# 저장소 루트에서 실행. DSC의 get/test/set 작업은 호출하지 않는다.
param([Parameter(Mandatory)][ValidateSet('Lint', 'Validate')][string]$Mode)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)

function Test-PowerShellSource {
    param([string]$Location, [string]$Code)

    $settings = $analyzerSettings.Clone()
    # 셸 초기화와 자동완성은 CLI가 생성한 코드와 전역 변수를 사용한다.
    if ($Location -eq 'features/powershell/profile.ps1') {
        $settings.ExcludeRules += @('PSAvoidGlobalVars', 'PSAvoidUsingInvokeExpression', 'PSUseSingularNouns')
    }

    $inputParameters = if ($PSBoundParameters.ContainsKey('Code')) {
        @{ ScriptDefinition = $Code }
    }
    else {
        @{ Path = $Location }
    }
    foreach ($issue in (Invoke-ScriptAnalyzer @inputParameters -Settings $settings)) {
        # Severity를 Error와 Warning으로 한정하면 ParseError가 빠진다.
        if ($issue.Severity -eq 'Information') {
            continue
        }
        "$Location($($issue.Line)) [$($issue.RuleName)] $($issue.Message)"
    }
}

function Get-DscSchema {
    param([string]$Type)

    if (-not $schemas.ContainsKey($Type)) {
        $schema = switch ($Type) {
            'configuration' {
                dsc schema -t configuration
            }
            'Microsoft.DSC/Include' {
                dsc schema -t include
            }
            default {
                dsc resource schema -r $Type
            }
        }
        if ($LASTEXITCODE -ne 0 -or -not $schema) {
            throw "DSC 스키마 조회 실패 ($Type)"
        }
        # 어댑터용 매니페스트의 속성 스키마는 embedded 아래에 있다.
        if ($Type -like 'lyra95.*/*') {
            $schema = ($schema | ConvertFrom-Json -AsHashtable).embedded | ConvertTo-Json -Depth 100 -Compress
        }
        $schemas[$Type] = $schema -join [Environment]::NewLine
    }
    return $schemas[$Type]
}

function Test-DscDocument {
    param([string]$Path, [string]$Json)

    if ($Path -like '*.dsc.configResource.yaml') {
        $validation = dsc config validate -f $Path -o json | ConvertFrom-Json
        if ($LASTEXITCODE -ne 0 -or $validation.valid -ne $true) {
            throw "DSC 구성 리소스 검증 실패 ($Path)"
        }
        return
    }

    $null = Test-Json -Json $Json -Schema (Get-DscSchema configuration) -ErrorAction Stop
    $document = $Json | ConvertFrom-Json -AsHashtable
    $resolvedProperties = @{}
    if ($document['parameters'] -or $document['variables']) {
        # 진입점의 매개변수와 변수를 실제 타입으로 검사한다. envvar()와 reference()는 실행 시에만 평가할 수 있다.
        $resolved = dsc config resolve -f $Path -o json `
            --preserve-properties lyra95.Environment/UserPathEntry `
            --preserve-properties lyra95.FileSystem/LinkDestination `
            --preserve-properties OpenDsc.FileSystem/SymbolicLink `
            --preserve-properties OpenDsc.FileSystem/Directory | ConvertFrom-Json -AsHashtable
        if ($LASTEXITCODE -ne 0) {
            throw "DSC 진입점 해석 실패 ($Path)"
        }
        foreach ($item in $resolved.resources) {
            $resolvedProperties["$($item.type)/$($item.name)"] = $item.properties
        }
    }
    $dependencies = @{}
    foreach ($resource in $document.resources) {
        $id = "[resourceId('$($resource.type)', '$($resource.name)')]"
        if ($dependencies.ContainsKey($id)) {
            throw "리소스 중복 $id"
        }
        $dependencies[$id] = @($resource['dependsOn'] | Where-Object { $_ })

        # VSComponents는 속성 스키마가 없어 어댑터가 실행 시 검사한다.
        if ($resource.type -eq 'Microsoft.VisualStudio.DSC/VSComponents' -and
            $resource['directives']?['requireAdapter'] -in $null, 'Microsoft.Adapter/PowerShell') {
            Write-Verbose "$id 속성은 dsc config test로 검사"
            continue
        }

        $properties = $resolvedProperties["$($resource.type)/$($resource.name)"] ?? $resource.properties
        $schema = Get-DscSchema $resource.type
        try {
            $null = Test-Json -Json (ConvertTo-Json -InputObject $properties -Depth 100 -Compress) -Schema $schema -ErrorAction Stop
        }
        catch {
            throw "$id — $_"
        }

        if ($resource.type -eq 'Microsoft.DSC/Include' -and $properties['configurationFile']) {
            $child = Join-Path (Split-Path -Parent $Path) $properties.configurationFile
            if (-not (Test-Path -LiteralPath $child -PathType Leaf)) {
                throw "Include 파일 없음 $child"
            }
            if ((Resolve-Path -LiteralPath $child).Path -eq $Path) {
                throw "자기 자신을 Include할 수 없습니다."
            }
        }
    }

    # 문서 내 참조를 확인하고, 선행 조건을 모두 충족한 리소스부터 제거
    foreach ($id in $dependencies.Keys) {
        foreach ($dependency in $dependencies[$id]) {
            if (-not $dependencies.ContainsKey($dependency)) {
                throw "$id — 잘못된 dependsOn $dependency"
            }
        }
    }
    while ($dependencies.Count) {
        $ready = @($dependencies.Keys | Where-Object {
                -not ($dependencies[$_] | Where-Object { $dependencies.ContainsKey($_) })
            })
        if (-not $ready.Count) {
            throw "순환 의존성 확인 필요 $($dependencies.Keys -join ', ')"
        }
        foreach ($id in $ready) {
            $dependencies.Remove($id)
        }
    }
}

$files = git -c core.quotePath=false ls-files --cached --others --exclude-standard -- '*.yaml' '*.yml' '*.ps1' '*.psd1' '*.psm1'
if ($LASTEXITCODE -ne 0) {
    throw 'Git 파일 목록 조회 실패'
}
$files = @($files | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf })
# bootstrap/winget.yaml은 Makefile에서 winget configure validate로 검사한다.
$documents = @($files -match '\.ya?ml$' -ne 'bootstrap/winget.yaml')
$schemas = @{}
$issues = [Collections.Generic.List[string]]::new()
$scriptCount = 0

if ($Mode -eq 'Lint') {
    $analyzerSettings = Import-PowerShellDataFile ./PSScriptAnalyzerSettings.psd1
    foreach ($file in ($files -match '\.ps[dm]?1$')) {
        foreach ($issue in (Test-PowerShellSource -Location $file)) {
            $issues.Add($issue)
        }
        $scriptCount++
    }
}

foreach ($file in $documents) {
    try {
        $json = yq -o=json -I=0 '.' $file
        if ($LASTEXITCODE -ne 0 -or $json -isnot [string]) {
            throw '단일 YAML 문서를 읽지 못했습니다.'
        }
        if ($Mode -eq 'Validate') {
            Test-DscDocument -Path (Resolve-Path -LiteralPath $file).Path -Json $json
            continue
        }
        $document = $json | ConvertFrom-Json -AsHashtable
        foreach ($resource in $document.resources) {
            if ($resource['type'] -ne 'Microsoft.DSC.Transitional/PowerShellScript') {
                continue
            }
            foreach ($key in 'getScript', 'testScript', 'setScript') {
                $code = $resource.properties[$key]
                if (-not $code) {
                    continue
                }
                $location = "$file/$($resource.name)/$key"
                foreach ($issue in (Test-PowerShellSource -Location $location -Code $code)) {
                    $issues.Add($issue)
                }
                $scriptCount++
            }
        }
    }
    catch {
        $issues.Add("$file — $_")
    }
}

if ($issues.Count) {
    $issues | ForEach-Object { [Console]::Error.WriteLine($_) }
    throw "$Mode 검사 실패 ($($issues.Count)건)"
}
if ($Mode -eq 'Lint') {
    "PowerShell 검사 통과 ($($scriptCount)개)"
}
else {
    "DSC 구성 검사 통과 ($($documents.Count)개)"
}

# 셸 초기화와 자동완성을 위해 CLI가 생성한 PowerShell 코드를 실행한다.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingInvokeExpression', '')]
# 자동완성 스크립트가 생성하는 전역 변수를 재사용한다.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', 'global:__podmanCompleterBlock')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', 'global:__kubectlCompleterBlock')]
# hosts와 known_hosts 파일 이름을 함수명에 유지한다.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', 'global:Open-Hosts')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', 'global:Open-KnownHosts')]
param()

$PSDefaultParameterValues['*:Encoding'] = 'utf8'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding = [System.Text.Encoding]::UTF8

# Starship
Invoke-Expression (@(&starship init powershell --print-full-init) -join "`n")

# file listup: Ctrl+t
Set-PSReadLineKeyHandler -Chord 'Ctrl+t' -ScriptBlock {
    Invoke-FzfPsReadlineHandlerProvider
}

# command history: Ctrl+r
Set-PSReadLineKeyHandler -Chord 'Ctrl+r' -ScriptBlock {
    Invoke-FzfPsReadlineHandlerHistory
}

# interactive 환경에서 winget search만 단독으로 실행하면 fzf로 검색
Set-PSReadLineOption -CommandValidationHandler {
    param($commandAst)

    $extent = $commandAst.Extent
    $line = $extent.StartScriptPosition.GetFullScript()
    if ($line -match '^\s*winget[ \t]+search\s*$') {
        [Microsoft.PowerShell.PSConsoleReadLine]::Replace($extent.StartOffset, $extent.Text.Length, 'Search-Winget')
    }
}
# 기본값인 AcceptLine은 CommandValidationHandler를 호출하지 않아 winget search 치환을 위해 변경
Set-PSReadLineKeyHandler -Chord Enter -Function ValidateAndAcceptLine

# mac-like open command
Set-Alias -Name open -Value Invoke-Item

Set-Alias -Name which -Value Get-Command

function global:Open-Hosts {
    $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    Start-Process -FilePath notepad.exe -Verb RunAs -ArgumentList "`"$hostsPath`""
}

function global:Open-KnownHosts {
    notepad.exe (Join-Path $HOME '.ssh\known_hosts')
}

# misc
Set-PSReadLineOption -HistoryNoDuplicates:$True

function Invoke-ExpressionGlobal {
    param([string]$Script)

    $existingVariables = Get-Variable -Scope Global | Select-Object -ExpandProperty Name
    $existingFunctions = Get-ChildItem function: | Select-Object -ExpandProperty Name

    Invoke-Expression $Script

    Get-Variable | Where-Object { $_.Name -notin $existingVariables } | ForEach-Object {
        Set-Variable -Name $_.Name -Value $_.Value -Scope Global
    }

    Get-ChildItem function: | Where-Object { $_.Name -notin $existingFunctions } | ForEach-Object {
        Set-Item "function:global:$($_.Name)" -Value $_.ScriptBlock
    }
}

# if codex is installed, set up completion
if (Get-Command codex -ErrorAction SilentlyContinue) {
    Invoke-Expression (codex completion powershell | Out-String)
}

# Claude 전용 자동완성
if (Get-Command carapace -CommandType Application -ErrorAction SilentlyContinue) {
    carapace claude powershell | Out-String | Invoke-Expression
}

# podman
Set-Alias -Name docker -Value podman
Register-ArgumentCompleter -CommandName 'podman', 'docker' -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)

    if (-not $global:__podmanCompleterBlock) {
        Invoke-ExpressionGlobal (podman completion powershell | Out-String)
    }

    $global:__podmanCompleterBlock.Invoke($wordToComplete, $commandAst, $cursorPosition)
}

# kubectl
if (Get-Command kubectl -ErrorAction SilentlyContinue) {
    Set-Alias -Name k -Value kubectl
    Register-ArgumentCompleter -CommandName 'kubectl', 'k' -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)

        if (-not $global:__kubectlCompleterBlock) {
            Invoke-ExpressionGlobal (kubectl completion powershell | Out-String)
        }

        $global:__kubectlCompleterBlock.Invoke($wordToComplete, $commandAst, $cursorPosition)
    }
}

function global:Set-Writable($Path) {
    $file = if ($Path -is [IO.FileInfo]) {
        $Path
    }
    else {
        Get-Item -LiteralPath $Path -ErrorAction Stop
    }
    if ($file.IsReadOnly) {
        $file.IsReadOnly = $false
    }
}

# 파일 내용은 다시 인코딩하지 않고 UTF-8 BOM만 변경
function global:Test-Utf8Preamble([byte[]]$Content) {
    $preamble = [Text.Encoding]::UTF8.GetPreamble()
    if ($Content.Length -lt $preamble.Length) {
        return $false
    }
    return [Linq.Enumerable]::SequenceEqual($preamble, [byte[]]$Content[0..($preamble.Length - 1)])
}

function global:Add-Bom($Path) {
    $file = Get-Item -LiteralPath $Path -ErrorAction Stop
    $content = [IO.File]::ReadAllBytes($file.FullName)
    if (Test-Utf8Preamble $content) {
        Write-Output "The file already starts with a UTF-8 BOM."
        return
    }

    Set-Writable $file
    [IO.File]::WriteAllBytes($file.FullName, [Text.Encoding]::UTF8.GetPreamble() + $content)
    Write-Output "BOM added to the file."
}

function global:Test-Bom($Path) {
    $file = Get-Item -LiteralPath $Path -ErrorAction Stop
    $reader = [IO.BinaryReader]::new($file.OpenRead())
    try {
        $prefix = $reader.ReadBytes([Text.Encoding]::UTF8.GetPreamble().Length)
    }
    finally {
        $reader.Dispose()
    }
    if (Test-Utf8Preamble $prefix) {
        Write-Output "BOM : $($file.FullName)"
    }
    else {
        Write-Output "NO BOM : $($file.FullName)"
    }
}

function global:Remove-Bom($Path) {
    $file = Get-Item -LiteralPath $Path -ErrorAction Stop
    $content = [IO.File]::ReadAllBytes($file.FullName)
    if (-not (Test-Utf8Preamble $content)) {
        Write-Output "The file does not start with a UTF-8 BOM."
        return
    }

    Set-Writable $file
    $offset = [Text.Encoding]::UTF8.GetPreamble().Length
    $payload = [byte[]]::new($content.Length - $offset)
    [Array]::Copy($content, $offset, $payload, 0, $payload.Length)
    [IO.File]::WriteAllBytes($file.FullName, $payload)
    Write-Output "BOM removed from the file."
}

function global:ConvertFrom-CRLF($Path) {
    $file = Get-Item -LiteralPath $Path -ErrorAction Stop
    $content = [IO.File]::ReadAllText($file.FullName)
    Set-Writable $file
    [IO.File]::WriteAllText($file.FullName, $content.Replace("`r`n", "`n"))
    Write-Output "CRLF line endings replaced with LF line endings."
}

function global:Reload {
    . $PROFILE
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
}

function global:Search-Winget {
    $selectedPackage = & { $ErrorActionPreference = 'SilentlyContinue'; winget search "" | Select-Object -Skip 5 | fzf }
    if (-not $selectedPackage) {
        return
    }
    $columns = $selectedPackage.Trim() -split '\s\s+'
    $packageId = $columns[1]
    if (-not $packageId) {
        return
    }
    $answer = Read-Host "Install $packageId? (y/n)"
    if ($answer -eq "y") {
        winget install "$packageId"
    }
}

Set-Alias -Name touch -Value Touch-File
function Touch-File {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '', Justification = 'Match the Unix touch command.')]
    param([Parameter(Mandatory)][string]$Path)

    $file = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($null -eq $file) {
        $null = New-Item -ItemType File -Path $Path -ErrorAction Stop
        return
    }
    $file.LastWriteTime = Get-Date
}


Set-Alias -Name dotenv -Value Set-DotEnv
function global:Set-DotEnv {
    [CmdletBinding()]
    param(
        # .env 파일 경로 (기본값: 현재 디렉토리의 .env)
        [Parameter(Position = 0)]
        [string]$Path = ".env",

        # 이미 존재하는 환경변수를 덮어쓸지 여부
        [switch]$Override
    )

    if (-not (Test-Path -Path $Path -PathType Leaf)) {
        Write-Error "Dotenv file not found: $Path"
        return
    }

    Get-Content -Path $Path -Encoding UTF8 | ForEach-Object {
        $line = $_.Trim()

        # 빈 줄, 주석(#) 건너뛰기
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith('#')) {
            return
        }

        # "export KEY=VALUE" 형식 지원
        if ($line -match '^export\s+') {
            $line = $line -replace '^export\s+', ''
        }

        # KEY=VALUE 파싱 (값에 = 이 포함되어도 처리)
        $separatorIndex = $line.IndexOf('=')
        if ($separatorIndex -lt 1) {
            Write-Warning "Skipping malformed line: $line"
            return
        }

        $key = $line.Substring(0, $separatorIndex).Trim()
        $value = $line.Substring($separatorIndex + 1).Trim()

        # 따옴표 제거 ("value" 또는 'value')
        if ($value.Length -ge 2) {
            if (($value.StartsWith('"') -and $value.EndsWith('"')) -or
                ($value.StartsWith("'") -and $value.EndsWith("'"))) {
                $value = $value.Substring(1, $value.Length - 2)
            }
        }

        # 큰따옴표 값의 이스케이프 처리 (\n, \t 등)
        $value = $value -replace '\\n', "`n" -replace '\\t', "`t"

        # 기존 환경변수가 있고 -Override가 없으면 건너뛰기
        $existing = [Environment]::GetEnvironmentVariable($key, 'Process')
        if ($null -ne $existing -and -not $Override) {
            Write-Verbose "Skipping existing variable: $key"
            return
        }

        [Environment]::SetEnvironmentVariable($key, $value, 'Process')
        Write-Verbose "Loaded: $key"
    }
}

# ~/.config/my-ps-scripts/*.ps1 로드 (파일명 순, 하나가 깨져도 나머지는 로드)
$myPsScripts = Join-Path $HOME '.config\my-ps-scripts'
if (Test-Path -Path $myPsScripts -PathType Container) {
    foreach ($scriptFile in Get-ChildItem -Path $myPsScripts -Filter '*.ps1' -File | Sort-Object Name) {
        try {
            . $scriptFile.FullName
        }
        catch {
            Write-Warning "Failed to load profile script: $($scriptFile.Name) - $($_.Exception.Message)"
        }
    }
}

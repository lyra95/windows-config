# 저장소 루트에서 실행. DSC의 get/test/set 작업은 호출하지 않는다.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)

# bootstrap/winget.yaml은 Makefile에서 winget configure validate로 검사한다.
$documents = @(./scripts/get-files.ps1 yaml yml | Where-Object { $_ -ne 'bootstrap/winget.yaml' })
$issues = [Collections.Generic.List[string]]::new()

foreach ($file in $documents) {
    try {
        if ($file -like '*.dsc.configResource.yaml') {
            # 종료 코드가 0이어도 valid가 false일 수 있다.
            $result = dsc config validate -f $file -o json | ConvertFrom-Json
            if ($LASTEXITCODE -ne 0 -or $result.valid -ne $true) {
                throw 'Failed to validate DSC configuration resource'
            }
        }
        else {
            # envvar()를 사용하는 속성은 실행 시 평가한다.
            $null = dsc config resolve -f $file -o json `
                --preserve-properties lyra95.Environment/UserPathEntry `
                --preserve-properties lyra95.FileSystem/FileSymbolicLink `
                --preserve-properties lyra95.FileSystem/Directory
            if ($LASTEXITCODE -ne 0) {
                throw 'Failed to resolve DSC configuration'
            }
        }
    }
    catch {
        $issues.Add("$file — $_")
    }
}

if ($issues.Count) {
    $issues | ForEach-Object { [Console]::Error.WriteLine($_) }
    throw "DSC validation failed (errors: $($issues.Count))"
}
"DSC validation passed (documents: $($documents.Count))"

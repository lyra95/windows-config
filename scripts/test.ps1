# DSC의 종료 코드가 0이어도 목표 상태와 다를 수 있음
param([Parameter(Mandatory)][string]$Path)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-DscMismatch {
    param([object[]]$Resources, [string]$Prefix)

    foreach ($resource in $Resources) {
        $name = "$Prefix$($resource.name)"
        if ($resource.result -is [array]) {
            Get-DscMismatch -Resources $resource.result -Prefix "$name/"
        }
        elseif ($resource.result.inDesiredState -ne $true) {
            $name
        }
    }
}

$env:PS_PROFILE_PATH = $PROFILE.CurrentUserCurrentHost
$output = dsc config test -f $Path -o json
if ($LASTEXITCODE -ne 0) {
    throw "DSC 검사 실패 ($Path, exit $LASTEXITCODE)"
}
$report = $output | ConvertFrom-Json
if ($report.hadErrors) {
    throw "DSC 리소스 검사 오류 ($Path)"
}

$mismatches = @(Get-DscMismatch -Resources $report.results)
if ($mismatches.Count) {
    throw "목표 상태와 다른 리소스 ($Path) — $($mismatches -join ', ')"
}
"DSC 상태 일치 ($Path)"

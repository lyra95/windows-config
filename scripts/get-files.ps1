# Git 추적 파일과 무시되지 않은 미추적 파일을 저장소 루트 기준으로 출력한다.
param(
    [Parameter(Mandatory, Position = 0, ValueFromRemainingArguments)]
    [string[]]$Extension
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot
$extensions = foreach ($item in $Extension) {
    '.' + $item.TrimStart('.')
}

$files = git -C $root -c core.quotePath=false ls-files --cached --others --exclude-standard
if ($LASTEXITCODE -ne 0) {
    throw 'Failed to list Git files'
}

foreach ($file in $files) {
    if ([IO.Path]::GetExtension($file) -in $extensions -and
        (Test-Path -LiteralPath (Join-Path $root $file) -PathType Leaf)) {
        $file
    }
}

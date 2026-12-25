# treefmt가 전달한 파일을 한 PowerShell 프로세스에서 처리
param(
    [Parameter(Mandatory, ValueFromRemainingArguments)]
    [string[]]$Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module PSScriptAnalyzer

foreach ($file in $Path) {
    $source = [IO.File]::ReadAllText($file)
    if ([string]::IsNullOrWhiteSpace($source)) { continue }

    $formatted = Invoke-Formatter -ScriptDefinition $source -Settings CodeFormattingStroustrup
    if ($source -cne $formatted) {
        [IO.File]::WriteAllText($file, $formatted)
    }
}

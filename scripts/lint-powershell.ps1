param(
    [Parameter(Mandatory, ValueFromRemainingArguments)]
    [string[]]$Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot
$settings = Import-PowerShellDataFile (Join-Path $root 'PSScriptAnalyzerSettings.psd1')
$issueCount = 0
foreach ($file in $Path) {
    foreach ($issue in (Invoke-ScriptAnalyzer -Path $file -Settings $settings)) {
        [Console]::Error.WriteLine("$file($($issue.Line)) [$($issue.RuleName)] $($issue.Message)")
        $issueCount++
    }
}

if ($issueCount) {
    throw "PowerShell lint failed (issues: $issueCount)"
}
"PowerShell lint passed (files: $($Path.Count))"

# treefmt가 전달한 파일을 한 PowerShell 프로세스에서 처리
param(
    [Parameter(Mandatory, ValueFromRemainingArguments)]
    [string[]]$Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$analyzer = Import-Module PSScriptAnalyzer -PassThru
$settings = Import-PowerShellDataFile (Join-Path $analyzer.ModuleBase 'Settings/CodeFormattingStroustrup.psd1')
$settings.Rules.PSPlaceOpenBrace.IgnoreOneLineBlock = $false
$settings.Rules.PSPlaceCloseBrace.IgnoreOneLineBlock = $false
$settings.Rules.PSAvoidTrailingWhitespace = @{ Enable = $true }
$settings.IncludeRules += 'PSAvoidTrailingWhitespace'

foreach ($file in $Path) {
    $source = [IO.File]::ReadAllText($file)
    if ([string]::IsNullOrWhiteSpace($source)) {
        continue
    }

    $formatted = Invoke-Formatter -ScriptDefinition $source -Settings $settings
    if ($source -cne $formatted) {
        [IO.File]::WriteAllText($file, $formatted)
    }
}

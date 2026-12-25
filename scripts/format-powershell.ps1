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

function Format-PowerShellWhitespace {
    param([string]$Code)

    # 문자열 내부의 줄바꿈은 건드리지 않고 구문상의 줄바꿈 앞 공백만 제거
    $tokens = $parseErrors = $null
    $null = [Management.Automation.Language.Parser]::ParseInput($Code, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors) {
        throw $parseErrors[0].Message
    }

    $result = [Text.StringBuilder]::new($Code)
    foreach ($token in $tokens | Where-Object Kind -EQ NewLine | Sort-Object { $_.Extent.StartOffset } -Descending) {
        $end = $token.Extent.StartOffset
        $start = $end
        while ($start -gt 0 -and $Code[$start - 1] -in ' ', "`t") {
            $start--
        }
        if ($start -lt $end -and ($start -eq 0 -or $Code[$start - 1] -ne '`')) {
            $null = $result.Remove($start, $end - $start)
        }
    }
    return $result.ToString().TrimEnd(' ', "`t")
}

foreach ($file in $Path) {
    $source = [IO.File]::ReadAllText($file)
    if ([string]::IsNullOrWhiteSpace($source)) {
        continue
    }

    $formatted = Invoke-Formatter -ScriptDefinition $source -Settings $settings
    $formatted = Format-PowerShellWhitespace -Code $formatted
    if ($source -cne $formatted) {
        [IO.File]::WriteAllText($file, $formatted)
    }
}

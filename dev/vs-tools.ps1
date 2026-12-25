# Rust MSVC 빌드용 C++ 워크로드와 Windows SDK를 함께 확인
param([Parameter(Mandatory)][ValidateSet('Test', 'Set')][string]$Mode)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$installerDirectory = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer'
$vswhere = Join-Path $installerDirectory 'vswhere.exe'
$components = @(
    'Microsoft.VisualStudio.Workload.VCTools'
    'Microsoft.VisualStudio.Component.VC.Tools.x86.x64'
    'Microsoft.VisualStudio.Component.Windows11SDK.26100'
)
$buildToolsFilter = @('-products', 'Microsoft.VisualStudio.Product.BuildTools', '-version', '[17,18)', '-latest', '-property', 'installationPath')

function Test-BuildToolchain {
    if (-not (Test-Path -LiteralPath $vswhere)) {
        return $false
    }
    $matchingInstallation = & $vswhere @buildToolsFilter -requires @components
    if ($LASTEXITCODE -ne 0) {
        throw "vswhere 실행 실패 (exit $LASTEXITCODE)"
    }
    return [bool]$matchingInstallation
}

if ($Mode -eq 'Test') {
    return Test-BuildToolchain
}
if (Test-BuildToolchain) {
    return
}
$installationPath = & $vswhere @buildToolsFilter
if ($LASTEXITCODE -ne 0 -or -not $installationPath) {
    throw 'Visual Studio 2022 Build Tools 설치 경로를 찾을 수 없습니다.'
}
$installerArguments = @('modify', '--installPath', ('"{0}"' -f $installationPath), '--quiet', '--norestart', '--includeRecommended')
foreach ($component in $components) {
    $installerArguments += @('--add', $component)
}
$process = Start-Process -FilePath "$installerDirectory\setup.exe" -ArgumentList $installerArguments -Wait -PassThru -WindowStyle Hidden
if ($process.ExitCode -eq 3010) {
    Write-Warning '빌드 도구 설치 후 재부팅이 필요합니다.'; return
}
if ($process.ExitCode -ne 0 -or -not (Test-BuildToolchain)) {
    throw "C++ 빌드 도구 및 SDK 설치 실패 (exit $($process.ExitCode))"
}

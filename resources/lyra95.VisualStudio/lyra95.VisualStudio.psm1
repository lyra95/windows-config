Set-StrictMode -Version Latest

$installer = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer'

function Get-BuildToolsPath {
    param([string]$ChannelId, [string[]]$Components)

    # DSC가 WinGet 설치 전에 상태를 조회할 수 있다.
    $locator = Join-Path $installer 'vswhere.exe'
    if (!(Test-Path -LiteralPath $locator -PathType Leaf)) {
        return
    }

    $options = @('-products', 'Microsoft.VisualStudio.Product.BuildTools', '-format', 'json', '-utf8')
    if ($Components) {
        $options += '-requires'
        $options += $Components
    }
    $json = & $locator @options
    if ($LASTEXITCODE -ne 0) {
        throw "vswhere failed (exit $LASTEXITCODE)"
    }
    $instances = $json | ConvertFrom-Json -ErrorAction Stop
    $instances | Where-Object channelId -EQ $ChannelId | Select-Object -First 1 -ExpandProperty installationPath
}

[DscResource()]
class BuildToolsComponents {
    [DscProperty(Key)]
    [ValidateNotNullOrEmpty()]
    [string]$ChannelId

    [DscProperty(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9._-]*$')]
    [string[]]$Components

    [DscProperty(NotConfigurable)]
    [bool]$Installed

    [BuildToolsComponents] Get() {
        $state = [BuildToolsComponents]::new()
        $state.ChannelId = $this.ChannelId
        $state.Components = $this.Components
        $state.Installed = [bool](Get-BuildToolsPath $this.ChannelId $this.Components)
        return $state
    }

    [bool] Test() {
        return $this.Get().Installed
    }

    [void] Set() {
        if ($this.Test()) {
            return
        }
        $path = Get-BuildToolsPath $this.ChannelId
        if (!$path) {
            throw "Build Tools not found on channel $($this.ChannelId)"
        }

        $setup = Join-Path $script:installer 'setup.exe'
        $options = @('modify', '--installPath', ('"{0}"' -f $path), '--quiet', '--norestart', '--includeRecommended')
        foreach ($component in $this.Components) {
            $options += '--add', $component
        }
        $process = Start-Process -FilePath $setup -ArgumentList $options -WindowStyle Hidden -Wait -PassThru -ErrorAction Stop
        if ($process.ExitCode -notin 0, 3010) {
            throw "Build Tools setup failed (exit $($process.ExitCode))"
        }
        if ($process.ExitCode -eq 3010) {
            Write-Warning 'Restart Windows to finish installing Build Tools.'
        }
        if (!$this.Test()) {
            throw 'Required Build Tools components are missing after setup'
        }
    }
}
[DscResource()]
class NpmGlobalPackage {
    [DscProperty(Key)]
    [ValidatePattern('^(@[a-z0-9][a-z0-9._-]*/)?[a-z0-9][a-z0-9._-]*$')]
    [string]$Name

    [DscProperty(NotConfigurable)]
    [bool]$Installed

    [NpmGlobalPackage] Get() {
        $state = [NpmGlobalPackage]::new()
        $state.Name = $this.Name

        $output = npm.cmd list --global --depth=0 --json
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to list global npm packages (exit $LASTEXITCODE)"
        }

        $packages = $output | ConvertFrom-Json -AsHashtable -ErrorAction Stop
        $state.Installed = [bool]$packages.dependencies?.ContainsKey($this.Name)
        return $state
    }

    [bool] Test() {
        return $this.Get().Installed
    }

    [void] Set() {
        if ($this.Test()) {
            return
        }

        npm.cmd install --global -- $this.Name | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to install $($this.Name) (exit $LASTEXITCODE)"
        }
        if (-not $this.Test()) {
            throw "Could not verify global installation of $($this.Name)."
        }
    }
}

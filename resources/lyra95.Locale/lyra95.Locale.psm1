[DscResource()]
class SystemLocale {
    [DscProperty(Key)]
    [ValidateNotNullOrEmpty()]
    [string]$Name

    [SystemLocale] Get() {
        $state = [SystemLocale]::new()
        $state.Name = (Get-WinSystemLocale -ErrorAction Stop).Name
        return $state
    }

    [bool] Test() {
        return $this.Get().Name -eq $this.Name
    }

    [void] Set() {
        if ($this.Test()) {
            return
        }

        Set-WinSystemLocale -SystemLocale $this.Name -ErrorAction Stop
        Write-Warning 'Restart Windows to finish changing the system locale.'
    }
}

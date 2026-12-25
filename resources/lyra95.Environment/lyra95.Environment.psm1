[DscResource()]
class UserPathEntry {
    [DscProperty(Key)]
    [ValidatePattern('^(?!\s)(?!.*\s$)[^;]+$')]
    [string]$Directory

    [DscProperty(NotConfigurable)]
    [bool]$Present

    hidden [bool] ContainsDirectory([string]$userPath) {
        $entries = $userPath.Split([IO.Path]::PathSeparator, [StringSplitOptions]::TrimEntries)
        return $entries -contains $this.Directory
    }

    [UserPathEntry] Get() {
        $state = [UserPathEntry]::new()
        $state.Directory = $this.Directory
        $state.Present = $this.ContainsDirectory([Environment]::GetEnvironmentVariable('Path', 'User'))
        return $state
    }

    [bool] Test() {
        return $this.Get().Present
    }

    [void] Set() {
        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        if ($this.ContainsDirectory($userPath)) {
            return
        }

        # 기존 항목의 순서와 표기를 유지한다.
        $newPath = (@($userPath, $this.Directory) | Where-Object { $_ }) -join [IO.Path]::PathSeparator
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
    }
}

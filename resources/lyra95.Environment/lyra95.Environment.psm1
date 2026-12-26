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

    hidden [string] GetUpdatedPath([string]$userPath) {
        if ($this.ContainsDirectory($userPath)) {
            return $userPath
        }

        # 기존 항목의 순서와 표기를 유지한다.
        return (@($userPath, $this.Directory) | Where-Object { $_ }) -join [IO.Path]::PathSeparator
    }

    [void] Set() {
        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $newPath = $this.GetUpdatedPath($userPath)
        if ($newPath -cne $userPath) {
            [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        }
    }
}

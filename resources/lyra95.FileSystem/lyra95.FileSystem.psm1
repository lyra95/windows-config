[DscResource()]
class LinkDestination {
    [DscProperty(Key)]
    [ValidateNotNullOrEmpty()]
    [string]$Path

    [DscProperty(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Target

    [DscProperty(NotConfigurable)]
    [string]$ResolvedPath

    [DscProperty(NotConfigurable)]
    [bool]$Ready

    [LinkDestination] Get() {
        $state = [LinkDestination]::new()
        $state.Path = $this.Path
        $state.Target = $this.Target
        $state.ResolvedPath = $this.Path

        # 어댑터 호스트와 무관하게 콘솔용 PowerShell 프로필을 조회한다.
        if ($this.Path -eq '$PROFILE.CurrentUserCurrentHost') {
            $state.ResolvedPath = pwsh.exe -NoProfile -Command '$PROFILE.CurrentUserCurrentHost'
            if ($LASTEXITCODE -ne 0 -or -not $state.ResolvedPath) {
                throw '프로필 경로를 확인하지 못했습니다.'
            }
        }

        $item = Get-Item -LiteralPath $state.ResolvedPath -Force -ErrorAction SilentlyContinue
        $state.Ready = (Test-Path -LiteralPath $this.Target -PathType Leaf) -and
        ($null -eq $item -or ($item.LinkType -eq 'SymbolicLink' -and -not $item.PSIsContainer))
        return $state
    }

    [bool] Test() {
        return $this.Get().Ready
    }

    [void] Set() {
        $state = $this.Get()
        if ($state.Ready) {
            return
        }

        if (-not (Test-Path -LiteralPath $this.Target -PathType Leaf)) {
            throw "링크 원본을 찾을 수 없습니다. $($this.Target)"
        }

        $destination = $state.ResolvedPath
        $item = Get-Item -LiteralPath $destination -Force -ErrorAction Stop
        if ($item.PSIsContainer -or $item.LinkType -eq 'SymbolicLink') {
            throw "백업할 수 없는 경로입니다. $destination"
        }

        Move-Item -LiteralPath $destination -Destination "$destination.backup-$([guid]::NewGuid())" -ErrorAction Stop
    }
}

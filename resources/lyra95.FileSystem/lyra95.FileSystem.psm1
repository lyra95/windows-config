[DscResource()]
class Directory {
    [DscProperty(Key)]
    [ValidateNotNullOrEmpty()]
    [string]$Path

    [DscProperty(NotConfigurable)]
    [bool]$Exists

    [Directory] Get() {
        $state = [Directory]::new()
        $state.Path = $this.Path
        $state.Exists = [IO.Directory]::Exists($this.Path)
        return $state
    }

    [bool] Test() {
        return $this.Get().Exists
    }

    [void] Set() {
        $null = [IO.Directory]::CreateDirectory($this.Path)
    }
}

[DscResource()]
class FileSymbolicLink {
    [DscProperty(Key)]
    [ValidateNotNullOrEmpty()]
    [string]$Path

    [DscProperty(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Target

    [FileSymbolicLink] Get() {
        $state = [FileSymbolicLink]::new()
        $state.Path = $this.Path
        $item = Get-Item -LiteralPath $this.Path -Force -ErrorAction SilentlyContinue
        if ($null -ne $item -and $item.LinkType -eq 'SymbolicLink' -and -not $item.PSIsContainer) {
            $state.Target = $item.LinkTarget
        }
        return $state
    }

    [bool] Test() {
        return $this.Get().Target -eq [IO.Path]::GetFullPath($this.Target) -and (Test-Path -LiteralPath $this.Target -PathType Leaf)
    }

    [void] Set() {
        if ($this.Test()) {
            return
        }

        if (-not (Test-Path -LiteralPath $this.Target -PathType Leaf)) {
            throw "Link target not found: $($this.Target)"
        }

        if ([IO.Path]::GetFullPath($this.Path) -eq [IO.Path]::GetFullPath($this.Target) -or (Test-Path -LiteralPath $this.Path -PathType Container)) {
            throw "Cannot replace this path with a file link: $($this.Path)"
        }

        $null = New-Item -ItemType SymbolicLink -Path $this.Path -Target $this.Target -Force -ErrorAction Stop
    }
}

[DscResource()]
class GitConfigSet {
    [DscProperty(Key)]
    [ValidateNotNullOrEmpty()]
    [string]$Key

    [DscProperty(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$Value

    [GitConfigSet] Get() {
        $state = [GitConfigSet]::new()
        $state.Key = $this.Key
        $path = Join-Path $env:USERPROFILE '.gitconfig'
        $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        if ($null -eq $item) {
            return $state
        }
        if ($item.LinkType -or $item.PSIsContainer) {
            throw "Expected a regular file at $path"
        }

        # include한 파일의 값은 교체 대상에서 제외한다.
        $values = @(git config get --file $path --no-includes --all --null -- $this.Key)
        if ($LASTEXITCODE -eq 1) {
            return $state
        }
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to read Git configuration ($path, exit $LASTEXITCODE)"
        }

        $state.Value = ($values -join "`n").TrimEnd([char]0).Split([char]0)
        return $state
    }

    [bool] Test() {
        return [System.Linq.Enumerable]::SequenceEqual([string[]]@($this.Get().Value), $this.Value)
    }

    [void] Set() {
        if ($this.Test()) {
            return
        }

        $path = Join-Path $env:USERPROFILE '.gitconfig'
        # 첫 값으로 기존 목록을 교체한 뒤 나머지를 선언 순서대로 추가한다.
        $option = '--all'
        foreach ($entry in $this.Value) {
            git config set --file $path $option -- $this.Key "$entry"
            if ($LASTEXITCODE -ne 0) {
                throw "Failed to update Git configuration ($($this.Key), exit $LASTEXITCODE)"
            }
            $option = '--append'
        }
    }
}

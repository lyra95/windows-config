using module ../lyra95.FileSystem.psd1

Describe 'FileSymbolicLink' {
    BeforeEach {
        $link = [FileSymbolicLink]::new()
        $link.Path = Join-Path $TestDrive 'link.txt'
        $link.Target = Join-Path $TestDrive 'target.txt'
        Set-Content $link.Path 'original'
    }

    It 'preserves the existing file when the link target is missing' {
        { $link.Set() } | Should -Throw '*Link target not found*'
        Get-Content $link.Path | Should -BeExactly 'original'
    }

    It 'rejects a link to itself' {
        $link.Target = $link.Path
        { $link.Set() } | Should -Throw '*Cannot replace this path with a file link*'
    }

    It 'replaces a regular file with a link and preserves the target on subsequent runs' {
        Set-Content $link.Target 'target'
        $link.Test() | Should -BeFalse
        $link.Set()
        $link.Test() | Should -BeTrue
        $link.Set()
        Get-Content $link.Path | Should -BeExactly 'target'
    }
}

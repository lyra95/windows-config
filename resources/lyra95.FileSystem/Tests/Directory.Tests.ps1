using module ../lyra95.FileSystem.psd1

Describe 'Directory' {
    It 'creates parent directories and preserves existing files on subsequent runs' {
        $directory = [Directory]::new()
        $directory.Path = Join-Path $TestDrive 'parent/child'
        $directory.Test() | Should -BeFalse
        $directory.Set()
        $directory.Test() | Should -BeTrue
        $file = Join-Path $directory.Path 'keep.txt'
        Set-Content $file 'keep'
        $directory.Set()
        Get-Content $file | Should -BeExactly 'keep'
    }
}

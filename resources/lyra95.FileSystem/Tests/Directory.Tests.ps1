using module ../lyra95.FileSystem.psd1

Describe 'Directory' {
    It '상위 디렉터리까지 생성하고 다시 실행해도 기존 파일을 유지한다' {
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

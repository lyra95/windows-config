using module ../lyra95.FileSystem.psd1

Describe 'FileSymbolicLink' {
    BeforeEach {
        $link = [FileSymbolicLink]::new()
        $link.Path = Join-Path $TestDrive 'link.txt'
        $link.Target = Join-Path $TestDrive 'target.txt'
        Set-Content $link.Path 'original'
    }

    It '원본이 없으면 기존 파일을 보존한다' {
        { $link.Set() } | Should -Throw '*링크 원본*'
        Get-Content $link.Path | Should -BeExactly 'original'
    }

    It '자기 자신을 링크 대상으로 지정할 수 없다' {
        $link.Target = $link.Path
        { $link.Set() } | Should -Throw '*교체할 수 없는*'
    }

    It '일반 파일을 링크로 교체하고 재실행해도 원본을 유지한다' {
        Set-Content $link.Target 'target'
        $link.Test() | Should -BeFalse
        $link.Set()
        $link.Test() | Should -BeTrue
        $link.Set()
        Get-Content $link.Path | Should -BeExactly 'target'
    }
}

using module ../lyra95.Environment.psd1

Describe 'UserPathEntry' {
    BeforeEach {
        $entry = [UserPathEntry]::new()
        $entry.Directory = 'C:\Tools'
    }

    It '공백과 대소문자가 달라도 기존 항목으로 인식한다' {
        $entry.ContainsDirectory('C:\bin; c:\tools ;C:\other') | Should -BeTrue
    }

    It '부분 일치와 빈 PATH는 기존 항목으로 인식하지 않는다' {
        $entry.ContainsDirectory('C:\Tools2;C:\Tools\sub') | Should -BeFalse
        $entry.ContainsDirectory('') | Should -BeFalse
    }

    It '여러 경로를 한 항목으로 추가할 수 없다' {
        { $entry.Directory = 'C:\one;C:\two' } | Should -Throw
    }

    It '기존 순서와 표기를 보존하며 새 항목을 한 번만 추가한다' {
        $updated = $entry.GetUpdatedPath('C:\bin; C:\Other')
        $updated | Should -BeExactly 'C:\bin; C:\Other;C:\Tools'
        $entry.GetUpdatedPath($updated) | Should -BeExactly $updated
        $entry.GetUpdatedPath('') | Should -BeExactly 'C:\Tools'
    }
}

using module ../lyra95.Environment.psd1

Describe 'UserPathEntry' {
    BeforeEach {
        $entry = [UserPathEntry]::new()
        $entry.Directory = 'C:\Tools'
    }

    It 'recognizes existing entries regardless of case and surrounding whitespace' {
        $entry.ContainsDirectory('C:\bin; c:\tools ;C:\other') | Should -BeTrue
    }

    It 'ignores partial matches and an empty PATH' {
        $entry.ContainsDirectory('C:\Tools2;C:\Tools\sub') | Should -BeFalse
        $entry.ContainsDirectory('') | Should -BeFalse
    }

    It 'rejects multiple paths in a single entry' {
        { $entry.Directory = 'C:\one;C:\two' } | Should -Throw
    }

    It 'appends an entry only once and preserves the order and spelling of existing entries' {
        $updated = $entry.GetUpdatedPath('C:\bin; C:\Other')
        $updated | Should -BeExactly 'C:\bin; C:\Other;C:\Tools'
        $entry.GetUpdatedPath($updated) | Should -BeExactly $updated
        $entry.GetUpdatedPath('') | Should -BeExactly 'C:\Tools'
    }
}

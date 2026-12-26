using module ../lyra95.Git.psd1

Describe 'GitConfigSet' {
    BeforeEach {
        $script:oldProfile = $env:USERPROFILE
        $env:USERPROFILE = $TestDrive
        $config = [GitConfigSet]::new()
        $config.Key = 'include.path'
        $config.Value = @('common config', 'home')
    }

    AfterEach {
        $env:USERPROFILE = $script:oldProfile
    }

    It 'detects changes in value order and replaces values without duplicates' {
        $config.Test() | Should -BeFalse
        $config.Set()
        $config.Get().Value | Should -Be @('common config', 'home')
        $config.Value = @('home', 'common config')
        $config.Test() | Should -BeFalse
        $config.Set()
        $config.Set()
        $config.Get().Value | Should -Be @('home', 'common config')
    }
}

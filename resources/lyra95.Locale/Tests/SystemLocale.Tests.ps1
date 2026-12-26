using module ../lyra95.Locale.psd1

Describe 'SystemLocale' {
    BeforeEach {
        $locale = [SystemLocale]::new()
        $locale.Name = 'ko-KR'
        Mock Get-WinSystemLocale -ModuleName lyra95.Locale { [cultureinfo]'en-US' }
        Mock Set-WinSystemLocale -ModuleName lyra95.Locale {}
        Mock Write-Warning -ModuleName lyra95.Locale {}
    }

    It 'skips the change and restart warning when the locale already matches' {
        Mock Get-WinSystemLocale -ModuleName lyra95.Locale { [cultureinfo]'ko-KR' }
        $locale.Test() | Should -BeTrue
        $locale.Set()
        Should -Invoke Set-WinSystemLocale -ModuleName lyra95.Locale -Times 0
        Should -Invoke Write-Warning -ModuleName lyra95.Locale -Times 0
    }

    It 'sets a different locale and requests a manual restart' {
        $locale.Get().Name | Should -BeExactly 'en-US'
        $locale.Test() | Should -BeFalse
        $locale.Set()
        Should -Invoke Set-WinSystemLocale -ModuleName lyra95.Locale -Times 1 -Exactly -ParameterFilter {
            $SystemLocale.Name -eq 'ko-KR' -and $ErrorAction -eq 'Stop'
        }
        Should -Invoke Write-Warning -ModuleName lyra95.Locale -Times 1 -Exactly -ParameterFilter {
            $Message -like '*Restart Windows*'
        }
    }

    It 'propagates a failed change without a restart warning' {
        Mock Set-WinSystemLocale -ModuleName lyra95.Locale { throw 'Locale change failed' }
        { $locale.Set() } | Should -Throw '*Locale change failed*'
        Should -Invoke Write-Warning -ModuleName lyra95.Locale -Times 0
    }
}

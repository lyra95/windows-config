using module ../lyra95.Windows.psd1

Describe 'PowerTimeout' {
    BeforeEach {
        $timeout = [PowerTimeout]::new()
        $timeout.Setting = 'Monitor'
        $timeout.SecondsAC = 900
        Mock Invoke-PowerCfg -ModuleName lyra95.Windows {
            'Current AC Power Setting Index: 0x00000384'
            'Current DC Power Setting Index: 0x00000258'
        }
    }

    It 'ignores battery timeouts and skips writes when AC already matches' {
        $timeout.Set()
        Should -Invoke Invoke-PowerCfg -ModuleName lyra95.Windows -Exactly -Times 1
        Should -Invoke Invoke-PowerCfg -ModuleName lyra95.Windows -Exactly -Times 1 -ParameterFilter {
            ($Arguments -join ' ') -eq '/query SCHEME_CURRENT SUB_VIDEO VIDEOIDLE'
        }
    }

    It 'updates only the AC value for <Setting> in the active plan' -ForEach @(
        @{ Setting = 'Monitor'; Subgroup = 'SUB_VIDEO'; AliasName = 'VIDEOIDLE'; Seconds = 600 }
        @{ Setting = 'Standby'; Subgroup = 'SUB_SLEEP'; AliasName = 'STANDBYIDLE'; Seconds = 0 }
        @{ Setting = 'Hibernate'; Subgroup = 'SUB_SLEEP'; AliasName = 'HIBERNATEIDLE'; Seconds = 0 }
    ) {
        $timeout.Setting = $Setting
        $timeout.SecondsAC = $Seconds
        $timeout.Set()
        Should -Invoke Invoke-PowerCfg -ModuleName lyra95.Windows -Exactly -Times 3
        Should -Invoke Invoke-PowerCfg -ModuleName lyra95.Windows -Exactly -Times 1 -ParameterFilter {
            ($Arguments -join ' ') -eq "/setacvalueindex SCHEME_CURRENT $Subgroup $AliasName $Seconds"
        }
        Should -Invoke Invoke-PowerCfg -ModuleName lyra95.Windows -Exactly -Times 1 -ParameterFilter {
            ($Arguments -join ' ') -eq '/setactive SCHEME_CURRENT'
        }
    }

    It 'does not treat a missing AC value as zero' {
        Mock Invoke-PowerCfg -ModuleName lyra95.Windows { 'Current DC Power Setting Index: 0x00000000' }
        $timeout.SecondsAC = 0
        { $timeout.Set() } | Should -Throw '*Cannot determine*'
        Should -Invoke Invoke-PowerCfg -ModuleName lyra95.Windows -Exactly -Times 1
    }

    It 'propagates powercfg errors without activating the plan' {
        Mock Invoke-PowerCfg -ModuleName lyra95.Windows { throw 'Write failed' } -ParameterFilter {
            $Arguments[0] -eq '/setacvalueindex'
        }
        $timeout.SecondsAC = 0
        { $timeout.Set() } | Should -Throw '*Write failed*'
        Should -Invoke Invoke-PowerCfg -ModuleName lyra95.Windows -Times 0 -ParameterFilter {
            $Arguments[0] -eq '/setactive'
        }
    }
}

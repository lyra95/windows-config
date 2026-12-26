using module ../lyra95.HyperV.psd1

Describe 'LabMachine' {
    BeforeEach {
        Set-StrictMode -Version Latest
        $lab = [LabMachine]::new()
        $lab.Stage = 'Child'
        Mock Get-LabState -ModuleName lyra95.HyperV { 'Child' }
        Mock Test-LabMachine -ModuleName lyra95.HyperV { $true }
    }

    It 'leaves an existing test machine unchanged' {
        Mock Set-LabStage -ModuleName lyra95.HyperV { throw 'unexpected change' }
        $lab.Set()
        $lab.Test() | Should -BeTrue
    }

    It 'rejects an uninitialized parent' {
        Mock Get-LabState -ModuleName lyra95.HyperV { 'Purged' }
        { $lab.Set() } | Should -Throw '*install Windows*'
    }

    It 'never resets the installation machine' {
        $lab.Stage = 'Absent'
        Mock Get-LabState -ModuleName lyra95.HyperV { 'Base' }
        { $lab.Set() } | Should -Throw '*Finish installation*'
    }

    It 'propagates ownership conflicts before making changes' {
        Mock Get-LabState -ModuleName lyra95.HyperV { throw 'Unmanaged VM' }
        $lab.Stage = 'Purged'
        { $lab.Set() } | Should -Throw '*Unmanaged VM*'
    }
}
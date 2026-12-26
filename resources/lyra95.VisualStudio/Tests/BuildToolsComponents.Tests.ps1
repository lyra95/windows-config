using module ../lyra95.VisualStudio.psd1

Describe 'BuildToolsComponents' {
    BeforeEach {
        Set-StrictMode -Version Latest
        $tools = [BuildToolsComponents]::new()
        $tools.ChannelId = 'VisualStudio.17.Release'
        $tools.Components = @('Microsoft.VisualStudio.Workload.VCTools', 'Microsoft.VisualStudio.Component.Windows11SDK.26100')
        Mock Start-Process -ModuleName lyra95.VisualStudio { throw 'Unexpected setup invocation' }
    }

    It 'reports missing tools before WinGet installs the locator' {
        Mock Test-Path -ModuleName lyra95.VisualStudio { $false } -ParameterFilter { $LiteralPath -like '*\vswhere.exe' }
        $tools.Test() | Should -BeFalse
        { $tools.Set() } | Should -Throw '*Build Tools not found*'
        Should -Invoke Start-Process -ModuleName lyra95.VisualStudio -Times 0
    }

    It 'skips setup when all requested components are installed' {
        Mock Get-BuildToolsPath -ModuleName lyra95.VisualStudio { 'C:\Build Tools' }
        $tools.Set()
        Should -Invoke Start-Process -ModuleName lyra95.VisualStudio -Times 0
        Should -Invoke Get-BuildToolsPath -ModuleName lyra95.VisualStudio -Times 1 -Exactly -ParameterFilter {
            $ChannelId -eq 'VisualStudio.17.Release' -and $Components.Count -eq 2
        }
    }

    Context 'missing components' {
        BeforeEach {
            Mock Get-BuildToolsPath -ModuleName lyra95.VisualStudio {
                if (!$PesterBoundParameters.ContainsKey('Components')) {
                    'C:\Build Tools'
                }
            }
        }

        It 'waits for the installer and verifies the result for exit <code>' -ForEach @( @{ code = 0 }, @{ code = 3010 } ) {
            Mock Write-Warning -ModuleName lyra95.VisualStudio {}
            Mock Start-Process -ModuleName lyra95.VisualStudio {
                Mock Get-BuildToolsPath -ModuleName lyra95.VisualStudio { 'C:\Build Tools' }
                [pscustomobject]@{ ExitCode = $code }
            }
            $tools.Set()
            $tools.Set()
            Should -Invoke Start-Process -ModuleName lyra95.VisualStudio -Times 1 -Exactly -ParameterFilter {
                $Wait -and $PassThru -and $FilePath -like '*\Installer\setup.exe' -and
                ($ArgumentList -join ' ') -eq 'modify --installPath "C:\Build Tools" --quiet --norestart --includeRecommended --add Microsoft.VisualStudio.Workload.VCTools --add Microsoft.VisualStudio.Component.Windows11SDK.26100'
            }
            Should -Invoke Write-Warning -ModuleName lyra95.VisualStudio -Times ([int]($code -eq 3010)) -Exactly
        }

        It 'reports a failed installer' {
            Mock Start-Process -ModuleName lyra95.VisualStudio { [pscustomobject]@{ ExitCode = 1603 } }
            { $tools.Set() } | Should -Throw '*exit 1603*'
        }

        It 'rejects a successful exit with missing components' {
            Mock Start-Process -ModuleName lyra95.VisualStudio { [pscustomobject]@{ ExitCode = 0 } }
            { $tools.Set() } | Should -Throw '*missing after setup*'
        }
    }
}
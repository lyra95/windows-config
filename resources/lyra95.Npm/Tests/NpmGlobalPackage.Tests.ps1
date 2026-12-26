using module ../lyra95.Npm.psd1

Describe 'NpmGlobalPackage' {
    BeforeEach {
        $package = [NpmGlobalPackage]::new()
        $package.Name = '@example/tool'
        Mock npm.cmd -ModuleName lyra95.Npm {
            '{"dependencies":{"@example/tool":{}}}'
        }
    }

    It 'skips installation when the package is already installed' {
        $package.Set()
        Should -Invoke npm.cmd -ModuleName lyra95.Npm -Exactly -Times 1
        Should -Invoke npm.cmd -ModuleName lyra95.Npm -Times 0 -ParameterFilter { $args[0] -eq 'install' }
    }

    It 'fails if the package is still missing after installation' {
        Mock npm.cmd -ModuleName lyra95.Npm { '{}' }
        { $package.Set() } | Should -Throw '*Could not verify global installation*'
        Should -Invoke npm.cmd -ModuleName lyra95.Npm -Times 1 -Exactly -ParameterFilter { $args[0] -eq 'install' }
    }
}

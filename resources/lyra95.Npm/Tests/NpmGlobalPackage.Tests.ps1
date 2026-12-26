using module ../lyra95.Npm.psd1

Describe 'NpmGlobalPackage' {
    BeforeEach {
        $package = [NpmGlobalPackage]::new()
        $package.Name = '@example/tool'
        Mock npm.cmd -ModuleName lyra95.Npm {
            '{"dependencies":{"@example/tool":{}}}'
        }
    }

    It '설치된 패키지는 다시 설치하지 않는다' {
        $package.Set()
        Should -Invoke npm.cmd -ModuleName lyra95.Npm -Exactly -Times 1
        Should -Invoke npm.cmd -ModuleName lyra95.Npm -Times 0 -ParameterFilter { $args[0] -eq 'install' }
    }

    It '설치 후에도 패키지가 없으면 실패한다' {
        Mock npm.cmd -ModuleName lyra95.Npm { '{}' }
        { $package.Set() } | Should -Throw '*설치를 확인할 수 없습니다*'
        Should -Invoke npm.cmd -ModuleName lyra95.Npm -Times 1 -Exactly -ParameterFilter { $args[0] -eq 'install' }
    }
}

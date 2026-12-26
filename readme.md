# Windows 설정

저장소 루트에서 DSC v3의 `dsc config`로 실행한다. WinGet은 패키지 설치에 사용한다.

## 준비

새 PC에서는 WinGet이 있는 일반 Windows PowerShell에서 시작한다. Visual C++ x64 런타임이 없으면 WinGet 구성 작업자가 시작되지 않을 수 있으므로 먼저 설치한다.

```powershell
winget install --id Microsoft.VCRedist.2015+.x64 --exact --source winget --scope machine
```

`bootstrap/winget.yaml`은 PowerShell 7과 Microsoft DSC 프리뷰를 설치한다. DSC 설치 전에도 실행할 수 있도록 이 파일만 WinGet 구성 0.2를 사용한다.

```powershell
winget configure -f .\bootstrap\winget.yaml
```

Microsoft Store 사용이 제한된 PC에서는 아래 명령으로 PowerShell 7을 설치하고 [DSC 공식 릴리스](https://github.com/PowerShell/DSC/releases)에서 Windows용 MSIX 번들을 설치한다.

```powershell
winget install --id Microsoft.PowerShell --exact --source winget
```

AI 구성 리소스는 DSC 3.4.0-preview.5부터 지원한다. Store 버전이 낮으면 [공식 릴리스](https://github.com/PowerShell/DSC/releases/tag/v3.4.0-preview.5)의 Windows 번들로 업데이트한다. 기존 안정판과 명령 별칭이 겹치면 프리뷰 설치를 확인한 뒤 안정판을 제거한다.

```powershell
Add-AppxPackage -Path https://github.com/PowerShell/DSC/releases/download/v3.4.0-preview.5/DSC-3.4.0-preview.5-Win.msixbundle
```

Windows용 preview.5에는 [registry.exe가 누락되어 있다](https://github.com/PowerShell/DSC/issues/1863). 이 버전에서는 [preview.4 x64 ZIP](https://github.com/PowerShell/DSC/releases/download/v3.4.0-preview.4/DSC-3.4.0-preview.4-x86_64-pc-windows-msvc.zip)의 서명된 `registry.exe`만 `~/.local/bin`에 복사한다. 시스템 구성 전에 관리자 PowerShell에서도 이 폴더가 PATH에 있어야 한다. 최초 설정에서 PATH에 아직 없다면 해당 세션에서 다음과 같이 추가한다.

```powershell
$env:Path += ";$HOME\.local\bin"
dsc resource schema -r Microsoft.Windows/Registry
```

PowerShell 7에서 아래 리소스가 모두 표시되는지 확인한다. `bootstrap/dsc.yaml`은 포맷과 린트에 필요한 PSScriptAnalyzer와 단위 테스트용 Pester를, `features/powershell/default.yaml`은 프로필에 필요한 PSFzf를 현재 사용자에게 설치한다. 검사 환경은 WinGet 1.30.320, DSC 3.4.0-preview.5, PowerShell 7.7.1(PSResourceGet 1.3.1)이다.

```powershell
pwsh --version
dsc --version
dsc resource list Microsoft.WinGet/Package
dsc resource list Microsoft.PowerShell.PSResourceGet/PSResourceList
```

## 적용 순서

1. PC에 맞는 시스템 구성을 관리자 PowerShell 7에서 적용한다. 두 구성 모두 공통 런타임, 개발자 모드, sudo, 전원 설정, WSL, Hyper-V, Rust 빌드 도구를 준비한다. Hyper-V를 지원하는 Windows 에디션과 펌웨어 가상화가 필요하다. 개인 PC에서는 비유니코드 프로그램용 시스템 로캘도 한국어로 변경한다.

```powershell
# 개인 PC. 회사 PC에서는 work.system.yaml을 사용한다.
dsc config set -f .\personal.system.yaml
```

2. Windows 기능이나 시스템 로캘이 변경되면 수동으로 재부팅한다. 관리자 PowerShell에서 같은 시스템 구성을 검사한다.

```powershell
dsc config test -f .\personal.system.yaml
```

3. 일반 사용자 PowerShell에서 PC에 맞는 구성 하나를 적용한다. 두 진입점 모두 Codex를 사용하므로 먼저 `node --version`과 `npm.cmd --version`이 동작하는지 확인한다. 두 구성 모두 `features/environment/default.yaml`에서 `lyra95.Environment/UserPathEntry`로 사용자 PATH에 `~/.local/bin`을 추가한다. 기존 경로는 순서와 표기를 유지한다. 이어 `features/powershell/default.yaml`에서 Starship, fzf, PSFzf를 설치하고 개인 스크립트 폴더를 만든 뒤 PowerShell 프로필을 연결한다.

```powershell
# 직접 dsc를 실행하는 PowerShell 7 콘솔에서 설정한다. make test는 자동으로 설정한다.
$env:PS_PROFILE_PATH = $PROFILE.CurrentUserCurrentHost
$dirs = Get-ChildItem features/*/*.dsc.configResource.yaml, resources/*/*.dsc.adaptedResource.json | Select-Object -ExpandProperty DirectoryName -Unique
$env:DSC_RESOURCE_PATH = (@($dirs) + @($env:DSC_RESOURCE_PATH) | Where-Object { $_ }) -join ';'

# 개인 PC
dsc config set -f .\personal.yaml
dsc config test -f .\personal.yaml

# 회사 PC
dsc config set -f .\work.yaml
dsc config test -f .\work.yaml
```

4. PATH와 프로필을 갱신하려면 터미널을 다시 연다. 검사 결과에서 `hadErrors`와 각 리소스의 `inDesiredState`를 함께 확인한다.

DSC는 `DSC_RESOURCE_PATH`에서 `*.dsc.adaptedResource.json`을 찾아 매니페스트의 상대 경로로 `resources/lyra95.*` 모듈을 로드한다. 사용자 모듈 폴더에 링크를 만들거나 `PSModulePath`를 수정할 필요가 없다.

`bootstrap/dsc.yaml`, `features/environment/default.yaml`, `features/powershell/default.yaml`은 루트 구성에서 불러오는 파일이다. 스크립트는 `$env:DSC_CONFIG_ROOT`를 저장소 루트로 사용한다. 개별 패키지 설치 프로그램이 UAC 승인을 요청할 수 있다.

## 개인·회사 프로필

`personal.yaml`과 `work.yaml`은 각각 `variables.profile`을 한 번 정의하고 `lyra95/Apps`와 `lyra95/Git`에 전달한다. 두 리소스 모두 `personal`과 `work`만 허용한다.

| profile    | 추가 앱 목록                  | Git 사용자 설정                |
| ---------- | ----------------------------- | ------------------------------ |
| `personal` | `features/apps/personal.yaml` | `features/git/.home.gitconfig` |
| `work`     | `features/apps/work.yaml`     | `features/git/.work.gitconfig` |

두 프로필 모두 카카오톡과 NVIDIA App을 Microsoft Store에서 설치한다. Windows Terminal과 JetBrains Mono Nerd Font도 공통으로 설치한다.

## 심볼릭 링크

`lyra95.FileSystem/FileSymbolicLink`는 Git 설정 링크, PowerShell 프로필, `~/.local/bin/docker.exe` 위치의 일반 파일이나 잘못된 링크를 백업 없이 교체한다. 원본이 없거나 링크 위치가 폴더이면 중단한다. Podman은 PATH와 기본 설치 경로에서 찾는다.

## Git 설정

`~/.gitconfig`는 일반 파일로 유지한다. Git이 자동으로 기록한 설정과 `git config --global`로 추가한 값은 이 PC에만 남는다.
공통 설정은 `features/git/.common.gitconfig`에서, 사용자 정보는 `features/git/.home.gitconfig` 또는 `features/git/.work.gitconfig`에서 수정한다.
DSC가 각각 `~/.common.gitconfig`과 프로필별 파일(`~/.home.gitconfig` 또는 `~/.work.gitconfig`)로 연결한다.

`lyra95.Git/GitConfigSet`은 `~/.gitconfig`의 지정한 키를 `value` 배열 순서대로 교체한다. 값이 하나여도 배열로 선언한다. 심볼릭 링크인 `~/.gitconfig`는 수정하지 않는다.
`include.path`에는 공통 설정과 선택한 프로필만 남는다. 직접 추가한 다른 `include.path`도 제거되며 다른 키는 유지된다.

## 환경별 진입점

각 PC에서 관리자 구성과 일반 사용자 구성을 순서대로 한 쌍만 실행한다. DSC가 리소스별로 권한 상승을 요청할 수 있을 때까지 진입점을 분리한다.

| 환경 | 관리자                 | 일반 사용자     |
| ---- | ---------------------- | --------------- |
| 개인 | `personal.system.yaml` | `personal.yaml` |
| 회사 | `work.system.yaml`     | `work.yaml`     |

두 환경 모두 일반 사용자 구성에서 kubectl, Helm, Kustomize, Podman CLI와 Desktop, Rustup을 설치한다. Podman은 WSL을 사용하며 `docker.exe`를 Podman CLI에 연결한다. 개인 PC에서는 넥슨 플러그와 ComfyUI를, 회사 PC에서는 Perforce를 추가한다.

## sudo와 전원 설정

두 관리자 구성은 `bootstrap/system.yaml`에서 개발자 모드와 Windows용 sudo를 켠다. sudo는 새 창에서 실행한다.

`features/windows/default.yaml`은 `lyra95.Windows/PowerTimeout`으로 활성 전원 관리 옵션의 전원 연결 시 대기 시간을 설정한다. `SecondsAC`는 초 단위이며 0은 자동 전환 안 함을 뜻한다. 화면은 15분 후 끄고 절전과 최대 절전에는 자동으로 진입하지 않는다. 배터리 설정과 최대 절전 기능 자체는 변경하지 않는다. 전원 관리 옵션을 전환하면 새 옵션에서 구성을 다시 적용해야 한다.

## 시스템 로캘

개인 PC의 관리자 구성에서만 `features/games/locale.yaml`을 포함한다. `lyra95.Locale/SystemLocale`의 `Name`은 비유니코드 프로그램에 사용할 시스템 로캘이다. 현재 값이 `ko-KR`과 다르면 변경하고 재부팅을 안내한다. 재부팅 후 관리자 PowerShell에서 `make test CONFIG=features/games/locale.yaml`로 확인한다.

## Rust 빌드 도구

두 관리자 진입점은 `features/rust/system.yaml`을 포함한다. 빌드 도구만 별도로 적용할 때는 아래 명령을 관리자 PowerShell 7에서 실행한다. DSC의 `resourceDiscovery: duringDeployment`로 실행 중에 리소스를 검색하므로 같은 구성에서 PSGallery의 `Microsoft.VisualStudio.DSC` 모듈을 현재 사용자에게 설치하고 `VSComponents`를 사용한다.

Visual Studio 2022 Build Tools 릴리스 채널에 C++ 워크로드, x86/x64 MSVC 도구와 Windows 11 SDK 26100을 지정한다. 설치 시 권장 구성 요소도 포함한다. Visual Studio Installer에서 재부팅을 요청하면 재부팅한 뒤 검사한다.

```powershell
dsc config set -f .\features\rust\system.yaml
make test CONFIG=features/rust/system.yaml
```

## AI 옵션

`lyra95/AI`는 uv, Codex, Claude Code, Carapace를 항상 설치한다. `enableComfy`는 개인 구성에서만 켠다. 기본값은 `false`이며 이미 설치된 ComfyUI는 그대로 둔다.

## npm 전역 패키지

`lyra95.Npm/NpmGlobalPackage`는 `name`으로 전역 설치 여부를 확인한다. 버전 갱신은 `make update-npm`에서 처리한다.

## Claude 자동완성

Claude CLI 구성 적용 후 PowerShell을 다시 열면 `features/powershell/profile.ps1`에서 `carapace claude powershell`로 Claude 전용 자동완성을 등록한다. 명령과 옵션 후보는 Carapace 버전에 따라 달라진다. 1.8.6에서는 `--model`에 일부 별칭만 표시되고 `--prompt-suggestions`의 값 후보는 제공되지 않는다.

## 업데이트

```powershell
make -n update           # 실행할 명령만 표시
make update              # 아래 두 작업을 차례로 실행
make update-powershell   # Update-PSResource로 PSGallery 모듈 업데이트
make update-npm          # npm이 있으면 전역 패키지 업데이트
```

저장소 루트에서 GNU Make로 실행한다. `make update`는 한 작업이 실패해도 나머지 작업을 시도하며, 실패한 작업이 있으면 0이 아닌 종료 코드를 반환한다. PowerShell 모듈은 실행 중에만 PSGallery를 신뢰하며 저장소 설정은 변경하지 않는다. `make -n update`는 업데이트 가능 여부를 조회하지 않는다. Podman CLI는 `winget upgrade --id Podman.CLI --exact`로 업데이트한다. NVIDIA App 업데이트는 앱에서 관리한다.

## 포맷과 검사

저장소 루트에서 GNU Make를 실행한다. 기본 구성에 GNU Make(`ezwinports.make`), PSScriptAnalyzer, Pester 5가 포함된다.
WinGet이 `make.exe`를 연결하므로 Make 설치 폴더를 PATH에 추가할 필요가 없다. 기존 PC에서는 `Get-Command make -All`로 우선순위를 확인한다. 기존 `GnuWin32.Make`와 해당 PATH 항목은 자동으로 제거하지 않는다.
린트에는 uv의 `uvx`, 포맷에는 `treefmt`, `-CommandWithArgs`를 지원하는 PowerShell 7 및 Node.js와 npm이 필요하다.
아래는 Go로 treefmt를 설치하고 빠진 도구를 준비하는 예시다.

```powershell
go install github.com/numtide/treefmt/v2@v2.6.0
winget install --id astral-sh.uv --exact --source winget
Install-PSResource PSScriptAnalyzer -Scope CurrentUser -Repository PSGallery
Install-PSResource Pester -Version '[5.5.0,6.0.0)' -Scope CurrentUser -Repository PSGallery
```

Go 실행 파일 설치 경로(기본값 `$HOME\go\bin`)와 `npx`가 PATH에 있어야 한다.
Prettier와 Taplo는 `npx`, yamllint는 `uvx`로 실행한다. 처음 실행할 때는 패키지를 내려받기 위해 네트워크 연결이 필요하다.

```powershell
make                              # make check와 동일. lint, validate, unit 실행
make fmt                          # treefmt로 파일 수정
make lint                         # YAML 문법과 PowerShell 정적 분석
make validate                     # DSC 문서 구조, Include 경로, dependsOn 검사
make unit                         # Pester로 커스텀 DSC 리소스 검사
make test                         # 현재 PC와 personal.yaml 비교
make test CONFIG=work.yaml         # 회사 PC
make test CONFIG=personal.system.yaml # 개인 PC 관리자 PowerShell
make test CONFIG=work.system.yaml     # 회사 PC 관리자 PowerShell
treefmt .\features\powershell\profile.ps1         # 파일 하나만 포맷
```

PowerShell은 PSScriptAnalyzer의 Stroustrup 프리셋에서 한 줄 블록 예외를 끄고 후행 공백을 정리한다.
`PSAvoidTrailingWhitespace`는 여러 줄 문자열 안이나 백틱 뒤의 줄 끝 공백도 제거한다. 값에 필요한 공백은 `$text + '  '`처럼 명시한다.
YAML과 Markdown은 Prettier, TOML은 Taplo로 정리한다.

각 모듈의 `Examples/`에는 DSC YAML 예제가, `Tests/`에는 Pester 테스트가 있다.
`make unit`은 임시 디렉터리에서 파일과 Git 설정을 검사하고 npm, powercfg 호출과 시스템 로캘 조회 및 변경은 모의 처리한다. PATH는 문자열로만 검사한다.
Git과 npm.cmd가 필요하며 파일 링크 테스트는 현재 계정에 심볼릭 링크 생성 권한이 있어야 한다.

`make check`는 저장소 파일과 PC 설정을 변경하지 않는다. PowerShell 린트는 `*.ps1`, `*.psm1`, `*.psd1` 파일만 검사한다.
`bootstrap/winget.yaml`은 `winget configure validate`로, `*.dsc.configResource.yaml`은 `dsc config validate`로 검사한다.
나머지 DSC 문서는 `dsc config resolve`로 구성 구조, 매개변수, Include 경로와 의존성을 검사한다. `dependsOn`은 같은 문서의 `[resourceId('타입', '이름')]` 형식으로 작성한다.
`resources/`의 PowerShell 클래스는 `*.dsc.adaptedResource.json`에 속성 스키마를 선언한다. `resolve`는 개별 리소스의 속성 스키마를 검사하지 않는다. 실제 속성과 설치 상태는 해당 구성의 `make test`로 확인한다. 예를 들어 `VSComponents`는 관리자 PowerShell에서 `make test CONFIG=features/rust/system.yaml`로 확인한다.
`make test`는 실제로 `dsc config test`를 실행하며 오류가 있거나 목표 상태와 다른 리소스가 있으면 실패한다.

## 메모

- [기타 설정](docs/settings.md)
- VS Code Dev Containers에서 Podman을 쓰려면 `"dev.containers.dockerPath": "podman"`을 설정한다.
- Podman 머신 저장 경로는 [관련 이슈](https://github.com/containers/podman/issues/13984)를 참고한다. 초기화 전에 `%USERPROFILE%\.local\share\containers\podman\machine\wsl\wsldist`에 원하는 디스크로 연결되는 정션을 만들 수 있다.
- GNU 툴체인도 필요하면 `rustup toolchain install stable-x86_64-pc-windows-gnu --profile minimal --component clippy`를 실행한다.

## TODO

- 간단한 interactive wrapper 스크립트 만들기
- VS Code 따로 빼내기

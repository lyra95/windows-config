# Windows 설정

저장소 루트에서 실행한다.

## 준비

새 PC에서는 일반 Windows PowerShell에서 시작한다. Visual C++ x64 런타임이 없으면 WinGet 구성 작업자가 시작되지 않을 수 있으므로 먼저 설치한다.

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

PowerShell 7에서 DSC 버전과 필수 리소스를 확인한다.

```powershell
pwsh --version
dsc --version
dsc resource list Microsoft.WinGet/Package
dsc resource list Microsoft.PowerShell.PSResourceGet/PSResourceList
```

## 적용 순서

| 환경 | 관리자                 | 일반 사용자     | 추가 앱                             | Git 사용자 설정                |
| ---- | ---------------------- | --------------- | ----------------------------------- | ------------------------------ |
| 개인 | `personal.system.yaml` | `personal.yaml` | [목록](features/apps/personal.yaml) | `features/git/.home.gitconfig` |
| 회사 | `work.system.yaml`     | `work.yaml`     | [목록](features/apps/work.yaml)     | `features/git/.work.gitconfig` |

**적용 전 주의사항**

- Hyper-V를 지원하는 Windows 에디션과 펌웨어 가상화가 필요하다.
- Git 설정 링크, PowerShell 프로필, `~/.local/bin/docker.exe` 위치의 기존 파일은 백업 없이 교체된다.
- `~/.gitconfig`는 로컬 일반 파일이어야 한다. 직접 추가한 `include.path`는 제거되며 다른 키는 유지된다. 공통 설정은 `features/git/.common.gitconfig`에서 수정한다.

아래 명령은 개인 PC 기준이다. 회사 PC에서는 표의 회사 파일명을 사용한다.

### 리소스 검색 경로

`dsc`를 직접 실행할 때는 관리자와 일반 사용자 PowerShell 7 세션에서 각각 먼저 실행한다. `make test`에서는 생략한다.

```powershell
$dirs = Get-ChildItem features/*/*.dsc.configResource.yaml, resources/*/*.dsc.adaptedResource.json | Select-Object -ExpandProperty DirectoryName -Unique
$env:DSC_RESOURCE_PATH = (@($dirs) + @($env:DSC_RESOURCE_PATH) | Where-Object { $_ }) -join ';'
```

### 1. 관리자 PowerShell

```powershell
dsc config set -f .\personal.system.yaml
```

Windows 기능이나 시스템 로캘이 바뀌었거나 설치 프로그램이 요청하면 수동으로 재부팅한다. 새 세션에서는 리소스 검색 경로를 다시 설정한다.

```powershell
dsc config test -f .\personal.system.yaml
```

### 2. 일반 사용자 PowerShell

Codex 설치에 필요한 `node --version`과 `npm.cmd --version`이 동작하는지 확인한다. 사용자 구성 전체를 관리자로 실행하지 않는다. 개별 설치 프로그램은 UAC 승인을 요청할 수 있다.

```powershell
$env:PS_PROFILE_PATH = $PROFILE.CurrentUserCurrentHost
dsc config set -f .\personal.yaml
dsc config test -f .\personal.yaml
```

검사 결과에서 `hadErrors`와 중첩된 리소스의 `inDesiredState`를 함께 확인한다. 적용 후 터미널을 다시 열어 PATH와 프로필을 갱신한다.

## 업데이트

```powershell
make -n update
make update
```

`make -n update`는 실행할 명령만 보여준다. `make update`는 PSGallery 모듈과 npm 전역 패키지를 갱신한다. Podman CLI는 `winget upgrade --id Podman.CLI --exact`로, NVIDIA App과 Podman Desktop은 각 앱에서 업데이트한다.

## 포맷과 검사

GNU Make와 PowerShell 7에서 실행한다. 사용자 구성을 적용하기 전이라면 [검사에 필요한 PowerShell 모듈](bootstrap/dsc.yaml)을 먼저 설치한다. 기존 PC에서는 `Get-Command make -All`로 오래된 GnuWin32.Make가 우선하는지 확인한다.

- 포맷에는 `treefmt`, `-CommandWithArgs`를 지원하는 PowerShell 7, `npx`가 필요하다. Go로 설치하면 `$HOME\go\bin`을 PATH에 추가한다.
- 린트에는 `uvx`, 단위 테스트에는 Git, `npm.cmd`, 심볼릭 링크 생성 권한이 필요하다. 첫 실행 시 패키지 다운로드에 네트워크 연결이 필요할 수 있다.

```powershell
go install github.com/numtide/treefmt/v2@v2.6.0
make fmt
make check
make test CONFIG=personal.yaml
```

`make check`는 린트, 구성 검증, 단위 테스트를 실행한다. `dsc config resolve`는 개별 리소스의 속성 스키마를 검사하지 않는다. 실제 PC의 상태는 해당 구성과 같은 권한으로 `make test`를 실행해 확인한다. 목표 상태와 다르면 실패한다.

`PSAvoidTrailingWhitespace`는 여러 줄 문자열 안이나 백틱 뒤의 줄 끝 공백도 제거한다. 값에 필요한 공백은 `$text + '  '`처럼 명시한다.

## 메모

- 전원 설정은 활성 전원 관리 옵션에만 적용된다. 옵션을 바꾸면 관리자 구성을 다시 적용한다. `SecondsAC`가 0이면 전원 연결 시 해당 자동 전환을 하지 않는다.
- 개인 PC의 시스템 로캘은 비유니코드 프로그램에 영향을 준다. 재부팅 후 관리자 PowerShell에서 `make test CONFIG=features/games/locale.yaml`로 확인한다.
- `enableComfy`를 꺼도 이미 설치한 ComfyUI는 제거되지 않는다.
- Claude 자동완성 후보는 Carapace 버전에 따라 다르다. 1.8.6에서는 `--model`에 일부 별칭만 표시되고 `--prompt-suggestions`의 값 후보는 제공되지 않는다.
- [원격 데스크톱 수동 설정](docs/settings.md)
- VS Code Dev Containers에서 Podman을 쓰려면 `"dev.containers.dockerPath": "podman"`을 설정한다.
- Podman 머신 저장 경로는 [관련 이슈](https://github.com/containers/podman/issues/13984)를 참고한다. 초기화 전에 `%USERPROFILE%\.local\share\containers\podman\machine\wsl\wsldist`에 원하는 디스크로 연결되는 정션을 만들 수 있다.
- GNU 툴체인도 필요하면 `rustup toolchain install stable-x86_64-pc-windows-gnu --profile minimal --component clippy`를 실행한다.

## TODO

- 간단한 interactive wrapper 스크립트 만들기
- VS Code 따로 빼내기

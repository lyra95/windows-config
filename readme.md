# Windows 설정

새 PC에서는 [최초 설정](docs/initial-setup.md)을 먼저 마친다. 아래 명령은 저장소 루트에서 실행한다.

## 적용 순서

| 환경 | 관리자                 | 일반 사용자     | 추가 앱                             | Git 사용자 설정                |
| ---- | ---------------------- | --------------- | ----------------------------------- | ------------------------------ |
| 개인 | `personal.system.yaml` | `personal.yaml` | [목록](features/apps/personal.yaml) | `features/git/.home.gitconfig` |
| 회사 | `work.system.yaml`     | `work.yaml`     | [목록](features/apps/work.yaml)     | `features/git/.work.gitconfig` |

**적용 전 주의사항**

- Hyper-V를 지원하는 Windows 에디션과 펌웨어 가상화가 필요하다.
- Git 설정 링크, PowerShell 프로필, `~/.local/bin/docker.exe` 위치의 기존 파일은 백업 없이 교체된다.
- `~/.gitconfig`는 로컬 일반 파일이어야 한다. 직접 추가한 `include.path`는 제거되며 다른 키는 유지된다. 공통 설정은 `features/git/.common.gitconfig`에서 수정한다.

### 1. 관리자 PowerShell

전원 설정은 활성 전원 관리 옵션에만 적용된다. 옵션을 바꾸면 관리자 구성을 다시 적용한다.

```powershell
make set CONFIG=personal.system.yaml
```

Windows 기능이나 시스템 로캘이 바뀌었거나 설치 프로그램이 요청하면 수동으로 재부팅한다.

```powershell
make test CONFIG=personal.system.yaml
```

### 2. 일반 사용자 PowerShell

Codex 설치에 필요한 `node --version`과 `npm.cmd --version`이 동작하는지 확인한다. 사용자 구성 전체를 관리자로 실행하지 않는다.

```powershell
make set CONFIG=personal.yaml
make test CONFIG=personal.yaml
```

`make test`는 DSC 오류와 중첩된 리소스의 목표 상태를 함께 검사한다. 적용 후 터미널을 다시 열고 필요하면 [수동 설정](docs/manual-settings.md)을 참고해 원격 데스크톱을 켠다.

## 업데이트 (non-winget)

winget으로 관리되지 않는 PSGallery 모듈과 npm 전역 패키지를 갱신한다.

```powershell
make -n update
make update
```

`make update`는 PSGallery 모듈과 npm 전역 패키지를 갱신한다.

## 포맷과 검사

새 Windows 환경에서 구성 적용을 검증하려면 [Hyper-V E2E 테스트](docs/e2e.md)를 참고한다.

GNU Make와 PowerShell 7에서 실행한다. 사용자 구성을 적용하기 전이라면 [검사에 필요한 PowerShell 모듈](bootstrap/dsc.yaml)을 먼저 설치한다.

- 포맷에는 `treefmt`, `-CommandWithArgs`를 지원하는 PowerShell 7, `npx`가 필요하다.
- 린트에는 `uvx`, 단위 테스트에는 Git, `npm.cmd`, 심볼릭 링크 생성 권한이 필요하다.

```powershell
go install github.com/numtide/treefmt/v2@v2.6.0
make fmt
make check
make test CONFIG=personal.yaml
```

`make check`는 린트, 구성 검증, 단위 테스트를 실행한다. `dsc config resolve`는 개별 리소스의 속성 스키마를 검사하지 않는다. 실제 PC의 상태는 해당 구성과 같은 권한으로 `make test`를 실행해 확인한다.

`PSAvoidTrailingWhitespace`는 여러 줄 문자열 안이나 백틱 뒤의 줄 끝 공백도 제거한다. 값에 필요한 공백은 `$text + '  '`처럼 명시한다.

## Known Issues

### Podman Machine vhdx 위치 수동으로 변경하기

podman machine init에 저장 경로 옵션 없음 (https://github.com/containers/podman/issues/13984)
init 전에 %USERPROFILE%\.local\share\containers\podman\machine\wsl\wsldist 를 지우고
New-Item -ItemType Junction -Path <위 경로> -Target E:\podman\wsldist 로 정션 연결

### dsc preview 버전 사용

정식 버전이 나오면 교체 필요

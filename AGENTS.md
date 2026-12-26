# Windows 설정 저장소 작업 지침

개인용과 회사용 Windows 환경을 DSC로 관리한다. 저장소 루트에서 PowerShell 7과 GNU Make를 사용한다. 설치와 적용 순서는 [README](readme.md), 코드 작성 기준은 [코딩 스타일](docs/coding-style/general.md)을 따른다.

파일은 UTF-8(BOM 없음)으로 저장한다. 주석과 커밋 메시지는 한국어로 작성한다.

## 구성과 권한

| 대상   | 개인                   | 회사               | 실행 권한           |
| ------ | ---------------------- | ------------------ | ------------------- |
| 사용자 | `personal.yaml`        | `work.yaml`        | 대상 사용자 일반 셸 |
| 시스템 | `personal.system.yaml` | `work.system.yaml` | 관리자 셸           |

- 관리자 권한이 필요한 작업은 시스템 구성에 둔다. 문서의 `directives.securityContext`는 실행 권한을 검사하며 UAC를 요청하지 않는다.
- 진입점에서 기능과 실행 순서를 조합한다. 순서가 필요하면 `dependsOn`에 `resourceId()`로 의존성을 명시한다. 앱 목록과 Git 사용자 선택은 각각 `features/apps/`, `features/git/`에서 관리한다.
- 일반 기능은 `features/<기능>/default.yaml`로 두고 `Microsoft.DSC/Include`로 불러온다. 구성 리소스는 `default.dsc.configResource.yaml`에 정의하고 상대 경로는 해당 파일 위치를 기준으로 작성한다.
- 기존 DSC 리소스와 `resources/` 구현을 먼저 확인한다. 새 리소스는 같은 설정을 두 번 적용해도 두 번째에는 변경이 없도록 만들고, 해당 리소스의 `Tests/`에 Pester 테스트를 추가한다.
- 리소스 디렉터리 구조를 바꾸면 [makefile](makefile)의 `RESOURCE_DIRS`가 새 경로를 찾는지 확인한다.

## 검증과 적용

- 저장소 검사는 `make fmt`와 `make check`로 실행한다. `make check`의 DSC 문서 해석 단계에서는 개별 리소스의 속성 스키마를 검사하지 않는다.
- 실제 PC 상태는 표의 권한에 맞춰 `make test CONFIG=personal.yaml`처럼 대상 파일을 명시해 확인한다. [검사 스크립트](scripts/test.ps1)는 DSC 종료 코드가 0이어도 중첩된 리소스가 목표 상태와 다르면 실패한다.
- `make set`과 `make test`는 리소스 검색 경로와 PowerShell 프로필 경로를 자동으로 설정한다. `make set`은 기존 파일을 심볼릭 링크로 교체할 수 있으므로 적용 요청이 있을 때만 실행한다.

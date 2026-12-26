# Windows 최초 설정

설정할 계정으로 Windows에 로그인하고 바탕화면이 열릴 때까지 기다린다. 모든 명령은 저장소 루트에서 실행한다.

## 1. 필수 프로그램 설치

일반 Windows PowerShell에서 다음 명령을 순서대로 실행한다. WinGet 구성 작업자가 시작하려면 Visual C++ x64 런타임이 필요하므로 먼저 설치한다. [WinGet 구성](../bootstrap/winget.yaml)은 PowerShell 7, GNU Make, Microsoft DSC 프리뷰를 설치한다.

```powershell
winget install --id Microsoft.VCRedist.2015+.x64 --exact --source winget --scope machine
winget configure -f .\bootstrap\winget.yaml
```

설치가 중단되면 [알려진 문제](#알려진-문제)에서 해당 증상을 확인하고 실패한 단계부터 다시 진행한다.

## 2. 설치 확인

터미널을 완전히 닫고 새 PowerShell 7을 열어 변경된 PATH를 반영한다.

```powershell
pwsh --version
make --version
dsc --version
dsc resource list Microsoft.WinGet/Package
dsc resource list Microsoft.PowerShell.PSResourceGet/PSResourceList
```

세 프로그램의 버전이 표시되고 마지막 두 명령에서 각각 요청한 리소스가 검색되는지 확인한다. 이 저장소에서 사용하는 DSC 버전은 `3.4.0-preview.5`다.

## 3. 시스템 구성 적용 준비

관리자 PowerShell 7에서 두 실행 파일의 경로와 각 리소스의 스키마를 확인한다. `OptionalFeatureList`는 스키마가 내장되어 있어 `dism_dsc.exe`가 없어도 스키마 조회에 성공한다.

```powershell
Get-Command registry.exe, dism_dsc.exe -CommandType Application -ErrorAction Stop
dsc resource schema -r Microsoft.Windows/Registry
dsc resource schema -r Microsoft.Windows/OptionalFeatureList
```

실행 파일을 찾지 못하면 아래의 [DSC 실행 파일 누락](#dsc-실행-파일-누락)을 확인한다. 검사를 모두 통과하면 [README의 적용 순서](../readme.md#적용-순서)에 따라 시스템 구성과 사용자 구성을 차례로 적용한다.

## 알려진 문제

### WinGet 원본 데이터 누락

`0x8a15000f`가 나오면 일반 사용자 셸에서 원본을 갱신하고 실패한 명령을 다시 실행한다.

```powershell
winget source update --name winget
```

Hyper-V에서 PowerShell Direct로 접속했을 때 원본 갱신 후에도 같은 오류가 나거나 `0x80070520`이 나오면 VM 바탕화면에 직접 로그인해 그 안에서 실행한다.

### 설치 권한 오류

Visual C++ 런타임 설치가 `0x80070005`로 실패하면 관리자 PowerShell에서 런타임 설치 명령만 다시 실행한다. 이후 일반 사용자 셸로 돌아온다. GNU Make는 사용자 범위로 설치되므로 관리자 셸에서 설치가 거부될 수 있다.

### WinGet Configuration 비활성화

`Configuration is not enabled`가 나오면 다음 명령을 단독으로 실행한다. 활성화가 끝나면 1단계의 `winget configure -f .\bootstrap\winget.yaml`을 다시 실행한다.

```powershell
winget configure --enable
```

### Microsoft Store 사용 불가 또는 DSC 버전이 낮은 경우

Store를 사용할 수 없거나 WinGet Configuration을 활성화하지 못하면 일반 Windows PowerShell에서 아래 명령으로 필요한 프로그램을 직접 설치한다. [DSC 프리뷰](https://github.com/PowerShell/DSC/releases/tag/v3.4.0-preview.5)만 업데이트하려면 마지막 명령만 실행한다.

```powershell
winget install --id Microsoft.PowerShell --exact --source winget
winget install --id ezwinports.make --exact --source winget
Add-AppxPackage -Path https://github.com/PowerShell/DSC/releases/download/v3.4.0-preview.5/DSC-3.4.0-preview.5-Win.msixbundle
```

설치 후 [2단계](#2-설치-확인)로 돌아가 설치 결과를 확인한다.

### DSC 실행 파일 누락

Windows용 `3.4.0-preview.5` MSIX에서 다음 실행 파일이 누락되는 문제가 확인됐다. 다른 버전에서는 먼저 3단계의 검사 결과를 확인한다.

| 오류에 표시된 파일                                              | 해당 리소스                             |
| --------------------------------------------------------------- | --------------------------------------- |
| [`registry.exe`](https://github.com/PowerShell/DSC/issues/1863) | `Microsoft.Windows/Registry`            |
| `dism_dsc.exe`                                                  | `Microsoft.Windows/OptionalFeatureList` |

1. [DSC preview.4 x64 ZIP](https://github.com/PowerShell/DSC/releases/download/v3.4.0-preview.4/DSC-3.4.0-preview.4-x86_64-pc-windows-msvc.zip)을 내려받아 압축을 푼다.
2. 누락된 파일의 **속성 → 디지털 서명 → 자세히**에서 서명자가 Microsoft Corporation이고 서명이 유효한지 확인한다.
3. 확인한 파일만 `~/.local/bin`에 복사한다. 폴더가 없으면 먼저 만든다.
4. 관리자 PowerShell에서 이 폴더가 PATH에 없으면 아래 명령으로 현재 세션에 추가한다. 같은 창에서 3단계 검사를 다시 실행하고 시스템 구성을 적용한다.

```powershell
$env:Path += ";$HOME\.local\bin"
```

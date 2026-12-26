# Windows 최초 설정

저장소 루트에서 실행한다.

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

Store 버전이 DSC 3.4.0-preview.5보다 낮으면 다음 명령으로 업데이트한다.

```powershell
Add-AppxPackage -Path https://github.com/PowerShell/DSC/releases/download/v3.4.0-preview.5/DSC-3.4.0-preview.5-Win.msixbundle
```

Windows용 preview.5에는 [registry.exe가 누락되어 있다](https://github.com/PowerShell/DSC/issues/1863). 이 버전에서는 [preview.4 x64 ZIP](https://github.com/PowerShell/DSC/releases/download/v3.4.0-preview.4/DSC-3.4.0-preview.4-x86_64-pc-windows-msvc.zip)의 서명된 `registry.exe`만 `~/.local/bin`에 복사한다. 시스템 구성 전에 관리자 PowerShell에서도 이 폴더가 PATH에 있어야 한다. 최초 설정에서 PATH에 아직 없다면 해당 세션에서 다음과 같이 추가한다.

```powershell
$env:Path += ";$HOME\.local\bin"
dsc resource schema -r Microsoft.Windows/Registry
```

GNU Make가 없으면 구성 적용 전에 설치한다.

```powershell
winget install --id ezwinports.make --exact --source winget
```

새 PowerShell 7에서 GNU Make와 DSC 버전, 필수 리소스를 확인한다.

```powershell
make --version
pwsh --version
dsc --version
dsc resource list Microsoft.WinGet/Package
dsc resource list Microsoft.PowerShell.PSResourceGet/PSResourceList
```

준비가 끝나면 [README의 적용 순서](../readme.md#적용-순서)에 따라 시스템 구성과 사용자 구성을 차례로 적용한다.

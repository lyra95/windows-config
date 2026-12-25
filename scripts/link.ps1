# 실행 시점에 사용자별 경로를 확인한다.
param(
    [Parameter(Mandatory)][ValidateSet('Profile', 'Docker', 'DscModules')][string]$Name,
    [Parameter(Mandatory)][ValidateSet('Test', 'Set')][string]$Mode
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$links = switch ($Name) {
    DscModules {
        $documents = [Environment]::GetFolderPath('MyDocuments')
        if (-not $documents) {
            throw '문서 폴더 경로를 확인하지 못했습니다.'
        }
        $modules = Get-ChildItem -LiteralPath "$root\resources" -Directory |
            Where-Object Name -Like 'lyra95.?*'
        if (-not $modules) {
            throw '등록할 DSC 모듈을 찾을 수 없습니다.'
        }

        foreach ($module in $modules) {
            $moduleName = $module.Name
            if (-not (Test-Path -LiteralPath "$module\$moduleName.psd1" -PathType Leaf)) {
                throw "모듈 매니페스트를 찾을 수 없습니다. $moduleName"
            }
            @{ path = "$documents\PowerShell\Modules\$moduleName"; target = $module.FullName }
        }
    }
    Profile {
        $profilePath = & "$PSHOME\pwsh.exe" -NoProfile -Command '$PROFILE.CurrentUserCurrentHost'
        if ($LASTEXITCODE -ne 0 -or -not $profilePath) {
            throw '프로필 경로를 확인하지 못했습니다.'
        }
        @{ path = $profilePath; target = "$root\features\powershell\profile.ps1" }
    }
    Docker {
        $podman = & "$root\features\podman\find-podman.ps1"
        @{ path = "$HOME\.local\bin\docker.exe"; target = $podman }
    }
}

foreach ($link in $links) {
    $path = $link.path
    if ($Name -ne 'DscModules' -and (-not $link.target -or -not (Test-Path -LiteralPath $link.target -PathType Leaf))) {
        if ($Mode -eq 'Test') {
            return $false
        }
        throw "링크 원본을 찾을 수 없습니다. $path -> $($link.target)"
    }

    $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    $linked = $null -ne $item -and $item.LinkType -eq 'SymbolicLink' -and $item.LinkTarget -eq $link.target
    if ($linked) {
        continue
    }
    if ($Mode -eq 'Test') {
        return $false
    }

    if ($Name -eq 'DscModules') {
        # 기존 모듈이나 다른 저장소의 링크는 덮어쓰지 않는다.
        $null = [IO.Directory]::CreateDirectory((Split-Path -LiteralPath $path))
        $null = New-Item -ItemType SymbolicLink -Path $path -Target $link.target
        continue
    }
    if ($null -ne $item -and $item.LinkType -ne 'SymbolicLink') {
        if ($item.PSIsContainer) {
            throw "파일 대신 폴더가 있습니다. $path"
        }
        Move-Item -LiteralPath $path -Destination "$path.backup-$([guid]::NewGuid())"
    }
    $null = New-Item -ItemType SymbolicLink -Path $path -Target $link.target -Force
}

if ($Mode -eq 'Test') {
    return $true
}

# 실행 시점에 사용자별 경로를 확인한다.
param(
    [Parameter(Mandatory)][ValidateSet('Profile', 'Docker', 'lyra95')][string]$Name,
    [Parameter(Mandatory)][ValidateSet('Test', 'Set')][string]$Mode
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$link = switch ($Name) {
    lyra95 {
        $documents = [Environment]::GetFolderPath('MyDocuments')
        if (-not $documents) {
            throw '문서 폴더 경로를 확인하지 못했습니다.'
        }
        @{ path = "$documents\PowerShell\Modules\lyra95"; target = "$root\resources\lyra95" }
    }
    Profile {
        $profilePath = & "$PSHOME\pwsh.exe" -NoProfile -Command '$PROFILE.CurrentUserCurrentHost'
        if ($LASTEXITCODE -ne 0 -or -not $profilePath) {
            throw '프로필 경로를 확인하지 못했습니다.'
        }
        @{ path = $profilePath; target = "$root\base\profile.ps1" }
    }
    Docker {
        $podman = & "$root\dev\find-podman.ps1"
        @{ path = "$HOME\.local\bin\docker.exe"; target = $podman }
    }
}

$path = $link.path
$pathType = if ($Name -eq 'lyra95') {
    'Container'
}
else {
    'Leaf'
}
if (-not $link.target -or -not (Test-Path -LiteralPath $link.target -PathType $pathType)) {
    if ($Mode -eq 'Test') {
        return $false
    }
    throw "링크 원본을 찾을 수 없습니다. $path -> $($link.target)"
}

$item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
$linked = $null -ne $item -and $item.LinkType -eq 'SymbolicLink' -and $item.LinkTarget -eq $link.target
if ($Mode -eq 'Test') {
    return $linked
}
if ($linked) {
    return
}

if ($Name -eq 'lyra95') {
    # 기존 모듈이나 다른 저장소의 링크는 덮어쓰지 않는다.
    $null = [IO.Directory]::CreateDirectory((Split-Path -LiteralPath $path))
    $null = New-Item -ItemType SymbolicLink -Path $path -Target $link.target
    return
}
if ($null -ne $item -and $item.LinkType -ne 'SymbolicLink') {
    if ($item.PSIsContainer) {
        throw "파일 대신 폴더가 있습니다. $path"
    }
    Move-Item -LiteralPath $path -Destination "$path.backup-$([guid]::NewGuid())"
}
$null = New-Item -ItemType SymbolicLink -Path $path -Target $link.target -Force

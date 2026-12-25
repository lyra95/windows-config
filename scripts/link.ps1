# 프로필과 Podman은 실행 시점에 경로를 조회하고 기존 일반 파일을 백업한다.
param(
    [Parameter(Mandatory)][ValidateSet('Profile', 'Docker')][string]$Name,
    [Parameter(Mandatory)][ValidateSet('Test', 'Set')][string]$Mode
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$link = switch ($Name) {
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
if (-not $link.target -or -not (Test-Path -LiteralPath $link.target -PathType Leaf)) {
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

if ($null -ne $item -and $item.LinkType -ne 'SymbolicLink') {
    if ($item.PSIsContainer) {
        throw "파일 대신 폴더가 있습니다. $path"
    }
    Move-Item -LiteralPath $path -Destination "$path.backup-$([guid]::NewGuid())"
}
$null = New-Item -ItemType SymbolicLink -Path $path -Target $link.target -Force

# 개발자 모드를 먼저 켜고 일반 사용자로 실행
param(
    [ValidateSet('home', 'work')][string]$Identity,
    [Parameter(Mandatory)][ValidateSet('Profile', 'Git', 'Identity', 'Claude', 'Docker')][string]$Name,
    [Parameter(Mandatory)][ValidateSet('Test', 'Set')][string]$Mode
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
switch ($Name) {
    Profile {
        $source = Join-Path $root 'base\profile.ps1'
        $target = & "$PSHOME\pwsh.exe" -NoProfile -Command '$PROFILE.CurrentUserCurrentHost'
        if ($LASTEXITCODE -ne 0 -or -not $target) {
            throw '프로필 경로를 확인하지 못했습니다.'
        }
    }
    Git {
        $source = Join-Path $root 'git\.gitconfig'
        $target = Join-Path $HOME '.gitconfig-common'
    }
    Identity {
        if (-not $Identity) {
            throw 'Git 사용자 정보를 선택하세요. home 또는 work'
        }
        $source = Join-Path $root "git\.$Identity.gitconfig"
        $target = Join-Path $HOME '.gitconfig-user'
    }
    Docker {
        $source = & "$root\dev\find-podman.ps1"
        if (-not $source) {
            if ($Mode -eq 'Test') {
                return $false
            }
            throw 'podman.exe를 찾을 수 없습니다.'
        }
        $target = Join-Path $HOME '.local\bin\docker.exe'
    }
    Claude {
        $source = Join-Path $root 'ai\claude-completion.ps1'
        $target = Join-Path $HOME '.config\my-ps-scripts\claude-completion.ps1'
    }
}

if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "원본 파일을 찾을 수 없습니다. $source"
}
$item = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
$linked = $null -ne $item -and $item.LinkType -eq 'SymbolicLink' -and $item.LinkTarget -eq $source
if ($Mode -eq 'Test') {
    return $linked
}
if ($linked) {
    return
}
$null = New-Item -ItemType Directory -Force -Path (Split-Path $target)
if ($null -ne $item -and $item.LinkType -ne 'SymbolicLink') {
    if ($item.PSIsContainer) {
        throw "파일 대신 폴더가 있습니다. $target"
    }
    Move-Item -LiteralPath $target -Destination "$target.backup-$([guid]::NewGuid())"
}
$null = New-Item -ItemType SymbolicLink -Path $target -Target $source -Force

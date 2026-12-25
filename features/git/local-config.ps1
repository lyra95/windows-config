param([Parameter(Mandatory)][ValidateSet('Test', 'Set')][string]$Mode)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$configPath = Join-Path $HOME '.gitconfig'
$config = Get-Item -LiteralPath $configPath -Force -ErrorAction SilentlyContinue
$required = @('~/.gitconfig-common', '~/.gitconfig-user')
$includes = @()

if ($null -ne $config) {
    if ($config.LinkType) {
        # 이전 버전에서 만든 링크만 일반 파일로 교체한다.
        if ($Mode -eq 'Test') {
            return $false
        }
        if ($config.LinkType -ne 'SymbolicLink' -or $config.LinkTarget -ne (Join-Path $PSScriptRoot '.gitconfig')) {
            throw "다른 곳을 가리키는 링크입니다. $configPath"
        }
    }
    else {
        if ($config.PSIsContainer) {
            throw "파일 대신 폴더가 있습니다. $configPath"
        }
        $includes = @(git config --file $configPath --no-includes --get-all include.path)
        if ($LASTEXITCODE -notin 0, 1) {
            throw "Git 설정을 읽지 못했습니다. $configPath"
        }
    }
}

$missing = @($required | Where-Object { $_ -notin $includes })
if ($Mode -eq 'Test') {
    return $missing.Count -eq 0
}
if ($missing.Count -eq 0) {
    return
}

# 기존 로컬 설정이 공통 설정보다 우선하도록 새 include를 앞에 둔다.
$temporary = "$configPath.$([guid]::NewGuid()).tmp"
try {
    foreach ($path in $missing) {
        # PowerShell이 ~를 절대 경로로 확장하지 않도록 따옴표 유지
        git config --file $temporary --add include.path "$path"
        if ($LASTEXITCODE -ne 0) {
            throw "Git include 추가 실패. $path"
        }
    }
    if ($null -ne $config -and -not $config.LinkType) {
        [IO.File]::AppendAllText($temporary, [IO.File]::ReadAllText($configPath))
    }
    [IO.File]::Move($temporary, $configPath, $true)
}
finally {
    if (Test-Path -LiteralPath $temporary) {
        Remove-Item -LiteralPath $temporary
    }
}

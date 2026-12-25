# 설치 직후에는 사용자 PATH가 현재 프로세스에 반영되지 않을 수 있음
$command = Get-Command podman -CommandType Application -ErrorAction SilentlyContinue
if ($command) {
    return $command.Source
}

foreach ($path in @("$env:LOCALAPPDATA\Programs\Podman\podman.exe", "$env:ProgramFiles\RedHat\Podman\podman.exe")) {
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        return $path
    }
}

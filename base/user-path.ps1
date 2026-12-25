param(
    [Parameter(Mandatory)][ValidateSet('Test', 'Set')][string]$Mode,
    [Parameter(Mandatory)][string]$Directory
)

# 기존 경로의 순서와 표기는 유지하고 공백이나 대소문자 차이로 중복 등록되지 않게 함
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
$entries = ([string]$userPath).Split([IO.Path]::PathSeparator, [StringSplitOptions]::TrimEntries)
$registered = $entries -contains $Directory
if ($Mode -eq 'Test') {
    return $registered
}
if ($registered) {
    return
}

$newPath = (@($userPath, $Directory) | Where-Object { $_ }) -join [IO.Path]::PathSeparator
[Environment]::SetEnvironmentVariable('Path', $newPath, 'User')

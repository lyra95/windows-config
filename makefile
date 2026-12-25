.PHONY: format

SHELL := pwsh.exe
.SHELLFLAGS := -NoLogo -NoProfile -Command

format:
	Invoke-Formatter -ScriptDefinition (Get-Content -Raw -LiteralPath base/profile.ps1) | Set-Content -NoNewline -Encoding utf8NoBOM -LiteralPath base/profile.ps1

.PHONY: check fmt lint validate test

CONFIG ?= personal.yaml
PWSH := pwsh.exe -NoLogo -NoProfile -NonInteractive -File

check: lint validate

fmt:
	treefmt

lint:
	uvx yamllint==1.38.0 --strict .
	$(PWSH) scripts/check.ps1 -Mode Lint

# DSC 구성 문서와 리소스 속성의 스키마, Include 경로 및 의존성을 정적으로 검사
validate:
	winget configure validate -f bootstrap.yaml --disable-interactivity
	$(PWSH) scripts/check.ps1 -Mode Validate

# 현재 PC의 설치 및 설정 상태가 CONFIG에 선언한 목표 상태와 일치하는지 검사
test:
	$(PWSH) scripts/test.ps1 -Path "$(CONFIG)"

.PHONY: check fmt lint validate test update update-powershell update-npm update-nvidia

CONFIG ?= personal.yaml
PWSH := pwsh.exe -NoLogo -NoProfile -NonInteractive
empty :=
space := $(empty) $(empty)
RESOURCE_DIRS := $(sort $(dir $(wildcard features/*/*.dsc.configResource.yaml resources/*/*.dsc.adaptedResource.json)))
# OpenDSC가 심볼릭 링크 대상을 비교할 때 Windows 경로 구분자를 유지한다.
RESOURCE_PATHS := $(CURDIR)/$(subst $(space),;$(CURDIR)/,$(RESOURCE_DIRS))
export DSC_RESOURCE_PATH := $(subst /,\,$(RESOURCE_PATHS))$(if $(DSC_RESOURCE_PATH),;$(DSC_RESOURCE_PATH))

check: lint validate

fmt:
	treefmt

lint:
	uvx yamllint==1.38.0 --strict .
	$(PWSH) -File scripts/check.ps1 -Mode Lint

# DSC 구성 문서와 리소스 속성의 스키마, Include 경로 및 의존성을 정적으로 검사
validate:
	winget configure validate -f bootstrap/winget.yaml --disable-interactivity
	$(PWSH) -File scripts/check.ps1 -Mode Validate

# 현재 PC의 설치 및 설정 상태가 CONFIG에 선언한 목표 상태와 일치하는지 검사
test:
	$(PWSH) -File scripts/test.ps1 -Path "$(CONFIG)"

# 한 항목이 실패해도 나머지를 실행하고 마지막에 실패 상태를 반환한다.
update:
	"$(MAKE)" --keep-going update-powershell update-npm update-nvidia

update-powershell:
	$(PWSH) -Command "Update-PSResource -Repository PSGallery -TrustRepository -ErrorAction Stop"

update-npm:
	$(if $(shell where.exe npm.cmd 2>NUL),npm.cmd update --global,@echo npm.cmd가 없어 건너뜁니다.)

update-nvidia:
	$(PWSH) -File features/nvidia/nvidia.ps1 -Mode Update

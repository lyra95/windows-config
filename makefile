.PHONY: check fmt lint validate unit test update update-powershell update-npm

CONFIG ?= personal.yaml
PWSH := pwsh.exe -NoLogo -NoProfile -NonInteractive
empty :=
space := $(empty) $(empty)
RESOURCE_DIRS := $(sort $(dir $(wildcard features/*/*.dsc.configResource.yaml resources/*/*.dsc.adaptedResource.json)))
# DSC 리소스 검색 경로에 Windows 경로 구분자를 사용한다.
RESOURCE_PATHS := $(CURDIR)/$(subst $(space),;$(CURDIR)/,$(RESOURCE_DIRS))
export DSC_RESOURCE_PATH := $(subst /,\,$(RESOURCE_PATHS))$(if $(DSC_RESOURCE_PATH),;$(DSC_RESOURCE_PATH))

check: lint validate unit

unit:
	$(PWSH) -Command "Import-Module Pester -MinimumVersion 5.5 -MaximumVersion 5.999 -ErrorAction Stop; Invoke-Pester -Configuration @{ Run = @{ Path = './resources'; Exit = $$true } }"

fmt:
	treefmt

lint:
	uvx yamllint==1.38.0 --strict .
	$(PWSH) -Command "./scripts/lint-powershell.ps1 -Path (./scripts/get-files.ps1 ps1 psm1 psd1)"

# DSC 구성 문서의 구조, Include 경로 및 의존성을 정적으로 검사
validate:
	winget configure validate -f bootstrap/winget.yaml --disable-interactivity
	$(PWSH) -File scripts/check.ps1

# 현재 PC의 설치 및 설정 상태가 CONFIG에 선언한 목표 상태와 일치하는지 검사
test:
	$(PWSH) -File scripts/test.ps1 -Path "$(CONFIG)"

# 한 항목이 실패해도 나머지를 실행하고 마지막에 실패 상태를 반환한다.
update:
	"$(MAKE)" --keep-going update-powershell update-npm

update-powershell:
	$(PWSH) -Command "Update-PSResource -Repository PSGallery -TrustRepository -ErrorAction Stop"

update-npm:
	$(if $(shell where.exe npm.cmd 2>NUL),npm.cmd update --global,@echo Skipping npm update because npm.cmd was not found.)

.PHONY: check fmt lint validate unit set test update update-powershell update-npm

CONFIG ?= personal.yaml
PWSH := pwsh.exe -NoLogo -NoProfile -NonInteractive
empty :=
space := $(empty) $(empty)
RESOURCE_DIRS := $(sort $(dir $(wildcard features/*/*.dsc.configResource.yaml resources/*/*.dsc.adaptedResource.json)))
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

validate:
	winget configure validate -f bootstrap/winget.yaml --disable-interactivity
	$(PWSH) -File scripts/check.ps1

set:
	$(PWSH) -CommandWithArgs "$$env:PS_PROFILE_PATH = $$PROFILE.CurrentUserCurrentHost; dsc config set -f $$args[0]; exit $$LASTEXITCODE" "$(CONFIG)"

test:
	$(PWSH) -File scripts/test.ps1 -Path "$(CONFIG)"

update:
	"$(MAKE)" --keep-going update-powershell update-npm

update-powershell:
	$(PWSH) -Command "Update-PSResource -Repository PSGallery -TrustRepository -ErrorAction Stop"

update-npm:
	$(if $(shell where.exe npm.cmd 2>NUL),npm.cmd update --global,@echo Skipping npm update because npm.cmd was not found.)

.PHONY: e2e-base e2e-create e2e-test e2e-reset e2e-destroy e2e-purge

e2e-base: override STAGE := Base
e2e-create: override STAGE := Child
e2e-destroy: override STAGE := Absent
e2e-purge: override STAGE := Purged
e2e-base e2e-create e2e-destroy e2e-purge:
	dsc config --parameter stage $(STAGE) set -f e2e/default.yaml

e2e-reset:
	"$(MAKE)" e2e-destroy
	"$(MAKE)" e2e-create

e2e-test:
	$(PWSH) -File scripts/test.ps1 -Path e2e/default.yaml

.PHONY: e2e-install
e2e-install: e2e-base
	$(PWSH) -File e2e/install.ps1

# Optional overrides, for example: make build BG=my-image RES=1920x1080
NAME  := eclipse
BG    :=
RES   :=
SCALE :=
OUT   := dist/$(NAME)

.PHONY: help fonts build preview install uninstall test lint clean

help: ## Show this help
	@grep -E '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) | sort | \
		awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-11s\033[0m %s\n", $$1, $$2}'

fonts: ## Download the fonts
	tools/fetch-fonts.sh

build: ## Assemble the theme into the output directory (OUT)
	tools/build.sh $(addprefix --background ,$(BG)) $(addprefix --resolution ,$(RES)) \
		$(addprefix --font-scale ,$(SCALE)) --output $(OUT)

preview: ## Build and boot the theme in QEMU
	tools/preview.sh $(addprefix --background ,$(BG)) $(addprefix --resolution ,$(RES)) \
		$(addprefix --font-scale ,$(SCALE))

install: ## Install into GRUB (run with sudo, interactive unless YES=1)
	tools/install.sh $(addprefix --background ,$(BG)) $(addprefix --resolution ,$(RES)) \
		$(addprefix --font-scale ,$(SCALE)) $(if $(filter 1,$(YES)),--yes)

uninstall: ## Remove the theme and restore GRUB settings (run with sudo)
	tools/install.sh --uninstall

test: ## Run the Python scaling tests and the rootless install test
	PYTHONDONTWRITEBYTECODE=1 python3 -m unittest -v
	bash tests/test_install.sh

lint: ## Shellcheck the scripts (lib.sh is checked through the scripts that source it)
	shellcheck $(filter-out tools/lib.sh,$(wildcard tools/*.sh)) tests/*.sh

clean: ## Remove build output
	rm -rf dist

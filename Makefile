.PHONY: format format-check check build-mac build-mac-arm build-mac-intel version-bump

format:
	bash scripts/format.sh --fix

format-check:
	bash scripts/format.sh --check

check: format-check

build-mac:
	bash scripts/package-dmg.sh universal

build-mac-arm:
	bash scripts/package-dmg.sh arm

build-mac-intel:
	bash scripts/package-dmg.sh intel

version-bump:
	bash scripts/bump-version.sh

.PHONY: format format-check check build-mac build-mac-arm build-mac-intel build-mac-app build-mac-arm-app build-mac-intel-app version-bump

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

build-mac-app:
	bash scripts/package-dmg.sh universal --app-only

build-mac-arm-app:
	bash scripts/package-dmg.sh arm --app-only

build-mac-intel-app:
	bash scripts/package-dmg.sh intel --app-only

version-bump:
	bash scripts/bump-version.sh

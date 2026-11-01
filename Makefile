.PHONY: format format-check check

format:
	bash scripts/format.sh --fix

format-check:
	bash scripts/format.sh --check

check: format-check

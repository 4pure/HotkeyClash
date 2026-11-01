#!/usr/bin/env bash
# format / format:check for Swift sources via SwiftFormat.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"

if ! command -v swiftformat >/dev/null 2>&1; then
  echo "> missing command: swiftformat (brew install swiftformat)" >&2
  exit 1
fi

MODE="${1:---fix}"
case "${MODE}" in
  --fix|fix|format)
    echo "> swiftformat (write)"
    swiftformat .
    ;;
  --check|check|format:check)
    echo "> swiftformat --lint (check only)"
    swiftformat --lint .
    ;;
  -h|--help)
    echo "Usage: bash scripts/format.sh [--fix|--check]"
    exit 0
    ;;
  *)
    echo "> unknown argument: ${MODE}" >&2
    exit 1
    ;;
esac

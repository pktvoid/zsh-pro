#!/usr/bin/env bash
# Compatibility entry point for the disposable Ubuntu package tests.
set -euo pipefail
case "${1:-}" in
  ''|--no-install) exec bash "$(dirname "$0")/run.sh" ;;
  *) echo "Usage: bash tests/vmtest.sh [--no-install]" >&2; exit 2 ;;
esac

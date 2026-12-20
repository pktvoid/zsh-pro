#!/usr/bin/env bash
# Inline the same preset definitions in both standalone entry points.
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-install}
case $mode in install|update) ;; *) exit 2 ;; esac
sed -e "s/^mode=install$/mode=$mode/" -e "s/^version=@RELEASE_TAG@$/version=v$(cat packaging/version)/" \
    -e '/^source .*presets\.sh"$/ {
      r presets.sh
      d
    }' \
    -e '/^source .*setup\.sh"$/ {
      r setup.sh
      d
    }' packaging/install-release.sh

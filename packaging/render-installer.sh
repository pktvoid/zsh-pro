#!/usr/bin/env bash
# Inline the same preset definitions in both standalone entry points.
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-install}
case $mode in install|update) ;; *) exit 2 ;; esac
# Only zupdate refreshes a profile. The published installer stays the same.
extra=()
if [[ $mode == update ]]; then extra=(-e "/'No package upgrade needed\.'$/r packaging/update-profile.sh"); fi
sed -e "s/^mode=install$/mode=$mode/" -e "s/^version=@RELEASE_TAG@$/version=v$(cat packaging/version)/" \
    -e '/^source .*presets\.sh"$/ {
      r presets.sh
      d
    }' \
    -e '/^source .*setup\.sh"$/ {
      r setup.sh
      d
    }' "${extra[@]}" packaging/install-release.sh

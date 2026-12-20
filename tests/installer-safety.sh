#!/usr/bin/env bash
# Only synthetic files and command stubs. Safe for the quick checks.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" LOG="$tmp/commands" PATH="$tmp:$PATH"
for name in sudo dpkg gh curl wget zsh-pro-install; do
  printf '%s\n' '#!/bin/sh' 'echo "$0" >> "$LOG"' 'exit 1' > "$tmp/$name"
  chmod 700 "$tmp/$name"
done
bash packaging/install-release.sh --help >/dev/null
bash packaging/install-release.sh --lang=en --dry-run --no-chsh | grep -q 'Would verify'
if bash packaging/install-release.sh --unknown 2>/dev/null; then exit 1; fi
bash packaging/render-installer.sh > "$tmp/standalone"
if grep -q '^source ' "$tmp/standalone"; then exit 1; fi
for preset in minimal developer devops server full; do
  bash "$tmp/standalone" --preset="$preset" --dry-run > "$tmp/plan"
  grep -Fq "[$preset] · Ubuntu 26.04 amd64: zsh curl jq" "$tmp/plan"
done
for arg in --preset= --preset=unknown --preset=../server; do
  if bash "$tmp/standalone" "$arg" --dry-run 2>/dev/null; then exit 1; fi
done
if bash "$tmp/standalone" --preset=server --preset=full 2>/dev/null; then exit 1; fi
if bash "$tmp/standalone" --interactive </dev/null 2>/dev/null; then exit 1; fi
if bash install.sh '--preferences=nord,off,1,1,0,9' --dry-run 2>/dev/null; then exit 1; fi
test ! -e "$LOG"

source profile.sh
if command -v sha256sum >/dev/null; then checksum=(sha256sum); else checksum=(shasum -a 256); fi
asset="$tmp/asset"
printf 'original' > "$tmp/before"
printf 'new' > "$asset"
hash=$("${checksum[@]}" < "$asset" | cut -d' ' -f1)
# Simulate termination after replacing a file, before committing its hash.
save_setting file "$asset" content "$tmp/before" "$hash" pending
restore_settings
test "$(cat "$asset")" = original
save_setting file "$asset" content '' "$hash" pending
printf 'user edit' > "$asset"
restore_settings
test "$(cat "$asset")" = 'user edit'
printf 'updated' > "$tmp/source"
(
  save_setting() { return 1; }
  if managed_asset "$tmp/source" "$asset"; then exit 1; fi
  test "$(cat "$asset")" = 'user edit'
)
# Reconcile pending state for the shell and both GSettings data types.
CHANGE_SHELL=yes
account_shell() { echo /bin/zsh; }
change_login_shell() { printf '%s\n' "$1" > "$tmp/shell"; }
gsettings() {
  case $1 in
    get) cat "$tmp/$3";;
    set) printf '%s\n' "$4" > "$tmp/$3";;
  esac
}
save_setting shell tester shell /bin/sh /bin/zsh pending
save_setting gsettings fixture palette "'before'" "'after'" pending
save_setting gsettings fixture opacity 1.0 0.85999999999999999 pending
echo "'after'" > "$tmp/palette"
echo 0.85999999999999999 > "$tmp/opacity"
restore_settings
test "$(cat "$tmp/shell")" = /bin/sh
test "$(cat "$tmp/palette")" = "'before'"
test "$(cat "$tmp/opacity")" = 1.0
echo 'OK  release options and settings recovery'

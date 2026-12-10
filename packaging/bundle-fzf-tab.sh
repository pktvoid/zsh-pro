#!/usr/bin/env bash
# Rebuild the shell-only fzf-tab archive from its pinned upstream checkout.
set -euo pipefail
repo=$(cd "${1:?pass the upstream fzf-tab checkout}" && pwd)
cd "$(dirname "$0")/.."
rev=24105b15714bfec37989ed5c5b6e60f572253019
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
git -C "$repo" show "$rev:fzf-tab.zsh" | sed \
  -e '/^build-fzf-tab-module() {$/,/^}$/d' \
  -e '/^  if \[\[ -n \$FZF_TAB_HOME\/modules\/Src/,/^  fi$/d' > "$tmp/fzf-tab.zsh"
git -C "$repo" -c core.autocrlf=false archive --format=tar --prefix=fzf-tab/ \
  --add-file="$tmp/fzf-tab.zsh" "$rev" -- . ':!modules' ':!lib/-ftb-build-module' ':!fzf-tab.zsh' \
  | gzip -n > "$tmp/fzf-tab.tar.gz"
cp "$tmp/fzf-tab.tar.gz" vendor/plugins/
(cd vendor/plugins && sha256sum *.tar.gz > SHA256SUMS)

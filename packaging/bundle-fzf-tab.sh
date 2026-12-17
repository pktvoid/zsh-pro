#!/usr/bin/env bash
# Bundle the patched native accelerator alongside the portable Zsh backend.
set -euo pipefail
repo=$(cd "${1:?pass the upstream fzf-tab checkout}" && pwd)
native=$(cd "${2:?pass the output of packaging/fzf-tab/build.sh}" && pwd)
cd "$(dirname "$0")/.."
rev=24105b15714bfec37989ed5c5b6e60f572253019
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/lib"
git -C "$repo" show "$rev:fzf-tab.zsh" | sed \
  -e '/^build-fzf-tab-module() {$/,/^}$/d' \
  -e '/^  if \[\[ -n \$FZF_TAB_HOME\/modules\/Src/r packaging/fzf-tab/load.zsh' \
  -e '/^  if \[\[ -n \$FZF_TAB_HOME\/modules\/Src/,/^  fi$/d' \
  -e 's/\[\[ \$FZF_TAB_MODULE_VERSION = "0.2.2" \]\] || source/source/' > "$tmp/fzf-tab.zsh"
# Brief group display needs the shell backend's duplicate-group bookkeeping.
git -C "$repo" show "$rev:lib/-ftb-generate-complist" | sed \
  's/if (( \$+builtins\[fzf-tab-candidates-generate\] )); then/if [[ $show_group != brief ]] \&\& (( $+builtins[fzf-tab-candidates-generate] )); then/' \
  > "$tmp/lib/-ftb-generate-complist"
files=(lib/-ftb-generate-query lib/-ftb-colorize lib/-ftb-fzf lib/-ftb-preview.tpl)
for file in "${files[@]}"; do git -C "$repo" show "$rev:$file" > "$tmp/$file"; done
git -C "$tmp" -c core.autocrlf=false apply "$PWD/packaging/fzf-tab/integration.patch"
extra=() exclude=()
for file in "${files[@]}"; do
  extra+=("--add-file=$tmp/$file")
  exclude+=(":!$file")
done
git -C "$repo" -c core.autocrlf=false archive --format=tar --prefix=fzf-tab/ \
  --add-file="$tmp/fzf-tab.zsh" --prefix=fzf-tab/lib/ --add-file="$tmp/lib/-ftb-generate-complist" "${extra[@]}" \
  --prefix=fzf-tab/native/ --add-file="$native/abi.txt" \
  --prefix=fzf-tab/native/aloxaf/ --add-file="$native/aloxaf/fzftab.so" \
  --prefix=fzf-tab/ "$rev" -- . ':!modules' ':!lib/-ftb-build-module' ':!fzf-tab.zsh' ':!lib/-ftb-generate-complist' "${exclude[@]}" \
  | gzip -n > "$tmp/fzf-tab.tar.gz"
cp "$tmp/fzf-tab.tar.gz" vendor/plugins/
(cd vendor/plugins && sha256sum *.tar.gz > SHA256SUMS)
bash packaging/source-manifest.sh > "$tmp/SOURCE.sha256"
mv -- "$tmp/SOURCE.sha256" SOURCE.sha256

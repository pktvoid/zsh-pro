#!/usr/bin/env bash
# Run from a checkout. Only the disposable container installs system packages.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
case "${1:-}" in
  ''|--check) ;;
  *) echo "Usage: bash tests/run.sh [--check]" >&2; exit 2 ;;
esac

for script in install.sh profile.sh packaging/*.sh packaging/fzf-tab/build.sh tests/*.sh; do bash -n "$script"; done
if command -v sha256sum >/dev/null; then
  bash packaging/source-manifest.sh | diff -u SOURCE.sha256 -
fi
bash install.sh --help >/dev/null
if bash install.sh --unknown-option >/dev/null 2>&1; then
  echo "Installer accepted an unknown option" >&2; exit 1
fi
if command -v sha256sum >/dev/null; then hash=(sha256sum); else hash=(shasum -a 256); fi
for bundle in vendor/plugins vendor/ubuntu-26.04-amd64 fonts/JetBrainsMono; do
  (cd "$bundle" && "${hash[@]}" -c SHA256SUMS >/dev/null)
  printf 'OK  %s\n' "$bundle"
done
[[ ${1:-} != --check ]] || exit 0

bash packaging/build-deb.sh

docker run --rm --platform linux/amd64 --network none \
  --mount "type=bind,src=$PWD,dst=/src,readonly" \
  -e DEBIAN_FRONTEND=noninteractive -e TERM=xterm-256color -e LC_ALL=C.UTF-8 \
  ubuntu:26.04 bash /src/tests/deb-install.sh

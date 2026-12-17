#!/usr/bin/env bash
# Verified online installer for Ubuntu 26.04 amd64.
set -euo pipefail
version=@RELEASE_TAG@
if [[ $version == @RELEASE_TAG@ ]]; then
  version="v$(cat "$(dirname "${BASH_SOURCE[0]}")/version")"
fi
repo=pktvoid/zsh-pro
plan=no
for arg in "$@"; do
  case $arg in
    --help|-h)
      echo 'Usage: bash install-release.sh [--dry-run] [--lang=en|ru] [--no-chsh] [--no-appearance] [--root|--no-root] [--apt-quiet|--apt-default]'
      echo 'For profile maintenance use the installed zsh-pro-install command.'
      exit 0 ;;
    --dry-run) plan=yes ;;
    --lang=en|--lang=ru|--no-chsh|--no-appearance|--root|--no-root|--apt-quiet|--apt-default) ;;
    *) printf 'Unsupported release installer option %s\n' "$arg" >&2; exit 2 ;;
  esac
done
if [[ $plan == yes ]]; then
  printf 'Would verify and install %s %s (Ubuntu 26.04 amd64) and run zsh-pro-install --no-root' "$repo" "$version"
  for arg in "$@"; do [[ $arg == --dry-run ]] || printf ' %s' "$arg"; done
  printf '\n'
  exit 0
fi
base="https://github.com/$repo/releases/download/$version"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
get() { if command -v curl >/dev/null; then curl -fsSL --retry 2 -o "$1" "$base/$1"; else wget -q -O "$1" "$base/$1"; fi; }
get zsh-pro_amd64.deb
get provenance.jsonl
verifier=gh
if ! gh attestation verify --help 2>/dev/null | grep -F -- --source-ref >/dev/null; then
  get gh-verifier.tar.gz
  echo '3ff57ee1d323cf8ccb836f8fa4e59b9490aec0ebf596478e90f2ddd796bbb270  gh-verifier.tar.gz' | sha256sum -c -
  tar -xzf gh-verifier.tar.gz gh_2.107.0_linux_amd64/bin/gh
  verifier="$work/gh_2.107.0_linux_amd64/bin/gh"
fi
"$verifier" attestation verify zsh-pro_amd64.deb --bundle provenance.jsonl --repo "$repo" \
  --signer-workflow "$repo/.github/workflows/test.yml" --source-ref "refs/tags/$version" --deny-self-hosted-runners
sudo dpkg -i zsh-pro_amd64.deb
cd "$HOME"
zsh-pro-install --no-root "$@"

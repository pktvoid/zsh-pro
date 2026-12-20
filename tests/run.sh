#!/usr/bin/env bash
# Run from a checkout. Only the disposable container installs system packages.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
case "${1:-}" in
  --offline)
    for preset in minimal developer devops server full; do
      docker run --rm --platform linux/amd64 --network none \
        --mount "type=bind,src=$PWD,dst=/src,readonly" \
        -e DEBIAN_FRONTEND=noninteractive -e TERM=xterm-256color -e LC_ALL=C.UTF-8 \
        ubuntu:26.04 bash /src/tests/presets.sh "$preset"
    done
    exec docker run --rm --platform linux/amd64 --network none \
      --mount "type=bind,src=$PWD,dst=/src,readonly" \
      -e DEBIAN_FRONTEND=noninteractive -e TERM=xterm-256color -e LC_ALL=C.UTF-8 \
      ubuntu:26.04 bash /src/tests/deb-install.sh ;;
  ''|--check) ;;
  *) echo "Usage: bash tests/run.sh [--check|--offline]" >&2; exit 2 ;;
esac

for script in install.sh presets.sh setup.sh profile.sh packaging/*.sh packaging/fzf-tab/build.sh tests/*.sh; do bash -n "$script"; done
if command -v sha256sum >/dev/null; then
  bash packaging/source-manifest.sh | diff -u SOURCE.sha256 -
fi
bash install.sh --help >/dev/null
bash tests/installer-safety.sh
if bash install.sh --unknown-option >/dev/null 2>&1; then
  echo "Installer accepted an unknown option" >&2; exit 1
fi
if command -v sha256sum >/dev/null; then hash=(sha256sum); else hash=(shasum -a 256); fi
# Validate the actual copyable snippets, including the plain text fallback.
tag="v$(cat packaging/version)"
checksum=$(bash packaging/render-installer.sh | "${hash[@]}" | cut -d' ' -f1)
install_blocks() {
  sed -n '/^($/,/^) && exec zsh$/p; /^gh attestation verify /,/^zsh-pro-install --interactive --no-root && exec zsh$/p' "$1"
}
for guide in README.md README.ru.md README.txt; do
  blocks=$(install_blocks "$guide")
  bash -n <<< "$blocks"
  grep -Fq "releases/download/$tag/install-release.sh" <<< "$blocks"
  grep -Fq "$checksum  install-release.sh" <<< "$blocks"
  grep -Fq -- "--source-ref refs/tags/$tag" <<< "$blocks"
  diff -u <(install_blocks README.md) <(printf '%s\n' "$blocks")
done
echo 'OK  installation snippets and checksums in all three guides'
for bundle in vendor/plugins vendor/ubuntu-26.04-amd64 fonts/JetBrainsMono; do
  (cd "$bundle" && "${hash[@]}" -c SHA256SUMS >/dev/null)
  printf 'OK  %s\n' "$bundle"
done
# Catch a stale vendor archive even when its recorded hash is valid.
(
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  test ! -e vendor/ubuntu-26.04-amd64/fzf.deb
  tar -xzf vendor/plugins/fzf-linux-amd64.tar.gz -C "$tmp"
  (
    cd "$tmp/fzf-linux-amd64"
    "${hash[@]}" -c - <<'HASHES'
267535c76e2454780654dd61437f53783d15f49c9ab559938892a7228a2d701a  bin/fzf
c4f40653bd1e22e744b3c8bdd77a113695e873c0387442e28df5dfb90b4327bc  bin/fzf-tmux
a296f423c0d30ce3581435e78e7e36c5fe73984a882d8720c72e713b4593588b  LICENSE
d29f462256d6e22240c10353c719598ede8717aade3c75b5b60c831a7574eddc  modules.tsv
HASHES
  )
  tar -xzf vendor/plugins/fzf-tab.tar.gz -C "$tmp"
  git -C "$tmp/fzf-tab" -c core.autocrlf=false apply --reverse --check "$PWD/packaging/fzf-tab/integration.patch"
  if [[ $(<"$tmp/fzf-tab/fzf-tab.zsh") != *"$(<packaging/fzf-tab/load.zsh)"* ]]; then
    echo "The bundled fzf-tab loader differs from packaging/fzf-tab/load.zsh" >&2
    exit 1
  fi
  echo 'OK  fzf-tab integration and loader'
)
[[ ${1:-} != --check ]] || exit 0

bash packaging/build-deb.sh

exec bash tests/run.sh --offline

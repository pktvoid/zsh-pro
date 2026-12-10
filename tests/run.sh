#!/usr/bin/env bash
# Run from a checkout. Only the disposable container installs system packages.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
case "${1:-}" in
  ''|--check) ;;
  *) echo "Usage: bash tests/run.sh [--check]" >&2; exit 2 ;;
esac

for script in install.sh packaging/*.sh tests/*.sh; do bash -n "$script"; done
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

docker run --rm -i --platform linux/amd64 --network none \
  --mount "type=bind,src=$PWD,dst=/src,readonly" \
  -e DEBIAN_FRONTEND=noninteractive -e TERM=xterm-256color -e LC_ALL=C.UTF-8 \
  ubuntu:26.04 bash -seu <<'CONTAINER'
export SHELL=/usr/bin/zsh
cd /tmp
mkdir -p "$HOME/.zsh/plugins/personal"
echo '# user settings' > "$HOME/.zshrc.local"
dpkg -i /src/dist/zsh-pro_amd64.deb
test "$(dpkg-query -W -f='${Version}' zsh-pro)" = "$(cat /src/packaging/version)"
test ! -e "$HOME/.zsh/zsh-pro-vendor/active"
zsh-pro-install --no-root
release=$(cat "$HOME/.zsh/zsh-pro-vendor/active")
zsh-pro-install --no-root
test "$release" = "$(cat "$HOME/.zsh/zsh-pro-vendor/active")"
test -d "$HOME/.zsh/plugins/personal"
grep -Fxq '# user settings' "$HOME/.zshrc.local"
for font in /src/fonts/JetBrainsMono/*.ttf; do
  cmp "$font" "$HOME/.local/share/fonts/JetBrainsMonoNerdFontMono/${font##*/}"
done
printf x >> /usr/share/zsh-pro/vendor/plugins/fzf-tab.tar.gz
if zsh-pro-install --no-root >/tmp/bad-bundle.log 2>&1; then
  echo 'Installer accepted a damaged plugin archive' >&2; exit 1
fi
grep -Fq 'Повреждён комплект плагинов' /tmp/bad-bundle.log
test "$release" = "$(cat "$HOME/.zsh/zsh-pro-vendor/active")"
for f in /src/zshrc /src/pro/*.zsh /src/tests/*.zsh; do zsh -n "$f"; done
script -qec 'zsh -ic "(( \$+functions[enable-fzf-tab] && \$+widgets[autosuggest-accept] && \$+widgets[history-substring-search-up] ))"' /dev/null
script -qec 'zsh -i /src/tests/checks.zsh' /dev/null
zsh /src/tests/zle.zsh
CONTAINER

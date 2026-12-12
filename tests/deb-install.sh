#!/usr/bin/env bash
# Invoked by tests/run.sh with a read-only checkout in a disposable container.
set -euo pipefail
trap 'echo "Package test failed at line $LINENO" >&2' ERR
if [[ ( ! -f /.dockerenv && ! -f /run/zsh-pro-disposable-vm ) || $EUID -ne 0 || ! -f /src/dist/zsh-pro_amd64.deb ]]; then
  echo "Use bash tests/run.sh to run the package tests inside Docker." >&2
  exit 2
fi
export SHELL=/usr/bin/zsh
cd /tmp
mkdir -p "$HOME/.zsh/plugins/personal"
echo '# user settings' > "$HOME/.zshrc.local"
echo '# original profile' > "$HOME/.zshrc"
dpkg -i /src/dist/zsh-pro_amd64.deb
test "$(dpkg-query -W -f='${Version}' zsh-pro)" = "$(cat /src/packaging/version)"
test ! -e "$HOME/.zsh/zsh-pro-vendor/active"
zsh-pro-install --no-root
apt_conf=/etc/apt/apt.conf.d/90zsh-pro-output
test ! -e "$apt_conf"
release=$(cat "$HOME/.zsh/zsh-pro-vendor/active")
zsh-pro-install --no-root --apt-quiet
cmp /src/apt/90zsh-pro-output "$apt_conf"
zsh-pro-install --no-root --apt-default
test ! -e "$apt_conf"
native="$HOME/.zsh/zsh-pro-vendor/$release/fzf-tab/native"
test -s "$native/aloxaf/fzftab.so"
zsh -f /src/tests/fzf-tab-native.zsh "$native"
test "$release" = "$(cat "$HOME/.zsh/zsh-pro-vendor/active")"
backups=("$HOME"/.zshrc.bak-*)
test "${#backups[@]}" -eq 1
grep -Fxq '# original profile' "${backups[0]}"
test -d "$HOME/.zsh/plugins/personal"
grep -Fxq '# user settings' "$HOME/.zshrc.local"
for font in /src/fonts/JetBrainsMono/*.ttf; do
  cmp "$font" "$HOME/.local/share/fonts/JetBrainsMonoNerdFontMono/${font##*/}"
done
# A simulated read-only opacity key must roll back the preceding palette write.
mkdir -p /tmp/ptyxis-test
cat > /tmp/ptyxis-test/gsettings <<'MOCK'
#!/bin/sh
case "$1/$3" in
  get/opacity) echo 1.0 ;;
  get/palette) echo "'original'" ;;
  get/use-system-font) echo false ;;
  get/font-name) echo "'Monospace 12'" ;;
  set/opacity|set/use-system-font) exit 1 ;;
  set/palette|set/font-name) printf '%s\n' "$4" > "/tmp/ptyxis-test/$3" ;;
  *) exit 2 ;;
esac
MOCK
chmod +x /tmp/ptyxis-test/gsettings
useradd -m qa-profile
chown qa-profile /tmp/ptyxis-test
runuser -u qa-profile -- env -u SSH_CONNECTION HOME=/home/qa-profile PATH="/tmp/ptyxis-test:$PATH" PTYXIS_PROFILE=abcd zsh-pro-install --no-root --profile-only --no-chsh
grep -Fxq "'original'" /tmp/ptyxis-test/palette
grep -Fxq "'Monospace 12'" /tmp/ptyxis-test/font-name
useradd -m qa-lifecycle
runuser -u qa-lifecycle -- bash /src/tests/profile-lifecycle.sh
runuser -u qa-profile -- env TERM=xterm-256color script -qec 'zsh -i /src/tests/audit.zsh' /dev/null
printf x >> /usr/share/zsh-pro/vendor/plugins/fzf-tab.tar.gz
if zsh-pro-install --no-root >/tmp/bad-bundle.log 2>&1; then
  echo 'Installer accepted a damaged plugin archive' >&2; exit 1
fi
grep -Fq 'Повреждён комплект плагинов' /tmp/bad-bundle.log
test "$release" = "$(cat "$HOME/.zsh/zsh-pro-vendor/active")"
for f in /src/zshrc /src/pro/*.zsh /src/tests/*.zsh; do zsh -n "$f"; done
export XDG_STATE_HOME=/tmp/welcome-state
for attempt in first second; do
  script -qec 'zsh -ic _zpro_first_welcome' /dev/null > "/tmp/welcome-$attempt"
done
grep -Fq 'Kernel:' /tmp/welcome-first
if grep -Fq 'Kernel:' /tmp/welcome-second; then
  echo 'The first-run banner appeared twice' >&2; exit 1
fi
script -qec 'zsh -ic "(( \$+functions[enable-fzf-tab] && \$+widgets[autosuggest-accept] && \$+widgets[history-substring-search-up] ))"' /dev/null
script -qec 'zsh -ic "zmodload -e aloxaf/fzftab && (( \$+builtins[fzf-tab-candidates-generate] ))"' /dev/null
ZSH_PRO_FZF_TAB_NATIVE=0 script -qec 'zsh -ic "(( ! \$+builtins[fzf-tab-candidates-generate] && \$+functions[enable-fzf-tab] ))"' /dev/null
runuser -u qa-profile -- env HOME=/home/qa-profile script -qec 'zsh -i /src/tests/checks.zsh' /dev/null
runuser -u qa-profile -- zsh /src/tests/zle.zsh
runuser -u qa-profile -- env ZSH_PRO_FZF_TAB_NATIVE=0 zsh /src/tests/zle.zsh --tab-only
echo 'PASS: offline install, repeat install, integrity, welcome screen, shell functions and ZLE'

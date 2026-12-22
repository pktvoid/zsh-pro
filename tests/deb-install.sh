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
test ! -e /usr/share/zsh-pro/vendor/ubuntu-26.04-amd64/fzf.deb
bin="$HOME/.zsh/zsh-pro-vendor/$(cat "$HOME/.zsh/zsh-pro-vendor/active")/fzf-linux-amd64/bin"
test -x "$bin/fzf-tmux"
"$bin/fzf" --version | grep -E '^0\.76\.0( |$)'
zsh -ic 'autoload -Uz is-at-least; is-at-least 0.76.0 "${$(fzf --version)%% *}"'
# Upgrade even when an older dependency already satisfies APT.
for package in perl perl-base perl-modules-5.40 libperl5.40 python3.14 libexpat1; do
  bundled=$(dpkg-deb -f "/src/vendor/ubuntu-26.04-amd64/$package.deb" Version)
  dpkg --compare-versions "$(dpkg-query -W -f='${Version}' "$package")" ge "$bundled"
done
apt_conf=/etc/apt/apt.conf.d/90zsh-pro-output
test ! -e "$apt_conf"
release=$(cat "$HOME/.zsh/zsh-pro-vendor/active")
# A profile kept from an older package with the same files is marked as current.
echo outdated > "$HOME/.zsh/zsh-pro-vendor/current/.payload.sha256"
zsh-pro-install --no-root --apt-quiet
cmp /usr/share/zsh-pro/PAYLOAD.sha256 "$HOME/.zsh/zsh-pro-vendor/current/.payload.sha256"
cmp /src/apt/90zsh-pro-output "$apt_conf"
zsh-pro-install --no-root --apt-default
test ! -e "$apt_conf"
native="$HOME/.zsh/zsh-pro-vendor/$release/fzf-tab/native"
test -s "$native/aloxaf/fzftab.so"
zsh -f /src/tests/fzf-tab-native.zsh "$native"
zsh -f /src/docs/audit-0.3.5/fzf-tab.zsh "${native%/native}"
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
runuser -u qa-profile -- env TERM=xterm-256color bash /src/tests/history-sessions.sh
runuser -u qa-profile -- env TERM=xterm-256color zsh -i /src/tests/doctor-preview.zsh
runuser -u qa-profile -- bash /src/tests/update.sh
useradd -m qa-tools
runuser -u qa-tools -- zsh-pro-install --no-root --no-appearance --profile-only --no-chsh
runuser -u qa-tools -- env ZSH_NO_WELCOME=1 TERM=xterm-256color zsh -i /src/tests/tools.zsh
useradd -m qa-setup
runuser -u qa-setup -- env TERM=xterm-256color bash /src/tests/setup.sh
runuser -u qa-setup -- env TERM=xterm-256color bash /src/tests/rapid-enter.sh
useradd -m qa-config
runuser -u qa-config -- env TERM=xterm-256color bash /src/tests/config.sh
runuser -u qa-profile -- env TERM=xterm-256color bash /src/tests/clipboard.sh
useradd -m qa-presets
runuser -u qa-presets -- bash /src/tests/preset-transitions.sh
useradd -m qa-lifecycle
runuser -u qa-lifecycle -- bash /src/tests/profile-lifecycle.sh
runuser -u qa-profile -- env TERM=xterm-256color script -qec 'zsh -i /src/tests/audit.zsh' /dev/null
mkdir -p /var/lib/update-notifier
printf '\n%s\n\n%s\n' 'Expanded Security Maintenance for Applications is not enabled.' \
  '53 updates can be applied immediately.' > /var/lib/update-notifier/updates-available
runuser -u qa-profile -- env TERM=xterm-256color zsh -i /src/tests/regressions.zsh
rm -- /var/lib/update-notifier/updates-available
archive=/usr/share/zsh-pro/vendor/plugins/fzf-tab.tar.gz
cp "$archive" /tmp/fzf-tab.original
printf x >> "$archive"
if zsh-pro-install --no-root >/tmp/bad-bundle.log 2>&1; then
  echo 'Installer accepted a damaged plugin archive' >&2; exit 1
fi
grep -Fq 'Повреждён комплект плагинов' /tmp/bad-bundle.log
mv /tmp/fzf-tab.original "$archive"
# Holding an installed tool must survive a repeat system installation.
apt-mark hold bat >/dev/null
zsh-pro-install --system-only --no-chsh --no-root
apt-mark showhold | grep -Fx bat
apt-mark unhold bat >/dev/null
test "$release" = "$(cat "$HOME/.zsh/zsh-pro-vendor/active")"
for f in /src/zshrc /src/pro/*.zsh /src/pro/helpers/*.zsh /src/tests/*.zsh; do zsh -n "$f"; done
export XDG_STATE_HOME=/tmp/welcome-state
zsh-pro-install --help --lang=en | grep -F 'Usage:'
zsh-pro-install --lang=ru --help | grep -F 'Использование:'
if zsh-pro-install --lang=xx --help; then exit 1; fi
ZSH_PRO_LANG=en zsh -ic 'zhelp; guard test "git push --force"; guard; zpalette; sysbrief; COLUMNS=0; zwelcome' 2>&1 |
  sed -E 's/\x1B\[[0-9;]*m//g' >/tmp/english-ui
for label in 'ZSH QUICK REFERENCE' 'overwrites remote history' 'guard: enabled' 'copy current path' 'uptime' 'Kernel:'; do
  grep -F "$label" /tmp/english-ui || { tail -n 25 /tmp/english-ui >&2; exit 1; }
done
if grep -E '[А-Яа-яЁё]' /tmp/english-ui; then exit 1; fi
zsh -ic 'zlang en'
test "$(zsh -ic zlang)" = en
test "$(ZSH_PRO_LANG=ru zsh -ic zlang)" = ru
zsh -ic 'zlang ru'
test "$(zsh -ic zlang)" = ru
for attempt in first second; do
  script -qec 'zsh -ic _zpro_first_welcome' /dev/null > "/tmp/welcome-$attempt"
done
grep -Fq 'Ядро:' /tmp/welcome-first
for width in 40 80 120 140; do
  start=$(date +%s%N)
  script -qec "stty cols $width; zsh -ic zwelcome" /dev/null > "/tmp/banner-$width"
  sed -E 's/\x1B\[[0-9;]*m//g' "/tmp/banner-$width" > /tmp/banner-plain
  grep -Fq 'Ядро:' /tmp/banner-plain
  case "$width" in
    140) grep -Fq '🬹🬓 🬹🬓🬦🬹🬹' /tmp/banner-plain ;;
    120) grep -Fq '🬹🬏🬦🬓🬹🬹🬓🬹' /tmp/banner-plain ;;
    *) grep -Fq 'WELCOME ZSH - PRO' /tmp/banner-plain ;;
  esac
  if (( width >= 120 )); then
    grep -Fq $'\e[38;2;92;224;248m' "/tmp/banner-$width"
    grep -Fq $'\e[48;2;46;24;112m' "/tmp/banner-$width"
  fi
  if grep -Fq 'Icons:' /tmp/banner-plain; then exit 1; fi
  echo "PTY banner $width columns: $(( ($(date +%s%N)-start)/1000000 )) ms including shell startup"
done
NO_COLOR=1 script -qec 'stty cols 140; zsh -ic zwelcome' /dev/null > /tmp/banner-no-color
grep -Fq 'WELCOME ZSH - PRO' /tmp/banner-no-color
for attempt in 1 2; do
  start=$(date +%s%N); zsh -ic 'exit 0' </dev/null >/dev/null
  echo "Interactive Zsh start $attempt: $(( ($(date +%s%N)-start)/1000000 )) ms"
done
if grep -Fq 'Ядро:' /tmp/welcome-second; then
  echo 'The first-run banner appeared twice' >&2; exit 1
fi
script -qec 'zsh -ic "(( \$+functions[enable-fzf-tab] && \$+widgets[autosuggest-accept] && \$+widgets[history-substring-search-up] ))"' /dev/null
script -qec 'zsh -ic "zmodload -e aloxaf/fzftab && (( \$+builtins[fzf-tab-candidates-generate] ))"' /dev/null
ZSH_PRO_FZF_TAB_NATIVE=0 script -qec 'zsh -ic "(( ! \$+builtins[fzf-tab-candidates-generate] && \$+functions[enable-fzf-tab] ))"' /dev/null
runuser -u qa-profile -- env HOME=/home/qa-profile script -qec 'zsh -i /src/tests/checks.zsh' /dev/null
runuser -u qa-profile -- zsh /src/tests/zle.zsh
runuser -u qa-profile -- env ZSH_PRO_FZF_TAB_NATIVE=0 zsh /src/tests/zle.zsh --tab-only
# A newer installed tool is kept. The disposable fixture has the same package
# contents with a higher version, so the shell still works after the test.
dpkg-deb -R /src/vendor/ubuntu-26.04-amd64/bat.deb /tmp/newer-bat
sed -i 's/^Version: .*/Version: 999:1/' /tmp/newer-bat/DEBIAN/control
dpkg-deb --build /tmp/newer-bat /tmp/newer-bat.deb >/dev/null
dpkg -i /tmp/newer-bat.deb >/dev/null
zsh-pro-install --system-only --no-chsh --no-root
test "$(dpkg-query -W -f='${Version}' bat)" = 999:1
# A missing dependency plus an installed conflicting package must fail without
# removing the conflicting package or advancing the active profile.
dpkg -r jq >/dev/null
mkdir -p /tmp/conflict/DEBIAN
printf '%s\n' 'Package: zsh-pro-qa-conflict' 'Version: 1' 'Architecture: all' 'Maintainer: QA <qa@example.test>' 'Conflicts: jq' 'Description: disposable fixture' > /tmp/conflict/DEBIAN/control
dpkg-deb --build /tmp/conflict /tmp/conflict.deb >/dev/null
dpkg -i /tmp/conflict.deb >/dev/null
if zsh-pro-install --no-root >/tmp/apt-conflict.log 2>&1; then exit 1; fi
dpkg-query -W zsh-pro-qa-conflict
test "$release" = "$(cat "$HOME/.zsh/zsh-pro-vendor/active")"
echo 'PASS: offline install, repeat install, integrity, welcome screen, shell functions and ZLE'

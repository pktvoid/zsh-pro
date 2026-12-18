#!/usr/bin/env bash
# Each preset starts in its own empty, network-disabled Ubuntu container.
set -euo pipefail
[[ ( -f /.dockerenv || -f /run/zsh-pro-disposable-vm ) && $EUID -eq 0 ]] || exit 2
trap 'echo "Preset $1 failed at line $LINENO" >&2' ERR
case $1 in
  minimal) required=(); absent=(tmux git bat starship ripgrep) ;;
  developer) required=(git python3 bat fd-find ripgrep zoxide unzip eza starship); absent=(tmux grc) ;;
  devops) required=(git fd-find ripgrep zoxide grc tmux starship); absent=(bat eza unzip) ;;
  server) required=(tmux ripgrep); absent=(git bat starship) ;;
  full) required=(git bat fd-find ripgrep zoxide unzip grc tmux eza starship); absent=() ;;
  *) exit 2 ;;
esac
dpkg -i /src/dist/zsh-pro_amd64.deb
base="$HOME/.zsh/zsh-pro-vendor"
echo '# original' > "$HOME/.zshrc"
zsh-pro-install --preset="$1" --no-chsh --no-root
test "$(cat "$base/current/.preset")" = "$1"
for pkg in zsh curl jq "${required[@]}"; do
  test "$(dpkg-query -W -f='${db:Status-Status}' "$pkg")" = installed
done
for pkg in "${absent[@]}"; do
  if [[ $(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null || :) == installed ]]; then
    echo "Unexpected package: $pkg"; exit 1
  fi
done
font="$HOME/.local/share/fonts/JetBrainsMonoNerdFontMono/JetBrainsMonoNerdFontMono-Regular.ttf"
case $1 in minimal|server) test ! -e "$font" ;; *) test -s "$font" ;; esac
zsh -ic 'zdoctor && zconfig --show && (( $+functions[guard] && $+functions[enable-fzf-tab] ))'
zsh-pro-install --uninstall
test ! -L "$base/current"
test ! -e "$font"
grep -Fx '# original' "$HOME/.zshrc"
echo "PASS: $1 offline installation and removal"

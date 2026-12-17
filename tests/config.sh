#!/usr/bin/env bash
# A dedicated account, a real pseudo-terminal and the installed profile.
set -euo pipefail
trap 'echo "Config test failed at line $LINENO" >&2' ERR
base="$HOME/.zsh/zsh-pro-vendor"
prefs="$base/language"
opts=(--no-chsh --no-appearance --no-root --profile-only)
echo 'export CONFIG_TEST=preserved' > "$HOME/.zshrc.local"
cp "$HOME/.zshrc.local" "$HOME/original"
zsh-pro-install "${opts[@]}" --lang=ru
cp "$prefs" "$HOME/before"
tm() { tmux -L config-test "$@"; }
trap 'tm kill-server 2>/dev/null || true' EXIT
await_text() {
  local text=$1 screen=''
  for attempt in {1..120}; do
    screen=$(tm capture-pane -p)
    [[ $screen == *"$text"* ]] && return 0
    sleep .1
  done
  printf 'Missing %s in\n%s\n' "$text" "$screen" >&2
  return 1
}
tm -f /dev/null new-session -d -x 90 -y 22 'exec zsh -i'
open_menu() {
  tm send-keys -l 'zconfig'
  tm send-keys Enter
  await_text 'ZSH-PRO  /'
}
open_menu
await_text 'Настройки'
tm send-keys Right
await_text 'Settings'
tm send-keys q
tm send-keys -l 'touch "$HOME/canceled"'
tm send-keys Enter
for n in {1..100}; do [[ ! -e $HOME/canceled ]] || break; sleep .1; done
test -e "$HOME/canceled"
cmp "$prefs" "$HOME/before"
open_menu
# Language, theme, welcome, autosuggestions, project history and margin.
tm send-keys Enter Down Right Down Left Down Enter Down Down Right Down Right
await_text 'Amber'
await_text 'Bottom margin'
tm send-keys Down Enter
await_text 'Settings saved'
test "$(stat -c %a "$prefs")" = 600
zsh -ic 'zconfig --show' > "$HOME/actual"
diff -u - "$HOME/actual" <<'EXPECTED'
language=en
theme=amber
welcome=off
suggestions=0
guard=1
history=0
margin=3
EXPECTED
zsh -ic '[[ $_zpro_lang == en && $ZSH_NO_WELCOME == 1 && $ZSH_PROJECT_HISTORY == 0 &&
  $ZSH_PRO_BOTTOM_MARGIN == 3 && -z $ZSH_GUARD_OFF && $FZF_DEFAULT_OPTS == *ffbb69* &&
  $CONFIG_TEST == preserved ]] && (( !$+widgets[autosuggest-accept] ))'
cp "$prefs" "$HOME/saved"
open_menu
tm send-keys Down Down Down Down Enter s
await_text 'Disable the command guard'
tm send-keys n
tm send-keys -l 'touch "$HOME/declined"'
tm send-keys Enter
for n in {1..100}; do [[ ! -e $HOME/declined ]] || break; sleep .1; done
test -e "$HOME/declined"
cmp "$prefs" "$HOME/saved"
zsh -ic 'zlang ru'
grep -Fxq 'theme=amber' "$prefs"
zsh-pro-install "${opts[@]}" --lang=en
cmp "$prefs" "$HOME/saved"
cmp "$HOME/.zshrc.local" "$HOME/original"
# Partial, unknown and shell-like values are data, never shell commands.
printf '%s\n' 'margin=123' 'guard=0; touch ~/guard-test' 'theme=$(touch ~/theme-test)' >> "$prefs"
zsh -ic '[[ -z $ZSH_GUARD_OFF && $ZSH_PRO_BOTTOM_MARGIN == 3 && $_zpro_prefs[theme] == amber ]]'
test ! -e "$HOME/guard-test"
test ! -e "$HOME/theme-test"
echo 'PASS: interactive settings, cancellation, guard confirmation, upgrade and local edits'

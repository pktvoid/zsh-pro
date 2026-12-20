#!/usr/bin/env bash
# Run as a new, unprivileged user in the offline package container.
set -euo pipefail
tm() { tmux -L setup-test "$@"; }
trap 'tm kill-server 2>/dev/null || true' EXIT
trap 'echo "Setup failed at $LINENO"; tm capture-pane -p' ERR
await_text() {
  local text=$1 screen
  for attempt in {1..100}; do
    screen=$(tm capture-pane -p)
    [[ $screen == *"$text"* ]] && return 0
    sleep .1
  done
  return 1
}
base="$HOME/.zsh/zsh-pro-vendor"
tm -f /dev/null new-session -d -x 80 -y 22 'exec bash --norc'
run_menu() {
  tm send-keys -l "$1; echo result=\$?"
  tm send-keys Enter
  await_text 'ZSH-PRO  /'
}
# Cancel from both entry points before package downloads or profile changes.
run_menu 'bash /src/dist/install-release.sh'
await_text 'Установка'
tm send-keys Right Down Left
await_text 'Server'
await_text 'Fonts and Ptyxis      —'
if tm capture-pane -p | grep -Eq 'Presetь|themeма|Installить'; then exit 1; fi
tm send-keys q
await_text 'result=130'
test ! -e "$base"
run_menu 'zsh-pro-install'
tm send-keys Right Down Down Down Down Down Left s
await_text 'Disable command guard?'
tm send-keys n
await_text 'Command guard         On'
tm send-keys Escape
await_text 'result=130'
test ! -e "$base"
# Pick the same preferences as the zconfig test, including a nondefault preset.
tm resize-window -x 48 -y 14
run_menu 'zsh-pro-install --interactive --profile-only --no-root --no-chsh --no-appearance'
tm send-keys Right Down Right Right Down Right Down Left Down Left Down Down Left Down Right
await_text 'Bottom margin         3'
tm send-keys Down Down Down Enter
await_text 'result=0'
test "$(cat "$base/current/.preset")" = developer
test "$(stat -c %a "$base/language")" = 600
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
tm resize-window -x 80 -y 22
run_menu 'zsh-pro-install --interactive --profile-only --no-root --no-chsh'
await_text 'Developer'
await_text 'Amber'
tm send-keys Up Up Enter
await_text 'Русский'
tm send-keys q
await_text 'result=130'
zsh -ic 'zconfig --show' | cmp - "$HOME/actual"
echo 'PASS: bilingual setup, cancellation, stored choices, short window and guard confirmation'

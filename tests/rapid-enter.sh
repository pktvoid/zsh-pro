#!/usr/bin/env bash
# Exercise the VTE branch under tmux so we can inspect actual rows and clocks.
set -euo pipefail
tm() { tmux -L rapid-enter "$@"; }
trap 'tm kill-server 2>/dev/null || true' EXIT
trap 'echo "Rapid Enter test failed at $LINENO"; tm capture-pane -p -S -' ERR
tm -f /dev/null new-session -d -x 116 -y 22 'unset TMUX; export VTE_VERSION=8200 ZSH_NO_WELCOME=1; exec zsh -i'
user=$(id -un)
screen() { tm capture-pane -p -S -; }
for attempt in {1..100}; do
  [[ $(screen) == *"$user"* ]] && break
  sleep .1
done
# Separate arrivals catch tty echo between prompts. Also test queued input.
for n in {1..20}; do tm send-keys Enter; sleep .003; done
tm send-keys -N 8 Enter
for attempt in {1..100}; do
  count=$(screen | grep -cF "$user" || :)
  [[ $count == 29 ]] && break
  sleep .1
done
screen | awk -v user="$user" '
  index($0,user) { if (prev && NR != prev + 2) exit 1; prev=NR; n++ }
  /[0-9][0-9]:[0-9][0-9]/ { clocks++ }
  END { if (n != 29 || clocks != 1) exit 1 }
'
# Empty continuation lines still belong to the command.
tm send-keys -l 'cat > ~/multiline <<END_TEXT'
tm send-keys Enter first Enter Enter last Enter END_TEXT Enter
for attempt in {1..100}; do
  [[ -s $HOME/multiline ]] && break
  sleep .1
done
printf 'first\n\nlast\n' | cmp - "$HOME/multiline"
echo 'PASS: 28 rapid Enter presses, one live clock and empty continuation lines'

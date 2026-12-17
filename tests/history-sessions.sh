#!/usr/bin/env bash
# Two real interactive Zsh sessions sharing one history file.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export ZDOTDIR="$tmp/dot" XDG_CACHE_HOME="$tmp/cache" ZSH_HISTORY_STRICT=1
export ZSH_NO_WELCOME=1 ZSH_NO_BRIEF=1
mkdir "$ZDOTDIR"
ln -s "$HOME/.zshrc" "$ZDOTDIR/.zshrc"
for n in 1 2; do
  # The quoted test value is intentionally synthetic. Never read real history.
  { printf '%s\n' "echo shared-test-$n" "export QA_TOKEN='fixture-value-$n'" \
      'echo fixture-short --password=x' 'echo fixture-short --token=xy' \
      'echo fixture-short --API-KEY="abc"' "echo fixture-short --secret 'abcd'" 'exit'; } |
    ZSH_HISTORY_STRICT=$((n - 1)) zsh -i > "$tmp/session$n" 2>&1 &
  jobs_to_wait[$n]=$!
done
for pid in "${jobs_to_wait[@]}"; do wait "$pid"; done
history="$XDG_CACHE_HOME/zsh/history"
for n in 1 2; do grep -Fq "echo shared-test-$n" "$history"; done
if grep -RFq -e 'fixture-value-' -e 'fixture-short' "$XDG_CACHE_HOME/zsh"; then exit 1; fi

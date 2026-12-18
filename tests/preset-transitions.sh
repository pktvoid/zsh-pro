#!/usr/bin/env bash
# Fresh, unprivileged test account. All system packages already installed.
set -euo pipefail
trap 'echo "Profile transitions failed at line $LINENO" >&2' ERR
base="$HOME/.zsh/zsh-pro-vendor"
opts=(--no-chsh --no-appearance --no-root --profile-only)
echo 'export PERSONAL=preserved' > "$HOME/.zshrc.local"
echo '# original' > "$HOME/.zshrc"
last=''
for preset in minimal developer devops server full; do
  zsh-pro-install "${opts[@]}" --preset="$preset"
  generation=$(readlink "$base/current")
  test "$(cat "$base/current/.preset")" = "$preset"
  zsh-pro-install --dry-run > "$HOME/plan"
  grep -Fq "[$preset]" "$HOME/plan"
  zsh-pro-install "${opts[@]}"
  test "$(readlink "$base/current")" = "$generation"
  if [[ -n $last ]]; then
    zsh-pro-install --rollback
    test "$(cat "$base/current/.preset")" = "$last"
    zsh-pro-install --rollback
    test "$(readlink "$base/current")" = "$generation"
  fi
  zsh -ic '[[ $PERSONAL == preserved ]] && (( !$+functions[_zpro_run_zconfig] )) &&
           zconfig --show && (( $+functions[_zpro_run_zconfig] ))'
  last=$preset
done
if zsh-pro-install "${opts[@]}" --preset=unknown; then exit 1; fi
test "$(cat "$base/current/.preset")" = full
# Cache reuse, changing fpath with the same file count, and unsafe dump rejection.
dump=$(zsh -ic 'print -r -- "$_zpro_dump"')
test -s "$dump"
zsh -ic '[[ $AUTOPAIR_SPC_WIDGET == self-insert && $AUTOPAIR_BKSPC_WIDGET == backward-delete-char &&
            $AUTOPAIR_DELWORD_WIDGET == backward-kill-word ]]'
test "$(stat -c %a "$dump")" = 600
test "$(zsh -ic 'print -r -- "$_zpro_dump"')" = "$dump"
for name in first second; do
  mkdir "$HOME/$name"
  echo "#compdef $name" > "$HOME/$name/_test"
  echo "fpath=(\"\$HOME/$name\" \$fpath)" > "$HOME/.zshrc.pre"
  zsh -ic "[[ \$_comps[$name] == _test && \$_zpro_dump != '$dump' ]]"
done
: > "$HOME/.zshrc.pre"
echo 'touch "$HOME/untrusted-dump"' >> "$dump"
chmod 666 "$dump"
zsh -ic '(( $+functions[compdef] ))'
test ! -e "$HOME/untrusted-dump"
zsh-pro-install --uninstall
grep -Fx '# original' "$HOME/.zshrc"
grep -Fx 'export PERSONAL=preserved' "$HOME/.zshrc.local"
echo 'PASS: preset transitions, rollback, private cache and lazy loading'

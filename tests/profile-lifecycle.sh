#!/usr/bin/env bash
# Runs as a fresh unprivileged user in the disposable Ubuntu environment.
set -euo pipefail
export ZDOTDIR="$HOME/dot files" XDG_CONFIG_HOME="$HOME/config files" XDG_CACHE_HOME="$HOME/cache files"
mkdir -p "$ZDOTDIR" "$XDG_CONFIG_HOME" "$HOME/.zsh/pro"
ln -s personal-rc "$ZDOTDIR/.zshrc"
printf 'personal\n' > "$XDG_CONFIG_HOME/starship.toml"
touch "$HOME/.zsh/pro/20-history.zsh.off" "$HOME/.zsh/pro/personal.zsh"
opts=(--no-root --no-appearance --no-chsh --profile-only)
# No terminal or cached sudo: a shell change must return immediately.
(
  HERE=$HOME/checkout; system_dir=/usr/share/zsh-pro; source /src/profile.sh
  if change_login_shell /usr/bin/zsh </dev/null; then exit 1; fi
)
zsh-pro-install --dry-run "${opts[@]}" > "$HOME/plan"
test ! -e "$HOME/.zsh/zsh-pro-vendor"
zsh-pro-install --lang=en "${opts[@]}" > "$HOME/install-en"
grep -Fq 'Checking and activating the profile' "$HOME/install-en"
test "$(zsh -ic zlang)" = en
base="$HOME/.zsh/zsh-pro-vendor"
first=$(readlink "$base/current")
# A previous Ubuntu install can still provide 0.67. Never source its --zsh.
mkdir -p "$HOME/bin"
cat > "$HOME/bin/fzf" <<'STUB'
#!/bin/sh
if [ "$1" = --version ]; then echo 0.67.0; exit 0; fi
touch "$HOME/legacy-fzf-invoked"
exit 1
STUB
chmod 700 "$HOME/bin/fzf"
zsh -ic '[[ $commands[fzf] == "$ZSH_PLUGINS/fzf-linux-amd64/bin/fzf" &&
           $commands[fzf-tmux] == "$ZSH_PLUGINS/fzf-linux-amd64/bin/fzf-tmux" ]]'
test ! -e "$HOME/legacy-fzf-invoked"
rm -- "$HOME/bin/fzf"
printf '\n# rollback marker\n' >> "$HOME/.tmux.conf"
if zsh-pro-install --rollback; then exit 1; fi
test -L "$HOME/.tmux.conf"
cmp "$HOME/.tmux.conf" "$base/$first/tmux.conf"
cp /src/tmux.conf "$HOME/.tmux.conf"
unlink "$ZDOTDIR/.zshrc"
zsh-pro-install "${opts[@]}"
test "$(readlink "$ZDOTDIR/.zshrc")" = "$base/loader.zsh"
test "$(zsh -ic zlang)" = en
mkdir "$base/profile-state/pending"
zsh-pro-install --prune
test ! -d "$base/profile-state/pending"
printf '\n# saved loader edit\nZPRO_USER_EDIT=retained\n' >> "$ZDOTDIR/.zshrc"
zsh-pro-install "${opts[@]}"
test "$(zsh -ic zlang)" = en
zsh -ic 'zlang ru'
test ! -e "$HOME/.zsh/pro/20-history.zsh"
test -e "$HOME/.zsh/pro/personal.zsh"
test ! -e "$HOME/.local/share/fonts"
test -L "$ZDOTDIR/.zshrc"
found_original=no
found_edit=no
for backup in "$ZDOTDIR"/.zshrc.bak-*; do
  if [[ -L $backup && $(readlink "$backup") == personal-rc ]]; then found_original=yes; fi
  if [[ -f $backup ]] && grep -Fxq '# saved loader edit' "$backup"; then found_edit=yes; fi
done
test "$found_original" = yes
test "$found_edit" = yes
zsh -ic '(( $+functions[zhelp] && !$+functions[hist] )) && [[ $ZPRO_USER_EDIT == retained ]]' 2>"$HOME/shell-startup.log"
if grep -Fq "can't change option: zle" "$HOME/shell-startup.log"; then exit 1; fi
# A private checkout can stage new generations as this user.
src="$HOME/checkout"
mkdir "$src"
cp -R /usr/share/zsh-pro/{apt,pro,ptyxis,fonts,install.sh,presets.sh,setup.sh,profile.sh,profile-entry.zsh,zshrc,starship.toml,tmux.conf} "$src/"
mkdir -p "$src/vendor/ubuntu-26.04-amd64" "$src/packaging"
cp /src/packaging/source-manifest.sh "$src/packaging/"
cp /src/vendor/ubuntu-26.04-amd64/SHA256SUMS "$src/vendor/ubuntu-26.04-amd64/"
cp -R /usr/share/zsh-pro/vendor/plugins "$src/vendor/"
printf '\n# next generation\n' >> "$src/starship.toml"
bash "$src/packaging/source-manifest.sh" > "$src/SOURCE.sha256"
bash "$src/install.sh" "${opts[@]}" & a=$!
bash "$src/install.sh" "${opts[@]}" & b=$!
wait "$a"; wait "$b"
second=$(readlink "$base/current")
test "$first" != "$second"; cmp "$src/starship.toml" "$XDG_CONFIG_HOME/starship.toml"
zsh -ic '[[ $ZPRO_USER_EDIT == retained ]]'
STARSHIP_CONFIG="$base/$first/starship.toml" zsh -ic '[[ $STARSHIP_CONFIG == "$XDG_CONFIG_HOME/starship.toml" ]]'
# Replay a committed switch whose previous pointer was not yet published.
mkdir "$base/profile-state/pending"
printf '%s\n' "$second" > "$base/profile-state/pending/generation"
printf 'interrupted' > "$base/profile-state/pending/.record.partial"
mv "$base/profile-state/previous" "$base/profile-state/pending/previous"
zsh-pro-install --prune
test ! -d "$base/profile-state/pending"
test "$(cat "$base/profile-state/previous")" = "$first"
printf '\nreturn 1\n' > "$src/pro/00-core.zsh"
bash "$src/packaging/source-manifest.sh" > "$src/SOURCE.sha256"
if bash "$src/install.sh" "${opts[@]}" > "$HOME/rejected" 2>&1; then exit 1; fi
test "$(readlink "$base/current")" = "$second"
zsh-pro-install --rollback
test "$(readlink "$base/current")" = "$first"
zsh-pro-install --prune
test -d "$base/$first" && test -d "$base/$second"
printf '\n# personal change through symlink\n' >> "$XDG_CONFIG_HOME/starship.toml"
# A local replacement belongs to the user on uninstall.
rm -- "$HOME/.tmux.conf"; printf 'personal tmux\n' > "$HOME/.tmux.conf"
printf '\n# edit immediately before removal\n' >> "$ZDOTDIR/.zshrc"
zsh-pro-install --uninstall
test "$(readlink "$ZDOTDIR/.zshrc")" = personal-rc
grep -Fx "# personal change through symlink" "$XDG_CONFIG_HOME/starship.toml"
grep -Fx personal "$XDG_CONFIG_HOME"/starship.toml.bak-*
grep -Fx 'personal tmux' "$HOME/.tmux.conf"
test -e "$HOME/.zsh/pro/personal.zsh"; test ! -e "$base/active"
saved_loader=$(cat "$base/profile-state/loader.backup")
grep -Fx '# edit immediately before removal' "$saved_loader"
zsh-pro-install "${opts[@]}"
grep -Fx '# edit immediately before removal' "$saved_loader"
zsh-pro-install --uninstall
test "$(readlink "$ZDOTDIR/.zshrc")" = personal-rc

# A minimal shell still starts without optional tools or core-dependent modules.
minimal="$HOME/minimal"
mkdir -p "$minimal/bin" "$minimal/.zsh/pro"
for command in mkdir chmod uname locale grep sed awk sort date ls cat rm mv touch tr head; do
  ln -s "$(command -v "$command")" "$minimal/bin/$command"
done
ln -s "$base/$first/fzf-linux-amd64/bin/fzf" "$minimal/bin/fzf"
cp "$src/zshrc" "$minimal/.zshrc"
printf '%s\n' 'ZSH_PRO_ALIASES=0' 'VISUAL=personal-editor' > "$minimal/.zshrc.pre"
env -i HOME="$minimal" PATH="$minimal/bin" TERM=dumb /usr/bin/zsh -ic \
  '(( $+functions[zhelp] && !$+commands[starship] && !$+functions[guard] && !$+aliases[cp] )) &&
   [[ -n $PROMPT && $VISUAL == personal-editor && -z $ZSH_PRO_PREVIEW && -z $FZF_CTRL_T_OPTS ]]'

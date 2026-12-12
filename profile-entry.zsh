# Resolve the generation once so a concurrent update cannot mix shell versions.
_zpro_entry=${HOME}/.zsh/zsh-pro-vendor/current
_zpro_entry=${_zpro_entry:A}
if [[ -f $_zpro_entry/.generation && -r $_zpro_entry/zshrc ]]; then
  source "$_zpro_entry/zshrc"
else
  print -u2 'zsh-pro: отсутствует активное поколение. Выполните zsh-pro-install --rollback.'
fi
unset _zpro_entry

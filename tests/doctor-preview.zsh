# Run in a freshly installed interactive profile as an unprivileged user.
emulate -L zsh
setopt errexit pipefail
trap 'print -u2 "doctor/preview failure at line $LINENO"' ZERR
tmp=$(mktemp -d)
trap 'command rm -rf -- "$tmp"' EXIT
cd -q -- "$tmp"
_zpro_lang=en
result=$(zdoctor)
[[ $result == *'plugins checksums match'* && $result == *'profile checksums match'* &&
   $result == *'fzf-tab native C module'* && $result == *'errors 0'* ]]
_zpro_lang=ru
result=$(zdoctor)
[[ $result == *'ошибок 0'* ]]
(
  _zpro_lang=en
  HISTFILE=$tmp/history
  : > "$HISTFILE"
  command chmod 644 "$HISTFILE"
  if zdoctor > report; then exit 1; fi
  command grep -Fq '[ERROR] HISTFILE' report
  command chmod 600 "$HISTFILE"
  command cp -R -- "$ZSH_PLUGINS" "$tmp/profile"
  ZSH_PLUGINS=$tmp/profile
  print '# fixture change' >> "$ZSH_PLUGINS/fzf-tab/fzf-tab.plugin.zsh"
  if zdoctor > report; then exit 1; fi
  command grep -Fq '[ERROR] plugins' report
)
[[ -r $ZSH_PRO_PREVIEW && $FZF_CTRL_T_OPTS == *'ZSH_PRO_PREVIEW'* ]]
zstyle -s ':fzf-tab:complete:cat:argument-rest' fzf-preview preview
[[ $preview == *'ZSH_PRO_PREVIEW'* ]]
command mkdir .ssh
command ln -s .ssh aliasdir
for testfile in .env .env.prod .ENV .ssh/config aliasdir/config id_ed25519 'a key.pem' '.npmrc' 'secrets.yml'; do
  print -r -- 'blocked fixture' >| "$testfile"
  shown=$(zsh -f "$ZSH_PRO_PREVIEW" "$testfile")
  [[ -z $shown ]]
done
print -r -- '-----BEGIN OPENSSH PRIVATE KEY-----' > renamed
command ln -s .env link
command mkfifo pipe
for testfile in renamed link pipe; do
  shown=$(timeout 3 zsh -f "$ZSH_PRO_PREVIEW" "$testfile")
  [[ -z $shown ]]
done
print -r -- 'visible' > 'file with spaces.txt'
shown=$(zsh -f "$ZSH_PRO_PREVIEW" 'file with spaces.txt')
[[ $shown == *visible* ]]
print 'PASS: diagnostics, permissions, plugin damage and private file previews'

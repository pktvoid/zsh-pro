# Fresh, disposable, unprivileged user with a Full profile.
emulate -L zsh
setopt errexit pipefail noaliases
trap 'print -ru2 -- "Tool test failed on line $LINENO"' ZERR
export LC_ALL=C.UTF-8
_zpro_lang=en
ZSH_AUTO_LS='' ZSH_REPO_BRIEF=''
tmp=$(command mktemp -d)
trap 'command rm -rf -- "$tmp"' EXIT
builtin cd -q -- "$tmp"
(( ! $+functions[_zpro_run_tools] ))
for name in zproject zgit zports zdocker zlogs zssh zbackup ztheme; do
  [[ -n $ZDOC[$name] && $($name --help) == "$name"* ]]
done
zhelp | command grep 'zproject' >/dev/null
# Real fzf filtering, path with spaces, multiple roots and an empty directory.
mkdir -p 'work space/api v2' 'work space/web' 'another root/cli' empty bin
ZSH_PROJECT_DIRS=("$tmp/work space" "$tmp/another root")
FZF_DEFAULT_OPTS='--filter=api' zproject
[[ $PWD == "$tmp/work space/api v2" ]]
zproject "$tmp/empty"
[[ $PWD == "$tmp/work space/api v2" ]]
FZF_DEFAULT_OPTS='--filter=cli' zproject
[[ $PWD == "$tmp/another root/cli" ]]
builtin cd -q -- "$tmp"
# Filter configuration through the same parser as zconfig, including
# unknown lines and attempted command substitutions.
prefs=$HOME/.zsh/zsh-pro-vendor/language
print -rl -- en theme=nord welcome=always guard=1 suggestions=0 history=0 margin=4 \
  'token=FAKE_PRIVATE_VALUE' 'theme=$(touch bad-config)' >| "$prefs"
print -r -- '# PRIVATE_LOCAL_OVERRIDE' >| "$HOME/.zshrc.local"
export MY_TOKEN=FAKE_PRIVATE_VALUE
zbackup 'saved settings' >/dev/null
[[ $(command stat -c %a 'saved settings') == 600 ]]
diff -u - 'saved settings' <<'EXPECTED'
format=1
preset=full
language=en
theme=nord
welcome=always
suggestions=0
guard=1
history=0
margin=4
EXPECTED
ln -s 'saved settings' shortcut
for file in 'saved settings' shortcut; do
  if zbackup "$file" 2>/dev/null; then exit 1; fi
done
dest=$(zbackup)
cmp "$dest" 'saved settings'
[[ ! -e bad-config ]]
FZF_DEFAULT_OPTS='--filter=Amber' ztheme
[[ $(ztheme --show) == amber && $(zconfig --show) == *'margin=4'* ]]
ztheme nord
if ztheme invalid 2>/dev/null; then exit 1; fi
[[ $(ztheme --show) == nord ]]
# Use deterministic menus to exercise multiple selections and cancellation.
export QUEUE=$tmp/queue LOG=$tmp/log
: > "$LOG"
cat > bin/fzf <<'STUB'
#!/bin/bash
set -eu
read -r n < "$QUEUE"
sed -i '1d' "$QUEUE"
if [[ $n == cancel ]]; then cat >/dev/null; exit 130; fi
sed -n "${n}p"
STUB
cat > bin/docker <<'STUB'
#!/bin/bash
case $1 in
  ps) printf '0123456789ab\tfrontend\tweb:latest\tUp 3 hours\n' ;;
  *) echo "docker $*" >> "$LOG" ;;
esac
STUB
cat > bin/ss <<'STUB'
#!/bin/sh
echo 'tcp LISTEN 0 128 127.0.0.1:8000 0.0.0.0:*'
STUB
cat > bin/systemctl <<'STUB'
#!/bin/sh
echo 'demo.service loaded active running Demo'
STUB
for tool in journalctl ssh; do
  cat > "bin/$tool" <<'STUB'
#!/bin/sh
echo "${0##*/} $*" >> "$LOG"
STUB
done
chmod 700 bin/*
path=("$tmp/bin" $path)
rehash
queue() { print -rl -- "$@" >| "$QUEUE"; }
mkdir -p "$HOME/.ssh"
print -r -- '[example.test]:2222 ssh-ed25519 placeholder' >| "$HOME/.ssh/known_hosts"
command git init -q -b main
command git -c user.name=test -c user.email=test@example.test commit --allow-empty -qm first
command git branch feature
for tool in zproject zgit zports zdocker zlogs zssh ztheme; do
  queue cancel
  "$tool"
  [[ ! -s $QUEUE && ! -s $LOG && $PWD == "$tmp" ]]
done
queue 1
[[ $(zports) == *'127.0.0.1:8000'* ]]
queue 1 1
[[ $(zssh) == 'ssh -p 2222 -- example.test' && ! -s $LOG ]]
queue 1 2
zssh
grep -Fxq 'ssh -p 2222 -- example.test' "$LOG"
queue 1 1
zlogs
grep -Fxq 'journalctl --no-pager -u demo.service -n 100' "$LOG"
print -r -- 'event 123' > 'example log'
queue 1
[[ $(zlogs 'example log') == 'event 123' ]]
queue 1 1
zdocker
grep -Fxq 'docker logs --tail 100 0123456789ab' "$LOG"
: >| "$LOG"
_ask() { return 1; }
queue 1 6
zdocker
[[ ! -s $LOG ]]
queue 5 1
zgit
[[ $(command git branch --show-current) == main ]]
_ask() { return 0; }
queue 1 6
zdocker
grep -Fxq 'docker restart 0123456789ab' "$LOG"
queue 5 1
zgit
[[ $(command git branch --show-current) == feature ]]
# Simulate an empty container list and missing tools without touching the host.
printf '#!/bin/sh\nexit 0\n' >| bin/docker
queue cancel
zdocker
[[ -s $QUEUE ]]
(
  path=()
  rehash
  for tool in zproject zgit zports zdocker zlogs ztheme; do
    if "$tool" 2>/dev/null; then exit 1; else [[ $? == 127 ]]; fi
  done
)
print 'PASS: eight tools, empty lists, missing dependencies, paths, cancellation, confirmation and private export'

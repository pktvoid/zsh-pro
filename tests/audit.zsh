# Run in a user-owned interactive profile with synthetic data.
emulate -L zsh
setopt errexit pipefail
ZSH_AUTO_LS= ZSH_REPO_BRIEF=
local scratch=$(mktemp -d) svc=''
trap '[[ -z $svc ]] || kill "$svc" 2>/dev/null; command rm -rf -- "$scratch"' EXIT
cd "$scratch"
VISUAL='personal-editor'; source "$HOME/.zshrc"
[[ $VISUAL == personal-editor ]]
ZSH_PROJECT_HISTORY=0; ZSH_DIRHIST="$scratch/project.tsv"
_hist_hook 'make test'
[[ ! -e $ZSH_DIRHIST ]]
ZSH_PROJECT_HISTORY=1; ZSH_HISTORY_STRICT=1
if _hist_hook 'export DEMO_TOKEN=fixture-value'; then return 1; else [[ $? == 1 ]]; fi
command mkdir -- $'tab\tand\nnewline'
cd -- $'tab\tand\nnewline'
_hist_hook 'make test'
[[ $(_hist_list "$PWD") == 'make test' ]]
local i
for i in {1..8}; do (_hist_hook "compile fixture$i") & done
wait
[[ $(command wc -l < "$ZSH_DIRHIST") -eq 9 ]]
ZSH_HISTORY_PRIVATE_DIRS=("$PWD"); _hist_hook 'private build'
[[ $(command wc -l < "$ZSH_DIRHIST") -eq 9 ]]
cd "$scratch"
(
  EDITOR='printf "%s|%s" --wait'
  _zpro_select_path() { printf 'two words\0'; }
  [[ $(fe) == '--wait|two words' ]]
)
(
  unset SYSBRIEF_SHOWN ZSH_NO_BRIEF TMUX
  SSH_CONNECTION=fixture
  path=()
  sysbrief() { print -r -- brief; }
  _sys_login_brief > "$scratch/brief"
  _sys_login_brief >> "$scratch/brief"
  [[ $(<"$scratch/brief") == brief ]]
)
ln -s -- "$ZSH_HISTORY_PRIVATE_DIRS[1]" private-link
cd private-link
_hist_hook 'private build by alias'
[[ $(command wc -l < "$ZSH_DIRHIST") -eq 9 ]]
cd "$scratch"
_guard_reason 'psql -c "UPDATE demo SET flag=1; DELETE FROM demo WHERE id=2"'
_guard_reason 'psql --command="DELETE FROM demo -- WHERE id=2"'
_guard_reason 'mysql --execute "UPDATE demo SET flag=1"'
if _guard_reason 'mysql --execute "UPDATE demo SET flag=1 WHERE id=2"'; then return 1; fi
if _guard_reason 'psql -c "UPDATE demo SET flag=1 WHERE id=1; DELETE FROM demo WHERE id=2"'; then return 1; fi
(
  export GIT_CONFIG_GLOBAL="$scratch/test-gitconfig"
  git init -q -b main graph && cd graph
  git config user.name Fixture; git config user.email test@example.invalid
  print initial > data; git add data; git commit -qm root
  git checkout -qb side; git commit --allow-empty -qm side
  git checkout -q main; git commit --allow-empty -qm main
  git merge --no-ff -qm merge side
  print initial > 'two words'; git add 'two words'; git commit -qm filename
  print change >> 'two words'
  _bat='capture_bat_args'
  bat_log="$scratch/bat-args"
  export BAT_LOG=$bat_log
  print -rl -- '#!/bin/sh' 'printf "%s\n" "$@" > "$BAT_LOG"' > "$scratch/$_bat"
  chmod 700 "$scratch/$_bat"
  _bat="$scratch/$_bat"
  batdiff
  [[ $(<"$bat_log") == $'--diff\n--\ntwo words' ]]
  git restore -- 'two words'
  print update >> data; git add data
  fzf() { command cat >/dev/null; git rev-list --max-parents=0 HEAD; }
  _ask() { return 0; }
  if gfix; then exit 1; fi
  [[ $(git rev-list --min-parents=2 --count HEAD) == 1 ]]
)
ZSH_NOTES_DIR="$scratch/notes"; umask 022; note 'fixture'
[[ $(stat -c %a "$ZSH_NOTES_DIR") == 700 && $(stat -c %a "$ZSH_NOTES_DIR"/*.md) == 600 ]]
chmod 644 "$ZSH_NOTES_DIR"/*.md
if note 'should not append'; then return 1; fi
chmod 600 "$ZSH_NOTES_DIR"/*.md
chmod 755 "$ZSH_NOTES_DIR"
if note 'should not append'; then return 1; fi
[[ $(command wc -l < "$ZSH_NOTES_DIR"/*.md) == 1 ]]
chmod 700 "$ZSH_NOTES_DIR"
if up -2 || killport 0 || serve 65536; then return 1; fi
# Inspect actual kernel socket table; this works in the offline test image.
local port=18347
serve $port > "$scratch/serve-output" 2>&1 & svc=$!
local found=0
for i in {1..30}; do
  if awk '$2=="0100007F:47AB" && $4=="0A" {ok=1} END{exit !ok}' /proc/net/tcp; then found=1; break; fi
  sleep .1
done
(( found )); kill "$svc"; wait "$svc" || true; svc=""
print -r -- 'regular data' > data; bak data; bak data
local -a backups; backups=(data.bak-*(/)); (( $#backups == 2 ))
tar -czf fixture.tar.gz data
local out=$(extract --safe fixture.tar.gz)
cmp "$out/data" data
ZSH_DANGER_PATTERNS+=('^fixture-tool reset@@fixture')
alias first-fixture='second-fixture' second-fixture='fixture-tool'
_guard_reason 'command first-fixture reset'
if _guard_reason 'print fixture-tool'; then return 1; fi
ZSH_OSC52=0 SSH_CONNECTION=fixture
if print -n test | _clip_write; then return 1; fi
(
  export HOME="$scratch/account" GIT_CONFIG_GLOBAL="$scratch/account/.gitconfig"
  export XDG_STATE_HOME="$HOME/state"
  command mkdir -p "$HOME/.ssh/parts"
  print -r -- 'Include parts/*.conf' > "$HOME/.ssh/config"
  print -r -- 'Host sample-fixture' > "$HOME/.ssh/parts/example.conf"
  print -r -- '[example.test]:2201 ssh-ed25519 fixture' > "$HOME/.ssh/known_hosts"
  _ssh_hosts | command grep -Fxq sample-fixture
  local -a reply; _ssh_target '[example.test]:2201'
  [[ "$reply[*]" == '-p 2201 -- example.test' ]]
  _ask() { return 0; }
  git config --file "$HOME/included" init.defaultBranch localChoice
  git config --global include.path "$HOME/included"
  devsetup git >/dev/null
  [[ $(git config --global --includes --get init.defaultBranch) == localChoice ]]
  git config --global fetch.prune false
  devsetup undo git
  [[ $(git config --global --get fetch.prune) == false ]]
  if git config --global --get alias.st; then exit 1; fi
  if (( $+commands[ssh] )); then
    devsetup ssh >/dev/null
    devsetup undo ssh
    [[ $(<"$HOME/.ssh/config") == 'Include parts/*.conf' ]]
    devsetup ssh >/dev/null
    _devsetup_state
    command rm -- "$(<"$REPLY/ssh-backup")"
    if devsetup undo ssh; then exit 1; fi
    [[ -s $HOME/.ssh/config && -s $REPLY/ssh-installed ]]
  fi
)
_hist_is_secret $'example --token\n"synthetic test"'
print 'PASS audit regressions'

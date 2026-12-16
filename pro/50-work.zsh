# ══════════════════════════════════════════════════════════════════
#  50-work.zsh — рабочие мелочи тимлида
#
#   gstandup [дней] [папка]  что я коммитил за период во ВСЕХ репозиториях папки (готовый стендап;
#                            по умолчанию вчера, в понедельник — с пятницы; ZSH_PROJECTS — папка по умолчанию)
#   gteam [период]           кто сколько коммитил и какие файлы «горячие» (текущий репозиторий)
#   gfix                     «поправить» старый коммит: выбираешь его в fzf → fixup + autosquash
#   note "текст" | notes     заметки с датой и папкой в ~/notes/ГГГГ-ММ.md;  notes слово — поиск
#   remind 10m "текст"       напоминание (уведомление дойдёт и по SSH)
#   долгие команды           дольше 30 с — уведомление по окончании (ZSH_NOTIFY_AFTER=секунды, 0 — выкл)
#   devsetup git | ssh       рекомендуемые настройки git / ssh (спрашивает, существующее не трогает)
# ══════════════════════════════════════════════════════════════════

# ── Стендап и статистика ─────────────────────────────────────────
gstandup() {
  local days="" base=${ZSH_PROJECTS:-$PWD} me since g repo out n=0
  local -a gits
  if [[ $1 == <-> ]]; then days=$1; [[ -n $2 ]] && base=$2
  elif [[ -n $1 ]]; then base=$1; fi
  [[ -d $base ]] || { print "нет папки: $base"; return 1; }
  if [[ -z $days ]]; then [[ $(date +%u) == 1 ]] && days=3 || days=1; fi
  me=$(git config user.email 2>/dev/null); [[ -n $me ]] || me=$(git config --global user.email 2>/dev/null)
  [[ -n $me ]] || { print "не задан git user.email (git config --global user.email ...)"; return 1; }
  since=$(date -d "-$days day" +%F 2>/dev/null || date -v-${days}d +%F)
  gits=( ${(f)"$(find "$base" -maxdepth 3 -name .git -prune 2>/dev/null | sort)"} )
  for g in $gits; do
    [[ -n $g ]] || continue
    repo=${g:h}
    out=$(git -C "$repo" log --all --no-merges --since="$since 00:00" --fixed-strings --author="<$me>" --color=never \
          --date=format:'%a %H:%M' --pretty=format:'%h %ad  %s' 2>/dev/null)
    [[ -n $out ]] || continue
    printf '%s  %s\n' "${${repo:t}//[[:cntrl:]]/}" "${repo//[[:cntrl:]]/}"
    print -r -- "$out" | sed 's/[[:cntrl:]]/ /g; s/^/  /'
    (( n++ ))
  done
  (( n )) || printf 'с %s коммитов от %s в %s не найдено\n' "$since" "${me//[[:cntrl:]]/}" "${base//[[:cntrl:]]/}"
  return 0
}

gteam() {
  local since=${1:-"1 week ago"}
  git rev-parse --git-dir >/dev/null 2>&1 || { print "не git-репозиторий"; return 1; }
  printf 'коммиты за «%s»\n' "${since//[[:cntrl:]]/}"
  git shortlog -sn --no-merges --since="$since" HEAD | head -15
  print -P "\n%B%F{cyan}самые часто меняемые файлы%f%b"
  git log --since="$since" --no-merges --name-only --pretty=format: | awk 'NF' | sort | uniq -c | sort -rn | head -10
}

gfix() {
  git rev-parse --git-dir >/dev/null 2>&1 || { print "не git-репозиторий"; return 1; }
  (( $+commands[fzf] )) || { print "нужен fzf"; return 1; }
  git diff --cached --quiet && { print "нет проиндексированных изменений (сначала git add …)"; return 1; }
  local sha marker
  for marker in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
    [[ -e $(git rev-parse --git-path "$marker") ]] && { print -u2 "Git: $marker"; return 1; }
  done
  sha=$(git log --oneline -40 --color=always | fzf --ansi --reverse --height=50% --border=rounded \
        --prompt='fixup к коммиту> ' --preview 'git show --stat --color=always {1}' | awk '{print $1}') || return 0
  [[ -n $sha ]] || return 0
  git commit --fixup="$sha" || return 1
  _ask "Сразу схлопнуть в тот коммит (rebase --autosquash)?" || return 0
  local base="${sha}~1" range published merges
  if git rev-parse -q --verify "$base" >/dev/null; then range="$base..HEAD"
  else base=--root; range=HEAD; fi
  published=$(git for-each-ref --contains="$sha" --format='%(refname)' refs/remotes) || return 1
  merges=$(git rev-list --max-count=1 --min-parents=2 "$range") || return 1
  if [[ -n $published || -n $merges ]]; then
    print -u2 'Fixup сохранён. Диапазон содержит merge или опубликованный коммит.'; return 1
  fi
  GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash --autostash $base
}

# ── Заметки и напоминания ────────────────────────────────────────
: ${ZSH_NOTES_DIR:=$HOME/notes}

note() {
  [[ ! -L $ZSH_NOTES_DIR ]] && (umask 077; mkdir -p -- "$ZSH_NOTES_DIR") || return 1
  local -A attrs
  zmodload -F zsh/stat b:zstat && zstat -H attrs -- "$ZSH_NOTES_DIR" || return 1
  (( attrs[uid] == EUID && (attrs[mode] & 8#022) == 0 )) || { print -u2 "Небезопасные права каталога заметок"; return 1; }
  local f now
  strftime -s f "%Y-%m.md" $EPOCHSECONDS || return 1
  f="$ZSH_NOTES_DIR/$f"
  [[ ! -L $f && ( ! -e $f || ( -f $f && -O $f ) ) ]] || return 1
  (umask 077; : >> "$f") || return 1
  if (( $# )); then
    strftime -s now '%Y-%m-%d %H:%M' $EPOCHSECONDS
    print -r -- "- $now · ${PWD/#$HOME/~} · $*" >> "$f" || return 1
    printf '✓ записано → %s\n' "${f//[[:cntrl:]]/}"
  else
    _zpro_edit "$f"
  fi
}

notes() {
  local -a files; files=( $ZSH_NOTES_DIR/*.md(N) )
  (( $#files )) || { print 'заметок пока нет (note "текст")'; return 0; }
  if (( $# )); then command cat $files | grep -Fi -- "$*" | tail -n 40 | LC_ALL=C tr -d '\000-\010\013-\037\177'
  else command cat $files | tail -n 25 | LC_ALL=C tr -d '\000-\010\013-\037\177'; fi
}

remind() {
  local t=${1:?"использование: remind 90s|10m|2h [текст]"} sec msg
  shift
  case $t in
    <->s|<->) sec=${t%s} ;;
    <->m)     sec=$(( ${t%m} * 60 )) ;;
    <->h)     sec=$(( ${t%h} * 3600 )) ;;
    *) print "формат времени: 90s | 10m | 2h"; return 1 ;;
  esac
  msg="${*:-время вышло}"
  ( sleep $sec; _notify "⏰ $msg" remind ) &>/dev/null &!
  printf '✓ напомню через %s: %s\n' "$t" "${msg//[[:cntrl:]]/}"
}

# ── Уведомление о завершении долгих команд ───────────────────────
: ${ZSH_NOTIFY_AFTER:=30}
typeset -g _NT_START="" _NT_CMD=""

_nt_preexec() { _NT_START=$EPOCHSECONDS; _NT_CMD=$1; }
_nt_precmd() {
  local rc=$?
  [[ -n $_NT_START ]] || return 0
  local el=$(( EPOCHSECONDS - _NT_START )) cmd=$_NT_CMD d first
  _NT_START=""
  (( ZSH_NOTIFY_AFTER > 0 && el >= ZSH_NOTIFY_AFTER )) || return 0
  first=${${cmd#sudo }%%[[:space:]]*}
  case $first in
    vim|nvim|vi|nano|less|man|htop|btop|top|ssh|mosh|tmux|screen|watch|tail|journalctl|fzf|bat|psql|mysql|redis-cli|mc|ranger|lazygit|k9s|claude) return 0 ;;
  esac
  if (( ! $+functions[_hist_is_secret] )) || _hist_is_secret "$cmd"; then cmd="(команда скрыта)"; fi
  cmd=${cmd//[[:cntrl:]]/ }
  if (( el >= 60 )); then d="$(( el/60 ))м $(( el%60 ))с"; else d="${el}с"; fi
  if (( rc == 0 )); then _notify "✅ ${cmd[1,60]} · $d" "zsh"
  else _notify "❌ ${cmd[1,60]} · код $rc · $d" "zsh"; fi
  return 0
}
add-zsh-hook preexec _nt_preexec
# наш precmd — первым, чтобы $? ещё был кодом команды
precmd_functions=(_nt_precmd ${precmd_functions:#_nt_precmd})

# ── devsetup: рекомендуемые настройки git и ssh ──────────────────
_ssh_block() {
  command cat <<'EOF'
# >>> zsh-pro defaults
Host *
    ServerAliveInterval 30
    ServerAliveCountMax 3
    ControlMaster auto
    ControlPath ~/.ssh/cm/%C
    ControlPersist 10m
    AddKeysToAgent yes
# <<< zsh-pro defaults
EOF
}

_devsetup_ssh() {
  local f=~/.ssh/config
  [[ ! -L $f ]] || { print -u2 "Ссылка ~/.ssh/config сохранена"; return 1; }
  if [[ -f $f ]] && grep -qE 'zsh-pro defaults|^[[:space:]]*ControlMaster' "$f"; then
    print "ControlMaster/zsh-pro уже есть в ~/.ssh/config — ничего не меняю"; return 0
  fi
  print -P "%F{cyan}Допишу в конец ~/.ssh/config (значения по умолчанию; конкретные Host выше имеют приоритет):%f"
  print; _ssh_block; print
  print "Что это даёт: повторные подключения к серверу — мгновенные (общее соединение 10 минут),"
  print "и соединение не «замерзает» при простое (keepalive каждые 30 с)."
  _ask "Дописать?" || return 1
  mkdir -p ~/.ssh/cm && chmod 700 ~/.ssh ~/.ssh/cm || return 1
  local tmp backup=''
  tmp=$(mktemp "$f.XXXXXXXX") || return 1
  {
    if [[ -f $f ]]; then
      command cp -p "$f" "$tmp" && command cp -p "$f" "$tmp.bak" || return 1
      backup="$tmp.bak"
    fi
    chmod 600 "$tmp" && { print; _ssh_block; } >> "$tmp" && command ssh -G -F "$tmp" localhost >/dev/null || return 1
    _devsetup_state || return 1
    command cp -- "$tmp" "$REPLY/ssh-installed" || return 1
    print -r -- "$backup" >| "$REPLY/ssh-backup" || return 1
    command mv -f "$tmp" "$f" || return 1
  } always { command rm -f -- "$tmp"; }
  print -P "%F{green}✓ готово%f (копия прежнего конфига: ~/.ssh/config.*.bak)"
}

_devsetup_git() {
  (( $+commands[git] )) || { print "git не найден"; return 1; }
  local -a gva want todo; gva=( $(git --version) ); local gv=${gva[3]} kv k v cur
  want=(
    "init.defaultBranch=main"
    "pull.rebase=true"
    "fetch.prune=true"
    "rebase.autoStash=true"
    "rebase.autoSquash=true"
    "rerere.enabled=true"
    "diff.algorithm=histogram"
    "diff.colorMoved=default"
    "commit.verbose=true"
    "branch.sort=-committerdate"
    "tag.sort=version:refname"
    "push.default=simple"
    "column.ui=auto"
    "alias.st=status -sb"
    "alias.br=branch -vv --sort=-committerdate"
    "alias.last=log -1 --stat"
    "alias.undo=reset --soft HEAD~1"
    "alias.wip=commit -m wip"
    "alias.lg=log --graph --date=short --pretty=format:'%C(yellow)%h%Creset %C(green)%ad%Creset %s %C(cyan)<%an>%Creset%C(auto)%d%Creset' -25"
  )
  is-at-least 2.35 $gv && want+=("merge.conflictstyle=zdiff3")
  is-at-least 2.37 $gv && want+=("push.autoSetupRemote=true")
  (( $+commands[delta] )) && want+=("core.pager=delta" "interactive.diffFilter=delta --color-only" "delta.navigate=true" "delta.line-numbers=true")
  for kv in $want; do
    k=${kv%%=*}; v=${kv#*=}
    if cur=$(git config --global --includes --get "$k" 2>/dev/null); then printf '  = %s уже задано: %s\n' "$k" "${${cur[1,50]}//[[:cntrl:]]/}"
    else printf '  + %s  %s\n' "$k" "$v"; todo+=("$kv"); fi
  done
  (( $#todo )) || { print "всё уже настроено"; return 0; }
  _ask "Записать ${#todo} настроек в ~/.gitconfig?" || return 1
  _devsetup_state || return 1
  local state_dir=$REPLY
  for kv in "$todo[@]"; do
    k=${kv%%=*}; v=${kv#*=}
    print -rn -- "$v" >| "$state_dir/git-$k" && git config --global "$k" "$v" || return 1
  done
  print -P "%F{green}✓ готово%f (откатить — devsetup undo git)"
}

_devsetup_state() {
  REPLY="${XDG_STATE_HOME:-$HOME/.local/state}/zsh-pro/devsetup"
  (umask 077; command mkdir -p -- "$REPLY")
}
_devsetup_undo() {
  _devsetup_state || return 1
  local dir=$REPLY f k v actual backup
  case $1 in
    git)
      for f in "$dir"/git-*(N.); do
        k=${f:t}; k=${k#git-}; v=$(<"$f")
        if actual=$(git config --global --no-includes --get-all "$k") && [[ $actual == "$v" ]]; then
          git config --global --fixed-value --unset-all "$k" "$v" || return 1
        fi
        command rm -- "$f" || return 1
      done ;;
    ssh)
      [[ -f $dir/ssh-installed ]] || return 0
      if [[ ! -L ~/.ssh/config ]] && cmp -s ~/.ssh/config "$dir/ssh-installed"; then
        [[ -f $dir/ssh-backup ]] || { print -u2 'Отсутствует запись о резервной копии SSH'; return 1; }
        backup=$(<"$dir/ssh-backup")
        if [[ -n $backup ]]; then
          [[ -f $backup ]] || { print -u2 "Резервная копия SSH отсутствует: $backup"; return 1; }
          command mv -- "$backup" ~/.ssh/config || return 1
        else command rm -- ~/.ssh/config || return 1; fi
      fi
      command rm -- "$dir/ssh-installed" "$dir/ssh-backup" ;;
    *) print -u2 'devsetup undo git|ssh'; return 2 ;;
  esac
}
devsetup() {
  case $1 in
    undo) _devsetup_undo "$2" ;;
    git) _devsetup_git ;;
    ssh) _devsetup_ssh ;;
    *)   print "devsetup git   — рекомендуемые настройки git (существующие не трогает)"
         print "devsetup ssh   — keepalive и общие соединения: ssh быстрее и не обрывается" ;;
  esac
}

zdoc gstandup "что я коммитил за вчера (пн — с пятницы) во всех репо папки: gstandup [дней] [папка]"
zdoc gteam    "кто сколько коммитил и горячие файлы: gteam [\"2 weeks ago\"]"
zdoc gfix     "поправить старый коммит: fzf → fixup → autosquash"
zdoc note     "заметка с датой и папкой: note \"текст\"  (без аргументов — открыть файл месяца)"
zdoc notes    "показать/найти заметки: notes [слово]"
zdoc remind   "напоминание: remind 10m \"позвонить\" (придёт и по SSH)"
zdoc devsetup "рекомендуемые настройки: devsetup git | ssh"

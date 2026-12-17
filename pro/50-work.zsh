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
  [[ -d $base ]] || { _zpro_print "нет папки: $base" "directory not found: $base"; return 1; }
  if [[ -z $days ]]; then [[ $(date +%u) == 1 ]] && days=3 || days=1; fi
  me=$(git config user.email 2>/dev/null); [[ -n $me ]] || me=$(git config --global user.email 2>/dev/null)
  [[ -n $me ]] || { _zpro_print "не задан git user.email (git config --global user.email ...)" "set your email with git config --global user.email ..."; return 1; }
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
  (( n )) || _zpro_printf 'с %s коммитов от %s в %s не найдено\n' 'since %s, no commits by %s in %s\n' "$since" "${me//[[:cntrl:]]/}" "${base//[[:cntrl:]]/}"
  return 0
}

gteam() {
  local since=${1:-"1 week ago"}
  git rev-parse --git-dir >/dev/null 2>&1 || { _zpro_print "не git-репозиторий" "not a Git repository"; return 1; }
  _zpro_printf 'коммиты за «%s»\n' 'commits since %s\n' "${since//[[:cntrl:]]/}"
  git shortlog -sn --no-merges --since="$since" HEAD | head -15
  _zpro_print -P "\n%B%F{cyan}самые часто меняемые файлы%f%b" "\n%B%F{cyan}most frequently changed files%f%b"
  git log --since="$since" --no-merges --name-only --pretty=format: | awk 'NF' | sort | uniq -c | sort -rn | head -10
}

gfix() {
  git rev-parse --git-dir >/dev/null 2>&1 || { _zpro_print "не git-репозиторий" "not a Git repository"; return 1; }
  (( $+commands[fzf] )) || { _zpro_print "нужен fzf" "fzf is required"; return 1; }
  git diff --cached --quiet && { _zpro_print "нет проиндексированных изменений (сначала git add …)" "no staged changes (run git add first)"; return 1; }
  local sha marker
  for marker in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
    [[ -e $(git rev-parse --git-path "$marker") ]] && { print -u2 "Git: $marker"; return 1; }
  done
  sha=$(git log --oneline -40 --color=always | fzf --ansi --reverse --height=50% --border=rounded \
        --prompt='fixup> ' --preview 'git show --stat --color=always {1}' | awk '{print $1}') || return 0
  [[ -n $sha ]] || return 0
  git commit --fixup="$sha" || return 1
  _ask "Сразу схлопнуть в тот коммит (rebase --autosquash)?" "Fold into that commit now (rebase --autosquash)?" || return 0
  local base="${sha}~1" range published merges
  if git rev-parse -q --verify "$base" >/dev/null; then range="$base..HEAD"
  else base=--root; range=HEAD; fi
  published=$(git for-each-ref --contains="$sha" --format='%(refname)' refs/remotes) || return 1
  merges=$(git rev-list --max-count=1 --min-parents=2 "$range") || return 1
  if [[ -n $published || -n $merges ]]; then
    _zpro_print -u2 'Fixup сохранён. Диапазон содержит merge или опубликованный коммит.' 'Fixup saved. The range includes a merge or a published commit.'; return 1
  fi
  GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash --autostash $base
}

# ── Заметки и напоминания ────────────────────────────────────────
: ${ZSH_NOTES_DIR:=$HOME/notes}

note() {
  [[ ! -L $ZSH_NOTES_DIR ]] && (umask 077; mkdir -p -- "$ZSH_NOTES_DIR") || return 1
  local -A attrs
  zmodload -F zsh/stat b:zstat && zstat -H attrs -- "$ZSH_NOTES_DIR" || return 1
  (( attrs[uid] == EUID && (attrs[mode] & 8#077) == 0 )) || { _zpro_print -u2 "Закройте доступ других пользователей к каталогу заметок (chmod 700)" "Make the notes directory private (chmod 700)"; return 1; }
  local f now
  strftime -s f "%Y-%m.md" $EPOCHSECONDS || return 1
  f="$ZSH_NOTES_DIR/$f"
  [[ ! -L $f && ( ! -e $f || ( -f $f && -O $f ) ) ]] || return 1
  (umask 077; : >> "$f") || return 1
  zstat -H attrs -- "$f" || return 1
  (( attrs[uid] == EUID && (attrs[mode] & 8#077) == 0 )) || { _zpro_print -u2 "Закройте доступ других пользователей к файлу заметок (chmod 600)" "Make the notes file private (chmod 600)"; return 1; }
  if (( $# )); then
    strftime -s now '%Y-%m-%d %H:%M' $EPOCHSECONDS
    print -r -- "- $now · ${PWD/#$HOME/~} · $*" >> "$f" || return 1
    _zpro_printf '✓ записано → %s\n' '✓ saved → %s\n' "${f//[[:cntrl:]]/}"
  else
    _zpro_edit "$f"
  fi
}

notes() {
  local -a files; files=( $ZSH_NOTES_DIR/*.md(N) )
  (( $#files )) || { _zpro_print 'заметок пока нет (note "текст")' 'no notes yet (note "text")'; return 0; }
  if (( $# )); then command cat $files | grep -Fi -- "$*" | tail -n 40 | LC_ALL=C tr -d '\000-\010\013-\037\177'
  else command cat $files | tail -n 25 | LC_ALL=C tr -d '\000-\010\013-\037\177'; fi
}

remind() {
  local usage="использование: remind 90s|10m|2h [текст]" fallback="время вышло"
  if [[ $_zpro_lang == en ]]; then usage="usage: remind 90s|10m|2h [text]" fallback="time is up"; fi
  local t=${1:?"$usage"} sec msg
  shift
  case $t in
    <->s|<->) sec=${t%s} ;;
    <->m)     sec=$(( ${t%m} * 60 )) ;;
    <->h)     sec=$(( ${t%h} * 3600 )) ;;
    *) _zpro_print "формат времени: 90s | 10m | 2h" "time format: 90s | 10m | 2h"; return 1 ;;
  esac
  msg="${*:-$fallback}"
  ( sleep $sec; _notify "⏰ $msg" remind ) &>/dev/null &!
  _zpro_printf '✓ напомню через %s: %s\n' '✓ reminder in %s: %s\n' "$t" "${msg//[[:cntrl:]]/}"
}

# ── Уведомление о завершении долгих команд ───────────────────────
: ${ZSH_NOTIFY_AFTER:=30}
typeset -g _NT_START="" _NT_CMD=""

_nt_preexec() {
  if [[ ${_zpro_private:-0} == 1 ]]; then _NT_START='' _NT_CMD=''; return 0; fi
  _NT_START=$EPOCHSECONDS; _NT_CMD=$1
}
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
  local hidden="(команда скрыта)" minutes=м seconds=с code=код
  if [[ $_zpro_lang == en ]]; then hidden="(command hidden)" minutes=m seconds=s code=exit; fi
  if (( ! $+functions[_hist_is_secret] )) || _hist_is_secret "$cmd"; then cmd=$hidden; fi
  cmd=${cmd//[[:cntrl:]]/ }
  if (( el >= 60 )); then d="$(( el/60 ))$minutes $(( el%60 ))$seconds"; else d="${el}$seconds"; fi
  if (( rc == 0 )); then _notify "✅ ${cmd[1,60]} · $d" "zsh"
  else _notify "❌ ${cmd[1,60]} · $code $rc · $d" "zsh"; fi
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
  [[ ! -L $f ]] || { _zpro_print -u2 "Ссылка ~/.ssh/config сохранена" "Left the ~/.ssh/config symlink unchanged"; return 1; }
  if [[ -f $f ]] && grep -qE 'zsh-pro defaults|^[[:space:]]*ControlMaster' "$f"; then
    _zpro_print "ControlMaster/zsh-pro уже есть в ~/.ssh/config — ничего не меняю" "ControlMaster/zsh-pro is already in ~/.ssh/config. Nothing changed."; return 0
  fi
  _zpro_print -P "%F{cyan}Допишу в конец ~/.ssh/config (значения по умолчанию; конкретные Host выше имеют приоритет):%f" "%F{cyan}Append these defaults to ~/.ssh/config (earlier Host entries take precedence):%f"
  print; _ssh_block; print
  _zpro_print "Что это даёт: повторные подключения к серверу — мгновенные (общее соединение 10 минут)," "Reuse the connection for 10 minutes to reconnect instantly."
  _zpro_print "и соединение не «замерзает» при простое (keepalive каждые 30 с)." "Keepalive packets every 30 seconds help prevent idle disconnects."
  _ask "Дописать?" "Append settings?" || return 1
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
  _zpro_print -P "%F{green}✓ готово%f (копия прежнего конфига: ~/.ssh/config.*.bak)" "%F{green}✓ done%f (old configuration saved in ~/.ssh/config.*.bak)"
}

_devsetup_git() {
  (( $+commands[git] )) || { _zpro_print "git не найден" "git not found"; return 1; }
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
    if cur=$(git config --global --includes --get "$k" 2>/dev/null); then _zpro_printf '  = %s уже задано: %s\n' '  = %s already set: %s\n' "$k" "${${cur[1,50]}//[[:cntrl:]]/}"
    else printf '  + %s  %s\n' "$k" "$v"; todo+=("$kv"); fi
  done
  (( $#todo )) || { _zpro_print "всё уже настроено" "everything is already configured"; return 0; }
  _ask "Записать ${#todo} настроек в ~/.gitconfig?" "Write ${#todo} settings to ~/.gitconfig?" || return 1
  _devsetup_state || return 1
  local state_dir=$REPLY
  for kv in "$todo[@]"; do
    k=${kv%%=*}; v=${kv#*=}
    print -rn -- "$v" >| "$state_dir/git-$k" && git config --global "$k" "$v" || return 1
  done
  _zpro_print -P "%F{green}✓ готово%f (откатить — devsetup undo git)" "%F{green}✓ done%f (undo with devsetup undo git)"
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
        [[ -f $dir/ssh-backup ]] || { _zpro_print -u2 'Отсутствует запись о резервной копии SSH' 'Missing SSH backup record'; return 1; }
        backup=$(<"$dir/ssh-backup")
        if [[ -n $backup ]]; then
          [[ -f $backup ]] || { _zpro_print -u2 "Резервная копия SSH отсутствует: $backup" "Missing SSH backup: $backup"; return 1; }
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
    *)   _zpro_print "devsetup git   — рекомендуемые настройки git (существующие не трогает)" "devsetup git   — apply recommended Git settings and keep existing values"
         _zpro_print "devsetup ssh   — keepalive и общие соединения: ssh быстрее и не обрывается" "devsetup ssh   — enable keepalives and connection sharing for SSH" ;;
  esac
}

zdoc gstandup "что я коммитил за вчера (пн — с пятницы) во всех репо папки: gstandup [дней] [папка]" "recent commits across repositories (since Friday on Mondays): gstandup [days] [directory]"
zdoc gteam    "кто сколько коммитил и горячие файлы: gteam [\"2 weeks ago\"]" "commit counts and frequently changed files: gteam [\"2 weeks ago\"]"
zdoc gfix     "поправить старый коммит: fzf → fixup → autosquash" "amend a past commit with fzf, fixup and autosquash"
zdoc note     "заметка с датой и папкой: note \"текст\"  (без аргументов — открыть файл месяца)" "add a dated note with the current path: note \"text\" (no arguments opens this month’s file)"
zdoc notes    "показать/найти заметки: notes [слово]" "list or search notes: notes [word]"
zdoc remind   "напоминание: remind 10m \"позвонить\" (придёт и по SSH)" "set a reminder, even over SSH: remind 10m \"call\""
zdoc devsetup "рекомендуемые настройки: devsetup git | ssh" "recommended settings: devsetup git | ssh"

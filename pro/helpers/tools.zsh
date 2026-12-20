# Run in the calling shell so a project change survives the menu.
_zpro_run_tools() {
  emulate -L zsh
  setopt noaliases
  local tool=$1 REPLY usage
  shift
  case $tool in
    zproject) usage='zproject [directory]' ;;
    zlogs) usage='zlogs [file]' ;;
    zbackup) usage='zbackup [new-file]' ;;
    ztheme) usage='ztheme [nord|amber|--show]' ;;
    *) usage=$tool ;;
  esac
  if [[ $# == 1 && $1 == (-h|--help) ]]; then
    print -r -- "$usage  ·  $ZDOC[$tool]"
    return 0
  fi
  if (( $# > 1 )) || [[ $# == 1 && $usage == "$tool" ]]; then
    print -ru2 -- "$usage"
    return 2
  fi
  "_zpro_tool_$tool" "$@"
}

_zpro_need() {
  local bin
  for bin in "$@"; do
    (( $+commands[$bin] )) || {
      _zpro_print -u2 -r -- "$tool — нужна команда $bin" "$tool requires $bin"
      return 127
    }
  done
}

# Use an index rather than parsing a label as a path or a command. Keep
# control characters out of the terminal and retain the original value.
_zpro_pick() {
  local title=$1 item selected rc
  [[ $_zpro_lang == en ]] && title=$2
  shift 2
  REPLY=''
  if (( ! $# )); then
    _zpro_print -u2 -r -- "$title — список пуст" "$title — no entries"
    return 0
  fi
  _zpro_need fzf || return $?
  local -a rows
  local -i n=0
  for item in "$@"; do
    rows+=("$((++n))"$'\t'"${item//[[:cntrl:]]/ }")
  done
  selected=$(print -rl -- "$rows[@]" | FZF_DEFAULT_OPTS_FILE='' command fzf \
    --no-multi --no-sort --layout=reverse --height=60% --border=rounded \
    --delimiter=$'\t' --with-nth=2.. --prompt="$title > ") || {
      rc=$?
      [[ $rc == 1 || $rc == 130 ]] && return 0
      return $rc
    }
  local index=${selected%%$'\t'*}
  [[ $index == <1-> && $selected == "$rows[index]" ]] || return 1
  REPLY=$index
}

_zpro_tool_zproject() {
  local root
  local -a roots
  local -aU dirs
  if (( $# )); then
    [[ -d $1 ]] || { _zpro_print -u2 'Укажите каталог проектов' 'Specify a project directory'; return 2; }
    roots=("$1")
  elif (( $#ZSH_PROJECT_DIRS )); then
    roots=("${ZSH_PROJECT_DIRS[@]}")
  else
    roots=("$HOME/src" "$HOME/projects" "$HOME/work")
    [[ -d $roots[1] || -d $roots[2] || -d $roots[3] ]] || roots=("$PWD")
  fi
  for root in "$roots[@]"; do
    [[ -n $root && -d $root ]] && dirs+=("${root:a}"/*(N-/))
  done
  _zpro_pick Проект Project "$dirs[@]" || return $?
  [[ -n $REPLY ]] || return 0
  builtin cd -- "$dirs[REPLY]"
}

_zpro_tool_zgit() {
  _zpro_need git || return $?
  [[ $(command git rev-parse --is-inside-work-tree 2>/dev/null) == true ]] || {
    _zpro_print -u2 'Откройте рабочий каталог Git' 'Open a Git working tree'
    return 1
  }
  local -a actions branches
  local refs branch
  actions=('Статус' 'Изменения' 'В индексе' 'Последние 20 коммитов' 'Переключить ветку')
  [[ $_zpro_lang == en ]] && actions=(Status 'Unstaged changes' 'Staged changes' 'Last 20 commits' 'Switch branch')
  _zpro_pick Git Git "$actions[@]" || return $?
  case $REPLY in
    1) command git status --short --branch ;;
    2) command git diff -- ;;
    3) command git diff --cached -- ;;
    4) command git log -20 --oneline --decorate ;;
    5)
      refs=$(command git for-each-ref --format='%(refname:strip=2)' refs/heads/) || return 1
      branches=(${(f)refs})
      _zpro_pick 'Локальная ветка' 'Local branch' "$branches[@]" || return $?
      [[ -n $REPLY ]] || return 0
      branch=$branches[REPLY]
      _ask "Переключиться на $branch?" "Switch to $branch?" || return 0
      command git switch -- "$branch" ;;
    '') return 0 ;;
  esac
}

_zpro_tool_zports() {
  _zpro_need ss || return $?
  local output
  local -a listeners
  output=$(command ss -H -lntup) || return 1
  listeners=(${(f)output})
  _zpro_pick 'Локальные порты' 'Local listeners' "$listeners[@]" || return $?
  [[ -n $REPLY ]] || return 0
  print -r -- "${listeners[REPLY]//[[:cntrl:]]/ }"
}

_zpro_tool_zdocker() {
  _zpro_need docker || return $?
  local output line id name verb
  local -a containers actions
  output=$(command docker ps -a --no-trunc --format '{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}') || return 1
  containers=(${(f)output})
  _zpro_pick Docker Docker "${(@)containers#*$'\t'}" || return $?
  [[ -n $REPLY ]] || return 0
  line=$containers[REPLY]
  id=${line%%$'\t'*}
  name=${line#*$'\t'}
  name=${name%%$'\t'*}
  [[ $id =~ '^[0-9a-f]{12,64}$' && $name =~ '^[[:alnum:]][[:alnum:]_.-]*$' ]] || return 1
  actions=('Журнал · 100 строк' 'Порты' 'Ресурсы' 'Запустить' 'Остановить' 'Перезапустить')
  [[ $_zpro_lang == en ]] && actions=('Logs · 100 lines' Ports Resources Start Stop Restart)
  _zpro_pick "$name" "$name" "$actions[@]" || return $?
  case $REPLY in
    1) command docker logs --tail 100 "$id" ;;
    2) command docker port "$id" ;;
    3) command docker stats --no-stream "$id" ;;
    4|5|6)
      local -a verbs=(start stop restart)
      verb=$verbs[REPLY-3]
      _ask "$actions[REPLY] $name?" "$actions[REPLY] $name?" || return 0
      command docker "$verb" "$id" ;;
    '') return 0 ;;
  esac
}

_zpro_tool_zlogs() {
  local data line unit
  local -a units actions args
  if (( $# )); then
    _zpro_need tail || return $?
    [[ -f $1 && -r $1 ]] || { _zpro_print -u2 'Файл недоступен' 'Cannot read this file'; return 1; }
  else
    _zpro_need systemctl journalctl || return $?
    data=$(command systemctl list-units --all --type=service --plain --no-legend --no-pager --full) || return 1
    for line in "${(@f)data}"; do
      unit=${line%%[[:space:]]*}
      [[ $unit == *.service ]] && units+=("$unit")
    done
    _zpro_pick Служба Service "$units[@]" || return $?
    [[ -n $REPLY ]] || return 0
    unit=$units[REPLY]
  fi
  actions=('Последние 100 строк' 'Следить за журналом · Ctrl+C')
  [[ $_zpro_lang == en ]] && actions=('Last 100 lines' 'Follow · Ctrl+C')
  _zpro_pick Журнал Logs "$actions[@]" || return $?
  [[ -n $REPLY ]] || return 0
  args=(-n 100)
  [[ $REPLY == 2 ]] && args+=(-f)
  if (( $# )); then command tail "$args[@]" -- "${1:a}"
  else command journalctl --no-pager -u "$unit" "$args[@]"; fi
}

_zpro_tool_zssh() {
  (( $+functions[_ssh_hosts] && $+functions[_ssh_target] && $+functions[sshm] )) || {
    _zpro_print -u2 'Включите модуль 40-sys' 'Enable the 40-sys module'
    return 1
  }
  local data host
  local -a hosts actions reply
  data=$(_ssh_hosts) || return 1
  hosts=(${(f)data})
  _zpro_pick SSH SSH "$hosts[@]" || return $?
  [[ -n $REPLY ]] || return 0
  host=$hosts[REPLY]
  actions=('Показать команду' 'Подключиться' 'Подключиться с tmux')
  [[ $_zpro_lang == en ]] && actions=('Print command' Connect 'Connect with tmux')
  _zpro_pick "$host" "$host" "$actions[@]" || return $?
  case $REPLY in
    1) _ssh_target "$host"; print -r -- ssh "${(@q)reply}" ;;
    2) _zpro_need ssh || return $?; _ssh_target "$host"; command ssh "$reply[@]" ;;
    3) _zpro_need ssh || return $?; sshm "$host" ;;
    '') return 0 ;;
  esac
}

# Serialize only values accepted by the profile reader. Do not copy arbitrary
# lines from the preferences file, shell overrides, environment or history.
_zpro_tool_zbackup() (
  umask 077
  _zpro_read_prefs
  local preset=full file=$ZSH_PLUGINS/.preset key dest fd
  if [[ -f $file && -O $file && ! -L $file ]]; then
    IFS= read -r preset < "$file" || return 1
  fi
  case $preset in minimal|developer|devops|server|full) ;; *) return 1 ;; esac
  zmodload zsh/system || return 1
  if (( $# )); then
    dest=${1:a}
  else
    strftime -s dest 'zsh-pro-settings-%Y%m%d-%H%M%S' "$EPOCHSECONDS" || return 1
    dest="$PWD/$dest-$RANDOM.conf"
  fi
  sysopen -w -o creat,excl -m 600 -u fd -- "$dest" || return 1
  {
    {
      print -r -- 'format=1' || return 1
      print -r -- "preset=$preset" || return 1
      for key in language theme welcome suggestions guard history margin; do
        print -r -- "$key=$_zpro_prefs[$key]" || return 1
      done
    } >&$fd
  } always {
    exec {fd}>&-
  }
  print -r -- "$dest"
)

_zpro_tool_ztheme() (
  _zpro_read_prefs
  local theme=$1
  case $theme in
    --show) print -r -- "$_zpro_prefs[theme]"; return ;;
    '')
      _zpro_pick 'Цветовая тема' 'Color theme' Nord Amber || return $?
      case $REPLY in 1) theme=nord ;; 2) theme=amber ;; *) return 0 ;; esac ;;
    nord|amber) ;;
    *) print -ru2 -- "$usage"; return 2 ;;
  esac
  _zpro_prefs[theme]=$theme
  _zpro_save_prefs || { _zpro_print -u2 'Не удалось сохранить тему' 'Could not save theme'; return 1; }
  _zpro_print -r -- "Тема $theme сохранена. Выполните exec zsh." "Saved $theme. Run exec zsh."
)

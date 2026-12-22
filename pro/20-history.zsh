# ══════════════════════════════════════════════════════════════════
#  20-history.zsh — чистая и полезная история
#
#   1. Команды с токенами/паролями НЕ пишутся в файл истории и в историю проекта
#      (в текущей сессии стрелкой ↑ они остаются доступны — можно поправить и повторить).
#   2. Мусор (ls, cd, clear, exit…) не засоряет историю.
#   3. Alt+R — поиск по командам, выполненным именно В ЭТОМ ПРОЕКТЕ (git-репозиторий или папка).
#      hist [-a] [текст] — то же из командной строки (-a — по всем проектам).
#
#  Свои секреты — в ~/.zshrc.local:
#    ZSH_SECRET_PATTERNS+=('регулярка')        # ERE, регистр важен
#    ZSH_SECRET_PATTERNS_CI+=('регулярка')     # без учёта регистра
# ══════════════════════════════════════════════════════════════════

typeset -g ZSH_DIRHIST="${ZSH_CACHE:-$HOME/.cache/zsh}/dirhist.tsv"   # время<TAB>корень проекта<TAB>команда
zmodload zsh/system

# Give this shell a separate, fileless history context. fc -P restores the
# original HISTFILE, HISTSIZE and SAVEHIST, including a previously unset file.
zprivate() {
  (( $# <= 1 )) || return 2
  case ${1:-status} in
    on)
      if [[ ${_zpro_private:-0} != 1 ]]; then
        builtin fc -p || return 1
        SAVEHIST=0
        typeset -g _zpro_private=1
        _PREV_CMD='' _NT_CMD='' _NT_START=''
      fi ;;
    off)
      if [[ ${_zpro_private:-0} == 1 ]]; then
        builtin fc -P || return 1
        unset _zpro_private
      fi ;;
    status) ;;
    *) _zpro_print -u2 'Использование: zprivate on|off|status' 'Usage: zprivate on|off|status'; return 2 ;;
  esac
  if [[ ${_zpro_private:-0} == 1 ]]; then
    _zpro_print 'zprivate ON — история этой оболочки отключена. Выход: zprivate off' 'zprivate ON — history disabled in this shell. Resume with zprivate off'
  else
    _zpro_print 'zprivate OFF — обычный режим истории' 'zprivate OFF — normal history settings'
  fi
}
zdoc zprivate "приватный режим истории: zprivate on|off|status" "pause history in this shell: zprivate on|off|status"

_hist_store() (
  [[ ${_zpro_private:-0} != 1 ]] || return 0
  [[ ${ZSH_PROJECT_HISTORY:-1} == 1 ]] || return 0
  [[ ! -L $ZSH_DIRHIST && ! -L $ZSH_DIRHIST.lock ]] || return 1
  umask 077
  local fd tmp
  : >> "$ZSH_DIRHIST.lock" || return 1
  zsystem flock -t 3 -i 0.02 -f fd "$ZSH_DIRHIST.lock" || return 1
  : >> "$ZSH_DIRHIST" && chmod 600 "$ZSH_DIRHIST" || return 1
  if (( $# )); then print -r -- "$1" >> "$ZSH_DIRHIST"
  elif [[ -n $ZSH_DIRHIST(#qN.Lm+3) ]]; then
    tmp=$(mktemp "$ZSH_DIRHIST.XXXXXXXX") || return 1
    command tail -n 15000 "$ZSH_DIRHIST" >| "$tmp" && command mv -f "$tmp" "$ZSH_DIRHIST"
    local rc=$?
    command rm -f -- "$tmp"
    return $rc
  fi
)

typeset -ga ZSH_SECRET_PATTERNS ZSH_SECRET_PATTERNS_CI ZSH_HIST_IGNORE
ZSH_SECRET_PATTERNS=(
  '(AKIA|ASIA)[0-9A-Z]{16}'                              # ключ AWS
  'gh[pousr]_[A-Za-z0-9]{30,}'                    # токен GitHub
  'github_pat_[A-Za-z0-9_]{30,}'
  '(glpat-|npm_|pypi-)[A-Za-z0-9_-]{15,}'                      # токен GitLab
  'xox[abprs]-[A-Za-z0-9-]{10,}'                  # токен Slack
  'sk-[A-Za-z0-9_-]{20,}'                         # ключи в стиле OpenAI / Anthropic
  'AIza[0-9A-Za-z_-]{30,}'                        # ключ Google API
  'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.'   # JWT
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'            # приватный ключ
)
ZSH_SECRET_PATTERNS_CI=(
  '(password|passwd|passphrase|secret|token|api[_-]?key|apikey|credential)[a-z0-9_]*[[:space:]]*[=:][[:space:]]*[^[:space:]]{4,}'
  '--(password|passwd|pass|token|secret|api-key|apikey)[= ][^[:space:]]{3,}'
  '(authorization|bearer)[: ]+[a-z0-9._~+/=-]{15,}'
  'authorization["'\'']?[[:space:]]*[:=][[:space:]]*["'\'']?(basic|bearer|token|digest|negotiate|apikey)[[:space:]]+[a-z0-9._~+/=-]{8,}'
  '[a-z][a-z0-9+.-]*://[^/[:space:]:@]+:[^/[:space:]@]+@'                    # user:pass@host
  '(mysql|mysqldump|mariadb|mysqladmin)[[:space:]]+([^;&|]*[[:space:]])?-p[^[:space:]]+'
  '(curl|wget)[[:space:]]+[^;&|]*(-u|--user)[[:space:]]+[^[:space:]]+:[^[:space:]]+'
  'sshpass[[:space:]]+-p'
  'export[[:space:]]+[a-z_]*(key|token|secret|password|passwd|pass)[a-z_]*='
  '_(pwd|pass)=["'\'']?[^[:space:]"'\''$][^[:space:]]{2,}'                     # MYSQL_PWD=…, DB_PASS=…
)
ZSH_HIST_IGNORE=(ls ll la l lt cd pwd clear c exit q reload zhelp history h fg bg jobs d .. ... -)

# Passwords given as arguments. Shell words keep a quoted & or ; inside its
# argument, and curl accepts joined short options such as -su user:password.
_hist_secret_args() {
  emulate -L zsh
  setopt extendedglob
  local w raw line nested cmd="" take=""
  local -a words; words=( ${(z)1} )
  for w in "$words[@]"; do
    case $w in '|'|'||'|'&&'|'&'|';'|'|&') cmd="" take=""; continue ;; esac
    raw=${(Q)w}
    case $take in
      pair)  [[ $raw == *:?* ]] && return 0; take=""; continue ;;
      value) [[ -n $raw ]] && return 0; take=""; continue ;;
    esac
    if [[ $cmd != login && $raw == (|*/)(curl|docker|podman|nerdctl|redis-cli|mysql|mysqldump|mariadb|mysqladmin) && $raw != *:* ]]; then
      cmd=${raw:t}; continue
    fi
    case $cmd in
      curl)
        case $raw in
          --user|--proxy-user) take=pair ;;
          -[\#:0-46aBfgGiIjJklLMnNOpqRsSvVZ]#[uU]*)     # только короткие ключи curl без значения
            raw=${raw##-[\#:0-46aBfgGiIjJklLMnNOpqRsSvVZ]#[uU]}
            if [[ -z $raw ]]; then take=pair
            elif [[ $raw == *:?* ]]; then return 0; fi ;;
        esac ;;
      docker|podman|nerdctl) [[ $raw == login ]] && cmd=login ;;
      login) case $raw in -p) take=value ;; -p?*) return 0 ;; esac ;;
      redis-cli) [[ $raw == -a ]] && take=value ;;
      mysql*|mariadb) [[ $raw == -p?* ]] && return 0 ;;
    esac
    # An apostrophe in a comment (# don't) glues the following lines into one word.
    if [[ $raw == *$'\n'* ]]; then
      for line in ${(f)raw}; do _hist_secret_args "$line" && return 0; done
    fi
    # sh -c '…', "$(…)" and `…` carry a command line of their own.
    if [[ $raw == *[[:space:]]* ]]; then
      nested=${${raw#*[\$\<\>=]\(}#\`}
      (( ${#nested} < ${#1} )) && _hist_secret_args "$nested" && return 0
    fi
  done
  return 1
}

_hist_is_secret() {
  local line=$1 lc=${(L)1} re
  local -a words; local w last=""
  words=( ${(z)line} )
  for w in "$words[@]"; do
    w=${(Q)w}
    w=${(L)w}
    if [[ $last == (--password|--passwd|--pass|--token|--api-key|--apikey|--secret) && -n $w ]]; then return 0; fi
    [[ $w == (--password|--passwd|--pass|--token|--api-key|--apikey|--secret)=?* ]] && return 0
    last=$w
  done
  for re in "${ZSH_SECRET_PATTERNS[@]}";    do [[ $line =~ $re ]] && return 0; done
  for re in "${ZSH_SECRET_PATTERNS_CI[@]}"; do [[ $lc   =~ $re ]] && return 0; done
  _hist_secret_args "$line"
}

# Хук zshaddhistory: 1 — не сохранять совсем, 2 — только в память сессии (не в файл).
_hist_hook() {
  [[ ${_zpro_private:-0} != 1 ]] || return 1
  local line=${1%$'\n'}
  [[ -n ${line//[[:space:]]/} ]] || return 1
  if _hist_is_secret "$line"; then
    _zpro_print -P "%F{244}🔒 похоже на секрет — в историю не записано%f" "%F{244}🔒 possible secret — excluded from history%f"
    [[ ${ZSH_HISTORY_STRICT:-0} == 1 ]] && return 1
    return 2
  fi
  # мусор — только в память сессии: стрелка ↑ его находит, а в файл истории он не попадает
  [[ $line == cd || $line == cd\ * || ${ZSH_HIST_IGNORE[(Ie)$line]} -gt 0 ]] && return 2
  if [[ ${ZSH_PROJECT_HISTORY:-1} == 1 && $line != *$'\n'* && $line != ' '* ]]; then       # история проекта: однострочные, без «пробельных»
    _proj_root || :
    local private
    for private in "${ZSH_HISTORY_PRIVATE_DIRS[@]}"; do
      [[ -n $private ]] || continue
      private=${private:A}
      [[ ${PWD:A} == "$private" || ${PWD:A} == "${private%/}/"* ]] && return 0
    done
    _hist_path_key "$REPLY"
    _hist_store "${EPOCHSECONDS}"$'\t'"${REPLY}"$'\t'"${line//$'\t'/ }"
  fi
  return 0
}
add-zsh-hook zshaddhistory _hist_hook

# История проекта не растёт бесконечно: больше ~3 МБ — оставляем последние 15 000 строк.
[[ -f $ZSH_DIRHIST && -n $ZSH_DIRHIST(#qN.Lm+3) ]] && _hist_store

# Список команд проекта: новые сверху, без повторов. $1 = корень (пусто — все проекты).
_hist_path_key() {
  REPLY=$1
  if [[ $1 == *$'\t'* || $1 == *$'\n'* ]]; then
    REPLY=${1//\%/%25}; REPLY=${REPLY//$'\t'/%09}; REPLY="encoded:${REPLY//$'\n'/%0A}"
  fi
}
_hist_list() {
  _hist_path_key "$1"
  R="$REPLY" awk -F'\t' '
    ENVIRON["R"]=="" || $2==ENVIRON["R"] { a[++n]=$3 }
    END { for (i=n; i>=1; i--) if (!seen[a[i]]++) print a[i] }' "$ZSH_DIRHIST" 2>/dev/null
}

# Alt+R — выбрать команду из истории проекта (то, что уже набрано, станет фильтром)
proj-history() {
  (( $+commands[fzf] )) || { _zpro_hint "нужен fzf (install.sh его ставит)" "fzf is required (installed by install.sh)"; return 0; }
  [[ -s $ZSH_DIRHIST ]] || { _zpro_hint "история проекта пока пуста" "project history is empty"; return 0; }
  local heading="команды, выполненные в"
  [[ $_zpro_lang == en ]] && heading="commands run in"
  _proj_root; local root=$REPLY sel
  sel=$(_hist_list "$root" | fzf --no-sort --reverse --height=50% --border=rounded \
        --prompt="${root:t}> " --header="$heading ${root/#$HOME/~}" --query="$LBUFFER") \
    || { zle reset-prompt; return 0; }
  [[ -n $sel ]] && { BUFFER=$sel; CURSOR=${#BUFFER}; }
  zle reset-prompt
}
zle -N proj-history
bindkey '^[r' proj-history

# hist [-a] [текст] — то же из командной строки; выбранная команда окажется в строке ввода
hist() {
  local all="" root="" sel p="все проекты"
  [[ $_zpro_lang == en ]] && p="all projects"
  [[ $1 == -a ]] && { all=1; shift; }
  (( $+commands[fzf] )) || { _zpro_print "нужен fzf" "fzf is required"; return 1; }
  [[ -s $ZSH_DIRHIST ]] || { _zpro_print "история проектов пока пуста" "project history is empty"; return 1; }
  if [[ -z $all ]]; then _proj_root; root=$REPLY; p=${root:t}; fi
  sel=$(_hist_list "$root" | fzf --no-sort --reverse --height=60% --border=rounded \
        --query="$*" --prompt="$p> ") || return 0
  [[ -n $sel ]] && print -rz -- "$sel"        # -r: обратные слеши в команде остаются как есть
}

zdoc hist "поиск по истории проекта: hist [-a] [текст]  (-a — по всем проектам)" "search project history: hist [-a] [text]  (-a for all projects)"
zkey "Alt+R" "история команд ЭТОГО проекта (fzf; набранное — фильтр)" "search THIS project’s history using your input as a filter"

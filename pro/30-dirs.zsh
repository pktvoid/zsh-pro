# ══════════════════════════════════════════════════════════════════
#  30-dirs.zsh — терминал знает, где ты находишься
#
#   • авто-venv включается для явно доверенных каталогов
#   • вошёл в git-репозиторий — одна строка сводки: ветка, ↑↓ к серверу, изменения, последний коммит
#   • после cd — короткий список файлов (если их не слишком много)
#
#  Отключить в ~/.zshrc.local (пустое значение):  ZSH_AUTO_VENV=  ZSH_REPO_BRIEF=  ZSH_AUTO_LS=
# ══════════════════════════════════════════════════════════════════

: ${ZSH_AUTO_VENV=} ${ZSH_REPO_BRIEF=1} ${ZSH_AUTO_LS=1} ${ZSH_AUTO_LS_MAX:=40}
export VIRTUAL_ENV_DISABLE_PROMPT=1          # имя окружения показывает промпт, activate его не трогает

typeset -g _AUTO_VENV="" _BRIEF_ROOT=""

_dirs_venv() {
  local v="" root d=${PWD:A} n candidate bin trusted=""
  if [[ $ZSH_AUTO_VENV == 1 ]]; then
    for root in "${ZSH_TRUSTED_PROJECTS[@]}"; do
      [[ $root == /* && ( $d == "${root:A}" || $d == "${root:A}/"* ) ]] || continue
      root=${root:A}
      (( ${#root} > ${#trusted} )) || continue
      for n in .venv venv; do
        candidate=$root/$n; bin=$candidate/bin
        [[ ${bin:A} == "$root/"* && -f $bin/activate ]] && { v=$candidate; trusted=$root; break; }
      done
    done
  fi
  if [[ -n $_AUTO_VENV && $v != "$_AUTO_VENV" ]]; then
    local entry
    local -a keep
    for entry in "$path[@]"; do [[ $entry == "$_AUTO_VENV/bin" ]] || keep+=("$entry"); done
    [[ $_ZPRO_ADDED_BIN == 1 ]] && path=("$keep[@]")
    [[ $VIRTUAL_ENV == "$_AUTO_VENV" ]] && unset VIRTUAL_ENV
    _AUTO_VENV=""
  fi
  if [[ -n $v && -z $VIRTUAL_ENV ]]; then
    export VIRTUAL_ENV=$v
    _ZPRO_ADDED_BIN=0
    if (( ! ${path[(Ie)$v/bin]} )); then path=("$v/bin" "$path[@]"); _ZPRO_ADDED_BIN=1; fi
    _AUTO_VENV=$v
  fi
  return 0
}

# Сводка по репозиторию: один вызов git, с таймаутом (в огромных репозиториях cd не зависает).
_dirs_brief() {
  [[ -n $ZSH_REPO_BRIEF ]] || return 0
  _proj_root || { _BRIEF_ROOT=""; return 0; }
  local root=$REPLY
  [[ $root == "$_BRIEF_ROOT" ]] && return 0          # внутри того же репозитория — не повторяем
  (( $+commands[git] )) || return 0
  local -a tmo status_lines; (( $+commands[timeout] )) && tmo=(timeout 2)
  local st head br last ahead=0 behind=0 dirty=0
  st=$(${tmo[@]} git -C "$root" status --porcelain=v1 -b 2>/dev/null) || return 0
  _BRIEF_ROOT=$root
  status_lines=("${(@f)st}")
  head=${status_lines[1]:3}                        # «main...origin/main [ahead 1, behind 2]»
  br=${head%%...*}; br=${br%% \[*}
  [[ $head =~ 'ahead ([0-9]+)'  ]] && ahead=$match[1]
  [[ $head =~ 'behind ([0-9]+)' ]] && behind=$match[1]
  dirty=$(( ${#status_lines} - 1 ))
  last=$(${tmo[@]} git -C "$root" log -1 --format='%cr · %s' 2>/dev/null)
  br=${br//[[:cntrl:]]/}; last=${last//[[:cntrl:]]/}
  printf '  %s %s%s' "${(%):-%F{magenta}}" "$br" "${(%):-%f}"
  (( ahead ))  && printf ' %s↑%d%s' "${(%):-%F{green}}" "$ahead" "${(%):-%f}"
  (( behind )) && printf ' %s↓%d%s' "${(%):-%F{red}}" "$behind" "${(%):-%f}"
  if (( dirty )); then printf ' %s±%d%s' "${(%):-%F{yellow}}" "$dirty" "${(%):-%f}"
  else print -nP ' %F{green}✔%f'; fi
  [[ -n $last ]] && printf ' %s· %s%s' "${(%):-%F{244}}" "${last[1,72]}" "${(%):-%f}"
  print
  return 0
}

_dirs_ls() {
  [[ -n $ZSH_AUTO_LS ]] || return 0
  [[ $ZSH_AUTO_LS_MAX == <0-10000> ]] || return 0
  local limit=$(( ZSH_AUTO_LS_MAX + 1 ))
  local -a e; e=( *(NY${limit}) )
  if   (( ${#e} == 0 ));              then _zpro_print -P "%F{244}  (пусто)%f" "%F{244}  (empty)%f"
  elif (( ${#e} <= ZSH_AUTO_LS_MAX )); then ls . </dev/null
  else _zpro_print -P "%F{244}  (больше $ZSH_AUTO_LS_MAX элементов — список пропущен, ZSH_AUTO_LS_MAX=$ZSH_AUTO_LS_MAX)%f" "%F{244}  (more than $ZSH_AUTO_LS_MAX entries — skipped listing, ZSH_AUTO_LS_MAX=$ZSH_AUTO_LS_MAX)%f"; fi
  return 0
}

_dirs_chpwd() {
  [[ -o interactive ]] || return 0
  _dirs_venv
  _dirs_brief
  _dirs_ls
  return 0
}
add-zsh-hook chpwd _dirs_chpwd

# Открыли терминал сразу в проекте: окружение и сводка (список файлов не нужен).
# Через ZPRO_ON_START — чтобы ZSH_AUTO_VENV= / ZSH_REPO_BRIEF= из ~/.zshrc.local работали и тут.
_dirs_start() { _dirs_venv; _dirs_brief; }
ZPRO_ON_START+=(_dirs_start)

zdoc venv-auto "авто-venv для ZSH_TRUSTED_PROJECTS (включить: ZSH_AUTO_VENV=1)" "auto-venv for ZSH_TRUSTED_PROJECTS (enable with ZSH_AUTO_VENV=1)"

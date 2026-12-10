# ══════════════════════════════════════════════════════════════════
#  30-dirs.zsh — терминал знает, где ты находишься
#
#   • вошёл в папку с .venv/ или venv/ — окружение включается само, вышел — выключается
#   • вошёл в git-репозиторий — одна строка сводки: ветка, ↑↓ к серверу, изменения, последний коммит
#   • после cd — короткий список файлов (если их не слишком много)
#
#  Отключить в ~/.zshrc.local (пустое значение):  ZSH_AUTO_VENV=  ZSH_REPO_BRIEF=  ZSH_AUTO_LS=
# ══════════════════════════════════════════════════════════════════

: ${ZSH_AUTO_VENV=1} ${ZSH_REPO_BRIEF=1} ${ZSH_AUTO_LS=1} ${ZSH_AUTO_LS_MAX:=40}
export VIRTUAL_ENV_DISABLE_PROMPT=1          # имя окружения показывает промпт, activate его не трогает

typeset -g _AUTO_VENV="" _BRIEF_ROOT=""

_dirs_venv() {
  [[ -n $ZSH_AUTO_VENV ]] || return 0
  local d=$PWD v="" n
  while [[ -n $d && $d != / ]]; do
    for n in .venv venv; do
      [[ -f $d/$n/bin/activate ]] && { v=$d/$n; break 2; }
    done
    [[ $d == "$HOME" ]] && break
    d=${d:h}
  done
  if [[ -n $v ]]; then
    # не перебиваем окружение, которое человек включил руками
    if [[ $VIRTUAL_ENV != "$v" && ( -z $VIRTUAL_ENV || $VIRTUAL_ENV == "$_AUTO_VENV" ) ]]; then
      source "$v/bin/activate" 2>/dev/null && _AUTO_VENV=$v
    fi
  elif [[ -n $_AUTO_VENV && $VIRTUAL_ENV == "$_AUTO_VENV" ]]; then
    (( $+functions[deactivate] )) && deactivate
    _AUTO_VENV=""
  fi
  return 0
}

# Сводка по репозиторию: один вызов git, с таймаутом (в огромных репозиториях cd не зависает).
_dirs_brief() {
  [[ -n $ZSH_REPO_BRIEF ]] || return 0
  _proj_root || { _BRIEF_ROOT=""; return 0; }
  local root=$REPLY
  [[ $root == "$_BRIEF_ROOT" ]] && return 0          # внутри того же репозитория — не повторяем
  _BRIEF_ROOT=$root
  (( $+commands[git] )) || return 0
  local -a tmo status_lines; (( $+commands[timeout] )) && tmo=(timeout 2)
  local st head br last ahead=0 behind=0 dirty=0 out
  st=$(${tmo[@]} git -C "$root" status --porcelain=v1 -b 2>/dev/null) || return 0
  status_lines=("${(@f)st}")
  head=${status_lines[1]:3}                        # «main...origin/main [ahead 1, behind 2]»
  br=${head%%...*}; br=${br%% \[*}
  [[ $head =~ 'ahead ([0-9]+)'  ]] && ahead=$match[1]
  [[ $head =~ 'behind ([0-9]+)' ]] && behind=$match[1]
  dirty=$(( ${#status_lines} - 1 ))
  last=$(${tmo[@]} git -C "$root" log -1 --format='%cr · %s' 2>/dev/null)
  out="%F{magenta} ${br//\%/%%}%f"
  (( ahead ))  && out+=" %F{green}↑$ahead%f"
  (( behind )) && out+=" %F{red}↓$behind%f"
  if (( dirty )); then out+=" %F{yellow}±$dirty%f"; else out+=" %F{green}✔%f"; fi
  [[ -n $last ]] && out+=" %F{244}· ${${last[1,72]}//\%/%%}%f"
  print -P -- "  $out"
  return 0
}

_dirs_ls() {
  [[ -n $ZSH_AUTO_LS ]] || return 0
  local -a e; e=( *(N) )
  if   (( ${#e} == 0 ));              then print -P "%F{244}  (пусто)%f"
  elif (( ${#e} <= ZSH_AUTO_LS_MAX )); then ls
  else print -P "%F{244}  (${#e} элементов — список пропущен, ZSH_AUTO_LS_MAX=$ZSH_AUTO_LS_MAX)%f"; fi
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

zdoc venv-auto "авто-venv: заходишь в папку с .venv — окружение включается само (ZSH_AUTO_VENV=)"

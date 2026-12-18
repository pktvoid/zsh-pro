# ═══ 00-core: общие помощники для остальных модулей ═══════════════════════
# Подключается первым (модули грузятся по порядку имён файлов).

autoload -Uz add-zsh-hook is-at-least
zmodload zsh/datetime 2>/dev/null            # даёт $EPOCHSECONDS без запуска date

# Keep the commands in the palette, but parse their bodies only on first use.
_zpro_lazy() {
  emulate -L zsh
  setopt noaliases
  local fn="_zpro_run_$1" file="$ZSH_PLUGINS/pro/helpers/$1.zsh"
  shift
  if (( ! $+functions[$fn] )); then
    _zpro_trusted_path "$file" && source "$file" || return 1
  fi
  "$fn" "$@"
}

# Справочник для палитры команд (Alt+/):
#   zdoc имя "описание"      — команда/функция
#   zkey "клавиши" "описание" — горячая клавиша
typeset -gA ZDOC ZKEYS
_zpro_hint() { if [[ $_zpro_lang == en ]]; then zle -M "$2"; else zle -M "$1"; fi; }
_zpro_printf() {
  local fmt=$1
  [[ $_zpro_lang == en ]] && fmt=$2
  shift 2
  builtin printf "$fmt" "$@"
}
zdoc() { if [[ $_zpro_lang == en ]]; then ZDOC[$1]=${3:-$2}; else ZDOC[$1]=$2; fi; }
zkey() { if [[ $_zpro_lang == en ]]; then ZKEYS[$1]=${3:-$2}; else ZKEYS[$1]=$2; fi; }

# Корень проекта: ближайшая папка с .git вверх по дереву (без запуска git — мгновенно).
# Результат в $REPLY. Код 0 — нашли репозиторий; код 1 — не репозиторий, тогда REPLY=$PWD.
_proj_root() {
  local d=$PWD
  while [[ $d != / ]]; do
    [[ -e $d/.git ]] && { REPLY=$d; return 0; }
    d=${d:h}
  done
  REPLY=$PWD
  return 1
}

# Вопрос «да/нет» (по умолчанию — нет): _ask "Удалить?" && …
_ask() {
  local r question=$1
  [[ $_zpro_lang == en ]] && question=${2:-$1}
  read -q "r?$question [y/N] "; local rc=$?
  print
  return $rc
}

# Мы на удалённой машине по SSH?
_is_ssh() { [[ -n $SSH_CONNECTION || -n $SSH_TTY ]]; }

# Уведомление: системное (notify-send / osascript) + звонок терминала + OSC 9.
# OSC 9 доходит до твоего компьютера даже через SSH и tmux (iTerm2, WezTerm, Windows Terminal, kitty).
_notify() {                          # _notify "текст" ["заголовок"]
  local msg=${1//[[:cntrl:]]/} title=${2:-zsh}
  title=${title//[[:cntrl:]]/}
  if (( $+commands[notify-send] )) && [[ -n $DISPLAY$WAYLAND_DISPLAY ]]; then
    notify-send -a zsh -- "$title" "$msg" 2>/dev/null
  elif (( $+commands[osascript] )); then
    osascript - "$msg" "$title" 2>/dev/null <<'APPLESCRIPT'
on run argv
  display notification (item 1 of argv) with title (item 2 of argv)
end run
APPLESCRIPT
  fi
  {
    print -n '\a'
    if [[ -n $TMUX ]]; then
      printf '\ePtmux;\e\e]9;%s\a\e\\' "$msg"
    else
      printf '\e]9;%s\a' "$msg"
    fi
  } 2>/dev/null >/dev/tty
  return 0
}

# Действия при старте, которые должны видеть ~/.zshrc.local (он грузится ПОСЛЕ модулей):
# модули кладут сюда имена функций, они выполняются один раз перед первым промптом.
typeset -ga ZPRO_ON_START
_zpro_start() {
  add-zsh-hook -d precmd _zpro_start
  local f; for f in $ZPRO_ON_START; do $f; done
  return 0
}
add-zsh-hook precmd _zpro_start

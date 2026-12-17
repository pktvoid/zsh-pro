# ══════════════════════════════════════════════════════════════════
#  60-clip.zsh — буфер обмена, который работает ВЕЗДЕ (в том числе по SSH)
#
#   команда | clip      скопировать вывод;   clip файл — скопировать содержимое файла
#   copypath            скопировать текущий путь;   copylast — последнюю команду
#   Ctrl+X Y            скопировать текущую строку ввода
#
#  Как это работает: локально — wl-copy / xclip / pbcopy / clip.exe; на сервере по SSH — через
#  escape-последовательность OSC 52, и текст попадает в буфер ТВОЕГО компьютера.
#  Нужен современный терминал (kitty, alacritty, wezterm, iTerm2, Windows Terminal, foot…);
#  в tmux включено в tmux.conf из этого набора.
# ══════════════════════════════════════════════════════════════════

_zpro_clip_method() {
  REPLY=''
  if ! _is_ssh; then
    if [[ -n $WAYLAND_DISPLAY ]] && (( $+commands[wl-copy] )); then REPLY=wl-copy
    elif [[ -n $DISPLAY ]] && (( $+commands[xclip] )); then REPLY=xclip
    elif [[ -n $DISPLAY ]] && (( $+commands[xsel] )); then REPLY=xsel
    elif (( $+commands[pbcopy] )); then REPLY=pbcopy
    elif (( $+commands[clip.exe] && $+commands[iconv] )); then REPLY=clip.exe
    fi
  fi
}
_clip_write() {
  setopt localoptions pipefail
  local REPLY
  _zpro_clip_method
  case $REPLY in
    wl-copy|pbcopy) command "$REPLY"; return ;;
    xclip) command xclip -selection clipboard; return ;;
    xsel) command xsel -ib; return ;;
    clip.exe) command iconv -f UTF-8 -t UTF-16LE | command clip.exe; return ;;
  esac
  [[ ${ZSH_OSC52:-1} == 1 ]] || { _zpro_print -u2 'OSC 52 отключён' 'OSC 52 is disabled'; return 1; }
  local b64 bytes limit=65536 temp
  ( : >/dev/tty ) 2>/dev/null || { _zpro_print -u2 'OSC 52 требует терминал' 'OSC 52 requires a terminal'; return 1; }
  temp=$(mktemp) || return 1
  {
    head -c $((limit+1)) > "$temp" || return 1
    bytes=$(wc -c < "$temp") || return 1
    (( bytes <= limit )) || { _zpro_print -u2 'OSC 52: максимум 65536 байт' 'OSC 52: limit of 65536 bytes'; return 1; }
    b64=$(base64 < "$temp" | tr -d '\n') || return 1
  } always { command rm -f -- "$temp"; }
  if [[ -n $TMUX ]]; then printf '\ePtmux;\e\e]52;c;%s\a\e\\' "$b64" >/dev/tty
  else printf '\e]52;c;%s\a' "$b64" >/dev/tty; fi
}

clip() {
  if (( $# == 1 )); then _clip_write < "$1"
  elif (( $# == 0 )) && [[ ! -t 0 ]]; then _clip_write
  else _zpro_print -u2 'использование: команда | clip или clip файл' 'usage: command | clip or clip file'; return 1; fi
}

copypath() { print -rn -- "$PWD" | clip; }
copylast() { print -rn -- "$(fc -ln -2 -2 | sed 's/^[[:space:]]*//')" | clip; }

copy-buffer() {
  if print -rn -- "$BUFFER" | clip >/dev/null 2>&1; then _zpro_hint "запрос на копирование отправлен" "copy requested"
  else _zpro_hint "ошибка буфера обмена" "clipboard error"; fi
}
zle -N copy-buffer
bindkey '^Xy' copy-buffer

zdoc clip     "в буфер обмена (работает и по SSH): команда | clip   или   clip файл" "copy to clipboard, including over SSH: command | clip or clip file"
zdoc copypath "скопировать текущий путь" "copy current path"
zdoc copylast "скопировать последнюю команду" "copy last command"
zkey "Ctrl+X Y" "скопировать текущую строку ввода в буфер обмена" "copy current input line to clipboard"

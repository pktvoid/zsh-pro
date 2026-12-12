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

_clip_write() {
  setopt localoptions pipefail
  if ! _is_ssh; then
    if [[ -n $WAYLAND_DISPLAY ]] && (( $+commands[wl-copy] )); then command wl-copy; return
    elif [[ -n $DISPLAY ]] && (( $+commands[xclip] )); then command xclip -selection clipboard; return
    elif [[ -n $DISPLAY ]] && (( $+commands[xsel] )); then command xsel -ib; return
    elif (( $+commands[pbcopy] )); then command pbcopy; return
    elif (( $+commands[clip.exe] && $+commands[iconv] )); then iconv -f UTF-8 -t UTF-16LE | clip.exe; return
    fi
  fi
  [[ ${ZSH_OSC52:-1} == 1 ]] || { print -u2 'OSC 52 отключён'; return 1; }
  local b64 bytes limit=65536 temp
  ( : >/dev/tty ) 2>/dev/null || { print -u2 'OSC 52 требует терминал'; return 1; }
  temp=$(mktemp) || return 1
  {
    head -c $((limit+1)) > "$temp" || return 1
    bytes=$(wc -c < "$temp") || return 1
    (( bytes <= limit )) || { print -u2 'OSC 52: максимум 65536 байт'; return 1; }
    b64=$(base64 < "$temp" | tr -d '\n') || return 1
  } always { command rm -f -- "$temp"; }
  if [[ -n $TMUX ]]; then printf '\ePtmux;\e\e]52;c;%s\a\e\\' "$b64" >/dev/tty
  else printf '\e]52;c;%s\a' "$b64" >/dev/tty; fi
}

clip() {
  if (( $# == 1 )); then _clip_write < "$1"
  elif (( $# == 0 )) && [[ ! -t 0 ]]; then _clip_write
  else print -u2 'использование: команда | clip или clip файл'; return 1; fi
}

copypath() { print -rn -- "$PWD" | clip; }
copylast() { print -rn -- "$(fc -ln -2 -2 | sed 's/^[[:space:]]*//')" | clip; }

copy-buffer() {
  if print -rn -- "$BUFFER" | clip >/dev/null 2>&1; then zle -M "запрос на копирование отправлен"
  else zle -M "ошибка буфера обмена"; fi
}
zle -N copy-buffer
bindkey '^Xy' copy-buffer

zdoc clip     "в буфер обмена (работает и по SSH): команда | clip   или   clip файл"
zdoc copypath "скопировать текущий путь"
zdoc copylast "скопировать последнюю команду"
zkey "Ctrl+X Y" "скопировать текущую строку ввода в буфер обмена"

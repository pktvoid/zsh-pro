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

_clip_osc52() {
  local b64; b64=$(print -rn -- "$1" | base64 | tr -d '\n')
  {
    printf '\e]52;c;%s\a' "$b64"
    [[ -n $TMUX ]] && printf '\ePtmux;\e\e]52;c;%s\a\e\\' "$b64"
    return 0
  } 2>/dev/null >/dev/tty
}

clip() {
  local data
  if (( $# )); then
    [[ -r $1 ]] || { print "clip: нет файла: $1"; return 1; }
    data=$(<"$1")
  elif [[ -t 0 ]]; then
    print "использование:  команда | clip     или     clip файл"; return 1
  else
    data=$(command cat)
  fi
  if   _is_ssh;                                                    then _clip_osc52 "$data"
  elif (( $+commands[wl-copy] ))  && [[ -n $WAYLAND_DISPLAY ]];    then print -rn -- "$data" | wl-copy
  elif (( $+commands[xclip] ))    && [[ -n $DISPLAY ]];            then print -rn -- "$data" | xclip -selection clipboard
  elif (( $+commands[xsel] ))     && [[ -n $DISPLAY ]];            then print -rn -- "$data" | xsel -ib
  elif (( $+commands[pbcopy] ));                                   then print -rn -- "$data" | pbcopy
  elif (( $+commands[clip.exe] && $+commands[iconv] ));            then print -rn -- "$data" | iconv -f UTF-8 -t UTF-16LE | clip.exe   # WSL: без UTF-16 кириллица ломается
  else _clip_osc52 "$data"; fi
  print -P "%F{244}скопировано: ${#data} симв.%f"
}

copypath() { print -rn -- "$PWD" | clip; }
copylast() { print -rn -- "$(fc -ln -2 -2 | sed 's/^[[:space:]]*//')" | clip; }

copy-buffer() {
  print -rn -- "$BUFFER" | clip >/dev/null 2>&1
  zle -M "строка скопирована в буфер обмена"
}
zle -N copy-buffer
bindkey '^Xy' copy-buffer

zdoc clip     "в буфер обмена (работает и по SSH): команда | clip   или   clip файл"
zdoc copypath "скопировать текущий путь"
zdoc copylast "скопировать последнюю команду"
zkey "Ctrl+X Y" "скопировать текущую строку ввода в буфер обмена"

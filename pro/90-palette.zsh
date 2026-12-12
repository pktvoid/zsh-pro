# ══════════════════════════════════════════════════════════════════
#  90-palette.zsh — палитра команд: Alt+/  (или F1)
#
#  Поиск по всему, что умеет терминал: команды модулей, горячие клавиши, алиасы, сниппеты.
#  Enter — команда вставляется в строку ввода (ничего не выполняется).
# ══════════════════════════════════════════════════════════════════

# Описания для функций из основного .zshrc (модули регистрируют свои сами)
zdoc mkcd    "создать папку и перейти в неё: mkcd имя"
zdoc up      "подняться на N уровней: up 3"
zdoc bak     "бэкап файла с датой: bak файл"
zdoc extract "распаковать любой архив: extract файл"
zdoc serve   "раздать текущую папку по HTTP: serve [--lan] [порт]"
zdoc killp   "выбрать процесс в fzf и завершить"
zdoc fcd     "выбрать папку через fzf и перейти"
zdoc fe      "найти файл через fzf и открыть в редакторе"
zdoc fgb     "переключить git-ветку через fzf"
zdoc cmd     "библиотека готовых команд (то же, что Ctrl+G)"
zdoc help    "цветная справка: help git"
zdoc tailf   "цветной tail -f логов"
zdoc cheat   "шпаргалка по утилите из cheat.sh: cheat tar"
zdoc zhelp   "краткая шпаргалка по всему конфигу"
zkey "Alt+/  или F1" "палитра команд (это окно)"
zkey "Ctrl+R"   "поиск по всей истории (fzf)"
zkey "Ctrl+T"   "вставить путь к файлу (fzf + превью)"
zkey "Alt+C"    "перейти в папку (fzf)"
zkey "Ctrl+G"   "библиотека готовых команд"
zkey "Alt+S / Esc Esc" "добавить или убрать sudo"
zkey "Ctrl+X Ctrl+E"   "открыть строку в редакторе"
zkey "Ctrl+Space"      "принять серую подсказку"
zkey "↑ / ↓"           "история по уже набранному началу"

zpalette() {
  local k v
  for k v in "${(@kv)ZDOC}";  do (( $+functions[$k] || $+commands[$k] || $+aliases[$k] )) || continue; printf 'cmd\t%-14s\t%s\n' "${k//[[:cntrl:]]/ }" "${v//[[:cntrl:]]/ }"; done | sort -t$'\t' -k2
  for k v in "${(@kv)ZKEYS}"; do printf 'key\t%-14s\t%s\n' "${k//[[:cntrl:]]/ }" "${v//[[:cntrl:]]/ }"; done | sort -t$'\t' -k2
  for k v in "${(@kv)aliases}"; do (( $+ZDOC[$k] )) || printf 'alias\t%-14s\t= %s\n' "${k//[[:cntrl:]]/ }" "${${v[1,70]}//[[:cntrl:]]/ }"; done | sort -t$'\t' -k2
  if (( ${+ZSH_SNIPPETS} )); then
    for k v in "${(@kv)ZSH_SNIPPETS}"; do printf 'snip\t%-14s\t%s\n' "${k//[[:cntrl:]]/ }" "${${v[1,70]}//[[:cntrl:]]/ }"; done | sort -t$'\t' -k2
  fi
}

zpalette-widget() {
  (( $+commands[fzf] )) || { zle -M "нужен fzf"; return 0; }
  local sel type name tab=$'\t'
  sel=$(zpalette | fzf --delimiter=$'\t' --with-nth=1,2,3 --tabstop=6 --reverse --height=60% \
          --border=rounded --prompt='что умеет терминал> ' \
          --header='Enter — вставить в строку · cmd/alias — команды · key — клавиши · snip — сниппеты') \
    || { zle reset-prompt; return 0; }
  type=${sel%%$tab*}; name=${${sel#*$tab}%%$tab*}; name=${name%% #}
  case $type in
    cmd|alias) LBUFFER+="$name " ;;
    snip)      LBUFFER+="${ZSH_SNIPPETS[$name]}" ;;
    key)       zle reset-prompt; zle -M "клавиши: $name — ${${ZKEYS[$name]}//[[:cntrl:]]/ }"; return 0 ;;
  esac
  zle reset-prompt
}
zle -N zpalette-widget
bindkey '^[/'  zpalette-widget      # Alt+/
bindkey '^[OP' zpalette-widget      # F1
bindkey '^[[11~' zpalette-widget    # F1 в некоторых терминалах

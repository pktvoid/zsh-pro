# ══════════════════════════════════════════════════════════════════
#  90-palette.zsh — палитра команд: Alt+/  (или F1)
#
#  Поиск по всему, что умеет терминал: команды модулей, горячие клавиши, алиасы, сниппеты.
#  Enter — команда вставляется в строку ввода (ничего не выполняется).
# ══════════════════════════════════════════════════════════════════

# Описания для функций из основного .zshrc (модули регистрируют свои сами)
zdoc mkcd    "создать папку и перейти в неё: mkcd имя" "create and enter a directory: mkcd name"
zdoc up      "подняться на N уровней: up 3" "go up N levels: up 3"
zdoc bak     "бэкап файла с датой: bak файл" "make a dated backup: bak file"
zdoc extract "распаковать любой архив: extract файл" "unpack an archive: extract file"
zdoc serve   "раздать текущую папку по HTTP: serve [--lan] [порт]" "share this directory over HTTP: serve [--lan] [port]"
zdoc killp   "выбрать процесс в fzf и завершить" "pick a process with fzf and terminate it"
zdoc fcd     "выбрать папку через fzf и перейти" "pick a directory with fzf and enter it"
zdoc fe      "найти файл через fzf и открыть в редакторе" "find a file with fzf and open it in your editor"
zdoc fgb     "переключить git-ветку через fzf" "switch Git branches with fzf"
zdoc cmd     "библиотека готовых команд (то же, что Ctrl+G)" "command snippets (also Ctrl+G)"
zdoc help    "цветная справка: help git" "colored help: help git"
zdoc tailf   "цветной tail -f логов" "follow logs in color with tail -f"
zdoc cheat   "шпаргалка по утилите из cheat.sh: cheat tar" "cheat sheet from cheat.sh: cheat tar"
zdoc zhelp   "краткая шпаргалка по всему конфигу" "quick reference for this profile"
zdoc zlang "сменить язык: zlang ru | en" "change language: zlang en | ru"
zkey "Alt+/  / F1" "палитра команд (это окно)" "command palette (this menu)"
zkey "Ctrl+R"   "поиск по всей истории (fzf)" "search all history with fzf"
zkey "Ctrl+T"   "вставить путь к файлу (fzf + превью)" "insert a file path with fzf preview"
zkey "Alt+C"    "перейти в папку (fzf)" "change directory with fzf"
zkey "Ctrl+G"   "библиотека готовых команд" "command snippets"
zkey "Alt+S / Esc Esc" "добавить или убрать sudo" "add or remove sudo"
zkey "Ctrl+X Ctrl+E"   "открыть строку в редакторе" "open the input line in your editor"
zkey "Ctrl+Space"      "принять серую подсказку" "accept the gray suggestion"
zkey "↑ / ↓"           "история по уже набранному началу" "search history by prefix"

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
  (( $+commands[fzf] )) || { _zpro_hint "нужен fzf" "fzf is required"; return 0; }
  local sel type name tab=$'\t'
  local query_prompt='что умеет терминал> ' header='Enter — вставить в строку · cmd/alias — команды · key — клавиши · snip — сниппеты'
  if [[ $_zpro_lang == en ]]; then
    query_prompt='find a command> '
    header='Enter to insert · cmd/alias commands · key shortcuts · snip snippets'
  fi
  sel=$(zpalette | fzf --delimiter=$'\t' --with-nth=1,2,3 --tabstop=6 --reverse --height=60% \
          --border=rounded --prompt="$query_prompt" \
          --header="$header") \
    || { zle reset-prompt; return 0; }
  type=${sel%%$tab*}; name=${${sel#*$tab}%%$tab*}; name=${name%% #}
  case $type in
    cmd|alias) LBUFFER+="$name " ;;
    snip)      LBUFFER+="${ZSH_SNIPPETS[$name]}" ;;
    key)       zle reset-prompt; _zpro_hint "клавиши: $name — ${${ZKEYS[$name]}//[[:cntrl:]]/ }" "shortcut: $name — ${${ZKEYS[$name]}//[[:cntrl:]]/ }"; return 0 ;;
  esac
  zle reset-prompt
}
zle -N zpalette-widget
bindkey '^[/'  zpalette-widget      # Alt+/
bindkey '^[OP' zpalette-widget      # F1
bindkey '^[[11~' zpalette-widget    # F1 в некоторых терминалах

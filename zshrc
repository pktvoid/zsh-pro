# ╔══════════════════════════════════════════════════════════════╗
# ║  ~/.zshrc — чистый zsh без oh-my-zsh                         ║
# ║  Справка по всему, что настроено: набери  zhelp              ║
# ║  Личные правки пиши в ~/.zshrc.local (он не перетрётся)      ║
# ╚══════════════════════════════════════════════════════════════╝

# Не продолжаем в неинтерактивных оболочках (scp, rsync и т.п.)
[[ $- != *i* ]] && return
[[ -n ${_ZPRO_LOADED:-} ]] && return 0
if (( EUID == 0 )); then
  path=(/usr/sbin /usr/bin /sbin /bin)
  [[ -d $HOME && -O $HOME && ! -L $HOME ]] || { print -u2 'zsh-pro: для root требуется его домашний каталог / root requires its own home directory'; return 1; }
  module_path=(${(M)module_path:#/usr/lib/*} ${(M)module_path:#/lib/*} ${(M)module_path:#/usr/lib64/*})
fi
typeset -g _ZPRO_LOADED=1
_zpro_trusted_path() {
  [[ ( -f $1 || -d $1 ) && -r $1 ]] || return 1
  (( EUID )) && return 0
  local f=${1:A}; local -A attrs
  zmodload -F zsh/stat b:zstat || return 1
  while true; do
    zstat -H attrs -- "$f" || return 1
    (( attrs[uid] == 0 && (attrs[mode] & 8#022) == 0 )) || return 1
    [[ $f == / ]] && return 0
    f=${f:h}
  done
}
if (( EUID == 0 )); then
  _zpro_trusted_path "$HOME" || return 1
  local -a _zpro_fpath
  for _zpro_dir in "$fpath[@]"; do
    [[ $_zpro_dir == /usr/* ]] && _zpro_trusted_path "$_zpro_dir" && _zpro_fpath+=("$_zpro_dir")
  done
  fpath=("${_zpro_fpath[@]}"); unset _zpro_dir _zpro_fpath
  unset XDG_CACHE_HOME XDG_CONFIG_HOME XDG_DATA_HOME STARSHIP_CONFIG
fi
_zpro_trusted_path "${ZDOTDIR:-$HOME}/.zshrc.pre" && source "${ZDOTDIR:-$HOME}/.zshrc.pre"

# Keep the first line compatible with earlier installers and zlang.
_zpro_language_file="$HOME/.zsh/zsh-pro-vendor/language"
typeset -gA _zpro_prefs
_zpro_defaults() {
  _zpro_prefs=(language ru theme nord welcome once suggestions 1 guard 1 history 1 margin 2)
}
_zpro_read_prefs() {
  emulate -L zsh
  _zpro_defaults
  local file=$_zpro_language_file line
  [[ -f $file && ! -L $file && -O $file ]] && _zpro_trusted_path "$file" || return 0
  {
    IFS= read -r line && [[ $line == en ]] && _zpro_prefs[language]=en
    while IFS= read -r line; do
      case $line in
        theme=nord|theme=amber|welcome=once|welcome=always|welcome=off|suggestions=[01]|guard=[01]|history=[01]|margin=[0-5])
          _zpro_prefs[${line%%=*}]=${line#*=} ;;
      esac
    done
  } < "$file"
}
_zpro_save_prefs() {
  emulate -L zsh
  local dir=${_zpro_language_file:h} tmp key
  command mkdir -p -m 700 -- "$dir" && _zpro_trusted_path "$dir" || return 1
  [[ ! -L $_zpro_language_file && ( ! -e $_zpro_language_file ||
     ( -f $_zpro_language_file && -O $_zpro_language_file ) ) ]] || return 1
  tmp=$(command mktemp "$dir/.language.XXXXXXXX") || return 1
  {
    {
      print -r -- "$_zpro_prefs[language]" || return 1
      for key in theme welcome suggestions guard history margin; do
        print -r -- "$key=$_zpro_prefs[$key]" || return 1
      done
    } >| "$tmp" || return 1
    command mv -f -- "$tmp" "$_zpro_language_file" || return 1
  } always {
    [[ ! -e $tmp ]] || command rm -f -- "$tmp"
  }
}
_zpro_read_prefs
typeset -g _zpro_lang=${ZSH_PRO_LANG:-$_zpro_prefs[language]}
[[ $_zpro_lang == en ]] || _zpro_lang=ru
[[ $_zpro_prefs[guard] == 0 ]] && ZSH_GUARD_OFF=1
[[ $_zpro_prefs[welcome] == off ]] && ZSH_NO_WELCOME=1
: ${ZSH_PRO_BOTTOM_MARGIN:=$_zpro_prefs[margin]}
: ${ZSH_PROJECT_HISTORY:=$_zpro_prefs[history]}
# The final two arguments are literal messages in Russian and English.
_zpro_print() {
  local msg=${argv[-2]}
  [[ $_zpro_lang == en ]] && msg=${argv[-1]}
  builtin print "${(@)argv[1,-3]}" "$msg"
}
zlang() {
  emulate -L zsh
  case ${1:-} in
    '') print -r -- "$_zpro_lang"; return ;;
    ru|en) ;;
    *) print -u2 'zlang [ru|en]'; return 2 ;;
  esac
  ( _zpro_read_prefs; _zpro_prefs[language]=$1; _zpro_save_prefs ) || return 1
  unset ZSH_PRO_LANG
  if [[ $1 == en ]]; then print 'English saved. Open a new terminal or run  exec zsh'
  else print 'Выбран русский язык. Открой новый терминал или выполни  exec zsh'; fi
}

typeset -gA _zpro_initial_aliases
_zpro_initial_aliases=("${(@kv)aliases}")
_zpro_alias_option=$options[aliases]
[[ ${ZSH_PRO_ALIASES:-1} == 1 ]] || unsetopt aliases

# Замер скорости старта:  zshprof   (включает профайлер на один запуск)
[[ -n $ZSH_PROFILE ]] && zmodload zsh/zprof

# ───────────────────────── 1. ОКРУЖЕНИЕ ─────────────────────────
# Редактор: свой $EDITOR не трогаем; иначе первый найденный из nvim → vim → vi → nano
if [[ -z $EDITOR || ( -z ${commands[$EDITOR]} && ! -x $EDITOR && $EDITOR != *" "* ) ]]; then
  for _editor in nvim vim vi nano; do
    if (( $+commands[$_editor] )); then EDITOR=$_editor; break; fi
  done
  unset _editor
fi
export EDITOR
export VISUAL="${VISUAL:-$EDITOR}"
_zpro_edit() {
  local editor=${EDITOR:-vi}
  if [[ -x $editor && ! -d $editor ]]; then "$editor" "$@"; return; fi
  local -a argv_editor
  argv_editor=( "${(@Q)${(z)editor}}" )
  "${argv_editor[@]}" "$@"
}
export PAGER="${PAGER:-less}"
export LESS="${LESS:--R -F -X -i -M}"                 # цвета, не открывать короткие, ignore-case
if [[ -z $LANG && -z $LC_ALL ]]; then
  if LC_ALL=C.UTF-8 locale charmap 2>/dev/null | command grep -qx UTF-8; then export LANG=C.UTF-8; else export LANG=C; fi
fi
export CLICOLOR=1

# PATH без дублей
typeset -U path PATH
if (( EUID )); then path=("$HOME/.local/bin" "$HOME/bin" "$HOME/go/bin" "$HOME/.cargo/bin" $path)
else path=(/usr/sbin /usr/bin /sbin /bin); fi

ZSH_DIR="$HOME/.zsh"
ZSH_PLUGINS="$ZSH_DIR/zsh-pro-vendor/uninstalled"
_zpro_source=${${(%):-%x}:A:h}
if [[ -f "$_zpro_source/.generation" ]]; then
  ZSH_PLUGINS=$_zpro_source
elif [[ -r "$ZSH_DIR/zsh-pro-vendor/active" ]]; then
  IFS= read -r _release < "$ZSH_DIR/zsh-pro-vendor/active"
  [[ $_release =~ '^release\.[[:alnum:]]+$' ]] && ZSH_PLUGINS="$ZSH_DIR/zsh-pro-vendor/$_release"
  unset _release
fi
ZSH_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
_zpro_private_mode() {
  local -A attrs
  [[ -O $1 && ! -L $1 ]] && zmodload -F zsh/stat b:zstat &&
    zstat -H attrs -- "$1" && (( (attrs[mode] & 8#777) == $2 ))
}
if [[ ! -d $ZSH_CACHE ]]; then
  (umask 077; command mkdir -p -- "$ZSH_CACHE")
elif [[ -O $ZSH_CACHE && ! -L $ZSH_CACHE ]] && ! _zpro_private_mode "$ZSH_CACHE" 8#700; then
  command chmod 700 -- "$ZSH_CACHE"
fi

# ───────────────────────── 2. ИСТОРИЯ ───────────────────────────
HISTFILE="$ZSH_CACHE/history"
[[ ! -e $HISTFILE && ! -L $HISTFILE && -f $HOME/.zsh_history && -O $HOME/.zsh_history && ! -L $HOME/.zsh_history ]] && cp "$HOME/.zsh_history" "$HISTFILE"   # переносим старую историю
if [[ -L $HISTFILE || ( -e $HISTFILE && ( ! -f $HISTFILE || ! -O $HISTFILE ) ) ]]; then
  unset HISTFILE
elif [[ ! -e $HISTFILE ]]; then (umask 077; : >> "$HISTFILE")
elif ! _zpro_private_mode "$HISTFILE" 8#600; then command chmod 600 -- "$HISTFILE"; fi
HISTSIZE=200000
SAVEHIST=200000
setopt EXTENDED_HISTORY          # хранить время и длительность команды
setopt SHARE_HISTORY             # история общая между всеми открытыми терминалами
setopt HIST_IGNORE_ALL_DUPS      # удалять старые дубли
setopt HIST_IGNORE_SPACE         # команда с пробелом в начале в историю не попадает (для паролей)
setopt HIST_REDUCE_BLANKS
setopt HIST_VERIFY               # !! подставляется в строку, а не выполняется сразу
setopt HIST_FIND_NO_DUPS

# ───────────────────────── 3. ПОВЕДЕНИЕ ОБОЛОЧКИ ────────────────
setopt AUTO_CD                   # ввёл имя папки = перешёл в неё
setopt AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT   # стек папок: dirs -v, cd -3
setopt INTERACTIVE_COMMENTS      # можно писать # комментарии в строке
setopt EXTENDED_GLOB             # **/*.log, ^исключение, *(.) только файлы
setopt NO_BEEP
setopt NO_FLOW_CONTROL           # освобождает Ctrl+S / Ctrl+Q
setopt TRANSIENT_RPROMPT         # часы остаются только у активной строки
setopt LONG_LIST_JOBS
setopt NOTIFY                    # сразу сообщать о завершении фоновых задач
setopt COMPLETE_IN_WORD ALWAYS_TO_END
setopt CORRECT                   # предлагать исправить опечатку в команде
SPROMPT="zsh: исправить '%R' на '%r'? [y/n/e/a] "
[[ $_zpro_lang == en ]] && SPROMPT="zsh: correct '%R' to '%r'? [y/n/e/a] "

# ───────────────────────── 4. АВТОДОПОЛНЕНИЕ ────────────────────
fpath=("$ZSH_PLUGINS/zsh-completions/src" $fpath)

# compdump contains executable shell code. Use only a private cache, keep
# compaudit enabled on every hit and never reuse a dump across generations.
_zpro_dump_path() {
  emulate -L zsh
  (( EUID && $+commands[sha256sum] )) || return 1
  [[ $ZSH_CACHE == /* && $ZSH_CACHE == ${ZSH_CACHE:A} ]] &&
    _zpro_private_mode "$ZSH_CACHE" 8#700 || return 1
  local dir key dump
  local -a stamp
  local -A attrs
  stamp=("$ZSH_VERSION" "$ZSH_PATCHLEVEL" "$ZSH_PLUGINS")
  for dir in "$fpath[@]"; do
    [[ $dir == /* ]] || return 1
    stamp+=("$dir")
    [[ -d $dir ]] || continue
    zstat -H attrs -F '%s.%N' -- "$dir" || return 1
    stamp+=("$attrs[device]" "$attrs[inode]" "$attrs[mtime]" "$attrs[ctime]")
  done
  key=$(builtin printf '%s\0' "$stamp[@]" | command sha256sum) || return 1
  key=${key%% *}
  [[ ${#key} == 64 && $key != *[^0-9a-f]* ]] || return 1
  dump="$ZSH_CACHE/compdump-$key"
  [[ ! -L $dump && ! -L $dump.zwc ]] || return 1
  if [[ -e $dump.zwc ]]; then
    [[ -f $dump && -f $dump.zwc ]] && _zpro_private_mode "$dump.zwc" 8#400 || return 1
  fi
  if [[ -e $dump ]]; then
    [[ -f $dump ]] && _zpro_private_mode "$dump" 8#600 || return 1
  fi
  typeset -g _zpro_dump=$dump
}
autoload -Uz compinit
if _zpro_dump_path; then
  _zpro_umask=$(umask)
  {
    umask 077
    compinit -i -d "$_zpro_dump"
    if [[ -s $_zpro_dump && ! -e $_zpro_dump.zwc ]]; then
      # Never expose half-written bytecode to another shell.
      () {
        local tmp="$_zpro_dump.$$.zwc"
        zcompile -R "$tmp" "$_zpro_dump" && command mv -f -- "$tmp" "$_zpro_dump.zwc"
        # Every package that touches a completion directory changes the key.
        # Keep one previous cache for a rolled back profile or another fpath.
        local -a stale
        stale=("$ZSH_CACHE"/compdump-[0-9a-f](#c64)(N.om))
        stale=("${(@)stale:#$_zpro_dump}")
        shift 1 stale && (( $#stale )) && command rm -f -- "$stale[@]" "${(@)^stale}.zwc"
      } 2>/dev/null || :
    fi
  } always {
    umask "$_zpro_umask"
    unset _zpro_umask
  }
else
  compinit -i -D
fi

_zpro_project_completion() {
  local root
  for root in "${ZSH_TRUSTED_PROJECTS[@]}"; do
    if [[ $root == /* && ( ${PWD:A} == "${root:A}" || ${PWD:A} == "${root:A}/"* ) ]]; then
      case $service in
        cap) _cap; return ;; bundle|bundler) _bundle; return ;; mix) _mix; return ;; thor) _thor; return ;;
      esac
    fi
  done
  _files
}
compdef _zpro_project_completion cap bundle bundler mix thor

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'  # регистр не важен, a-b находит app-bar
[[ -z $LS_COLORS ]] && (( $+commands[dircolors] )) && eval "$(dircolors -b)"   # цвета файлов для ls и меню
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path "$ZSH_CACHE/zcompcache"
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%d'
zstyle ':completion:*:warnings'     format '%F{red}нет совпадений%f'
[[ $_zpro_lang == en ]] && zstyle ':completion:*:warnings' format '%F{red}no matches%f'
zstyle ':completion:*' special-dirs true
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#)*=0=01;31'
zstyle ':completion:*:*:kill:*' menu yes select
zstyle ':completion:*' squeeze-slashes true

# ───────────────────────── 5. ПЛАГИНЫ ───────────────────────────
# Keep the binary and tmux helper together. Do not reuse a previous
# generation's PATH entry in a nested shell after an update or rollback.
autoload -Uz is-at-least
path=("${(@)path:#"$ZSH_DIR"/zsh-pro-vendor/release.*/fzf-linux-amd64/bin}")
_zpro_fzf_version=0
if (( $+commands[fzf] )); then _zpro_fzf_version=${$(command fzf --version 2>/dev/null)%% *}; fi
_zpro_fzf_bin="$ZSH_PLUGINS/fzf-linux-amd64/bin"
if [[ $OSTYPE == linux* && $MACHTYPE == x86_64 && -x $_zpro_fzf_bin/fzf ]] &&
   _zpro_trusted_path "$_zpro_fzf_bin" && ! is-at-least 0.76.1 "$_zpro_fzf_version"; then
  path=("$_zpro_fzf_bin" $path)
  _zpro_fzf_version=${$(command fzf --version 2>/dev/null)%% *}
fi
unset _zpro_fzf_bin

# Порядок важен: fzf-tab → autosuggestions → substring-search → syntax-highlighting (всегда последним)
_load() { _zpro_trusted_path "$ZSH_PLUGINS/$1/$2" && source "$ZSH_PLUGINS/$1/$2"; }

_load fzf-tab                    fzf-tab.plugin.zsh
if [[ $_zpro_prefs[suggestions] == 1 ]]; then
  _load zsh-autosuggestions zsh-autosuggestions.zsh
fi
_load zsh-history-substring-search zsh-history-substring-search.zsh
# Preserve custom widgets without autopair's three bindkey | cut pipelines.
() {
  local widget
  widget=$(bindkey ' ');  : ${AUTOPAIR_SPC_WIDGET:=${widget##* }}
  widget=$(bindkey '^?'); : ${AUTOPAIR_BKSPC_WIDGET:=${widget##* }}
  widget=$(bindkey '^w'); : ${AUTOPAIR_DELWORD_WIDGET:=${widget##* }}
}
_load zsh-autopair                 autopair.zsh        # авто-закрытие скобок и кавычек

ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=200
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=244'
HISTORY_SUBSTRING_SEARCH_ENSURE_UNIQUE=1

# Сохраняем цвета вариантов, скрываем легенду. Enter вставляет только текущий пункт.
zstyle ':fzf-tab:*' show-group quiet
zstyle ':fzf-tab:*' fzf-flags --height=50% --border=rounded --no-multi
zstyle ':fzf-tab:*' fzf-bindings ctrl-space:ignore
# fzf меняет позицию до обработки клика. Возвращаем её до перерисовки,
# даже если терминал передал движение мыши как нажатие кнопки.
_zpro_tab_menu() {
  local -x ZPRO_TAB_POS
  local restore='transform(printf "pos(%s)" "$(<"$ZPRO_TAB_POS")")'
  ZPRO_TAB_POS=$(mktemp) || return 1
  {
    command fzf "$@" --bind=up:up,down:down,scroll-up:up,scroll-down:down \
      --bind='focus:execute-silent(printf "%s" "$FZF_POS" > "$ZPRO_TAB_POS")' \
      --bind="left-click:$restore,right-click:$restore,double-click:$restore"
  } always {
    command rm -f -- "$ZPRO_TAB_POS"
  }
}
if is-at-least 0.65 "$_zpro_fzf_version"; then
  zstyle ':fzf-tab:*' fzf-command _zpro_tab_menu
fi
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always --icons $realpath 2>/dev/null || ls -1 --color=always $realpath'
unset ZSH_PRO_PREVIEW
if (( $+commands[zsh] )) && _zpro_trusted_path "$ZSH_PLUGINS/pro/helpers/preview.zsh"; then
  export ZSH_PRO_PREVIEW="$ZSH_PLUGINS/pro/helpers/preview.zsh"
  zstyle ':fzf-tab:complete:(nvim|vim|cat|bat|less):*' fzf-preview 'zsh -f "$ZSH_PRO_PREVIEW" "$realpath"'
fi
zstyle ':fzf-tab:complete:systemctl-*:*' fzf-preview 'SYSTEMD_COLORS=1 systemctl status $word 2>/dev/null'
zstyle ':fzf-tab:*' switch-group ',' '.'

_load zsh-syntax-highlighting    zsh-syntax-highlighting.zsh
typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=red,bold'
ZSH_HIGHLIGHT_STYLES[command]='fg=green'
ZSH_HIGHLIGHT_STYLES[alias]='fg=cyan'
ZSH_HIGHLIGHT_STYLES[path]='underline'
if [[ $_zpro_prefs[theme] == amber ]]; then
  ZSH_HIGHLIGHT_STYLES[command]='fg=215,bold'
  ZSH_HIGHLIGHT_STYLES[alias]='fg=179'
  ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=138'
fi

# ───────────────────────── 6. КЛАВИШИ ───────────────────────────
bindkey -e                                           # emacs-стиль (Ctrl+A/E/W/K/U)

_up=up-line-or-history _down=down-line-or-history
(( $+widgets[history-substring-search-up] )) && _up=history-substring-search-up
(( $+widgets[history-substring-search-down] )) && _down=history-substring-search-down
bindkey '^[[A' "$_up"; bindkey '^[OA' "$_up"
bindkey '^[[B' "$_down"; bindkey '^[OB' "$_down"
unset _up _down
bindkey '^[[1;5C' forward-word                       # Ctrl+→
bindkey '^[[1;5D' backward-word                      # Ctrl+←
bindkey '^[[H'  beginning-of-line                    # Home
bindkey '^[[F'  end-of-line                          # End
bindkey '^[[3~' delete-char                          # Delete
bindkey '^[[3;5~' kill-word                          # Ctrl+Delete
bindkey '^H'    backward-kill-word                   # Ctrl+Backspace
bindkey '^[[Z'  reverse-menu-complete                # Shift+Tab
(( $+widgets[autosuggest-accept] )) && bindkey '^ ' autosuggest-accept                   # Ctrl+Space принять подсказку целиком
bindkey '^[[1;5A' up-line-or-history

# Alt+S — дописать sudo в начало строки (или в предыдущую команду, если строка пустая)
sudo-toggle() {
  [[ -z $BUFFER ]] && zle up-history
  # Shortening BUFFER already moves a cursor that was at its end, so read it first.
  local -i pos=$CURSOR
  if [[ $BUFFER == sudo\ * ]]; then BUFFER="${BUFFER#sudo }"; CURSOR=$(( pos > 5 ? pos - 5 : 0 ))
  else BUFFER="sudo $BUFFER"; CURSOR=$(( CURSOR + 5 )); fi
}
zle -N sudo-toggle; bindkey '^[s' sudo-toggle; bindkey '\e\e' sudo-toggle   # Alt+S или двойной Esc

# Ctrl+X Ctrl+E — открыть длинную команду в $EDITOR
autoload -Uz edit-command-line; zle -N edit-command-line
bindkey '^X^E' edit-command-line

# ───────────────────────── 7. FZF / ZOXIDE ──────────────────────
if command -v fzf >/dev/null; then
  # fzf restores ZLE options on exit, which fails for command-only shells.
  if [[ ! -o zle || ! -t 0 || ! -t 1 || ! -t 2 || -n ${ZSH_EXECUTION_STRING:-} ]]; then :
  # Old fzf --zsh includes unsafe completion code (CVE-2026-121717).
  elif ! is-at-least 0.76.0 "$_zpro_fzf_version"; then :
  elif _fzf_init=$(command fzf --zsh 2>/dev/null); then
    source <(print -r -- "$_fzf_init"); unset _fzf_init
  else
    _zpro_print -u2 "Не удалось загрузить сочетания клавиш fzf" "Could not load fzf key bindings"
  fi
  _fd=${commands[fd]:-${commands[fdfind]:-}}
  if [[ -n $_fd ]]; then
    export FZF_DEFAULT_COMMAND="$_fd --type f --hidden --follow --exclude .git"
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND="$_fd --type d --hidden --follow --exclude .git"
  fi
  # Палитра Nord + скруглённая рамка
  export FZF_DEFAULT_OPTS="--height=45% --layout=reverse --border=rounded --info=inline \
--bind=ctrl-/:toggle-preview \
--color=fg:#e5e9f0,bg:-1,hl:#81a1c1,fg+:#e5e9f0,bg+:#3b4252,hl+:#81a1c1 \
--color=info:#eacb8a,prompt:#bf6069,pointer:#b48dac,marker:#a3be8b,spinner:#b48dac,header:#a3be8b,border:#5e81ac"
  if [[ $_zpro_prefs[theme] == amber ]]; then
    FZF_DEFAULT_OPTS+=" --color=fg:#fff1d6,hl:#ffbb69,fg+:#fff6e6,bg+:#4a3428,hl+:#ffd68b,info:#f5bf83,prompt:#ff975c,pointer:#ffbb69,marker:#e8c77d,spinner:#ff9966,header:#e8c77d,border:#b5764c"
  fi
  if [[ -n $ZSH_PRO_PREVIEW ]]; then
    export FZF_CTRL_T_OPTS="--preview 'zsh -f \"\$ZSH_PRO_PREVIEW\" {}' --preview-window=right:55%:wrap"
  else
    unset FZF_CTRL_T_OPTS
  fi
  export FZF_ALT_C_OPTS="--preview 'ls -1 --color=always {}'"
  export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window=down:3:wrap"
  unset _fd
fi
unset _zpro_fzf_version

command -v zoxide >/dev/null && eval "$(zoxide init zsh --cmd cd)"   # умный cd: «cd proj» прыгает в самую частую папку

# ───────────────────────── 8. АЛИАСЫ ────────────────────────────
# Навигация
alias ..='cd ..'  ...='cd ../..'  ....='cd ../../..'  -- -='cd -'
alias d='dirs -v'

# ls → eza (если есть), иначе ls с цветами
if command -v eza >/dev/null; then
  alias ls='eza --group-directories-first --icons=auto'
  alias ll='eza -lah --group --header --group-directories-first --git --icons=auto --time-style=long-iso'
  alias la='eza -a --group-directories-first --icons=auto'
  alias lt='eza --tree --level=2 --icons=auto'
  alias lta='eza --tree --level=3 -a --icons=auto -I ".git|node_modules"'
elif command ls --color=auto --group-directories-first -d / >/dev/null 2>&1; then   # GNU ls
  alias ls='ls --color=auto --group-directories-first'
  alias ll='ls -lAh'  la='ls -A'
else                                                                                  # macOS / BSD ls
  alias ls='ls -G'
  alias ll='ls -lAhG'  la='ls -AG'
fi

# cat → bat
if command -v bat >/dev/null; then alias cat='bat --paging=never --style=plain'
elif command -v batcat >/dev/null; then alias cat='batcat --paging=never --style=plain'; fi

alias grep='grep --color=auto'  egrep='grep -E --color=auto'
alias df='df -hT'  du='du -h'  free='free -h'
alias ip='ip -c=auto'  diff='diff --color=auto'
alias cp='cp -iv'  mv='mv -iv'  mkdir='mkdir -pv'
alias h='history 1'  hg='history 1 | grep -i'
alias c='clear'  q='exit'
alias path='print -l $path'
alias now='date +"%Y-%m-%d %H:%M:%S"'
alias myip='curl -s https://ifconfig.me; echo'
alias ports='ss -tulpn'
alias reload='exec zsh'                      # перезапуск оболочки
alias zshrc='_zpro_edit "${ZDOTDIR:-$HOME}/.zshrc.local"'

# Git
alias g='git'  gs='git status -sb'  ga='git add'  gaa='git add -A'
alias gc='git commit -v'  gcm='git commit -m'  gca='git commit --amend'
alias gd='git diff'  gds='git diff --staged'
alias gl='git log --oneline --graph --decorate -20'  gla='git log --oneline --graph --decorate --all'
alias gp='git push'  gpl='git pull --rebase --autostash'  gf='git fetch --all --prune'
alias gco='git checkout'  gsw='git switch'  gb='git branch -vv'
alias gst='git stash'  gstp='git stash pop'

# Docker
alias dk='docker'  dps='docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
alias dpa='docker ps -a'  dim='docker images'
alias dc='docker compose'  dcu='docker compose up -d'  dcd='docker compose down'
alias dcl='docker compose logs -f --tail=100'  dcr='docker compose restart'

# systemd / логи
alias sc='sudo systemctl'  scs='systemctl status'  scu='systemctl --user'
alias jc='journalctl -e'  jcf='journalctl -f'  jcu='journalctl -u'
# Подготовить предыдущую команду перед запуском с sudo.
typeset -g _PREV_CMD=""
_please_preexec() {
  if [[ ${_zpro_private:-0} == 1 ]]; then _PREV_CMD=''; return 0; fi
  [[ $1 == please || $1 == please\ * ]] && return 0
  _PREV_CMD=""
  [[ $1 != ' '* && $1 != *$'\n'* ]] && (( $+functions[_hist_is_secret] )) && ! _hist_is_secret "$1" && _PREV_CMD=$1
  return 0
}
preexec_functions+=(_please_preexec)
please() {
  [[ -n $_PREV_CMD ]] || { _zpro_print "please: ещё нет предыдущей команды" "please: no previous command"; return 1; }
  print -rz -- "sudo $_PREV_CMD"
}

# Пакеты
if   command -v apt    >/dev/null; then alias upd='sudo apt update && sudo apt full-upgrade -y && sudo apt autoremove -y'  ins='sudo apt install'
elif command -v dnf    >/dev/null; then alias upd='sudo dnf upgrade -y'  ins='sudo dnf install'
elif command -v pacman >/dev/null; then alias upd='sudo pacman -Syu'     ins='sudo pacman -S'
fi

# Глобальные алиасы (работают в любом месте строки):  ps aux G nginx


# ───────────────────────── 9. ФУНКЦИИ ───────────────────────────
mkcd()  { mkdir -p -- "$1" && cd -- "$1"; }                       # создать папку и зайти
up() {
  local n=${1:-1} i
  [[ $n == <1-100> ]] || { print -u2 'up: 1..100'; return 2; }
  local destination=.
  for ((i=0;i<n;i++)); do destination+=/..; done
  cd -- "$destination"
}
bak() {
  (( $# == 1 )) && [[ -e $1 || -L $1 ]] || return 2
  # Put the copy beside the directory, also for names such as dir/ and "."
  local src=$1 dir
  while [[ $src == ?*/ ]]; do src=${src%/}; done
  [[ ${src:t} == (.|..) ]] && src=${src:a}
  [[ $src != / ]] || return 2
  dir=$(mktemp -d -- "$src.bak-XXXXXXXX") || return 1
  cp -a -- "$1" "$dir/" && print -r -- "$dir"
}
serve() {
  local host=127.0.0.1
  if [[ $1 == --lan ]]; then host=0.0.0.0; shift; fi
  local port=${1:-8000}
  (( $# <= 1 )) && [[ $port == <1-65535> ]] || { print -u2 'serve [--lan] [1..65535]'; return 2; }
  command python3 -m http.server --bind "$host" "$port"
}
psg() {
  [[ -n $1 ]] || return 1
  ps aux | NEEDLE="$1" awk 'index(tolower($0),tolower(ENVIRON["NEEDLE"]))'
}
killp() {
  local sig=${1:--15} selection
  sig=${sig#-}; [[ $sig =~ '^([1-9][0-9]?|[A-Z]+)$' ]] || return 2
  kill -l "$sig" >/dev/null 2>&1 || return 2
  selection=$(ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | fzf --header-lines=1 -m) || return 1
  local -a pids; pids=( ${(@f)"$(print -r -- "$selection" | awk '$1+0>1 {print $1}')"} )
  (( $#pids )) || return 1
  print -r -- "$selection"; _ask "Отправить SIG$sig?" "Send SIG$sig?" || return 1
  kill "-$sig" "$pids[@]"
}
fkill() { killp "$@"; }
_zpro_web_text() {
  setopt localoptions pipefail
  curl -fgsSL --max-time 15 --proto '=https' --proto-redir '=https' -- "$1" | LC_ALL=C tr -d '\000-\010\013-\037\177'
}
cheat() { _zpro_web_text "https://cheat.sh/$1"; }
weather() {
  emulate -L zsh
  setopt extendedglob nomultibyte             # кодируем байты, а не символы
  local place="$*" MATCH MBEGIN MEND
  place=${${place// /+}//(#m)[^A-Za-z0-9._\~:@,+\/-]/%${(l:2::0:)$(( [##16] #MATCH ))}}
  _zpro_web_text "https://wttr.in/$place?lang=ru&format=3"
}

extract() (
  emulate -L zsh
  setopt pipefail
  if [[ $1 != --safe ]]; then _zpro_extract_here "$@"; return; fi
  shift
  (( $# == 1 )) && [[ -f $1 ]] || { _zpro_print -u2 'extract [--safe] файл' "extract [--safe] file"; return 2; }
  local archive=${1:A} dir tmp
  dir=$(mktemp -d -- "./${1:t}.unpacked-XXXXXXXX") || return 1
  trap '[[ -z $dir ]] || command rm -rf -- "$dir"' EXIT
  local check='/(^|\/)\.\.(\/|$)|^\/|[\\[:cntrl:]]/ {exit 1}'
  case $archive in
    *.tar|*.tar.*|*.tbz2|*.tgz|*.txz)
      LC_ALL=C tar -tf "$archive" | LC_ALL=C awk "$check" || return 1
      LC_ALL=C tar -tvf "$archive" | LC_ALL=C awk '!/^[d-]/ {exit 1}' || return 1
      tar --no-same-owner --no-same-permissions -xf "$archive" -C "$dir" || return 1 ;;
    *.zip)
      unzip -Z1 "$archive" | LC_ALL=C awk "$check" || return 1
      unzip -Z -l "$archive" | LC_ALL=C awk '/^[lbcps]/ {exit 1}' || return 1
      unzip -q "$archive" -d "$dir" || return 1 ;;
    *.gz|*.bz2|*.xz)
      local decoder; case $archive in *.gz) decoder=gzip;; *.bz2) decoder=bzip2;; *.xz) decoder=xz;; esac
      "$decoder" -dc -- "$archive" > "$dir/${archive:t:r}" || return 1 ;;
    *) _zpro_print -u2 'Безопасная распаковка поддерживает tar, zip и однопоточное сжатие' "Safe extraction supports tar, zip and single-stream compression"; return 2 ;;
  esac
  print -r -- "$dir"; dir=""
)
_zpro_extract_here() {
  [[ -f $1 ]] || { _zpro_print "extract: '$1' не файл" "extract: '$1' is not a file"; return 1; }
  case "$1" in
    *.tar.bz2|*.tbz2) tar xjf "$1" ;;  *.tar.gz|*.tgz) tar xzf "$1" ;;
    *.tar.xz|*.txz)   tar xJf "$1" ;;  *.tar.zst)      tar --zstd -xf "$1" ;;
    *.tar)  tar xf "$1" ;;  *.zip) unzip "$1" ;;  *.7z) 7z x "$1" ;;
    *.gz)   gunzip "$1" ;;  *.bz2) bunzip2 "$1" ;;  *.xz) unxz "$1" ;;
    *.rar)  unrar x "$1" ;; *) _zpro_print "extract: неизвестный формат '$1'" "extract: unknown format '$1'"; return 1 ;;
  esac
}

# fcd — интерактивно выбрать папку и перейти;  fe — выбрать файл и открыть в редакторе
_zpro_select_path() {
  local kind=$1
  local -a preview
  [[ $kind == f && -n $ZSH_PRO_PREVIEW ]] && preview=(--preview 'zsh -f "$ZSH_PRO_PREVIEW" {}')
  find . -name .git -prune -o -type "$kind" -print0 | fzf --read0 --print0 "${preview[@]}"
}
fcd() {
  local d
  IFS= read -r -d '' d < <(_zpro_select_path d) && cd -- "$d"
}
fe() {
  local f
  IFS= read -r -d '' f < <(_zpro_select_path f) && _zpro_edit "$f"
}

# fgb — переключение git-ветки через fzf
fgb() {
  local ref
  ref=$(git for-each-ref --format='%(if)%(symref)%(then)%(else)%(refname)%(end)' refs/heads refs/remotes | sed '/^$/d' | fzf) || return 1
  case $ref in
    refs/heads/*) git switch -- "${ref#refs/heads/}";;
    refs/remotes/*) git switch --track -- "${ref#refs/remotes/}";;
    *) return 1;;
  esac
}

# Цветные man-страницы
export MANPAGER="${MANPAGER:-less -R}"        # --use-color нет в less < 581 (Ubuntu 20.04) — man бы не открывался
export LESS_TERMCAP_mb=$'\e[1;31m' LESS_TERMCAP_md=$'\e[1;36m' LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_so=$'\e[1;44;33m' LESS_TERMCAP_se=$'\e[0m' LESS_TERMCAP_us=$'\e[1;32m' LESS_TERMCAP_ue=$'\e[0m'

# ───────── Цветной вывод: bat для man/--help/логов, grc для утилит ─────────
_bat=${commands[bat]:-${commands[batcat]:-}}
if [[ -n $_bat ]]; then
  export BAT_THEME="${BAT_THEME:-Nord}"
  export COLORTERM="${COLORTERM:-truecolor}"
  [[ $MANPAGER != "less -R" ]] || export MANPAGER="sh -c 'col -bx | $_bat --language=man --style=plain'"
  export MANROFFOPT="-c"
  # help git  /  help docker — справка в цвете (функция объявлена ДО глобального алиаса)
  help()    { "$@" --help 2>&1 | "$_bat" --language=help --style=plain --paging=auto; }
  tailf()   { tail -f "$@" | "$_bat" --paging=never --language=log; }     # tailf /var/log/syslog
  batdiff() {
    setopt localoptions pipefail
    git diff --name-only -z --relative --diff-filter=d |
      xargs -0 sh -c 'test "$#" -eq 0 || exec "$0" --diff -- "$@"' "$_bat"
  }
fi

# grc раскрашивает ping, ss, df, ps, dig и т.д. Только когда вывод идёт в терминал —
# в пайпах и скриптах команды работают как обычно. Интерактивные (docker, systemctl) не трогаем.
if command -v grc >/dev/null; then
  for _c in ping traceroute netstat ss ps df du free mount findmnt lsblk lsof dig ifconfig \
            stat uptime w who last nmap whois sysctl iptables blkid fdisk lspci tcpdump; do
    command -v "$_c" >/dev/null || continue
    _real="${aliases[$_c]:-$_c}"          # сохраняем уже заданные флаги (df -hT и т.п.)
    unalias "$_c" 2>/dev/null
    eval "$_c() { if [[ -t 1 ]]; then command grc --colour=auto --stderr --stdout ${_real} \"\$@\"; else command $_c \"\$@\"; fi; }"   # в пайпах/скриптах — чистая команда без добавленных флагов
  done
  unset _c _real
fi

# ───────── Библиотека готовых команд ─────────
# Ctrl+G — выбрать через fzf и вставить в строку (ничего не выполняется, можно поправить HOST/URL/DIR)
# cmd — то же из командной строки;  cmd <Tab> — список;  свои добавляй в ~/.zshrc.local:
#   ZSH_SNIPPETS[my_key]="команда"
typeset -gA ZSH_SNIPPETS
ZSH_SNIPPETS=(
  top_cpu        "ps --sort=-%cpu -eo user,pid,ppid,state,comm | head -n 6"
  top_mem        "ps --sort=-%mem -eo user,pid,ppid,state,comm | head -n 6"
  zombies        "ps -eo user,pid,ppid,state,comm | awk '\$4==\"Z\"'"
  disk_top20     "du -xh / 2>/dev/null | sort -rh | head -n 20"
  disk_over80    "command df -hP | awk '\$5+0>=80 {print \$6, \$5}'"
  big_files      "find . -type f -size +100M -exec ls -lh {} + 2>/dev/null"
  port_who       "sudo lsof -i :PORT"
  ports_listen   "sudo ss -tulpn"
  cert_check     "echo | openssl s_client -connect HOST:443 -servername HOST 2>/dev/null | openssl x509 -noout -subject -dates"
  curl_timing    "curl -o /dev/null -s -w 'dns %{time_namelookup}s connect %{time_connect}s tls %{time_appconnect}s ttfb %{time_starttransfer}s total %{time_total}s\n' URL"
  journal_errors "journalctl -p err -b --no-pager | tail -n 50"
  journal_vacuum "sudo journalctl --vacuum-size=500M"
  git_undo       "git reset --soft HEAD~1"
  git_prune_br   "git branch --merged | grep -vE '^\*|main|master|develop' | xargs -r git branch -d"
  git_who        "git shortlog -sn --no-merges"
  docker_clean   "docker system prune -af --volumes"
  docker_stats   "docker stats --no-stream"
  docker_ips     "docker inspect -f '{{.Name}} {{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' \$(docker ps -q)"
  ssh_keygen     "ssh-keygen -t ed25519 -C \"\$(whoami)@\$(hostname)\""
  rsync_push     "rsync -avzh --progress ./ user@host:/path/"
  tar_pack       "tar czf archive.tar.gz DIR/"
)

cmd() {
  local key="$1" k v
  if [[ -z $key ]]; then
    if command -v fzf >/dev/null; then
      key=$(for k v in "${(@kv)ZSH_SNIPPETS}"; do printf '%-16s %s\n' "$k" "$v"; done | sort \
            | fzf --prompt='snippet> ' --preview 'echo {}' --preview-window=down:3:wrap | awk '{print $1}') || return
      [[ -z $key ]] && return
    else
      printf '%-16s %s\n' "${(@kv)ZSH_SNIPPETS}" | sort; return
    fi
  fi
  [[ -n ${ZSH_SNIPPETS[$key]} ]] || { _zpro_print "cmd: нет сниппета '$key'" "cmd: no snippet named '$key'"; return 1; }
  print -zr -- "${ZSH_SNIPPETS[$key]}"        # кладём в строку ввода, не выполняем
}
_cmd_snip() { compadd -- "${(@k)ZSH_SNIPPETS}"; }
compdef _cmd_snip cmd

snippet-widget() {
  local sel k v tab=$'\t'
  sel=$(for k v in "${(@kv)ZSH_SNIPPETS}"; do printf '%s\t%s\n' "$k" "$v"; done | sort \
        | fzf --delimiter='\t' --prompt='snippet> ' --preview-window=down:3:wrap --preview 'echo {2}') || { zle reset-prompt; return; }
  [[ -n $sel ]] && LBUFFER+="${sel#*$tab}"
  zle reset-prompt
}
zle -N snippet-widget; bindkey '^G' snippet-widget

# ───────── tmux и kubectl (если установлены) ─────────
command -v tmux >/dev/null && alias t='tmux attach -t work 2>/dev/null || tmux new -s work'
if command -v kubectl >/dev/null; then
  source <(kubectl completion zsh)
  alias k='kubectl' kgp='kubectl get pods' kgs='kubectl get svc' kgn='kubectl get nodes' \
        kl='kubectl logs -f' kd='kubectl describe' kx='kubectl config use-context'
  compdef k=kubectl
fi

# Шпаргалка по всему настроенному
zhelp() {
  local b=$'\e[1m' y=$'\e[33m' c=$'\e[36m' r=$'\e[0m'
  if [[ $_zpro_lang == en ]]; then
    command cat <<EOF
${b}${y}═══ ZSH QUICK REFERENCE ═══${r}

${c}zdoctor${r}       Check profile and plugins      ${c}zprivate on|off${r}  Pause or resume history

${b}Shortcuts${r}
${c}Ctrl+R${r}        Search history (fzf)          ${c}Ctrl+T${r}     Insert file path with preview
${c}Alt+C${r}         Change directory              ${c}Tab${r}        Completion menu (fzf-tab)
${c}↑ / ↓${r}         Search history by prefix      ${c}Ctrl+Space${r} Accept suggestion
${c}→ / End${r}       Accept suggestion             ${c}Alt+S${r}      Toggle sudo
${c}Ctrl+←/→${r}      Move by word                  ${c}Ctrl+W/U/K${r} Delete word / to start / to end
${c}Ctrl+X Ctrl+E${r} Edit line in editor           ${c}Ctrl+/${r}     Toggle fzf preview
${c}Ctrl+G${r}        Command snippets              ${c}Esc Esc${r}    Toggle sudo

${b}Navigation${r}
${c}cd word${r}       Jump with zoxide              ${c}cdi${r}        Pick a frequent directory
${c}..  ...  -${r}    Up / up twice / back          ${c}up 3${r}       Go up three levels
${c}mkcd dir${r}      Create and enter directory    ${c}fcd${r}        Pick a directory with fzf
${c}d${r}             Directory stack (then cd -2)

${b}Files${r}     ll la lt lta (eza) · fe find and open · bak f dated backup
          extract a.tgz unpack · serve 8080 share this directory over HTTP
${b}Git${r}       gs gd gds ga gaa gc gcm gca gl gla gp gpl gf gco gsw gb gst gstp · fgb switch branch
${b}System${r}    sc scs jc jcf jcu ports myip upd ins killp please · psg name find process
${b}Tools${r}     reload restart zsh · zshrc edit settings · cheat tar · weather
${b}Display${r}   help git colored help · tailf file colored logs · t tmux work session
${b}Snippets${r}  Ctrl+G or cmd + Tab (disk_top20, port_who, cert_check, git_undo …)

${b}${y}── Pro modules ──${r}   ${c}Alt+/${r} Search all commands and shortcuts
${b}Guard${r}     For risky commands the first Enter warns, the second runs the command
          guard test 'cmd' · guard off/on · prod on/off strict mode and PROD badge
${b}History${r}   Alt+R current project · hist -a all projects · filters likely secrets
${b}Folders${r}   On cd, activate venv, show Git status and list files
${b}Server${r}    sysbrief summary at SSH login · netcheck host DNS/port/TLS/HTTP · killport 8080
${b}SSH${r}       sshf pick host · sshm host remote tmux · devsetup ssh
${b}Git${r}       gstandup recent work · gteam stats · gfix fixup commit · devsetup git
${b}Work${r}      note "…" / notes · remind 10m "…" · notifications for commands over 30 s
${b}Clipboard${r} cmd | clip (also over SSH) · copypath · copylast · Ctrl+X Y copy line
${b}Menus${r}     zproject · zgit · zports · zdocker · zlogs · zssh
${b}Settings${r}  ztheme [nord|amber] · zbackup [new-file]
${b}Speed${r}     zshtime · zshprof
${b}Language${r}  zlang en / zlang ru · restart with exec zsh
${c}zconfig${r}   Edit settings · zupdate --check · zupdate · zupdate --rollback
${b}Global aliases (ZSH_GLOBAL_ALIASES=1)${r}  ps aux G nginx  |  cmd L  |  cmd W  |  curl url J
EOF
    return
  fi
  command cat <<EOF
${b}${y}═══ ШПАРГАЛКА ZSH ═══${r}

${b}Клавиши${r}
  ${c}zdoctor${r}       проверка профиля и плагинов    ${c}zprivate on|off${r}  пауза и возврат истории
  ${c}Ctrl+R${r}        поиск по истории (fzf)         ${c}Ctrl+T${r}   вставить файл (fzf + превью)
  ${c}Alt+C${r}         перейти в папку (fzf)          ${c}Tab${r}      меню автодополнения (fzf-tab)
  ${c}↑ / ↓${r}         история по набранному началу   ${c}Ctrl+Space${r} принять серую подсказку
  ${c}→ / End${r}       принять подсказку              ${c}Alt+S${r}    добавить/убрать sudo
  ${c}Ctrl+←/→${r}      прыжок по словам               ${c}Ctrl+W/U/K${r} удалить слово / до начала / до конца
  ${c}Ctrl+X Ctrl+E${r} открыть строку в редакторе     ${c}Ctrl+/${r}   вкл/выкл превью в fzf
  ${c}Ctrl+G${r}        библиотека готовых команд      ${c}Esc Esc${r}  то же, что Alt+S (sudo)

${b}Навигация${r}
  ${c}cd слово${r}      zoxide: прыжок в частую папку  ${c}cdi${r}      выбор из частых папок
  ${c}..  ...  -${r}    вверх / вверх×2 / назад        ${c}up 3${r}     вверх на 3 уровня
  ${c}mkcd dir${r}      создать и зайти                ${c}fcd${r}      выбрать папку через fzf
  ${c}d${r}             стек папок (потом  cd -2)

${b}Файлы${r}
  ${c}ll la lt lta${r}  списки (eza)    ${c}fe${r} найти и открыть файл    ${c}bak f${r} бэкап с датой
  ${c}extract a.tgz${r} распаковать что угодно    ${c}serve 8080${r} раздать папку по HTTP

${b}Git${r}   gs gd gds ga gaa gc gcm gca gl gla gp gpl gf gco gsw gb gst gstp   ${c}fgb${r} выбор ветки
${b}Docker${r} dk dps dpa dim dc dcu dcd dcl dcr
${b}Система${r} sc scs jc jcf jcu ports myip upd ins killp please   ${c}psg имя${r} найти процесс
${b}Прочее${r}  reload (перезапуск zsh)  zshrc (правка конфига)  cheat tar  weather
${b}Цвет и справка${r}  ${c}help git${r} цветная справка   ${c}tailf файл${r} цветные логи   ${c}t${r} tmux-сессия «work»
${b}Сниппеты${r}  ${c}Ctrl+G${r} или ${c}cmd${r} + Tab — готовые команды (disk_top20, port_who, cert_check, git_undo …)

${b}${y}── Модули pro ──${r}   ${c}Alt+/${r} — палитра: ВСЕ команды и клавиши с поиском
${b}Защита${r}   опасная команда (rm -rf /, push --force, DROP TABLE…) — первый Enter предупреждает, второй выполняет
         ${c}guard test 'cmd'${r} проверить · ${c}guard off/on${r} · ${c}prod on/off${r} строгий режим + плашка PROD
${b}История${r}  ${c}Alt+R${r} команды ЭТОГО проекта · ${c}hist -a${r} по всем · пароли/токены в историю не пишутся
${b}Папки${r}    при cd: авто-venv, сводка git-репозитория (ветка ↑↓ ±), список файлов
${b}Сервер${r}   ${c}sysbrief${r} сводка (сама при входе по SSH) · ${c}netcheck host${r} DNS/порт/TLS/HTTP · ${c}killport 8080${r}
${b}SSH${r}      ${c}sshf${r} выбор хоста · ${c}sshm host${r} сразу в tmux на сервере · ${c}devsetup ssh${r}
${b}Git${r}      ${c}gstandup${r} что делал вчера во всех репо · ${c}gteam${r} статистика · ${c}gfix${r} fixup старого коммита · ${c}devsetup git${r}
${b}Работа${r}   ${c}note "…"${r}/${c}notes${r} заметки · ${c}remind 10m "…"${r} · уведомление после команд дольше 30 с
${b}Буфер${r}    ${c}cmd | clip${r} (и по SSH) · ${c}copypath${r} · ${c}copylast${r} · ${c}Ctrl+X Y${r} копировать строку
${b}Скорость${r} ${c}zshtime${r} · ${c}zshprof${r}
${b}Язык${r}     zlang ru / zlang en · перезапуск через exec zsh
${b}Меню${r}      zproject · zgit · zports · zdocker · zlogs · zssh
${b}Профиль${r}   ztheme [nord|amber] · zbackup [новый-файл]
${c}zconfig${r}   Настройки · zupdate --check · zupdate · zupdate --rollback
${b}Глобальные алиасы (ZSH_GLOBAL_ALIASES=1)${r}: ps aux ${c}G${r} nginx  |  cmd ${c}L${r}  |  cmd ${c}W${r}  |  curl url ${c}J${r}
EOF
}

# ───────────────────────── 9b. МОДУЛИ  ~/.zsh/pro/*.zsh ─────────
# Защита от опасных команд, история по проектам, сводка сервера, заметки,
# SSH/git-помощники, буфер обмена, палитра команд (Alt+/).
# Грузятся по порядку имён. Не нужен модуль — переименуй файл (20-history.zsh.off) или удали.
if _zpro_trusted_path "$ZSH_DIR/pro/00-core.zsh" && zmodload zsh/datetime && zmodload zsh/system; then
  for _f in "$ZSH_DIR"/pro/*.zsh(N); do
    _zpro_trusted_path "$_f" || continue
    if [[ -L $_f && -f $ZSH_PLUGINS/pro/${_f:t} && ${_f:A:h:h} == "$ZSH_DIR"/zsh-pro-vendor/release.* ]]; then
      source "$ZSH_PLUGINS/pro/${_f:t}"
    else source "$_f"; fi
  done
else _zpro_print -u2 'zsh-pro: модули требуют 00-core.zsh, zsh/datetime и zsh/system' "zsh-pro: modules require 00-core.zsh, zsh/datetime and zsh/system"; fi
unset _f _zpro_source

# ───────────────────────── 10. ПОДСКАЗКА (PROMPT) ───────────────
_starship=${commands[starship]:-}
if (( EUID == 0 )) && [[ -x /usr/bin/starship ]]; then _starship=/usr/bin/starship; fi
if [[ -n $_starship ]]; then
  _zpro_config="${XDG_CONFIG_HOME:-$HOME/.config}/starship.toml"
  # A shell started by an older profile may inherit its generation-specific path.
  if [[ ${STARSHIP_CONFIG:-} == "$ZSH_DIR"/zsh-pro-vendor/release.[[:alnum:]]##/starship.toml ]]; then
    STARSHIP_CONFIG=$_zpro_config
  fi
  export STARSHIP_CONFIG="${STARSHIP_CONFIG:-$_zpro_config}"
  unset _zpro_config
  eval "$("$_starship" init zsh)"
else
  # Запасной вариант без внешних программ
  autoload -Uz vcs_info; precmd() { vcs_info }
  zstyle ':vcs_info:git:*' formats ' %F{magenta}(%b)%f'
  setopt PROMPT_SUBST
  PROMPT='%(!.%F{red}%B⚡ %n%b.%F{green}%n)${SSH_CONNECTION:+@%m}%f %F{blue}%~%f${vcs_info_msg_0_} %(?.%F{green}.%F{red})❯%f '
fi

unset _starship

# Заголовок окна терминала = текущая папка
precmd_title() {
  local title="${(%):-%n@%m: %~}"
  printf '\e]0;%s\a' "${title//[[:cntrl:]]/}"
}
precmd_functions+=(precmd_title)

# Keep spacing outside the editable prompt so ZLE can reflow it on resize.
_zpro_reserve_rows() {
  local rows=${ZSH_PRO_BOTTOM_MARGIN:-2}
  [[ $rows == [0-5] ]] || rows=2
  (( rows < LINES - 1 )) || rows=$(( LINES - 2 ))
  (( rows > 0 )) || return 0
  repeat $rows print
  repeat $rows print -rn -- "$terminfo[cuu1]"
}
_zpro_prompt_margin() {
  [[ -o zle && -t 0 && -t 1 && $TERM != dumb && $LINES -gt 2 ]] || return 0
  _zpro_width=$COLUMNS
  _zpro_input_cells=0
  _zpro_at_end=1
  unset _zpro_prompt_cells _zpro_left _zpro_right
  _zpro_last_size="$COLUMNS $LINES"
  _zpro_ready_width=$COLUMNS
  _zpro_wakeup=0
  local up=${terminfo[cuu1]:-}
  [[ -n $up ]] || return 0
  # PROMPT_SP probes for partial output with a screenful of spaces and CR.
  # Erase those cells before the newline so terminal reflow keeps this row empty.
  print -rn -- "${terminfo[el]:-}"
  if (( $+functions[prompt_starship_precmd] )); then print; fi
  _zpro_reserve_rows
  return 0
}
zmodload zsh/terminfo 2>/dev/null && precmd_functions+=(_zpro_prompt_margin)

# Leaving ZLE between empty lines briefly turns tty echo back on. A second
# Return during Starship startup would then insert a newline of its own.
# Finish the visible line and redraw the same prompt inside the editor.
_zpro_empty_prompt() {
  [[ -t 2 && $TERM != dumb && $LINES -gt 2 && -n ${terminfo[cuu1]:-} &&
     -z $PREDISPLAY && -z $POSTDISPLAY && -o transientrprompt ]] || return 1
  (( $+functions[prompt_starship_precmd] )) || return 1
  zle -I || return 1
  print >&2
  _zpro_reserve_rows >&2
  zle -R
  return 0
}

# VTE and tmux rewrap the text before ZLE moves up by the old row count.
# Compensate during prompt expansion, before ZLE can overwrite previous output.
if (( $+functions[prompt_starship_precmd] )) && [[ -o zle && -t 2 && -n ${terminfo[cuu1]:-} &&
      -n ${VTE_VERSION:-}${PTYXIS_PROFILE:-}${PTYXIS_VERSION:-}${TMUX:-} ]]; then
  _zpro_measure_prompt() {
    # Ignore Starship's zero-width colour escapes and count %% as one cell.
    local visible=${1//\%\{[^\%]#\%\}/}
    visible=${visible//\%\%/\%}
    [[ $visible != *$'\n'* ]] || return 1
    REPLY=${(m)#visible}
  }
  _zpro_track_cursor() {
    local -i prev=$_zpro_input_cells REPLY
    _zpro_input_cells=-1
    [[ $CONTEXT == start && -z $PREDISPLAY && $LBUFFER != *[[:cntrl:]]* ]] || return 0
    if (( ! ${+_zpro_prompt_cells} )); then
      _zpro_measure_prompt "$_zpro_left" || return 0
      _zpro_prompt_cells=$REPLY
    fi
    _zpro_input_cells=${(m)#LBUFFER}
    _zpro_at_end=$(( CURSOR == $#BUFFER && ! $#POSTDISPLAY ))
    # Incremental editing can leave a hard line break in tmux. Redisplay
    # once on entering a new row so that the pane can rewrap the whole input.
    if [[ -n $TMUX ]] && (( COLUMNS > 0 && prev >= 0 &&
        (_zpro_prompt_cells + _zpro_input_cells - 1) / COLUMNS > (_zpro_prompt_cells + prev - 1) / COLUMNS )); then
      zle .redisplay
    fi
    return 0
  }
  _zpro_reflow() {
    (( _zpro_width > 0 && COLUMNS > 0 && _zpro_input_cells >= 0 )) || return 0
    local -i REPLY
    _zpro_measure_prompt "$_zpro_left" || return 0
    local -i cells=$(( REPLY + _zpro_input_cells ))
    (( cells / _zpro_width < LINES && cells / COLUMNS < LINES )) || return 0
    local -i delta=$(( cells / COLUMNS - cells / _zpro_width ))
    if [[ -n $TMUX && -n $TMUX_PANE ]]; then
      # At a wrap boundary tmux can leave the cursor just beyond the
      # last cell (pending wrap) or already on a separate blank row.
      if (( cells && (cells % _zpro_width == 0 || cells % COLUMNS == 0 || (cells + 1) % COLUMNS == 0) )); then
        local column=$(command tmux display-message -t "$TMUX_PANE" -p '#{cursor_x}' 2>/dev/null)
        # A pending wrap belongs to the last printed row on both sides of
        # the resize. Do not shift up on shrink or down again on expansion.
        if (( cells % COLUMNS == 0 )) && [[ $column == "$COLUMNS" ]]; then
          (( --delta ))
        fi
        # When the input exactly fills the narrower row, tmux can wrap the
        # old right prompt onto the next line. Clear that tail before moving
        # up, or it can pull the cursor off the empty row on expansion.
        if (( _zpro_at_end && delta > 0 && cells % COLUMNS == 0 )) && [[ $column == 0 ]]; then
          print -rn -- "${terminfo[el]:-}" >&2
        fi
        if (( cells % _zpro_width == 0 )) && [[ $column == 0 || $column == "$(( cells % COLUMNS ))" ]]; then
          (( ++delta ))
        elif (( (cells + 1) % COLUMNS == 0 )) && [[ $column == 0 ]]; then
          (( ++delta ))
        fi
      fi
    elif (( _zpro_at_end && cells && cells % COLUMNS == 0 )); then
      # VTE keeps a cursor just past the last printed cell on the preceding
      # row when there was no room for a right prompt.
      _zpro_measure_prompt "$_zpro_right" || return 0
      if (( cells + REPLY + ${ZLE_RPROMPT_INDENT:-1} >= _zpro_width )); then (( --delta )); fi
    fi
    if (( delta > 0 )); then repeat $delta print -rn -- "$terminfo[cuu1]" >&2
    elif (( delta < 0 )); then repeat $((-delta)) print >&2; fi
  }
  autoload -Uz add-zle-hook-widget
  add-zle-hook-widget line-pre-redraw _zpro_track_cursor
  # Only run the correction on a width change. Remember the new width and
  # the rendered left prompt without invoking Starship a second time.
  if [[ -z $TMUX && -t 0 && -t 1 && $TERM != dumb && -z ${functions[TRAPWINCH]-} &&
        $(trap) != *WINCH* ]] && zmodload zsh/zselect && zmodload zsh/datetime; then
    # While VTE is rewrapping, a clock at the old width can turn into an extra
    # row. Reuse the left prompt during the drag, restore the clock after it.
    PROMPT='${${_zpro_width:#$COLUMNS}:+${${_zpro_input_cells:#0}:+$(_zpro_reflow)}}${${_zpro_width::=$COLUMNS}:+}${_zpro_left:='"$PROMPT"'}'
    RPROMPT='${${(M)_zpro_ready_width:#$COLUMNS}:+${_zpro_right:='"$RPROMPT"'}}'
    TRAPWINCH() {
      zle || return 0
      local -F now=$EPOCHREALTIME
      if [[ $_zpro_last_size != "$COLUMNS $LINES" ]]; then
        _zpro_last_size="$COLUMNS $LINES"
        _zpro_ready_width=0
        _zpro_changed=$now
      elif (( _zpro_ready_width == COLUMNS )); then
        return 0
      elif (( now - _zpro_changed >= 0.095 )); then
        _zpro_ready_width=$COLUMNS
        unset _zpro_right
        _zpro_reserve_rows >&2
        zle reset-prompt
        return 0
      fi
      # Wake a blocked editor even if no key is pressed. Allow for coalesced
      # resize signals without starting a timer for every pixel of the drag.
      (( now < _zpro_wakeup )) && return 0
      _zpro_wakeup=$(( now + 0.07 ))
      (zselect -t 10; kill -WINCH $$ 2>/dev/null) &!
      return 0
    }
  else
    PROMPT='${${_zpro_width:#$COLUMNS}:+$(_zpro_reflow)}${${_zpro_width::=$COLUMNS}:+}${_zpro_left::='"$PROMPT"'}'
    RPROMPT='${_zpro_right::='"$RPROMPT"'}'
  fi
fi

for _zpro_name in ${(k)aliases}; do
  if (( ${+_zpro_initial_aliases[$_zpro_name]} )); then aliases[$_zpro_name]=${_zpro_initial_aliases[$_zpro_name]}
  elif [[ ${ZSH_PRO_ALIASES:-1} != 1 ]]; then unalias -- "$_zpro_name"; fi
done
[[ $_zpro_alias_option == on ]] && setopt aliases
unset _zpro_initial_aliases _zpro_alias_option _zpro_name

# ───────────────────────── 11. ЛОКАЛЬНЫЕ ПРАВКИ ─────────────────
_zpro_trusted_path "${ZDOTDIR:-$HOME}/.zshrc.local" && source "${ZDOTDIR:-$HOME}/.zshrc.local"
if [[ $ZSH_GLOBAL_ALIASES == 1 ]]; then
  alias -g G='| grep -i' L='| less' H='| head' T='| tail' W='| wc -l' J='| jq .'
fi

# Плашка «кто я» для промпта — её рисует starship.toml (env_var ZSH_WHO_ROOT / ZSH_WHO_USER):
#   root → красная «⚡ root»,  обычный пользователь → тёмная « user».
#   Имя хоста добавляется само по SSH (чтобы не перепутать машины); всегда — ZSH_PROMPT_HOST=1 в ~/.zshrc.local.
# Считаем ПОСЛЕ ~/.zshrc.local, чтобы работал ZSH_PROMPT_HOST.
() {
  local who="${(%):-%n}"
  [[ -n $ZSH_PROMPT_HOST || -n $SSH_CONNECTION || -n $SSH_TTY ]] && who+="@${(%):-%m}"
  if (( EUID == 0 )); then
    export ZSH_WHO_ROOT="⚡ $who"; unset ZSH_WHO_USER
  else
    export ZSH_WHO_USER=" $who"; unset ZSH_WHO_ROOT
  fi
}

# ───────────────────────── 12. ЗАПУСК (после .zshrc.local) ──────
# (сводка сервера при входе по SSH показывается модулем 40-sys; отключить: ZSH_NO_BRIEF=1)
# Авто-вход в tmux-сессию «work» при SSH-подключении (включить: ZSH_AUTO_TMUX=1 в ~/.zshrc.local).
# Оборвалась связь — работа не потеряна: после входа окажешься в той же сессии.
if [[ -n $ZSH_AUTO_TMUX && -n $SSH_CONNECTION && -z $TMUX ]] && (( $+commands[tmux] )); then
  exec tmux new-session -A -s work
fi

[[ -n $ZSH_PROFILE ]] && zprof

return 0

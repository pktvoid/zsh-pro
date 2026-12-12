# ╔══════════════════════════════════════════════════════════════╗
# ║  ~/.zshrc — чистый zsh без oh-my-zsh                         ║
# ║  Справка по всему, что настроено: набери  zhelp              ║
# ║  Личные правки пиши в ~/.zshrc.local (он не перетрётся)      ║
# ╚══════════════════════════════════════════════════════════════╝

# Не продолжаем в неинтерактивных оболочках (scp, rsync и т.п.)
[[ $- != *i* ]] && return
[[ -n ${_ZPRO_LOADED:-} ]] && return 0
typeset -g _ZPRO_LOADED=1
[[ -r ${ZDOTDIR:-$HOME}/.zshrc.pre ]] && source "${ZDOTDIR:-$HOME}/.zshrc.pre"

# Замер скорости старта:  zshprof   (включает профайлер на один запуск)
[[ -n $ZSH_PROFILE ]] && zmodload zsh/zprof

# ───────────────────────── 1. ОКРУЖЕНИЕ ─────────────────────────
# Редактор: свой $EDITOR не трогаем; иначе первый найденный из nvim → vim → vi → nano
if [[ -z $EDITOR ]]; then
  for _editor in nvim vim vi nano; do
    if (( $+commands[$_editor] )); then EDITOR=$_editor; break; fi
  done
  unset _editor
fi
export EDITOR
export VISUAL="${VISUAL:-$EDITOR}"
export PAGER="${PAGER:-less}"
export LESS="-R -F -X -i -M"                 # цвета, не открывать короткие, ignore-case
export LANG="${LANG:-C.UTF-8}"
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
(umask 077; mkdir -p "$ZSH_CACHE") && chmod 700 "$ZSH_CACHE"

# ───────────────────────── 2. ИСТОРИЯ ───────────────────────────
HISTFILE="$ZSH_CACHE/history"
[[ ! -e $HISTFILE && ! -L $HISTFILE && -f $HOME/.zsh_history && -O $HOME/.zsh_history && ! -L $HOME/.zsh_history ]] && cp "$HOME/.zsh_history" "$HISTFILE"   # переносим старую историю
(umask 077; : >> "$HISTFILE") && chmod 600 "$HISTFILE"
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
setopt LONG_LIST_JOBS
setopt NOTIFY                    # сразу сообщать о завершении фоновых задач
setopt COMPLETE_IN_WORD ALWAYS_TO_END
setopt CORRECT                   # предлагать исправить опечатку в команде
SPROMPT="zsh: исправить '%R' на '%r'? [y/n/e/a] "

# ───────────────────────── 4. АВТОДОПОЛНЕНИЕ ────────────────────
fpath=("$ZSH_PLUGINS/zsh-completions/src" $fpath)

autoload -Uz compinit
compinit -i -D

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
zstyle ':completion:*:descriptions' format '%F{yellow}── %d ──%f'
zstyle ':completion:*:warnings'     format '%F{red}нет совпадений%f'
zstyle ':completion:*' special-dirs true
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#)*=0=01;31'
zstyle ':completion:*:*:kill:*' menu yes select
zstyle ':completion:*' squeeze-slashes true

# ───────────────────────── 5. ПЛАГИНЫ ───────────────────────────
# Порядок важен: fzf-tab → autosuggestions → substring-search → syntax-highlighting (всегда последним)
_load() { [[ -r "$ZSH_PLUGINS/$1/$2" ]] && source "$ZSH_PLUGINS/$1/$2"; }

_load fzf-tab                    fzf-tab.plugin.zsh
_load zsh-autosuggestions        zsh-autosuggestions.zsh
_load zsh-history-substring-search zsh-history-substring-search.zsh
_load zsh-autopair                 autopair.zsh        # авто-закрытие скобок и кавычек

ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=200
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=244'
HISTORY_SUBSTRING_SEARCH_ENSURE_UNIQUE=1

# fzf-tab: превью при Tab
zstyle ':fzf-tab:*' fzf-flags --height=50% --border=rounded
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always --icons $realpath 2>/dev/null || ls -1 --color=always $realpath'
zstyle ':fzf-tab:complete:(nvim|vim|cat|bat|less):*' fzf-preview '[[ -d $realpath ]] && ls -1 $realpath || (bat --color=always --style=numbers --line-range=:80 $realpath 2>/dev/null || head -80 $realpath)'
zstyle ':fzf-tab:complete:systemctl-*:*' fzf-preview 'SYSTEMD_COLORS=1 systemctl status $word 2>/dev/null'
zstyle ':fzf-tab:*' switch-group ',' '.'

_load zsh-syntax-highlighting    zsh-syntax-highlighting.zsh
typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=red,bold'
ZSH_HIGHLIGHT_STYLES[command]='fg=green'
ZSH_HIGHLIGHT_STYLES[alias]='fg=cyan'
ZSH_HIGHLIGHT_STYLES[path]='underline'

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
  if [[ $BUFFER == sudo\ * ]]; then BUFFER="${BUFFER#sudo }"; CURSOR=$(( CURSOR - 5 ))
  else BUFFER="sudo $BUFFER"; CURSOR=$(( CURSOR + 5 )); fi
}
zle -N sudo-toggle; bindkey '^[s' sudo-toggle; bindkey '\e\e' sudo-toggle   # Alt+S или двойной Esc

# Ctrl+X Ctrl+E — открыть длинную команду в $EDITOR
autoload -Uz edit-command-line; zle -N edit-command-line
bindkey '^X^E' edit-command-line

# ───────────────────────── 7. FZF / ZOXIDE ──────────────────────
if command -v fzf >/dev/null; then
  if _fzf_init=$(fzf --zsh 2>/dev/null); then
    source <(print -r -- "$_fzf_init"); unset _fzf_init                              # fzf ≥ 0.48
  else
    for f in /usr/share/doc/fzf/examples/{key-bindings,completion}.zsh \
             /usr/share/fzf/{key-bindings,completion}.zsh \
             /usr/share/fzf/shell/key-bindings.zsh; do
      [[ -r $f ]] && source "$f"
    done
  fi
  _fd=$(command -v fd || command -v fdfind)
  if [[ -n $_fd ]]; then
    export FZF_DEFAULT_COMMAND="$_fd --type f --hidden --follow --exclude .git"
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND="$_fd --type d --hidden --follow --exclude .git"
  fi
  _bat=$(command -v bat || command -v batcat)
  # Палитра Nord + скруглённая рамка
  export FZF_DEFAULT_OPTS="--height=45% --layout=reverse --border=rounded --info=inline \
--bind=ctrl-/:toggle-preview \
--color=fg:#e5e9f0,bg:-1,hl:#81a1c1,fg+:#e5e9f0,bg+:#3b4252,hl+:#81a1c1 \
--color=info:#eacb8a,prompt:#bf6069,pointer:#b48dac,marker:#a3be8b,spinner:#b48dac,header:#a3be8b,border:#5e81ac"
  export FZF_CTRL_T_OPTS="--preview '${_bat:-cat} --color=always --style=numbers --line-range=:120 {} 2>/dev/null' --preview-window=right:55%:wrap"
  export FZF_ALT_C_OPTS="--preview 'ls -1 --color=always {}'"
  export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window=down:3:wrap"
  unset _fd
fi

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
alias ip='ip -c'  diff='diff --color=auto'
alias cp='cp -iv'  mv='mv -iv'  mkdir='mkdir -pv'
alias h='history 1'  hg='history 1 | grep -i'
alias c='clear'  q='exit'
alias path='print -l $path'
alias now='date +"%Y-%m-%d %H:%M:%S"'
alias myip='curl -s https://ifconfig.me; echo'
alias ports='ss -tulpn'
alias reload='exec zsh'                      # перезапуск оболочки
alias zshrc='$EDITOR ~/.zshrc'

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
  [[ $1 == please || $1 == please\ * ]] && return 0
  _PREV_CMD=""
  [[ $1 != ' '* && $1 != *$'\n'* ]] && (( $+functions[_hist_is_secret] )) && ! _hist_is_secret "$1" && _PREV_CMD=$1
  return 0
}
preexec_functions+=(_please_preexec)
please() {
  [[ -n $_PREV_CMD ]] || { print "please: ещё нет предыдущей команды"; return 1; }
  print -z -- "sudo $_PREV_CMD"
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
  local dir
  dir=$(mktemp -d -- "$1.bak-XXXXXXXX") || return 1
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
  sig=${sig#-}; [[ $sig =~ '^([1-9][0-9]?|[A-Z]+) || return 2
  kill -l "$sig" >/dev/null 2>&1 || return 2
  selection=$(ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | fzf --header-lines=1 -m) || return 1
  local -a pids; pids=( ${@(f)"$(print -r -- "$selection" | awk '$1+0>1 {print $1}')"} )
  (( $#pids )) || return 1
  print -r -- "$selection"; _ask "Отправить SIG$sig?" || return 1
  kill "-$sig" "$pids[@]"
}
fkill() { killp "$@"; }
_zpro_web_text() {
  setopt localoptions pipefail
  curl -fgsSL --max-time 15 --proto '=https' --proto-redir '=https' -- "$1" | LC_ALL=C tr -d '\000-\010\013-\037\177'
}
cheat() { _zpro_web_text "https://cheat.sh/$1"; }
weather() { _zpro_web_text "https://wttr.in/$1?lang=ru&format=3"; }

extract() {                                                        # extract любой_архив
  [[ -f $1 ]] || { echo "extract: '$1' не файл"; return 1; }
  case "$1" in
    *.tar.bz2|*.tbz2) tar xjf "$1" ;;  *.tar.gz|*.tgz) tar xzf "$1" ;;
    *.tar.xz|*.txz)   tar xJf "$1" ;;  *.tar.zst)      tar --zstd -xf "$1" ;;
    *.tar)  tar xf "$1" ;;  *.zip) unzip "$1" ;;  *.7z) 7z x "$1" ;;
    *.gz)   gunzip "$1" ;;  *.bz2) bunzip2 "$1" ;;  *.xz) unxz "$1" ;;
    *.rar)  unrar x "$1" ;; *) echo "extract: неизвестный формат '$1'"; return 1 ;;
  esac
}

# fcd — интерактивно выбрать папку и перейти;  fe — выбрать файл и открыть в редакторе
_zpro_select_path() {
  local kind=$1
  find . -name .git -prune -o -type "$kind" -print0 | fzf --read0 --print0
}
fcd() {
  local d
  IFS= read -r -d '' d < <(_zpro_select_path d) && cd -- "$d"
}
fe() {
  local f
  IFS= read -r -d '' f < <(_zpro_select_path f) && "${EDITOR:-vi}" "$f"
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
export MANPAGER="less -R"        # --use-color нет в less < 581 (Ubuntu 20.04) — man бы не открывался
export LESS_TERMCAP_mb=$'\e[1;31m' LESS_TERMCAP_md=$'\e[1;36m' LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_so=$'\e[1;44;33m' LESS_TERMCAP_se=$'\e[0m' LESS_TERMCAP_us=$'\e[1;32m' LESS_TERMCAP_ue=$'\e[0m'

# ───────── Цветной вывод: bat для man/--help/логов, grc для утилит ─────────
_bat=${$(command -v bat || command -v batcat):-}
if [[ -n $_bat ]]; then
  export BAT_THEME="${BAT_THEME:-Nord}"
  export COLORTERM="${COLORTERM:-truecolor}"
  export MANPAGER="sh -c 'col -bx | $_bat --language=man --style=plain'"
  export MANROFFOPT="-c"
  # help git  /  help docker — справка в цвете (функция объявлена ДО глобального алиаса)
  help()    { "$@" --help 2>&1 | "$_bat" --language=help --style=plain --paging=auto; }
  tailf()   { tail -f "$@" | "$_bat" --paging=never --language=log; }     # tailf /var/log/syslog
  batdiff() { git diff --name-only --relative --diff-filter=d | xargs "$_bat" --diff; }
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
  disk_over80    "df -h | awk '\$5+0>=80 {print \$6, \$5}'"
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
  [[ -n ${ZSH_SNIPPETS[$key]} ]] || { echo "cmd: нет сниппета '$key'"; return 1; }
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
  command cat <<EOF
${b}${y}═══ ШПАРГАЛКА ZSH ═══${r}

${b}Клавиши${r}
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
${b}Глобальные алиасы (ZSH_GLOBAL_ALIASES=1)${r}: ps aux ${c}G${r} nginx  |  cmd ${c}L${r}  |  cmd ${c}W${r}  |  curl url ${c}J${r}
EOF
}

# ───────────────────────── 9b. МОДУЛИ  ~/.zsh/pro/*.zsh ─────────
# Защита от опасных команд, история по проектам, сводка сервера, заметки,
# SSH/git-помощники, буфер обмена, палитра команд (Alt+/).
# Грузятся по порядку имён. Не нужен модуль — переименуй файл (20-history.zsh.off) или удали.
if [[ -r "$ZSH_DIR/pro/00-core.zsh" ]]; then
  for _f in "$ZSH_DIR"/pro/*.zsh(N); do
    if [[ -L $_f && -f $ZSH_PLUGINS/pro/${_f:t} && ${_f:A:h:h} == "$ZSH_DIR"/zsh-pro-vendor/release.* ]]; then
      source "$ZSH_PLUGINS/pro/${_f:t}"
    else source "$_f"; fi
  done
else print -u2 'zsh-pro: модули требуют 00-core.zsh'; fi
unset _f _zpro_source

# ───────────────────────── 10. ПОДСКАЗКА (PROMPT) ───────────────
_starship=${commands[starship]:-}
if (( EUID == 0 )) && [[ -x /usr/bin/starship ]]; then _starship=/usr/bin/starship; fi
if [[ -n $_starship ]]; then
  export STARSHIP_CONFIG="${STARSHIP_CONFIG:-$HOME/.config/starship.toml}"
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

# ───────────────────────── 11. ЛОКАЛЬНЫЕ ПРАВКИ ─────────────────
[[ -r "${ZDOTDIR:-$HOME}/.zshrc.local" ]] && source "${ZDOTDIR:-$HOME}/.zshrc.local"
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
 ]] || return 2
  kill -l "$sig" >/dev/null 2>&1 || return 2
  selection=$(ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | fzf --header-lines=1 -m) || return 1
  local -a pids; pids=( ${@(f)"$(print -r -- "$selection" | awk '$1+0>1 {print $1}')"} )
  (( $#pids )) || return 1
  print -r -- "$selection"; _ask "Отправить SIG$sig?" || return 1
  kill -s "$sig" "$pids[@]"
}
fkill() { killp "$@"; }
_zpro_web_text() {
  setopt localoptions pipefail
  curl -fgsSL --max-time 15 --proto '=https' --proto-redir '=https' -- "$1" | LC_ALL=C tr -d '\000-\010\013-\037\177'
}
cheat() { _zpro_web_text "https://cheat.sh/$1"; }
weather() { _zpro_web_text "https://wttr.in/$1?lang=ru&format=3"; }

extract() {                                                        # extract любой_архив
  [[ -f $1 ]] || { echo "extract: '$1' не файл"; return 1; }
  case "$1" in
    *.tar.bz2|*.tbz2) tar xjf "$1" ;;  *.tar.gz|*.tgz) tar xzf "$1" ;;
    *.tar.xz|*.txz)   tar xJf "$1" ;;  *.tar.zst)      tar --zstd -xf "$1" ;;
    *.tar)  tar xf "$1" ;;  *.zip) unzip "$1" ;;  *.7z) 7z x "$1" ;;
    *.gz)   gunzip "$1" ;;  *.bz2) bunzip2 "$1" ;;  *.xz) unxz "$1" ;;
    *.rar)  unrar x "$1" ;; *) echo "extract: неизвестный формат '$1'"; return 1 ;;
  esac
}

# fcd — интерактивно выбрать папку и перейти;  fe — выбрать файл и открыть в редакторе
_zpro_select_path() {
  local kind=$1
  find . -name .git -prune -o -type "$kind" -print0 | fzf --read0 --print0
}
fcd() {
  local d
  IFS= read -r -d '' d < <(_zpro_select_path d) && cd -- "$d"
}
fe() {
  local f
  IFS= read -r -d '' f < <(_zpro_select_path f) && "${EDITOR:-vi}" "$f"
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
export MANPAGER="less -R"        # --use-color нет в less < 581 (Ubuntu 20.04) — man бы не открывался
export LESS_TERMCAP_mb=$'\e[1;31m' LESS_TERMCAP_md=$'\e[1;36m' LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_so=$'\e[1;44;33m' LESS_TERMCAP_se=$'\e[0m' LESS_TERMCAP_us=$'\e[1;32m' LESS_TERMCAP_ue=$'\e[0m'

# ───────── Цветной вывод: bat для man/--help/логов, grc для утилит ─────────
_bat=${$(command -v bat || command -v batcat):-}
if [[ -n $_bat ]]; then
  export BAT_THEME="${BAT_THEME:-Nord}"
  export COLORTERM="${COLORTERM:-truecolor}"
  export MANPAGER="sh -c 'col -bx | $_bat --language=man --style=plain'"
  export MANROFFOPT="-c"
  # help git  /  help docker — справка в цвете (функция объявлена ДО глобального алиаса)
  help()    { "$@" --help 2>&1 | "$_bat" --language=help --style=plain --paging=auto; }
  tailf()   { tail -f "$@" | "$_bat" --paging=never --language=log; }     # tailf /var/log/syslog
  batdiff() { git diff --name-only --relative --diff-filter=d | xargs "$_bat" --diff; }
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
  disk_over80    "df -h | awk '\$5+0>=80 {print \$6, \$5}'"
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
  [[ -n ${ZSH_SNIPPETS[$key]} ]] || { echo "cmd: нет сниппета '$key'"; return 1; }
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
  command cat <<EOF
${b}${y}═══ ШПАРГАЛКА ZSH ═══${r}

${b}Клавиши${r}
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
${b}Глобальные алиасы (ZSH_GLOBAL_ALIASES=1)${r}: ps aux ${c}G${r} nginx  |  cmd ${c}L${r}  |  cmd ${c}W${r}  |  curl url ${c}J${r}
EOF
}

# ───────────────────────── 9b. МОДУЛИ  ~/.zsh/pro/*.zsh ─────────
# Защита от опасных команд, история по проектам, сводка сервера, заметки,
# SSH/git-помощники, буфер обмена, палитра команд (Alt+/).
# Грузятся по порядку имён. Не нужен модуль — переименуй файл (20-history.zsh.off) или удали.
if [[ -r "$ZSH_DIR/pro/00-core.zsh" ]]; then
  for _f in "$ZSH_DIR"/pro/*.zsh(N); do
    if [[ -L $_f && -f $ZSH_PLUGINS/pro/${_f:t} && ${_f:A:h:h} == "$ZSH_DIR"/zsh-pro-vendor/release.* ]]; then
      source "$ZSH_PLUGINS/pro/${_f:t}"
    else source "$_f"; fi
  done
else print -u2 'zsh-pro: модули требуют 00-core.zsh'; fi
unset _f _zpro_source

# ───────────────────────── 10. ПОДСКАЗКА (PROMPT) ───────────────
_starship=${commands[starship]:-}
if (( EUID == 0 )) && [[ -x /usr/bin/starship ]]; then _starship=/usr/bin/starship; fi
if [[ -n $_starship ]]; then
  export STARSHIP_CONFIG="${STARSHIP_CONFIG:-$HOME/.config/starship.toml}"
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

# ───────────────────────── 11. ЛОКАЛЬНЫЕ ПРАВКИ ─────────────────
[[ -r "${ZDOTDIR:-$HOME}/.zshrc.local" ]] && source "${ZDOTDIR:-$HOME}/.zshrc.local"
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

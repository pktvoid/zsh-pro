# Проверка живой строки ввода (ZLE): запускает настоящий интерактивный zsh в псевдотерминале
# (zsh/zpty), «нажимает» клавиши и смотрит, что произошло.   Запуск:  zsh tests/zle.zsh
zmodload zsh/zpty
setopt extendedglob
integer FAILS=0
ok()  { print -r -- "  ok   $*"; }
bad() { print -r -- "  FAIL $*"; (( FAILS++ )); }

OUT=""
drain() {                       # подождать $1 с и собрать всё, что вывел терминал
  local chunk t=${1:-1.5} expected=${2:-} step
  local -i probes=0
  OUT=""
  sleep $t
  for step in {1..100}; do
    while zpty -rt Z chunk 2>/dev/null; do OUT+=$chunk; done
    # Reply to cursor position probes in the pseudo-terminal.
    if [[ $OUT == *$'\e[6n'* && $probes -lt 4 ]]; then
      zpty -n -w Z $'\e[20;1R'
      OUT=${OUT//$'\e[6n'/}
      (( ++probes ))
      sleep .5
    elif [[ -z $expected || $OUT == *"$expected"* ]]; then
      break
    else
      sleep .1
    fi
  done
  RAW_OUT=$OUT
  OUT=${OUT//$'\e'\[[0-9;?]#[A-Za-z]/}          # без цветов и управляющих кодов
}
send() { zpty -n -w Z "$1"; }
stop_shell() {
  local step
  send 'exit'$'\r'
  # Let the shell finish writing its history before the EXIT trap removes HOME.
  for step in {1..100}; do
    zpty -t Z 2>/dev/null || break
    drain .1
  done
  zpty -d Z 2>/dev/null
}


SRC=${0:A:h:h}
TMPD=$(mktemp -d) || exit 1
trap 'rm -rf -- "$TMPD"' EXIT
export HOME=$TMPD ZDOTDIR=$TMPD ZSH_NO_WELCOME=1
export PATH="/usr/local/bin:/usr/bin:/bin"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_GLOBAL GIT_CONFIG_COUNT STARSHIP_CONFIG XDG_CONFIG_HOME XDG_CACHE_HOME XDG_DATA_HOME XDG_STATE_HOME
mkdir -p "$HOME/.config" "$HOME/.zsh/zsh-pro-vendor/release.test" "$HOME/bin" || exit 1
cp -R "$SRC/pro" "$HOME/.zsh/" && cp "$SRC/starship.toml" "$HOME/.config/" || exit 1
print -r -- release.test > "$HOME/.zsh/zsh-pro-vendor/active"
for archive in "$SRC"/vendor/plugins/*.tar.gz; do tar -xzf "$archive" -C "$HOME/.zsh/zsh-pro-vendor/release.test" || exit 1; done
cp "$SRC/zshrc" "$HOME/profile.zsh" || exit 1
printf '#!/bin/sh\nexit 1\n' > "$HOME/bin/git"
printf '#!/bin/sh\ncat > "$HOME/copied.new" && mv "$HOME/copied.new" "$HOME/copied"\n' > "$HOME/bin/wl-copy"
chmod 700 "$HOME/bin/git" "$HOME/bin/wl-copy"
cat > "$TMPD/.zshrc" <<'FIXTURES'
source "$HOME/profile.zsh"
export WAYLAND_DISPLAY=fixture; unset SSH_CONNECTION SSH_TTY
if (( $+builtins[fzf-tab-candidates-generate] )); then
  fzf-tab-candidates-generate() {
    builtin fzf-tab-candidates-generate "$@" || return
    if (( $# == 0 && $#tcandidates > 0 )); then print -r -- native > "$HOME/tab-backend"; fi
    return 0
  }
fi
zpro_fixture() { print -r -- "$1"; }
zpro_complete() { print -r -- "TAB_SELECTED=$1"; }
zpro_pick() { print -r -- "PICK=$#:$1"; }
compdef '_files' zpro_complete zpro_pick
zpro_duplicate() { print -r -- "DUPLICATE=$1"; }
_zpro_duplicate() { local -a labels=(same same); compadd -d labels -- alpha beta; }
compdef _zpro_duplicate zpro_duplicate
zstyle ':fzf-tab:complete:zpro_duplicate:*' fzf-preview 'print -r -- "$word" >> "$HOME/preview-log"'
ZSH_DANGER_PATTERNS+=('^zpro_fixture@@fixture')
sudo() { [[ $1 == echo ]] && builtin echo "${@:2}"; }
autoload -Uz add-zle-hook-widget
_zpro_ready() { : > "$HOME/editor-ready"; add-zle-hook-widget -d line-init _zpro_ready; }
add-zle-hook-widget line-init _zpro_ready
FIXTURES
zpty -b Z "stty cols 200 rows 50 && cd ${(q)TMPD} && ZDOTDIR=${(q)TMPD} TERM=xterm-256color zsh -i"
for pass in {1..300}; do
  drain .1
  [[ ! -e $TMPD/editor-ready ]] || break
done
[[ -e $TMPD/editor-ready ]] || { bad "ZLE не запустился"; zpty -d Z; exit 1; }
drain .3
for attempt in 1 2; do
  send 'print -l {1..55}'$'\r'; drain 1 $'\e[A\e[A'
  [[ ${RAW_OUT//$'\r'/} == *$'\n\n\e[A\e[A'* ]] && ok "под промптом две строки" || bad "нет нижнего отступа"
done

print -r -- "-- Tab дополняет имя файла через fzf-tab"
touch "$TMPD/native-tab-example.txt"
send 'zpro_complete native-tab-exa'; send $'\t'; drain 1
send $'\r'; drain 1 'TAB_SELECTED='
[[ $OUT == *TAB_SELECTED=native-tab-example.txt* ]] && ok "Tab дополнил имя" || bad "Tab: ${OUT[1,300]}"
if [[ ${ZSH_PRO_FZF_TAB_NATIVE:-1} == 1 ]]; then
  [[ -s $TMPD/tab-backend ]] && ok "Tab вызвал C-модуль" || bad "Tab не вызвал C-модуль"
else
  [[ ! -e $TMPD/tab-backend ]] || bad "В резервном режиме вызван C-модуль"
fi
send $'cd\t'; drain 1 cdi
[[ $OUT == *cdi* && $OUT != *('external command'|'builtin command'|'shell function'|'alias'|'parameter'|'%F{')* ]] \
  && ok "Tab без заголовков категорий" || bad "Категории в Tab: ${OUT[1,350]}"
send $'\e'; drain 0.5
send $'\C-c'; drain 0.5
touch "$TMPD"/pick-{a,b,c}.txt
send $'zpro_pick pick-\t'; drain 1 pick-b
send $'\e[B\e[<65;10;25M\e[<35;10;24M\e[<64;10;25M'; drain 0.5
send $'\r'; drain 0.5
send $'\r'; drain 1 'PICK=1:'
[[ $OUT == *PICK=1:pick-b.txt* ]] && ok "Стрелка и колесо перемещают один указатель, Enter вставляет один пункт" \
  || bad "Прокрутка Tab: ${OUT[1,350]}"
send $'zpro_duplicate \t'; drain 1 beta
send $'\e[B'; drain 1
send $'\r'; drain 0.5
send $'\r'; drain 1 DUPLICATE=
[[ $OUT == *DUPLICATE=beta* ]] && ok "Второй вариант с одинаковой подписью" || bad "Одинаковые подписи: ${OUT[1,350]}"
grep -Fxq beta "$HOME/preview-log" && ok "Предпросмотр второго варианта" || bad "Предпросмотр одинаковых подписей"
if [[ $1 == --tab-only ]]; then
  stop_shell
  exit $(( FAILS != 0 ))
fi

print -r -- "-- защита: первый Enter предупреждает, второй выполняет"
send 'zpro_fixture RAN-$((40+2))'$'\r'
drain 1.5 'Enter ещё раз'
[[ $OUT == *RAN-42* ]] && bad "выполнилось с первого Enter" || ok "первый Enter не выполнил"
[[ $OUT == *fixture* && $OUT == *Enter\ ещё\ раз* ]] && ok "показано предупреждение" || bad "нет предупреждения: ${OUT[1,200]}"
send $'\r'; drain 1.5 'RAN-42'
[[ $OUT == *RAN-42* ]] && ok "второй Enter выполнил" || bad "второй Enter не выполнил: ${OUT[1,200]}"

print -r -- "-- защита: изменённая строка снова требует подтверждения"
send 'zpro_fixture RUN-$((1+2))'$'\r'; drain 1.5 'Enter ещё раз'
[[ $OUT == *RUN-3* ]] && bad "новая опасная команда прошла сразу" || ok "новая команда снова предупреждает"
send $'\C-u'; send $'\r'; drain 1

print -r -- "-- защита: Alt+A и Ctrl+O тоже выполняют строку"
for key name in $'\ea' HOLD $'\C-o' NEXT; do
  send "zpro_fixture $name-\$((40+2))$key"; drain 1.5 'Enter ещё раз'
  [[ $OUT == *$name-42* || $OUT != *Enter\ ещё\ раз* ]] && bad "$name: нет предупреждения" || ok "$name: предупреждает"
  send "$key"; drain 1.5 "$name-42"
  [[ $OUT == *$name-42* ]] && ok "$name: второе нажатие выполняет" || bad "$name: не выполнилось: ${OUT[1,200]}"
  send $'\C-u'; send $'\r'; drain 1
done

print -r -- "-- безопасные команды — с первого Enter"
send 'echo SAFE-$((3+4))'$'\r'; drain 1.5 'SAFE-7'
[[ $OUT == *SAFE-7* ]] && ok "echo выполнился сразу" || bad "echo не выполнился: ${OUT[1,200]}"

print -r -- "-- секреты не попадают в файл истории"
send 'echo ghp_abcdefghijklmnopqrstuvwxyz0123456789ab >/dev/null; echo S-$((1+1))'$'\r'; drain 1.5 'S-2'
[[ $OUT == *секрет* ]] && ok "предупреждение «похоже на секрет»" || bad "нет предупреждения о секрете"
send 'echo CNT-$(grep -c "ghp_""abcdefghij" $HISTFILE)'$'\r'; drain 1.5 'CNT-0'
[[ $OUT == *CNT-0* ]] && ok "токена нет в $HISTFILE" || bad "токен попал в файл истории: ${OUT[1,200]}"

print -r -- "-- please: повторить прошлую команду с sudo"
send 'echo P-$((2+3))'$'\r'; drain 1.5 'P-5'
send 'please'$'\r'; drain 2 'sudo echo P-'
[[ $OUT == *"sudo echo P-"* && $OUT != *P-5* ]] && ok "please подготовил команду" || bad "please: ${OUT[1,300]}"
send $'\r'; drain 1.5 'P-5'
[[ $OUT == *P-5* ]] && ok "Enter выполнил подготовленную команду" || bad "please Enter: ${OUT[1,300]}"

print -r -- "-- Alt+S добавляет sudo"
send 'echo AS-$((5+5))'; send $'\es'; send $'\r'; drain 2 'AS-10'
[[ $OUT == *AS-10* ]] && ok "Alt+S: команда с sudo выполнилась" || bad "Alt+S: ${OUT[1,300]}"
send 'print -r -- LAST=${history[$((HISTCMD-1))]}'$'\r'; drain 1.5 'LAST=sudo'
[[ $OUT == *'LAST=sudo echo AS-$((5+5))'* ]] && ok "Alt+S → в строке было «sudo echo …»" || bad "Alt+S: ${OUT[1,300]}"

print -r -- "-- Alt+S убирает sudo и оставляет курсор на месте"
send 'sudo echo CUR-$((4+4))'; send $'\es'; send 'X'$'\r'; drain 2 'CUR-8X'
[[ $OUT == *CUR-8X* ]] && ok "курсор остался в конце строки" || bad "курсор сдвинулся: ${OUT[1,300]}"
send 'sudo echo MID-5'; send $'\C-b\C-b'; send $'\es'; send 'Z'$'\r'; drain 1.5 'MIDZ-5'
send 'print -r -- LAST=${history[$((HISTCMD-1))]}'$'\r'; drain 1.5 'LAST=echo'
[[ $OUT == *'LAST=echo MIDZ-5'* ]] && ok "курсор в середине строки" || bad "курсор в середине: ${OUT[1,300]}"

print -r -- "-- copylast копирует последнюю команду"
send 'echo COPY-first'$'\r'; drain 1 'COPY-first'
send 'echo COPY-second'$'\r'; drain 1 'COPY-second'
send 'copylast'$'\r'
for pass in {1..50}; do drain .1; [[ ! -e $HOME/copied ]] || break; done
[[ "$(<"$HOME/copied")" == 'echo COPY-second' ]] && ok "в буфере последняя команда" || bad "copylast: $(<"$HOME/copied")"

print -r -- "-- Ctrl+G и Alt+/ открывают fzf"
send $'\C-g'; drain 2 'snippet>'
[[ $OUT == *snippet\>* ]] && ok "Ctrl+G — библиотека команд" || bad "Ctrl+G: ${OUT[1,200]}"
send $'\e'; drain 1
send $'\e/'; drain 2 'что умеет терминал'
[[ $OUT == *что\ умеет\ терминал* ]] && ok "Alt+/ — палитра" || bad "Alt+/: ${OUT[1,200]}"
send $'\e'; drain 1

print -r -- "-- автосписок файлов и сводка после cd"
send 'mkdir -p d1 && touch d1/hello.txt && cd d1'$'\r'; drain
[[ $OUT == *hello.txt* ]] && ok "после cd показан список файлов" || bad "нет списка файлов: ${OUT[1,200]}"

print -r -- "-- промпт starship"
send 'prod on >/dev/null'$'\r'; drain 2 'PROD'
[[ $OUT == *PROD* ]] && ok "после prod on в промпте плашка PROD" || bad "нет плашки PROD"
send 'prod off >/dev/null'$'\r'; drain 1

stop_shell
print; (( FAILS )) && print "ИТОГ ZLE: $FAILS проверок не прошло" || print "ИТОГ ZLE: все проверки прошли"
(( FAILS == 0 ))

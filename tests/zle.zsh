# Проверка живой строки ввода (ZLE): запускает настоящий интерактивный zsh в псевдотерминале
# (zsh/zpty), «нажимает» клавиши и смотрит, что произошло.   Запуск:  zsh tests/zle.zsh
zmodload zsh/zpty
setopt extendedglob
integer FAILS=0
ok()  { print -r -- "  ok   $*"; }
bad() { print -r -- "  FAIL $*"; (( FAILS++ )); }

OUT=""
drain() {                       # подождать $1 с и собрать всё, что вывел терминал
  local chunk t=${1:-1.5} pass
  sleep $t; OUT=""
  for pass in 1 2 3; do
    while zpty -rt Z chunk 2>/dev/null; do OUT+=$chunk; done
    # fzf спрашивает у терминала позицию курсора (ESC[6n) — в zpty ему некому ответить, отвечаем сами
    if [[ $OUT == *$'\e[6n'* && $pass -lt 3 ]]; then zpty -n -w Z $'\e[20;1R'; OUT=${OUT//$'\e[6n'/}; sleep 1; else break; fi
  done
  RAW_OUT=$OUT
  OUT=${OUT//$'\e'\[[0-9;?]#[A-Za-z]/}          # без цветов и управляющих кодов
}
send() { zpty -n -w Z "$1"; }

SRC=${0:A:h:h}
TMPD=$(mktemp -d) || exit 1
trap 'rm -rf -- "$TMPD"' EXIT
export HOME=$TMPD ZDOTDIR=$TMPD
export PATH="/usr/local/bin:/usr/bin:/bin"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_GLOBAL GIT_CONFIG_COUNT STARSHIP_CONFIG XDG_CONFIG_HOME XDG_CACHE_HOME XDG_DATA_HOME XDG_STATE_HOME
mkdir -p "$HOME/.config" "$HOME/.zsh/zsh-pro-vendor/release.test" "$HOME/bin" || exit 1
cp -R "$SRC/pro" "$HOME/.zsh/" && cp "$SRC/starship.toml" "$HOME/.config/" || exit 1
print -r -- release.test > "$HOME/.zsh/zsh-pro-vendor/active"
for archive in "$SRC"/vendor/plugins/*.tar.gz; do tar -xzf "$archive" -C "$HOME/.zsh/zsh-pro-vendor/release.test" || exit 1; done
cp "$SRC/zshrc" "$HOME/profile.zsh" || exit 1
printf '#!/bin/sh\nexit 1\n' > "$HOME/bin/git"
chmod 700 "$HOME/bin/git"
cat > "$TMPD/.zshrc" <<'FIXTURES'
source "$HOME/profile.zsh"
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
ZSH_DANGER_PATTERNS+=('^zpro_fixture@@fixture')
sudo() { [[ $1 == echo ]] && builtin echo "${@:2}"; }
FIXTURES
zpty -b Z "stty cols 200 rows 50 && cd ${(q)TMPD} && ZDOTDIR=${(q)TMPD} TERM=xterm-256color zsh -i"
drain 4
for attempt in 1 2; do
  send 'print -l {1..55}'$'\r'; drain 1
  [[ ${RAW_OUT//$'\r'/} == *$'\n\n\e[A\e[A'* ]] && ok "под промптом две строки" || bad "нет нижнего отступа"
done

print -r -- "-- Tab дополняет имя файла через fzf-tab"
touch "$TMPD/native-tab-example.txt"
send 'zpro_complete native-tab-exa'; send $'\t'; drain 1
send $'\r'; drain 1
[[ $OUT == *TAB_SELECTED=native-tab-example.txt* ]] && ok "Tab дополнил имя" || bad "Tab: ${OUT[1,300]}"
if [[ ${ZSH_PRO_FZF_TAB_NATIVE:-1} == 1 ]]; then
  [[ -s $TMPD/tab-backend ]] && ok "Tab вызвал C-модуль" || bad "Tab не вызвал C-модуль"
else
  [[ ! -e $TMPD/tab-backend ]] || bad "В резервном режиме вызван C-модуль"
fi
send $'cd\t'; drain 1
[[ $OUT == *cdi* && $OUT != *('external command'|'builtin command'|'shell function'|'alias'|'parameter'|'%F{')* ]] \
  && ok "Tab без заголовков категорий" || bad "Категории в Tab: ${OUT[1,350]}"
send $'\e'; drain 0.5
send $'\C-c'; drain 0.5
touch "$TMPD"/pick-{a,b,c}.txt
send $'zpro_pick pick-\t'; drain 1
send $'\e[B\e[<65;10;25M\e[<35;10;24M\e[<64;10;25M'; drain 0.5
send $'\r'; drain 0.5
send $'\r'; drain 1
[[ $OUT == *PICK=1:pick-b.txt* ]] && ok "Стрелка и колесо перемещают один указатель, Enter вставляет один пункт" \
  || bad "Прокрутка Tab: ${OUT[1,350]}"
if [[ $1 == --tab-only ]]; then
  zpty -d Z
  exit $(( FAILS != 0 ))
fi

print -r -- "-- защита: первый Enter предупреждает, второй выполняет"
send 'zpro_fixture RAN-$((40+2))'$'\r'
drain
[[ $OUT == *RAN-42* ]] && bad "выполнилось с первого Enter" || ok "первый Enter не выполнил"
[[ $OUT == *fixture* && $OUT == *Enter\ ещё\ раз* ]] && ok "показано предупреждение" || bad "нет предупреждения: ${OUT[1,200]}"
send $'\r'; drain
[[ $OUT == *RAN-42* ]] && ok "второй Enter выполнил" || bad "второй Enter не выполнил: ${OUT[1,200]}"

print -r -- "-- защита: изменённая строка снова требует подтверждения"
send 'zpro_fixture RUN-$((1+2))'$'\r'; drain
[[ $OUT == *RUN-3* ]] && bad "новая опасная команда прошла сразу" || ok "новая команда снова предупреждает"
send $'\C-u'; send $'\r'; drain 1

print -r -- "-- безопасные команды — с первого Enter"
send 'echo SAFE-$((3+4))'$'\r'; drain
[[ $OUT == *SAFE-7* ]] && ok "echo выполнился сразу" || bad "echo не выполнился: ${OUT[1,200]}"

print -r -- "-- секреты не попадают в файл истории"
send 'echo ghp_abcdefghijklmnopqrstuvwxyz0123456789ab >/dev/null; echo S-$((1+1))'$'\r'; drain
[[ $OUT == *секрет* ]] && ok "предупреждение «похоже на секрет»" || bad "нет предупреждения о секрете"
send 'echo CNT-$(grep -c "ghp_""abcdefghij" $HISTFILE)'$'\r'; drain
[[ $OUT == *CNT-0* ]] && ok "токена нет в $HISTFILE" || bad "токен попал в файл истории: ${OUT[1,200]}"

print -r -- "-- please: повторить прошлую команду с sudo"
send 'echo P-$((2+3))'$'\r'; drain
send 'please'$'\r'; drain 2
[[ $OUT == *"sudo echo P-"* && $OUT != *P-5* ]] && ok "please подготовил команду" || bad "please: ${OUT[1,300]}"
send $'\r'; drain
[[ $OUT == *P-5* ]] && ok "Enter выполнил подготовленную команду" || bad "please Enter: ${OUT[1,300]}"

print -r -- "-- Alt+S добавляет sudo"
send 'echo AS-$((5+5))'; send $'\es'; send $'\r'; drain 2
[[ $OUT == *AS-10* ]] && ok "Alt+S: команда с sudo выполнилась" || bad "Alt+S: ${OUT[1,300]}"
send 'print -r -- LAST=${history[$((HISTCMD-1))]}'$'\r'; drain
[[ $OUT == *'LAST=sudo echo AS-$((5+5))'* ]] && ok "Alt+S → в строке было «sudo echo …»" || bad "Alt+S: ${OUT[1,300]}"

print -r -- "-- Ctrl+G и Alt+/ открывают fzf"
send $'\C-g'; drain 2
[[ $OUT == *snippet\>* ]] && ok "Ctrl+G — библиотека команд" || bad "Ctrl+G: ${OUT[1,200]}"
send $'\e'; drain 1
send $'\e/'; drain 2
[[ $OUT == *что\ умеет\ терминал* ]] && ok "Alt+/ — палитра" || bad "Alt+/: ${OUT[1,200]}"
send $'\e'; drain 1

print -r -- "-- автосписок файлов и сводка после cd"
send 'mkdir -p d1 && touch d1/hello.txt && cd d1'$'\r'; drain
[[ $OUT == *hello.txt* ]] && ok "после cd показан список файлов" || bad "нет списка файлов: ${OUT[1,200]}"

print -r -- "-- промпт starship"
send 'prod on >/dev/null'$'\r'; drain 2
[[ $OUT == *PROD* ]] && ok "после prod on в промпте плашка PROD" || bad "нет плашки PROD"
send 'prod off >/dev/null'$'\r'; drain 1

send 'exit'$'\r'; sleep 1
zpty -d Z 2>/dev/null
print; (( FAILS )) && print "ИТОГ ZLE: $FAILS проверок не прошло" || print "ИТОГ ZLE: все проверки прошли"
(( FAILS == 0 ))

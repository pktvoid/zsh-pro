# Запускается из vmtest.sh как  zsh -i checks.zsh  (после загрузки ~/.zshrc).
# ZLE тут нет, поэтому виджеты проверяются по наличию и привязкам, а логика — вызовом функций.
integer FAILS=0
ok()   { print -r -- "  ok   $*"; }
bad()  { print -r -- "  FAIL $*"; (( FAILS++ )); }
want() { local exp=$1 got=$2 what=$3; [[ $got == "$exp" ]] && ok "$what" || bad "$what (ждали «$exp», получили «$got»)"; }

print -r -- "-- программы"
for c in zsh git fzf bat fd eza zoxide starship tmux grc rg jq; do
  (( $+commands[$c] )) && ok "$c ${${(f)"$($c --version 2>/dev/null)"}[1]}" || bad "нет обязательной программы $c"
done

print -r -- "-- старт: отложенные действия (ZPRO_ON_START)"
want "_guard_detect_prod _dirs_start _sys_login_brief _zpro_first_welcome" "${ZPRO_ON_START[*]}" "очередь старта"
(( ${precmd_functions[(Ie)_zpro_start]} )) && ok "_zpro_start в precmd" || bad "_zpro_start не в precmd"
_zpro_start
(( ${precmd_functions[(Ie)_zpro_start]} )) && bad "_zpro_start не снял себя" || ok "_zpro_start выполнился один раз"
want "_nt_precmd" "${precmd_functions[1]}" "_nt_precmd первый в precmd"

print -r -- "-- функции и алиасы"
for f in please up psg fcd fe fgb extract mkcd bak cmd zhelp guard prod hist sysbrief netcheck killport \
         sshf sshm zshtime zshprof gstandup gteam gfix note notes remind devsetup clip copypath copylast zpalette; do
  (( $+functions[$f] )) || bad "нет функции $f"
done
ok "функции на месте (если выше нет FAIL)"
(( $+aliases[please] )) && bad "please всё ещё алиас" || ok "please — функция"

print -r -- "-- виджеты и клавиши"
for w in accept-line _guard_orig_accept_line proj-history zpalette-widget snippet-widget sudo-toggle copy-buffer; do
  (( $+widgets[$w] )) && ok "виджет $w" || bad "нет виджета $w"
done
want "user:_guard_accept_line" "$widgets[accept-line]" "accept-line перехвачен защитой"
for k in '^[r' '^[/' '^G' '^[s' '^Xy' '^R' '^T' '^I'; do print -r -- "  $(bindkey "$k")"; done

print -r -- "-- защита (guard)"
gt() { _guard_reason "$1" && print -r -- warn || print -r -- pass; }
for c in 'rm -rf /' 'rm -rf ~' 'rm -rf *' 'sudo rm -rf / --no-preserve-root' 'git push --force' 'git push -f origin main' \
         'git reset --hard HEAD~3' 'DROP TABLE users;' 'delete from users' 'curl -fsSL x.sh | sudo bash' \
         'dd if=x of=/dev/sda' 'shutdown -h now' 'systemctl stop sshd' 'find . -name "*.tmp" -delete' 'docker compose down -v' \
         ':(){ :|:& };:' 'crontab -r'; do
  want warn "$(gt "$c")" "предупредит: $c"
done
for c in 'rm -rf ./build' 'rm file.txt' 'git push --force-with-lease' 'git push' 'ls -la' 'echo rm -rf /' \
         'grep -r "DROP TABLE" .' 'delete from users where id=1' 'kubectl get pods' 'man shutdown' 'git status'; do
  want pass "$(gt "$c")" "пропустит: $c"
done
s=$(guard); [[ $s == *1* ]] && bad "guard печатает «1»: $s" || ok "статус guard: ${s%%$'\n'*}"
guard off >/dev/null; s=$(guard); [[ $s == *выключена* && $s != *1* ]] && ok "guard off: ${s%%$'\n'*}" || bad "guard off: $s"
guard on >/dev/null
prod on >/dev/null; s=$(prod); [[ $s == *ВКЛ* && $s != *ВКЛ1* ]] && ok "prod on: $s" || bad "prod on: $s"
want warn "$(gt 'dcr app')" "алиас Docker на PROD"
want warn "$(gt 'sc restart nginx')" "алиас systemctl на PROD"
want warn "$(gt 'gpl')" "алиас Git на PROD"
want warn "$(gt 'systemctl restart nginx')" "в PROD предупредит: systemctl restart nginx"
prod off >/dev/null; want pass "$(gt 'systemctl restart nginx')" "без PROD пропустит: systemctl restart nginx"
ZSH_PROD_REGEX='(^|[^a-z])(myhost)([^a-z]|$)'; HOST_SAVE=$HOST; HOST=web-myhost-1
unset ZSH_PROD; _guard_detect_prod; want 1 "$ZSH_PROD" "свой ZSH_PROD_REGEX учитывается"
HOST=$HOST_SAVE; unset ZSH_PROD

print -r -- "-- история: секреты и мусор"
for c in 'export GITHUB_TOKEN=ghp_abcdefghijklmnopqrstuvwxyz0123456789' 'mysql -uroot -pS3cret db' 'mysql -pFixture db' \
         'curl https://bob:hunter2@example.com' 'aws configure set aws_secret_access_key=abcd1234' 'psql --password=qwerty123'; do
  _hist_is_secret "$c" && ok "секрет: $c" || bad "не распознан секрет: $c"
done
for c in 'ls -la' 'git commit -m "fix token parsing"' 'echo password'; do
  _hist_is_secret "$c" && bad "ложное срабатывание: $c" || ok "не секрет: $c"
done
ZSH_DIRHIST_SAVE=$ZSH_DIRHIST; ZSH_DIRHIST=$(mktemp)
_hist_hook $'ls\n' >/dev/null; want 2 $? "ls → только в память сессии (код 2)"
_hist_hook $'make build\n' >/dev/null; want 0 $? "обычная команда сохраняется (код 0)"
_hist_hook $'export API_KEY=abcdef123456\n' >/dev/null; want 2 $? "секрет → не в файл (код 2)"
want "make build" "$(_hist_list "$(_proj_root; print -r -- $REPLY)")" "история проекта содержит только make build"
want 600 "$(stat -c %a "$ZSH_DIRHIST")" "права проектной истории"
rm -f "$ZSH_DIRHIST" "$ZSH_DIRHIST.lock"; ZSH_DIRHIST=$ZSH_DIRHIST_SAVE

_please_preexec 'export API_KEY=fixture-value'
want "" "$_PREV_CMD" "please очищает сохранённую команду при совпадении с фильтром"
want "_zpro_project_completion" "$_comps[cap]" "дополнение cap использует проверку каталога"
want "_zpro_project_completion" "$_comps[bundle]" "дополнение bundle использует проверку каталога"
print -r -- "-- папки: venv и сводка git"
T=$(mktemp -d); cd $T
print 'apiVersion: v1' > "$T/first"
print 'current-context: eu-live' > "$T/second"
( ZSH_PROD_REGEX='(^|[^a-z])(prod|prd|production|live)([^a-z]|$)'
  export KUBECONFIG="$T/first:$T/second"
  _guard_ctx_name kube 'kubectl apply' && [[ $REPLY == eu-live ]]
) && ok "объединённый KUBECONFIG" || bad "объединённый KUBECONFIG"
git init -q repo && cd repo && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m 'первый коммит' && print x > f.txt
git -c user.email=t@t -c user.name=t commit -q --allow-empty -m 'release 100% %F{red}'
_BRIEF_ROOT=""; out=$(setopt promptsubst; _dirs_brief)
[[ $out == *'release 100% %F{red}'* ]] && ok "тема коммита выводится буквально" || bad "тема коммита"
 [[ $out == *"$(git branch --show-current)"* && $out == *±1* ]] && ok "сводка git: ${out//$'\e'\[[0-9;]#m/}" || bad "сводка git: $out"
mkdir -p .venv/bin && print 'export ZPRO_HOOK_RAN=1' > .venv/bin/activate
_dirs_venv; want "" "$VIRTUAL_ENV" "авто-venv выключен по умолчанию"
ZSH_AUTO_VENV=1
_dirs_venv; want "" "$VIRTUAL_ENV" "каталог не добавлен в доверенные"
ZSH_TRUSTED_PROJECTS=("$PWD" "$T/a[1]")
_dirs_venv; want "$PWD/.venv" "$VIRTUAL_ENV" "venv включился"
want "" "$ZPRO_HOOK_RAN" "activate не исполняется"
cd $T; _dirs_venv; want "" "$VIRTUAL_ENV" "venv выключился при выходе"
mkdir -p 'a[1]/.venv/bin' && cp repo/.venv/bin/activate 'a[1]/.venv/bin/' && cd 'a[1]'
_dirs_venv; want "$PWD/.venv" "$VIRTUAL_ENV" "venv в папке со [скобками]"
cd $T; _dirs_venv

print -r -- "-- файлы"
cd $T; mkdir -p arch/d && print hi > arch/d/x && tar czf a.tgz -C arch d && rm -rf arch
mkdir out && cd out && extract ../a.tgz && [[ -f d/x ]] && ok "extract .tgz" || bad "extract .tgz"
extract ../nope.xyz >/dev/null 2>&1; want 1 $? "extract: несуществующий файл → код 1"
print > ../w.unknown; extract ../w.unknown >/dev/null; want 1 $? "extract: неизвестный формат → код 1"
cd $T; up_dir=$PWD; mkdir -p 1/2/3 && cd 1/2/3 && up 3 && want "$up_dir" "$PWD" "up 3"
(( $+parameters[i] )) && bad "up оставил глобальную i" || ok "up не мусорит переменными"
psg >/dev/null 2>&1; want 1 $? "psg без аргумента → подсказка"

print -r -- "-- заметки, напоминания, буфер"
ZSH_NOTES_DIR=$T/notes; note "тестовая заметка" >/dev/null
s=$(notes тестовая); [[ $s == *тестовая* ]] && ok "note/notes" || bad "note/notes: $s"
s=$(remind 2x 2>&1); [[ $s == *формат* ]] && ok "remind проверяет формат" || bad "remind: $s"
mkdir -p "$T/bin"
printf '#!/bin/sh\ncat > "$CLIP_OUTPUT"\n' > "$T/bin/wl-copy"
chmod 700 "$T/bin/wl-copy"
(
  export WAYLAND_DISPLAY=test CLIP_OUTPUT="$T/copied"
  unset SSH_CONNECTION SSH_TTY
  path=("$T/bin" "$path[@]")
  printf 'привет\n\n' > "$T/input"
  clip "$T/input" && cmp -s "$T/input" "$T/copied" || exit 1
  CLIP_OUTPUT="$T/missing/output" clip "$T/input" 2>/dev/null && exit 1
  exit 0
) && ok "clip сохраняет переводы строк и код ошибки" || bad "clip"
(
  local host port authority scheme resource
  _netcheck_target 'http://example.test/a?b=c' && [[ $port == 80 && $scheme == http && $resource == '/a?b=c' ]] &&
  _netcheck_target 'https://[::1]:8443/page' && [[ $host == ::1 && $port == 8443 && $authority == '[::1]' ]] &&
  ! _netcheck_target 'example.test:70000'
) && ok "адреса netcheck" || bad "адреса netcheck"

printf '#!/bin/sh\nexit 0\n' > "$T/bin/nc"
printf '#!/bin/sh\nprintf "404 dns=0 tcp=0 tls=0 ttfb=0 total=0 ip=127.0.0.1 ver=1.1"\n' > "$T/bin/curl"
chmod 700 "$T/bin/nc" "$T/bin/curl"
( path=("$T/bin" "$path[@]"); netcheck 'http://127.0.0.1:8123/test' > "$T/http-report" ) && bad "HTTP 404 дал успех" || {
  command grep -Fq '404 · http://127.0.0.1:8123/test' "$T/http-report" && ok "netcheck сообщает отказ HTTP" || bad "netcheck потерял адрес"
}
print -r -- "-- палитра"
n=$(zpalette | wc -l); (( n > 50 )) && ok "палитра: $n строк" || bad "палитра: всего $n строк"
zpalette | awk -F'\t' 'NF!=3 {bad=1} END {exit bad}' && ok "формат палитры" || bad "формат палитры"

print -r -- "-- snippets / cmd"
(( ${#ZSH_SNIPPETS} > 10 )) && ok "сниппетов: ${#ZSH_SNIPPETS}" || bad "сниппеты не загрузились"

print -r -- "-- сеть и система"
sysbrief
if (( $+commands[lsof] || $+commands[ss] )); then
  s=$(killport 65432 </dev/null 2>&1); [[ $s == *никто* ]] && ok "killport свободного порта: $s" || bad "killport: $s"
else
  s=$(killport 65432 2>&1); want 1 $? "killport сообщает об отсутствии lsof/ss"
fi

print -r -- "-- starship"
if (( $+commands[starship] )); then
  s=$(ZSH_PROD=1 STARSHIP_LOG=warn starship prompt 2>&1); [[ $s == *PROD* ]] && ok "плашка PROD появляется" || bad "нет плашки PROD"
  e=$(STARSHIP_LOG=warn starship prompt 2>&1 >/dev/null); [[ -z $e ]] && ok "starship без ошибок конфига" || bad "starship: $e"
  # Каждый модуль из конфига читается отдельно: «Unknown key» (опечатка или ключ не в той секции) всплывёт здесь
  _sc=${STARSHIP_CONFIG:-$HOME/.config/starship.toml}; e=""
  for m in ${(f)"$(grep -o '^\[[a-z_]*\]' $_sc | tr -d '[]')"}; do
    e+=$(STARSHIP_LOG=warn starship module $m 2>&1 >/dev/null)
  done
  [[ -z $e ]] && ok "все секции starship.toml без предупреждений" || bad "starship.toml: $e"
  [[ -n $(STARSHIP_LOG=warn starship prompt --right 2>/dev/null) ]] && ok "правая часть промпта (время и т.д.) рисуется" || bad "правая часть промпта пустая — right_format не на верхнем уровне?"
  s=$(ZSH_WHO_USER="me@host" ZSH_WHO_ROOT= starship prompt 2>&1); [[ $s == *me@host* ]] && ok "плашка пользователя в промпте" || bad "нет плашки пользователя"
  s=$(ZSH_WHO_ROOT="⚡ root@host" starship prompt 2>&1); [[ $s == *root@host* ]] && ok "плашка root в промпте" || bad "нет плашки root"
fi

print -r -- "-- tmux.conf"
if (( $+commands[tmux] )); then
  # ошибки конфига source-file печатает в stderr (при new-session они ушли бы в окно сессии)
  e=$(tmux -L zsh-pro-test -f /dev/null new-session -d -s t 2>&1; tmux -L zsh-pro-test source-file ~/.tmux.conf 2>&1; tmux -L zsh-pro-test kill-server 2>/dev/null)
  [[ -z $e ]] && ok "tmux.conf загружается без ошибок" || bad "tmux: $e"
  # Measure the actual cursor after the prompt and its right-hand clock render.
  prompt_count() {
    awk -v user="$(id -un)" '/^30$/ {seen=1; next} seen && index($0,user) {n++} END {print n+0}'
  }
  # Record only dimensions from this synthetic pane for redraw diagnostics.
  command cat > "$T/trace-resize.zsh" <<'TRACE'
functions -c _zpro_reflow _qa_reflow
_zpro_reflow() {
  local REPLY
  _zpro_measure_prompt "$_zpro_left"
  print -r -- "$_zpro_width -> $COLUMNS, cells $REPLY + $_zpro_input_cells, cursor $(tmux display-message -t "$TMUX_PANE" -p '#{cursor_x},#{cursor_y}')" >> "$QA_RESIZE"
  _qa_reflow
}
TRACE
  tmux -L zsh-pro-margin -f /dev/null new-session -d -x 100 -y 20 -e "QA_RESIZE=$T/resize.log" 'exec zsh -i'
  tmux -L zsh-pro-margin send-keys -l "source ${(q)T}/trace-resize.zsh"
  tmux -L zsh-pro-margin send-keys Enter
  for attempt in 1 2; do
    ready="$T/margin-$attempt"
    tmux -L zsh-pro-margin send-keys -l "print -l {1..30}; touch ${(q)ready}"
    tmux -L zsh-pro-margin send-keys Enter
    gap=""
    # A cold shell may still be loading the completion cache under emulation.
    for pass in {1..300}; do
      sleep .1
      [[ -e $ready ]] || continue
      position=$(tmux -L zsh-pro-margin display-message -p '#{pane_height} #{cursor_y} #{cursor_x}')
      fields=( ${=position} )
      (( fields[3] > 0 )) || continue
      gap=$((fields[1] - fields[2] - 1))
      [[ $gap == 2 ]] && break
    done
    want 2 "$gap" "две свободные строки под промптом после прокрутки $attempt"
  done
  for phase in ожидание ввод; do
    if [[ $phase == ввод ]]; then
      tmux -L zsh-pro-margin send-keys -l "print -r -- 'resize keeps the complete command' > ${(q)T}/resize-result"
      # Wait for ZLE to finish drawing the input before sending SIGWINCH.
      for pass in {1..100}; do
        screen=$(tmux -L zsh-pro-margin capture-pane -pJ)
        [[ $screen == *"/resize-result"* ]] && break
        sleep .1
      done
      [[ $screen == *"/resize-result"* ]] || bad "tmux не показал команду до изменения ширины"
    fi
    for geometry in 44x18 120x28 52x16 100x20; do
      tmux -L zsh-pro-margin resize-window -x "${geometry%x*}" -y "${geometry#*x}"
      sleep .2
      screen=$(tmux -L zsh-pro-margin capture-pane -p)
      gap=$(print -r -- "$screen" | awk '/^30$/ {last=NR; next} last && NF {print NR-last-1; exit}')
      want 1 "$gap" "между выводом и вводом одна пустая строка ($phase, $geometry)"
      prompts=$(prompt_count <<< "$screen")
      want 1 "$prompts" "приглашение без повторов ($phase, $geometry)"
    done
  done
  # Put the cursor exactly at a wrap boundary, then expand the pane again.
  tmux -L zsh-pro-margin resize-window -x 180
  sleep .2
  edge=$(tmux -L zsh-pro-margin display-message -p '#{cursor_x}')
  tmux -L zsh-pro-margin resize-window -x "$edge"
  # tmux initially wraps the old clock below the command. Do not send a
  # second resize until ZLE has redrawn the input without that stale tail.
  for pass in {1..50}; do
    sleep .1
    narrow=$(tmux -L zsh-pro-margin capture-pane -p)
    [[ $narrow == *"/resize-result" ]] && grep -q "^180 -> $edge," "$T/resize.log" && break
  done
  [[ $narrow == *"/resize-result" ]] || bad "лишний вывод после команды на границе строки"
  tmux -L zsh-pro-margin resize-window -x 180
  # tmux may show the command and prompt while ZLE is still moving them.
  # Wait for the output and its spacer too. Keep the final checks independent.
  for pass in {1..50}; do
    sleep .1
    screen=$(tmux -L zsh-pro-margin capture-pane -p)
    prompts=$(prompt_count <<< "$screen")
    [[ $screen == *$'\n30\n\n'* && $screen == *"/resize-result"* && $prompts == 1 ]] &&
      grep -q "^$edge -> 180," "$T/resize.log" && break
  done
  if [[ $prompts != 1 || $screen != *"/resize-result"* || $narrow != *"/resize-result" ||
        $narrow != *$'\n30\n\n'* || $screen != *$'\n30\n\n'* ]]; then
    print -r -- "wrap width=$edge, polls=$pass"
    command cat "$T/resize.log"
    print -r -- "$narrow"
    tmux -L zsh-pro-margin display-message -p 'cursor=#{cursor_x},#{cursor_y}'
    print -r -- "$screen"
  fi
  [[ $narrow == *$'\n30\n\n'* ]] || bad "потеря вывода при сужении до границы строки"
  [[ $screen == *$'\n30\n\n'* ]] || bad "потеря вывода при расширении с границы строки"
  [[ $screen == *"/resize-result"* ]] || bad "после переноса исчезла строка ввода"
  want 1 "$prompts" "нет повторов после переноса точно на границе строки"
  tmux -L zsh-pro-margin send-keys Enter
  for pass in {1..100}; do [[ -s $T/resize-result ]] && break; sleep .1; done
  want 'resize keeps the complete command' "$(<"$T/resize-result")" "ввод после изменения ширины"
  for pass in {1..100}; do
    screen=$(tmux -L zsh-pro-margin capture-pane -p)
    clocks=$(print -r -- "$screen" | grep -Ec '[[:space:]][0-9]{2}:[0-9]{2}[[:space:]]*$')
    [[ $clocks == 1 ]] && break
    sleep .1
  done
  want 1 "$clocks" "после изменения ширины часы только у текущего промпта"
  for margin in 2 0 3 invalid; do
    expected_gap=$margin
    [[ $margin == invalid ]] && expected_gap=2
    ready="$T/entered-$margin"
    tmux -L zsh-pro-margin send-keys -l "ZSH_PRO_BOTTOM_MARGIN=$margin; print -l {1..30}; touch ${(q)ready}"
    tmux -L zsh-pro-margin send-keys Enter Enter Enter Enter Enter
    gap=""
    for pass in {1..100}; do
      sleep .1
      [[ -e $ready ]] || continue
      position=$(tmux -L zsh-pro-margin display-message -p '#{pane_height} #{cursor_y} #{cursor_x}')
      fields=( ${=position} )
      gap=$((fields[1] - fields[2] - 1))
      (( gap == expected_gap && fields[3] > 0 )) && break
    done
    want "$expected_gap" "$gap" "нижний отступ после пустых Enter ($margin)"
  done
  tmux -L zsh-pro-margin kill-server
fi

print -r -- "-- скорость старта"
zshtime 2>&1
print -r -- "-- самое медленное при старте (zprof)"
zshprof 12

cd ~; rm -rf $T
print; (( FAILS )) && print "ИТОГ: $FAILS проверок не прошло" || print "ИТОГ: все проверки прошли"
(( FAILS == 0 ))

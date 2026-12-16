# ══════════════════════════════════════════════════════════════════
#  10-guard.zsh — защита от «самострела»
#
#  Опасная команда не уходит сразу: первый Enter показывает предупреждение,
#  второй — выполняет. Ctrl+C — отмена. На боевых (PROD) машинах и в боевых
#  контекстах kubectl / terraform / aws проверяются и обычные изменяющие команды,
#  а в промпте горит красная плашка PROD.
#
#    guard                    — статус        guard off | on — выкл/вкл на сессию
#    guard test 'команда'     — проверить, сработает ли защита (ничего не выполняется)
#    prod on | off            — вручную включить/выключить режим PROD
#
#  Свои правила — в ~/.zshrc.local:
#    ZSH_DANGER_PATTERNS+=('регулярка@@что предупредить')      # ERE, регистр важен
#    ZSH_DANGER_PATTERNS_CI+=('регулярка@@сообщение')           # без учёта регистра
# ══════════════════════════════════════════════════════════════════

# «Боевое» имя: слово prod / prd / production, отделённое не-буквами (preprod и product — не считаются).
: ${ZSH_PROD_REGEX:='(^|[^a-z])(prod|prd|production|live)([^a-z]|$)'}
# Проверяем после ~/.zshrc.local, чтобы работал свой ZSH_PROD_REGEX
_guard_detect_prod() { [[ -z $ZSH_PROD && ${(L)HOST} =~ $ZSH_PROD_REGEX ]] && export ZSH_PROD=1; return 0; }
ZPRO_ON_START+=(_guard_detect_prod)

# ── Правила: регистр важен (проверяются по тексту как набран) ──
typeset -ga ZSH_DANGER_PATTERNS
ZSH_DANGER_PATTERNS=(
  '(^|[;&|[:space:]])rm[[:space:]]+(-[A-Za-z-]+[[:space:]]+)*"?(/|~|\$HOME|\$\{HOME\}|/\*|~/\*|\./\*|\*|\.|\.\.)/?"?([[:space:]]|$)@@rm: удаляет корень, домашнюю папку или всё в текущей папке'
  '(^|[;&|[:space:]])dd[[:space:]]+[^;&|]*of=/dev/(sd|nvme|vd|hd|xvd|mmcblk|disk)@@dd пишет прямо на диск'
  '(^|[;&|[:space:]])(mkfs(\.[a-z0-9]+)?|wipefs|shred)[[:space:]]+@@форматирование/затирание диска или файлов'
  '>[[:space:]]*/dev/(sd|nvme|vd|hd|xvd|mmcblk)@@запись в блочное устройство'
  '(^|[;&|[:space:]])(chmod|chown|chgrp)[[:space:]]+(-[A-Za-z-]+[[:space:]]+)*[^[:space:]]+[[:space:]]+/([[:space:]]|$)@@смена прав/владельца на корне /'
  ':\(\)[[:space:]]*\{@@форк-бомба'
  '(^|[;&|])[[:space:]]*(sudo[[:space:]]+(-[A-Za-z]+[[:space:]]+)*)?(shutdown|reboot|poweroff|halt|init[[:space:]]+[06]|systemctl[[:space:]]+(poweroff|reboot|halt|kexec))([[:space:]]|$)@@выключение/перезагрузка машины'
  '(^|[;&|[:space:]])(ufw[[:space:]]+(enable|reset|default[[:space:]]+deny)|iptables[[:space:]]+(-F|--flush|-P[[:space:]]+INPUT[[:space:]]+(DROP|REJECT))|ip6tables[[:space:]]+(-F|--flush)|nft[[:space:]]+flush[[:space:]]+ruleset)@@правила файрвола: легко отрезать себе доступ по SSH'
  '(^|[;&|[:space:]])systemctl[[:space:]]+(stop|disable|mask|kill)[[:space:]]+(--?[a-z-]+[[:space:]]+)*(ssh|sshd|ssh\.socket|sshd\.socket|networking|NetworkManager|systemd-networkd|tailscaled|wg-quick@[^[:space:]]+)(\.service)?([[:space:]]|$)@@остановка SSH/сети: можно потерять доступ к серверу'
  '(^|[;&|[:space:]])service[[:space:]]+(ssh|sshd|networking|NetworkManager)[[:space:]]+(stop|disable)@@остановка SSH/сети: можно потерять доступ к серверу'
  '(^|[;&|[:space:]])(ifdown|ip[[:space:]]+link[[:space:]]+set[[:space:]]+[^[:space:]]+[[:space:]]+down|nmcli[[:space:]]+(con|connection|device)[[:space:]]+(down|delete|disconnect))@@отключение сетевого интерфейса'
  '(^|[;&|[:space:]])kill[[:space:]]+(-[0-9A-Z]+[[:space:]]+(-1|1)|1)([[:space:]]|$)@@kill по PID 1 / -1 убьёт систему или все процессы'
  '(^|[;&|[:space:]])crontab[[:space:]]+-r@@crontab -r удалит ВСЕ задачи без подтверждения (рядом с -e)'
  '(^|[;&|[:space:]])(userdel|deluser|groupdel)[[:space:]]@@удаление пользователя/группы'
  '(^|[;&|[:space:]])git[[:space:]]+push([[:space:]]+[^;&|]*)?[[:space:]](--force|-f)([[:space:]]|$)@@git push --force перезапишет историю на сервере (безопаснее --force-with-lease)'
  '(^|[;&|[:space:]])git[[:space:]]+push[[:space:]]+[^;&|]*(--delete|[[:space:]]:[^[:space:]]+)@@git push удаляет ветку/тег на сервере'
  '(^|[;&|[:space:]])git[[:space:]]+(reset[[:space:]]+--hard|clean[[:space:]]+-[A-Za-z]*[fx][A-Za-z]*|checkout[[:space:]]+(--[[:space:]]+)?\.|restore[[:space:]]+(--[[:space:]]+)?\.|stash[[:space:]]+(drop|clear)|branch[[:space:]]+-D|filter-branch|reflog[[:space:]]+expire|gc[[:space:]]+--prune=now)([[:space:]]|$)@@git: необратимо удалит изменения, ветки или историю'
  '(^|[;&|[:space:]])docker[[:space:]]+(system|volume|image|container|network|builder)[[:space:]]+prune@@docker prune удалит неиспользуемое (в т.ч. тома с данными)'
  '(^|[;&|[:space:]])docker[[:space:]]+volume[[:space:]]+rm@@удаление тома с данными'
  '(^|[;&|[:space:]])docker([[:space:]]+compose|-compose)[[:space:]]+down([[:space:]]+[^;&|]*)?[[:space:]](-v|--volumes)([[:space:]]|$)@@compose down -v удалит тома с данными'
  '(^|[;&|[:space:]])docker[[:space:]]+(rm|kill|stop)[[:space:]]+(-[A-Za-z-]+[[:space:]]+)*\$\(docker[[:space:]]+ps@@массовое удаление/остановка всех контейнеров'
  '(^|[;&|[:space:]])kubectl[[:space:]]+(delete|drain|replace[[:space:]]+--force)([[:space:]]|$)@@kubectl: удаление ресурсов / вывод ноды из кластера'
  '(^|[;&|[:space:]])helm[[:space:]]+(uninstall|delete)([[:space:]]|$)@@helm: удаление релиза'
  '(^|[;&|[:space:]])(terraform|tofu)[[:space:]]+(destroy|apply[[:space:]]+[^;&|]*-auto-approve)@@terraform: destroy или apply без подтверждения'
  '(curl|wget)[[:space:]][^|;&]*\|[[:space:]]*(sudo[[:space:]]+(-[A-Za-z]+[[:space:]]+)*)?(ba|z|da|k)?sh([[:space:]]|$)@@запуск скрипта из сети вслепую (curl | sh) — лучше скачать и прочитать'
  '(^|[;&|[:space:]])find[[:space:]]+[^;&|]*(-delete|-exec[[:space:]]+rm)@@find с удалением — сперва прогони без -delete'
)

# ── Правила без учёта регистра (проверяются по тексту в нижнем регистре) ──
typeset -ga ZSH_DANGER_PATTERNS_CI
ZSH_DANGER_PATTERNS_CI=(
  '(^|[^a-z_])drop[[:space:]]+(table|database|schema|index)@@SQL: DROP удаляет данные безвозвратно'
  '(^|[^a-z_])truncate[[:space:]]+table@@SQL: TRUNCATE очищает таблицу'
  'redis-cli[^;&|]*(flushall|flushdb)@@Redis: очистка всех данных'
  'dropdatabase@@MongoDB: удаление базы'
)

# ── Только на PROD-хосте (по имени машины или после `prod on`) ──
typeset -ga ZSH_PROD_PATTERNS
ZSH_PROD_PATTERNS=(
  '(^|[;&|[:space:]])(rm|mv|kill|killall|pkill|truncate)[[:space:]]@@удаление / перемещение / остановка процессов'
  '(^|[;&|[:space:]])(systemctl|service)[[:space:]]+[^;&|]*(stop|restart|reload|disable|enable|mask|start|daemon-reload)@@управление службами'
  '(^|[;&|[:space:]])docker([[:space:]]+compose|-compose)?[[:space:]]+(rm|stop|restart|kill|up|down|run|exec|pull|build|rmi|volume|network|system)([[:space:]]|$)@@управление контейнерами'
  '(^|[;&|[:space:]])(apt|apt-get|dnf|yum|pip|pip3|npm)[[:space:]]+(-[A-Za-z-]+[[:space:]]+)*(install|remove|purge|upgrade|dist-upgrade|full-upgrade|autoremove)@@установка/удаление пакетов'
  '(^|[;&|[:space:]])git[[:space:]]+(pull|push|checkout|switch|reset|merge|rebase|commit|stash|cherry-pick|apply|clean|restore)([[:space:]]|$)@@изменение кода на боевой машине'
  '(^|[;&|[:space:]])(psql|mysql|mariadb|mongosh|mongo|redis-cli|sqlite3)([[:space:]]|$)@@прямой доступ к базе'
  '(^|[;&|[:space:]])(vi|vim|nvim|nano|tee)[[:space:]]+(-[A-Za-z-]+[[:space:]]+)*/(etc|opt|srv|usr|var/www)@@правка боевого конфига'
  '(^|[;&|[:space:]])sed[[:space:]]+(-[A-Za-z-]+[[:space:]]+)*-i@@правка файлов на месте (sed -i)'
)

# ── Боевые контексты: что считается изменяющей командой ──
typeset -gA ZSH_CTX_MUTATING
ZSH_CTX_MUTATING=(
  kube      '(^|[;&|[:space:]])(kubectl|k|oc)[[:space:]]+([^;&|]*[[:space:]])?(apply|create|delete|edit|patch|replace|scale|rollout|drain|cordon|uncordon|taint|label|annotate|set|exec|cp|run|expose|autoscale|debug)([[:space:]]|$)|(^|[;&|[:space:]])helm[[:space:]]+([^;&|]*[[:space:]])?(install|upgrade|uninstall|delete|rollback)([[:space:]]|$)'
  terraform '(^|[;&|[:space:]])(terraform|tofu)[[:space:]]+([^;&|]*[[:space:]])?(apply|destroy|import|taint|untaint|state|force-unlock)([[:space:]]|$)'
  aws       '(^|[;&|[:space:]])aws[[:space:]]+([a-z0-9-]+[[:space:]]+)+(delete|terminate|remove|put|create|update|modify|deregister|detach|attach|run|stop|start|reboot|revoke|authorize|rm|sync|cp|mv)[a-z0-9-]*'
)

# Имя боевого контекста для семейства команд: REPLY = имя, код 0 — контекст «боевой».
# Сначала смотрим явные флаги в самой команде (--context prod, --profile prod), потом — текущий контекст.
_guard_ctx_name() {
  local kind=$1 line=$2 ctx="" f l
  REPLY=""
  case $kind in
    kube)
      local -a words opts
      words=(${(z)line})
      local i w
      for (( i=1; i<=${#words}; i++ )); do
        w=${(Q)words[i]}
        case $w in
          --context|--kube-context) (( i++ )); ctx=${(Q)words[i]} ;;
          --context=*|--kube-context=*) ctx=${w#*=} ;;
          --kubeconfig) (( i++ )); opts=(--kubeconfig "${(Q)words[i]}") ;;
          --kubeconfig=*) opts=(--kubeconfig "${w#*=}") ;;
        esac
      done
      if [[ -z $ctx ]] && (( $+commands[kubectl] )); then ctx=$(command kubectl "${opts[@]}" config current-context 2>/dev/null)
      elif [[ -z $ctx ]]; then
        local configs=${KUBECONFIG:-$HOME/.kube/config}
        [[ -n $opts[2] ]] && configs=$opts[2]
        for f in "${(@s.:.)configs}"; do
          [[ -r $f ]] || continue
          while IFS= read -r l; do
            if [[ $l == current-context:* ]]; then ctx=${l#current-context:}; ctx=${ctx//[\'\"[:space:]]/}; [[ -n $ctx ]] && break 2; fi
          done < "$f"
        done
      fi ;;
    terraform)
      ctx=${TF_WORKSPACE:-}
      [[ -z $ctx && -r .terraform/environment ]] && ctx=$(<.terraform/environment) ;;
    aws)
      if [[ $line =~ '--profile[= ]+([^[:space:]]+)' ]]; then ctx=$match[1]
      else ctx=${AWS_PROFILE:-${AWS_DEFAULT_PROFILE:-${AWS_VAULT:-}}}; fi ;;
  esac
  [[ -n $ctx && ${(L)ctx} =~ $ZSH_PROD_REGEX ]] || return 1
  REPLY=$ctx
}

# Главная проверка. Код 0 — команда рискованная, причина в $REPLY.
_guard_reason() {
  local line=$1 token word head=1 skip=0 depth=0 segment="" rendered="" value wrapper="" cmd=""
  local -a words
  if [[ $line == ':(){'* ]]; then _guard_match "$line" && return 0; fi
  words=( ${(z)line} )
  while (( $#words )); do
    token=$words[1]; shift words
    case $token in
      '|'|'||'|'&&'|';'|'&'|$'\n')
        [[ -n $segment ]] && _guard_match "$segment" && return 0
        rendered+=" $segment $token"; segment=""; head=1; skip=0; wrapper=""; cmd=""; depth=0; continue ;;
    esac
    word=${(Q)token}
    if (( head )); then
      if (( skip )); then skip=0; continue; fi
      if [[ -n $wrapper ]]; then
        case $word in -u|-g|-h|-p|-C|--user|--group|--host|--chdir|--unset) skip=1; continue;; -*) continue;; esac
      fi
      [[ $word =~ '^[A-Za-z_][A-Za-z_0-9]*=' ]] && continue
      case ${word:t} in sudo|command|env|builtin|noglob) wrapper=${word:t}; continue;; esac
      if [[ $token == "$word" && -n ${aliases[$word]} ]] && (( depth++ < 8 )); then
        value=$aliases[$word]; words=( ${(z)value} "$words[@]" ); continue
      fi
      word=${word:t}; cmd=${(L)word}; head=0
    elif [[ $cmd == (update|delete) ]]; then word=$token
    elif [[ $cmd == (man|echo|print|printf|grep|rg|cat|less|note|remind) && $word != "$token" ]]; then word=argument
    fi
    segment+=${segment:+ }$word
  done
  [[ -n $segment ]] && _guard_match "$segment" && return 0
  # Cross-command patterns (e.g. a pipe) require operators from the lexer.
  [[ -n $rendered ]] && _guard_match "$rendered $segment" && return 0
  return 1
}

_guard_unfiltered_sql() {
  # Preserve statement boundaries while discarding quoted text and comments.
  LC_ALL=C awk '
    function unfiltered(s) {
      if (!match(s, /(^|[^a-z_])(delete[[:space:]]+from|update[[:space:]]+[a-z0-9_.]+[[:space:]]+set)[[:space:]]/)) return 0
      return substr(s, RSTART + RLENGTH) !~ /(^|[^a-z0-9_])where([^a-z0-9_]|$)/
    }
    {
      for (i=1; i<=length($0); i++) {
        c=substr($0,i,1); pair=substr($0,i,2)
        if (block) { if (pair=="*/") { block=0; i++ }; continue }
        if (quote!="") {
          if (c==quote) { if (substr($0,i+1,1)==quote) i++; else quote="" }
          continue
        }
        # A leading --command or --execute is part of the client invocation.
        if (pair=="--" && s ~ /(^|[^a-z_])(update|delete)[[:space:]]/) break
        if (pair=="/*") { block=1; s=s " "; i++; continue }
        if (c=="\047" || c=="\"" || c=="`") { quote=c; s=s "identifier"; continue }
        if (c==";") { if (unfiltered(s)) found=1; s=""; continue }
        s=s c
      }
      s=s " "
    }
    END { exit !(found || unfiltered(s)) }'
}

_guard_match() {
  local line=$1 lc=${(L)1} e re msg kind first=${1%%[[:space:]]*}
  REPLY=""
  # Справочные команды (man, echo, grep…) не проверяем, но только если в строке нет цепочек и перенаправлений.
  if [[ $first == (man|which|type|whereis|help|echo|print|printf|grep|egrep|rg|cat|bat|less|tldr|cheat|alias|guard|note|remind) \
        && $line != *[\;\&\|\`\>$'\n']* && $line != *'$('* ]]; then
    return 1
  fi
  for e in "${ZSH_DANGER_PATTERNS[@]}"; do
    re=${e%%@@*}; msg=${e#*@@}
    [[ $line =~ $re ]] && { REPLY=$msg; return 0; }
  done
  for e in "${ZSH_DANGER_PATTERNS_CI[@]}"; do
    re=${e%%@@*}; msg=${e#*@@}
    [[ $lc =~ $re ]] && { REPLY=$msg; return 0; }
  done
  if [[ $lc == *delete* || $lc == *update* ]] && _guard_unfiltered_sql <<< "$lc"; then
    REPLY="SQL: DELETE/UPDATE без WHERE заденет все строки"; return 0
  fi
  if [[ -n $ZSH_PROD ]]; then
    for e in "${ZSH_PROD_PATTERNS[@]}"; do
      re=${e%%@@*}; msg=${e#*@@}
      [[ $line =~ $re ]] && { REPLY="🔴 PROD ($HOST): $msg"; return 0; }
    done
  fi
  for kind in ${(k)ZSH_CTX_MUTATING}; do
    re=$ZSH_CTX_MUTATING[$kind]
    if [[ $line =~ $re ]] && _guard_ctx_name $kind "$line"; then
      REPLY="🔴 боевой контекст $kind=$REPLY: команда меняет прод"; return 0
    fi
  done
  return 1
}

# ── Перехват Enter ──
typeset -g _GUARD_ARMED=""
# Запоминаем текущий accept-line (его мог обернуть плагин) и зовём его же после проверки.
(( $+widgets[_guard_orig_accept_line] )) || zle -A accept-line _guard_orig_accept_line

_guard_accept_line() {
  if [[ -n $BUFFER && -z $ZSH_GUARD_OFF ]] && _guard_reason "$BUFFER"; then
    local signature="$PWD"$'\t'"$ZSH_PROD"$'\t'"$REPLY"$'\t'"$BUFFER"
    if [[ $_GUARD_ARMED != "$signature" ]]; then
      _GUARD_ARMED=$signature
      local why=$REPLY
      _is_ssh && [[ $why == *выключение* ]] && why+=" (ты по SSH!)"
      zle -M "⚠ $why — Enter ещё раз выполнит, Ctrl+C отменит"
      return 0
    fi
  fi
  _GUARD_ARMED=""
  zle _guard_orig_accept_line
}
zle -N accept-line _guard_accept_line

_guard_reset() { _GUARD_ARMED=""; }             # новая строка ввода — защита снова «взведена»
add-zsh-hook precmd _guard_reset
autoload -Uz add-zle-hook-widget
add-zle-hook-widget line-finish _guard_reset
_guard_refresh() { [[ $_GUARD_ARMED == *$'\t'"$BUFFER" ]] || _GUARD_ARMED=""; return 0; }
add-zle-hook-widget line-pre-redraw _guard_refresh

# ── Управление ──
guard() {
  case $1 in
    off)  ZSH_GUARD_OFF=1;  print -P "%F{yellow}защита ВЫКЛЮЧЕНА до конца сессии (guard on — вернуть)%f" ;;
    on)   unset ZSH_GUARD_OFF; print -P "%F{green}защита включена%f" ;;
    test) shift
          [[ $# -gt 0 ]] || { print "использование: guard test 'команда'"; return 1; }
          if _guard_reason "$*"; then print -r -- "⚠ сработает: ${REPLY//[[:cntrl:]]/}"
          else print -P "%F{green}✓ пропустит без вопросов%f"; fi ;;
    *)    local gs="%F{green}включена%f" ps="выкл"          # ${x:-…} при заданном x печатал «1»
          [[ -n $ZSH_GUARD_OFF ]] && gs="%F{yellow}выключена%f"
          [[ -n $ZSH_PROD ]] && ps="%F{red}ВКЛ%f"
          print -P "защита: $gs · PROD-режим: $ps"
          print "  guard test 'команда' · guard on|off · prod on|off" ;;
  esac
}

prod() {
  case $1 in
    on)  export ZSH_PROD=1;  print -P "%F{red}PROD-режим ВКЛ%f — строгая защита, красная плашка в промпте" ;;
    off) unset ZSH_PROD;     print -P "%F{green}PROD-режим выкл%f" ;;
    *)   if [[ -n $ZSH_PROD ]]; then print -P "PROD-режим: %F{red}ВКЛ%f  (prod off — выключить)"
         else print "PROD-режим: выкл  (prod on — включить)"; fi ;;
  esac
}

zdoc guard "защита от опасных команд: guard test 'cmd' | on | off"
zdoc prod  "ручной режим PROD (красная плашка + строгая защита): prod on | off"
zkey "Enter, Enter" "подтвердить опасную команду (первый Enter только предупреждает)"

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
typeset -ga ZSH_DANGER_PATTERNS ZSH_DANGER_PATTERNS_CI ZSH_PROD_PATTERNS
typeset -gA ZSH_CTX_MUTATING
() {
# b, e — границы слова; a — любые аргументы перед нужным;
# o — общие ключи перед подкомандой, со значением или без: git -C каталог push
local b='(^|[;&|[:space:]])' e='([[:space:]]|$)' a='([^;&|]*[[:space:]])?'
local o='(-[^[:space:]]+[[:space:]]+([^-[:space:]][^[:space:]]*[[:space:]]+)?)*'
local disk='/dev/(sd|nvme|vd|hd|xvd|mmcblk|disk|mapper/|dm-|md[0-9])'
local sysdir='/(bin|boot|dev|etc|home|lib[a-z0-9]*|opt|proc|root|run|sbin|srv|sys|usr|var)'
local docker='(docker|podman|nerdctl)[[:space:]]+'$o
local compose='('$docker'compose|(docker|podman)-compose)[[:space:]]+'$o
ZSH_DANGER_PATTERNS=(
  $b'rm[[:space:]]+'$a'"?(/\*?|\*/?|\.\*|(~[a-z0-9_-]*|\$HOME|\$\{HOME\}|\$PWD|\$\{PWD\}|\.\.?|/home/[^/[:space:]]+|'$sysdir')(/\*?)?)"?'$e'@@rm: удаляет корень, системный или домашний каталог либо всё в текущей папке@@rm deletes the root, a system or home directory, or everything in the current directory'
  $b'dd[[:space:]]+[^;&|]*of='$disk'@@dd пишет прямо на диск@@dd writes directly to a disk'
  $b'(mkfs(\.[a-z0-9]+)?|wipefs|shred|blkdiscard)[[:space:]]+@@форматирование/затирание диска или файлов@@formats or wipes a disk or files'
  '(>[|!]?[[:space:]]*|'$b'tee[[:space:]]+'$a')'$disk'@@запись в блочное устройство@@writes to a block device'
  $b'(chmod|chown|chgrp)[[:space:]]+('$a'/\*?|'$a'(-[A-Za-z]*R[A-Za-z]*|--recursive)[[:space:]]+'$a$sysdir'(/\*?)?|'$a$sysdir'(/\*?)?[[:space:]]+'$a'(-[A-Za-z]*R[A-Za-z]*|--recursive))'$e'@@смена прав/владельца на корне / или на всём системном каталоге@@changes permissions or ownership on / or a whole system directory'
  ':\(\)[[:space:]]*\{@@форк-бомба@@fork bomb'
  '(^|[;&|])[[:space:]]*(shutdown|reboot|poweroff|halt|(init|telinit)[[:space:]]+[06]|systemctl[[:space:]]+'$o'(poweroff|reboot|halt|kexec|rescue|emergency|isolate[[:space:]]+(poweroff|reboot|halt|rescue|emergency)(\.target)?))'$e'@@выключение/перезагрузка машины@@shuts down or restarts the machine'
  $b'(ufw[[:space:]]+'$o'(enable|reset|default[[:space:]]+deny|(deny|reject)[[:space:]]+'$a'(22(/tcp)?|ssh|OpenSSH)'$e')|ip6?tables[[:space:]]+'$o'(-F|--flush|(-P|--policy)[[:space:]]+INPUT[[:space:]]+(DROP|REJECT))|nft[[:space:]]+'$o'flush[[:space:]]+(ruleset|table|chain))@@правила файрвола: легко отрезать себе доступ по SSH@@firewall rules may cut off SSH access'
  $b'systemctl[[:space:]]+'$o'(stop|disable|mask|kill)[[:space:]]+'$a'(ssh|sshd|ssh\.socket|sshd\.socket|networking|NetworkManager|systemd-networkd|tailscaled|wg-quick@[^[:space:]]+)(\.service)?'$e'@@остановка SSH/сети: можно потерять доступ к серверу@@stopping SSH or networking may disconnect you'
  $b'service[[:space:]]+(ssh|sshd|networking|NetworkManager)[[:space:]]+(stop|disable)@@остановка SSH/сети: можно потерять доступ к серверу@@stopping SSH or networking may disconnect you'
  $b'(ifdown|ifconfig[[:space:]]+[^[:space:]]+[[:space:]]+down|ip[[:space:]]+'$o'((l|link)[[:space:]]+(s|set)[[:space:]]+'$a'down|(l|link)[[:space:]]+del(ete)?|(a|addr|address|r|route)[[:space:]]+flush|(r|route)[[:space:]]+del(ete)?[[:space:]]+default)|nmcli[[:space:]]+'$o'((c|con|connection|d|dev|device)[[:space:]]+(down|delete|disconnect)|(n|net|networking)[[:space:]]+off))'$e'@@отключение сетевого интерфейса или маршрута@@disables a network interface or route'
  $b'kill[[:space:]]+(((-s|-n)[[:space:]]+[^[:space:]]+[[:space:]]+|-[0-9A-Z]+[[:space:]]+)(--[[:space:]]+)?|--[[:space:]]+)?([^-[:space:]][^[:space:]]*[[:space:]]+)*1'$e'@@kill по PID 1 / -1 убьёт систему или все процессы@@kill with PID 1 or -1 can stop the system or all processes'
  $b'kill[[:space:]]+((-s|-n)[[:space:]]+[^[:space:]]+[[:space:]]+|-[0-9A-Z]+[[:space:]]+|--[[:space:]]+)+-1'$e'@@kill по PID 1 / -1 убьёт систему или все процессы@@kill with PID 1 or -1 can stop the system or all processes'
  $b'crontab[[:space:]]+'$a'-r@@crontab -r удалит ВСЕ задачи без подтверждения (рядом с -e)@@crontab -r deletes ALL jobs without confirmation'
  $b'(userdel|deluser|groupdel|delgroup)[[:space:]]@@удаление пользователя/группы@@deletes a user or group'
  $b'git[[:space:]]+'$o'push[[:space:]]+'$a'(--force|--mirror|-[A-Za-z]*f[A-Za-z]*|\+[^[:space:]]+)'$e'@@git push --force перезапишет историю на сервере (безопаснее --force-with-lease)@@git push --force overwrites remote history. Consider --force-with-lease'
  $b'git[[:space:]]+'$o'push[[:space:]]+'$a'(--delete|--prune|-[A-Za-z]*d[A-Za-z]*|:[^[:space:]]+)'$e'@@git push удаляет ветку/тег на сервере@@deletes a remote branch or tag'
  $b'git[[:space:]]+'$o'(reset[[:space:]]+'$a'--hard|clean[[:space:]]+'$a'(--force|-[A-Za-z]*[fx][A-Za-z]*)|(checkout|switch)[[:space:]]+'$a'(-f|--force|--discard-changes)|checkout[[:space:]]+'$a'(\./?|:/|\*)|restore[[:space:]]+(((-s|--source)[[:space:]]+[^[:space:]]+|--source=[^[:space:]]+|-q|--quiet|--)[[:space:]]+)*(\./?|:/|\*)|restore[[:space:]]+'$a'(--worktree|-[A-Z]*W[A-Z]*)[[:space:]]+'$a'(\./?|:/|\*)|stash[[:space:]]+(drop|clear)|branch[[:space:]]+'$a'(-[A-Za-z]*D[A-Za-z]*|(-d|--delete)[[:space:]]+'$a'(-f|--force)|(-f|--force)[[:space:]]+'$a'(-d|--delete))|worktree[[:space:]]+remove[[:space:]]+'$a'(-f|--force)|filter-branch|filter-repo|reflog[[:space:]]+(expire|delete)|gc[[:space:]]+'$a'--prune=(now|all))'$e'@@git: необратимо удалит изменения, ветки или историю@@Git may permanently delete changes, branches or history'
  $b$docker'(system|volume|image|container|network|builder)[[:space:]]+prune@@docker prune удалит неиспользуемое (в т.ч. тома с данными)@@docker prune removes unused resources, possibly including data volumes'
  $b$docker'volume[[:space:]]+(rm|remove)'$e'@@удаление тома с данными@@deletes a data volume'
  $b$compose'down[[:space:]]+'$a'(-[a-z]*v[a-z]*|--volumes)'$e'@@compose down -v удалит тома с данными@@compose down -v deletes data volumes'
  $b$docker'((container[[:space:]]+)?(rm|remove|kill|stop)[[:space:]]+'$a'(\$\(|`)[[:space:]]*'$docker'(container[[:space:]]+)?(ps|ls)|(container[[:space:]]+)?(ps|ls)[^;&|]*\|[[:space:]]*xargs[[:space:]]+'$a$docker'(container[[:space:]]+)?(rm|remove|kill|stop))@@массовое удаление/остановка всех контейнеров@@removes or stops all containers'
  $b'(kubectl|oc)[[:space:]]+'$o'(delete|drain|replace[[:space:]]+'$a'--force)'$e'@@kubectl: удаление ресурсов / вывод ноды из кластера@@kubectl deletes resources or drains a node'
  $b'helm[[:space:]]+'$o'(uninstall|delete|del|un)'$e'@@helm: удаление релиза@@Helm removes a release'
  $b'(terraform|tofu)[[:space:]]+'$o'(destroy|apply[[:space:]]+'$a'--?(auto-approve|destroy))@@terraform: destroy или apply без подтверждения@@Terraform destroy or unattended apply'
  '(curl|wget)[[:space:]][^|;&]*\|([^|;&]+\|)*[[:space:]]*(ba|z|da|k)?sh'$e'@@запуск скрипта из сети вслепую (curl | sh) — лучше скачать и прочитать@@runs an unreviewed download (curl | sh). Read the script first'
  '(curl|wget)[[:space:]][^|;&]*\|([^|;&]+\|)*[[:space:]]*(python[0-9.]*|perl|ruby|node)([[:space:]]+-)?[[:space:]]*([;&|]|$)@@запуск скрипта из сети вслепую (curl | sh) — лучше скачать и прочитать@@runs an unreviewed download (curl | sh). Read the script first'
  $b'(((ba|z|da|k)?sh|python[0-9.]*|perl|ruby|node)[[:space:]]+(-[^[:space:]]+[[:space:]]+)*(-[A-Za-z]*[ce][[:space:]]+(\$\(|`)|<\()|(source|\.)[[:space:]]+<\(|eval[[:space:]]+(\$\(|`))[[:space:]]*(sudo[[:space:]]+)?(curl|wget)[[:space:]]@@запуск скрипта из сети вслепую (sh -c "$(curl …)") — лучше скачать и прочитать@@runs an unreviewed download (sh -c "$(curl …)"). Read the script first'
  $b'find[[:space:]]+([^;&|]*(-delete'$e'|-exec(dir)?[[:space:]]+([^;&|]*/)?(sudo[[:space:]]+)?(rm|unlink)[[:space:]]|-exec(dir)?[[:space:]]+([^[:space:]]*/)?(ba|z|da|k)?sh[[:space:]]+-c[[:space:]]+'$a'(rm|unlink)[[:space:]])|[^;&|]*\|[[:space:]]*xargs[[:space:]]+(-[^[:space:]]+[[:space:]]+([0-9{}%]+[[:space:]]+)?)*(sudo[[:space:]]+)?(rm|unlink)'$e')@@find с удалением — сперва прогони без -delete@@find deletes files. Try running without -delete first'
)

# ── Правила без учёта регистра (проверяются по тексту в нижнем регистре) ──
ZSH_DANGER_PATTERNS_CI=(
  '(^|[^a-z_])drop[[:space:]]+(table|database|schema|index)@@SQL: DROP удаляет данные безвозвратно@@SQL DROP permanently deletes data'
  $b'(dropdb|mysqladmin[[:space:]]+'$a'drop)[[:space:]]@@SQL: DROP удаляет данные безвозвратно@@SQL DROP permanently deletes data'
  '(^|[^a-z_])truncate[[:space:]]+table@@SQL: TRUNCATE очищает таблицу@@SQL TRUNCATE empties a table'
  'redis-cli[^;&|]*(flushall|flushdb)@@Redis: очистка всех данных@@Redis clears all data'
  'dropdatabase@@MongoDB: удаление базы@@MongoDB deletes a database'
)

# ── Только на PROD-хосте (по имени машины или после `prod on`) ──
ZSH_PROD_PATTERNS=(
  $b'(rm|mv|kill|killall|pkill|truncate)[[:space:]]@@удаление / перемещение / остановка процессов@@deletes or moves files or stops processes'
  $b'(systemctl|service)[[:space:]]+[^;&|]*(stop|restart|reload|disable|enable|mask|start|daemon-reload)@@управление службами@@manages services'
  $b'('$docker'|'$compose')(compose[[:space:]]+)?(rm|stop|restart|kill|up|down|run|exec|pull|build|rmi|volume|network|system)'$e'@@управление контейнерами@@manages containers'
  $b'(apt|apt-get|dnf|yum|pip|pip3|npm)[[:space:]]+'$o'(install|remove|purge|upgrade|dist-upgrade|full-upgrade|autoremove)@@установка/удаление пакетов@@installs or removes packages'
  $b'git[[:space:]]+'$o'(pull|push|checkout|switch|reset|merge|rebase|commit|stash|cherry-pick|apply|clean|restore)'$e'@@изменение кода на боевой машине@@changes code on a production machine'
  $b'(psql|mysql|mariadb|mongosh|mongo|redis-cli|sqlite3)'$e'@@прямой доступ к базе@@accesses a database directly'
  '('$b'(vi|vim|nvim|nano|tee)[[:space:]]+'$a'|>[|!]?[[:space:]]*)/(etc|opt|srv|usr|var/www)/@@правка боевого конфига@@edits production configuration'
  $b'sed[[:space:]]+'$a'(-[A-Za-z]*i|--in-place)@@правка файлов на месте (sed -i)@@edits files in place (sed -i)'
)

# ── Боевые контексты: что считается изменяющей командой ──
ZSH_CTX_MUTATING=(
  kube      $b'(kubectl|k|oc)[[:space:]]+'$a'(apply|create|delete|edit|patch|replace|scale|rollout|drain|cordon|uncordon|taint|label|annotate|set|exec|cp|run|expose|autoscale|debug)'$e'|'$b'helm[[:space:]]+'$a'(install|upgrade|uninstall|delete|rollback)'$e
  terraform $b'(terraform|tofu)[[:space:]]+'$a'(apply|destroy|import|taint|untaint|state|force-unlock)'$e
  aws       $b'aws[[:space:]]+'$o'([a-z0-9-]+[[:space:]]+'$o')+(delete|terminate|remove|put|create|update|modify|deregister|detach|attach|run|stop|start|reboot|revoke|authorize|rm|sync|cp|mv)[a-z0-9-]*'
)
}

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
      # Во вставке из многих команд текущий контекст спрашиваем один раз
      if [[ -z $ctx ]] && (( $+commands[kubectl] )); then
        f="kube ${opts[2]}"
        (( $+context_names[$f] )) || context_names[$f]=$(command kubectl "${opts[@]}" config current-context 2>/dev/null)
        ctx=$context_names[$f]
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
      f=.terraform/environment
      [[ $line =~ '-chdir=([^[:space:]]+)' ]] && f=${~match[1]}/$f
      [[ -z $ctx && -r $f ]] && ctx=$(<"$f") ;;
    aws)
      if [[ $line =~ '--profile[= ]+([^[:space:]]+)' ]]; then ctx=$match[1]
      else ctx=${AWS_PROFILE:-${AWS_DEFAULT_PROFILE:-${AWS_VAULT:-}}}; fi ;;
  esac
  [[ -n $ctx && ${(L)ctx} =~ $ZSH_PROD_REGEX ]] || return 1
  REPLY=$ctx
}

# ── Разбор строки на команды ──
# Правила проверяют каждую команду отдельно, без sudo, алиасов и кавычек. Команды
# внутри $(…), `…`, блоков if/for/case/{ } и строк sh -c '…' — такие же команды.

# Команды, которые только показывают свои аргументы
_ZPRO_GUARD_TEXT='(man|which|type|whence|whereis|help|echo|print|printf|grep|egrep|rg|cat|bat|less|tldr|cheat|alias|guard|note|remind)'
# Обёртки перед самой командой и их короткие ключи, у которых значение идёт отдельным словом
typeset -gA _ZPRO_GUARD_WRAP
_ZPRO_GUARD_WRAP=(
  sudo ughpCDRTrt  doas uC  command -  env uCS  builtin -  noglob -  nocorrect -  nohup -  setsid -
  exec a  time fo  nice n  ionice cnpPu  stdbuf ioe  timeout ks  chroot -
)

# Тексты команд, вложенных в одно слово: reply
_guard_subst() {
  local rest=$1 quote="" body
  local -a words
  # Слово целиком — подстановка, частый случай
  if [[ $rest == \$\(*\) ]]; then reply=("${rest[3,-2]}"); return; fi
  reply=()
  while true; do
    rest=${rest#${rest%%[\\\'\"\`\$\<\>=]*}}
    case $rest in
      '') return ;;
      \\*) rest=${rest#??} ;;
      \"*) [[ -n $quote ]] && quote="" || quote=1; rest=${rest#?} ;;
      \$\'*) [[ -n $quote ]] && rest=${rest#??} || rest=${rest##\$\'([^\\\']|\\?)#(\'|)} ;;
      \'*) [[ -n $quote ]] && rest=${rest#?} || rest=${rest##\'[^\']#(\'|)} ;;
      \`*) body=${rest##\`([^\\\`]|\\?)#}; body=${rest[2,$#rest-$#body]}
           reply+=("${body//\\\`/\`}"); rest=${rest[$#body+3,-1]} ;;
      \$\(*|[\<\>=]\(*)
        if [[ -n $quote && $rest != \$* ]]; then rest=${rest#??}; continue; fi
        # Конец подстановки находит сам лексер zsh: внутри бывают кавычки, скобки и case
        words=( ${(Z+C+)rest} ); body=$words[1]
        rest=${rest#"$body"}; body=${body#??}; body=${body%\)*}
        [[ -n $body ]] && reply+=("$body") ;;
      *) rest=${rest#?} ;;
    esac
  done
}

# Текст между <<EOF и EOF — данные, а не команды. Его выполнит только оболочка.
_guard_heredocs() {
  local text=$1 line body tag shell='(^|[;&|/[:space:]])((ba|z|da|k)?sh|ssh|su)([;&|[:space:]]|$)'
  local -a lines kept
  local -i i=1 end
  lines=( "${(@f)text}" )
  while (( i <= $#lines )); do
    line=$lines[i]; kept+=("$line"); (( i++ ))
    [[ $line == *'<<'* && $line =~ $'(^|[^<])<<-?[[:space:]]*["\'\\\\]?([A-Za-z0-9_.-]+)' ]] || continue
    tag=$match[2]
    end=${lines[(ib:i:)[[:blank:]]#$tag]}
    (( end <= $#lines )) || continue            # это не heredoc: например, $((1 << 3))
    body=${(F)lines[i,end-1]}
    if [[ $line =~ $shell ]]; then _guard_parse "$body"
    elif [[ $line != (|*[[:space:]\;\&\|])(cat|tee)[[:space:]]* ]]; then segments+=("$body"); fi
    i=end+1
  done
  REPLY=${(F)kept}
}

# Состояние разбора объявлено здесь. Вложенная команда начинает со своим.
#   closing — чего ждём: конца a=( … ), for (( … )) или шаблона case
#   expect  — чем будет следующее слово: целью перенаправления или значением ключа
_guard_parse() {
  local text=$1 segment="" plain="" tail="" rendered="" operators="" wrapper="" cmd="" shows="" piped="" closing="" expect=""
  local -i head=1 positional=0 from
  local -a args busy tokens
  (( level < 8 )) || return 0
  (( level++ ))
  if [[ $text == *'<<'*$'\n'* ]]; then _guard_heredocs "$text"; text=$REPLY; fi
  if (( comments )); then tokens=( ${(Z+C+)text} ); else tokens=( ${(z)text} ); fi
  # Частями: обращение к элементу массива в zsh тем дольше, чем длиннее массив
  for (( from=1; from <= $#tokens; from+=200 )); do _guard_feed "${(@)tokens[from,from+199]}"; done
  _guard_flush ""
  # Правилам о связке команд (curl … | sh) нужна вся строка с операторами
  if [[ -n $operators ]]; then segments+=("$rendered"); fi
  (( level-- ))
  return 0
}

# Каждая составная конструкция zsh (if, case, &&) — это системные вызовы, а во вставке
# бывают тысячи слов. Поэтому обычные слова берём пачкой, для остальных цепочка одна.
_guard_feed() {
  local token word value
  local -a words
  local -i at=1 next
  words=("$@")
  while (( at <= $#words )); do
    if [[ $head$closing$expect == 0 && $cmd != case ]]; then
      next=${words[(ib:at:)$~special]}
      if (( next > at )); then
        args+=("${(@)words[at,next-1]}")
        value=" ${shows:-${(j: :)words[at,next-1]}}"
        segment+=$value plain+=$value at=next
        continue
      fi
    fi
    token=$words[at] word=${(Q)words[at]}
    (( at++ ))
    if [[ $token == *(\`|[\$\<\>=]\()* ]]; then
      _guard_subst "$token"
      for value in "$reply[@]"; do _guard_parse "$value"; done
    fi
    if [[ -n $closing ]]; then
      if [[ $token == $closing || ( $closing == case && $token == (')'|esac) ) ]]; then closing=""; fi
    elif [[ $expect == target ]]; then
      expect=""; if [[ $tail != *\& ]]; then tail+=" "; fi; tail+=$word
    elif [[ $token == (';'|'|'|'&&'|'||'|'&'|'&|'|'&!'|')'|$'\n') ]]; then _guard_flush "$token"
    elif [[ $token == '|&' ]]; then _guard_flush '|'
    elif [[ $token == (';;'|';&'|';|') ]]; then _guard_flush ';'; closing=case
    elif [[ $token == ('{'|'('|']]'|\(\(*\)\)) ]]; then _guard_flush ""
    elif [[ $token == '((' ]]; then _guard_flush ""; closing='))'
    elif [[ $token == '()' ]]; then segment="" plain="" cmd=""; _guard_flush ""      # имя новой функции
    elif [[ $token == ([0-9]#|\&)[\<\>]##[\&\|\!-]# ]]; then      # перенаправление, его цель — следующее слово
      tail+=" $token"; if [[ $token != *[^\<]- ]]; then expect=target; fi
    elif [[ $token == "$word" && -n ${galiases[$word]} && ${busy[(Ie)$word]} == 0 ]]; then
      busy+=("$word"); _guard_feed ${(z)galiases[$word]}; busy[-1]=()

    elif (( ! head )); then
      args+=("$word")
      if [[ -n $shows ]]; then word=argument
      elif [[ $cmd == case && $token == in && $#args == 3 ]]; then _guard_flush ""; closing=case; continue
      elif [[ $cmd == (update|delete) ]]; then word=$token
      # Имя в кавычках остаётся одним словом: rm "a * b"
      elif [[ $cmd == rm || ( $cmd == git && $args[-2] == (-C|--git-dir|--work-tree) ) ]]; then word=${word//[[:space:];&|]/_}
      elif [[ $cmd == git && $args[-2] == (-[a-z]#m|--message) ]]; then word=argument
      fi
      # Во всей строке команды разделяют только настоящие операторы, а не & внутри URL
      segment+=" $word" plain+=" ${word//[;&|]/_}"

    # Дальше — только начало команды
    elif [[ $expect == value ]]; then expect=""
    elif [[ $wrapper == command && $word == -*[vV]* ]]; then      # только справка
      cmd=which segment=which plain=which shows=argument head=0 args=(which)
    elif [[ -n $wrapper && $word == -* ]]; then
      if [[ $word == --(user|group|host|prompt|chdir|chroot|role|type|unset|signal|kill-after|adjustment) ||
            ( $word != --* && $word == -[^$_ZPRO_GUARD_WRAP[$wrapper]]#[$_ZPRO_GUARD_WRAP[$wrapper]] ) ]]; then expect=value; fi
    elif [[ $token == [A-Za-z_][A-Za-z0-9_]#(\[*\]|)(+|)=* ]]; then
      if [[ $token == *=\( ]]; then closing=')'; fi
    elif (( positional )); then positional=0
    elif [[ $token == (if|then|elif|else|fi|while|until|do|done|esac|'}'|'!'|-|coproc|always) ]]; then word=""
    elif [[ $token == repeat ]]; then expect=value
    elif [[ -n ${_ZPRO_GUARD_WRAP[${word:t}]} ]]; then
      wrapper=${word:t}; if [[ $wrapper == (timeout|chroot) ]]; then positional=1; fi
    elif [[ $token == "$word" && -n ${aliases[$word]} && ${busy[(Ie)$word]} == 0 ]]; then
      busy+=("$word"); _guard_feed ${(z)aliases[$word]}; busy[-1]=()
    else
      word=${word:t}; cmd=${(L)word} head=0 args=("$word")
      segment=$word plain=${word//[;&|]/_} shows=${${(M)cmd:#$~_ZPRO_GUARD_TEXT}:+argument}
    fi
  done
}

# Конец команды. $1 — оператор после неё.
_guard_flush() {
  if [[ -n $segment$tail ]]; then segments+=("$segment$tail"); fi
  rendered+=" $plain${tail//[;&|]/_} $1" operators+=$1
  REPLY=""
  if [[ -n $cmd && ( $cmd == (eval|su|runuser) || $segment == *sh* || ( $1 == '|' && -n $shows ) ) ]]; then _guard_script "$1"; fi
  if [[ -n $piped && $1 != '|' ]]; then piped=""; fi
  segment="" plain="" tail="" wrapper="" cmd="" shows="" expect="" head=1 positional=0 args=()
  if [[ -n $REPLY ]]; then _guard_parse "$REPLY"; fi
}

# Строка, которую завершённая команда сама выполнит как команды: REPLY
_guard_script() {
  local -i i j
  if [[ -n $shows ]]; then
    if [[ $1 == '|' ]]; then piped="${(j: :)args[2,-1]}"; fi      # echo "rm -rf /" | sh
  elif [[ $cmd == eval ]]; then REPLY="${(j: :)args[2,-1]}"
  elif [[ $cmd == ssh ]]; then
    for (( i=2; i<=$#args; i++ )); do
      [[ $args[i] == -* ]] || break
      [[ $args[i] == -[^BbcDEeFIiJLlmOoPpQRSWw]#[BbcDEeFIiJLlmOoPpQRSWw] ]] && (( i++ ))
    done
    REPLY="${(j: :)args[i+1,-1]}"
  else
    # Оболочка бывает и не первым словом: xargs sh -c '…', docker exec app sh -c '…'
    i=${args[(i)(*/|)(ba|da|z|k|)sh]}; [[ $cmd == (su|runuser) ]] && i=1
    for (( j=i+1; j<=$#args; j++ )); do
      if [[ $args[j] == (-[A-Za-z]#c|--command) ]]; then REPLY=$args[j+1]; break
      elif [[ $args[j] == -*o ]]; then (( j++ ))
      elif [[ $args[j] != -* && $cmd != (su|runuser) ]]; then break; fi
    done
    if (( i == 1 )) && [[ -z $REPLY ]]; then REPLY=$piped; fi
  fi
}

# Правила, которые могут сработать хотя бы для одной команды из текста: reply.
# Большая вставка проверяется целиком один раз, а не каждая её команда каждым правилом.
_guard_select() {
  local e re rest
  reply=()
  for e in "${(@P)1}"; do
    re=${e%%@@*}
    # Команды в тексте разделены «;» и пробелом, поэтому обычные границы слова видны.
    # Другие ^ и $ бывают в своих правилах: их проверяем по каждой команде.
    rest=${${${${re//'(^|[;&|[:space:]])'}//'([[:space:]]|$)'}//'(^|[^a-z_])'}//'(^|[;&|])'}
    rest=${${${rest//'([;&|]|$)'}//'[^'}//'\$'}
    [[ $rest == *[\^\$]* || $2 =~ $re ]] && reply+=("$e")
  done
}

# Главная проверка. Код 0 — команда рискованная, причина в $REPLY.
_guard_reason() {
  local -i comments=0 level=0
  [[ -o interactivecomments ]] && comments=1
  emulate -L zsh
  setopt extendedglob
  local text line kind MATCH MBEGIN MEND
  # Слова, которые нельзя добавить к команде не глядя: операторы, кавычки, подстановки
  local special='*[^[:alnum:]_.,/:=@%+~^$*?-]*'
  (( $#galiases )) && special="($special|${(j:|:)${(@bk)galiases}})"
  local -a segments danger danger_ci prod contexts reply match mbegin mend
  local -A context_names
  REPLY=""
  [[ $1 == *:\(\)[[:space:]]#\{* ]] && segments=("$1")
  _guard_parse "$1"
  REPLY=""
  text=";${(pj: \n;:)segments} "
  _guard_select ZSH_DANGER_PATTERNS "$text"; danger=("$reply[@]")
  _guard_select ZSH_DANGER_PATTERNS_CI "${(L)text}"; danger_ci=("$reply[@]")
  if [[ -n $ZSH_PROD ]]; then _guard_select ZSH_PROD_PATTERNS "$text"; prod=("$reply[@]"); fi
  for kind in ${(k)ZSH_CTX_MUTATING}; do
    [[ $text =~ $ZSH_CTX_MUTATING[$kind] ]] && contexts+=($kind)
  done
  (( $#danger + $#danger_ci + $#prod + $#contexts )) || [[ ${(L)text} == *(delete*from|update*set)* ]] || return 1
  for line in "${(@u)segments}"; do _guard_match "$line" && return 0; done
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

# Built-ins use regex@@ru@@en. A custom regex@@message works in both languages.
_guard_message() {
  local msg=${1#*@@}
  if [[ $_zpro_lang == en ]]; then REPLY=${msg#*@@}; else REPLY=${msg%%@@*}; fi
}

_guard_match() {
  local line=$1 lc=${(L)1} e re kind first=${1%%[[:space:]]*}
  REPLY=""
  # Справочные команды (man, echo, grep…) не проверяем, но только если в строке нет цепочек и перенаправлений.
  if [[ $first == $~_ZPRO_GUARD_TEXT \
        && $line != *[\;\&\|\`\>$'\n']* && $line != *'$('* ]]; then
    return 1
  fi
  for e in "$danger[@]"; do
    re=${e%%@@*}
    [[ $line =~ $re ]] && { _guard_message "$e"; return 0; }
  done
  for e in "$danger_ci[@]"; do
    re=${e%%@@*}
    [[ $lc =~ $re ]] && { _guard_message "$e"; return 0; }
  done
  if [[ $lc == *delete*from* || $lc == *update*set* ]] && _guard_unfiltered_sql <<< "$lc"; then
    if [[ $_zpro_lang == en ]]; then REPLY="SQL: DELETE/UPDATE without WHERE affects every row"
    else REPLY="SQL: DELETE/UPDATE без WHERE заденет все строки"; fi
    return 0
  fi
  for e in "$prod[@]"; do
    re=${e%%@@*}
    [[ $line =~ $re ]] && { _guard_message "$e"; REPLY="🔴 PROD ($HOST): $REPLY"; return 0; }
  done
  for kind in $contexts; do
    re=$ZSH_CTX_MUTATING[$kind]
    if [[ $line =~ $re ]] && _guard_ctx_name $kind "$line"; then
      if [[ $_zpro_lang == en ]]; then REPLY="🔴 production context $kind=$REPLY: command changes production"
      else REPLY="🔴 боевой контекст $kind=$REPLY: команда меняет прод"; fi
      return 0
    fi
  done
  return 1
}

# ── Перехват Enter ──
typeset -g _GUARD_ARMED=""
# Запоминаем текущие виджеты (их мог обернуть плагин) и зовём их же после проверки.
# Alt+A (accept-and-hold) и Ctrl+O тоже выполняют строку, поэтому проверяются и они.
(( $+widgets[_guard_orig_accept_line] )) || zle -A accept-line _guard_orig_accept_line
(( $+widgets[_guard_orig_accept_hold] )) || zle -A accept-and-hold _guard_orig_accept_hold
(( $+widgets[_guard_orig_accept_next] )) || zle -A accept-line-and-down-history _guard_orig_accept_next

# Код 1 — показано предупреждение, строку пока не выполняем
_guard_confirm() {
  if [[ -n $BUFFER && -z $ZSH_GUARD_OFF ]] && _guard_reason "$BUFFER"; then
    local signature="$PWD"$'\t'"$ZSH_PROD"$'\t'"$REPLY"$'\t'"$BUFFER"
    if [[ $_GUARD_ARMED != "$signature" ]]; then
      _GUARD_ARMED=$signature
      local why=$REPLY
      if [[ $_zpro_lang == en ]]; then
        _is_ssh && [[ $why == 'shuts down '* ]] && why+=" (SSH session!)"
        zle -M "⚠ $why — Enter again to run, Ctrl+C to cancel"
      else
        _is_ssh && [[ $why == *выключение* ]] && why+=" (ты по SSH!)"
        zle -M "⚠ $why — Enter ещё раз выполнит, Ctrl+C отменит"
      fi
      return 1
    fi
  fi
  _GUARD_ARMED=""
}
_guard_accept_line() {
  _guard_confirm || return 0
  if [[ -z $BUFFER && -z $PREBUFFER && $CONTEXT == start ]] && (( $+functions[_zpro_empty_prompt] )); then
    _zpro_empty_prompt && return 0
  fi
  zle _guard_orig_accept_line
}
_guard_accept_hold() { _guard_confirm || return 0; zle _guard_orig_accept_hold; }
_guard_accept_next() { _guard_confirm || return 0; zle _guard_orig_accept_next; }
zle -N accept-line _guard_accept_line
zle -N accept-and-hold _guard_accept_hold
zle -N accept-line-and-down-history _guard_accept_next

_guard_reset() { _GUARD_ARMED=""; }             # новая строка ввода — защита снова «взведена»
add-zsh-hook precmd _guard_reset
autoload -Uz add-zle-hook-widget
add-zle-hook-widget line-finish _guard_reset
_guard_refresh() { [[ $_GUARD_ARMED == *$'\t'"$BUFFER" ]] || _GUARD_ARMED=""; return 0; }
add-zle-hook-widget line-pre-redraw _guard_refresh

# ── Управление ──
guard() {
  case $1 in
    off)  ZSH_GUARD_OFF=1;  _zpro_print -P "%F{yellow}защита ВЫКЛЮЧЕНА до конца сессии (guard on — вернуть)%f" "%F{yellow}guard OFF for this session (guard on to enable)%f" ;;
    on)   unset ZSH_GUARD_OFF; _zpro_print -P "%F{green}защита включена%f" "%F{green}guard enabled%f" ;;
    test) shift
          [[ $# -gt 0 ]] || { _zpro_print "использование: guard test 'команда'" "usage: guard test 'command'"; return 1; }
          if _guard_reason "$*"; then _zpro_print -r -- "⚠ сработает: ${REPLY//[[:cntrl:]]/}" "⚠ would warn: ${REPLY//[[:cntrl:]]/}"
          else _zpro_print -P "%F{green}✓ пропустит без вопросов%f" "%F{green}✓ would run without a warning%f"; fi ;;
    *)    local gs ps
          if [[ $_zpro_lang == en ]]; then
            gs="%F{green}enabled%f" ps=off
            [[ -n $ZSH_GUARD_OFF ]] && gs="%F{yellow}disabled%f"
            [[ -n $ZSH_PROD ]] && ps="%F{red}ON%f"
          else
            gs="%F{green}включена%f" ps="выкл"
            [[ -n $ZSH_GUARD_OFF ]] && gs="%F{yellow}выключена%f"
            [[ -n $ZSH_PROD ]] && ps="%F{red}ВКЛ%f"
          fi
          _zpro_print -P "защита: $gs · PROD-режим: $ps" "guard: $gs · PROD mode: $ps"
          _zpro_print "  guard test 'команда' · guard on|off · prod on|off" "  guard test 'command' · guard on|off · prod on|off" ;;
  esac
}

prod() {
  case $1 in
    on)  export ZSH_PROD=1;  _zpro_print -P "%F{red}PROD-режим ВКЛ%f — строгая защита, красная плашка в промпте" "%F{red}PROD mode ON%f — strict guard and red prompt badge" ;;
    off) unset ZSH_PROD;     _zpro_print -P "%F{green}PROD-режим выкл%f" "%F{green}PROD mode off%f" ;;
    *)   if [[ -n $ZSH_PROD ]]; then _zpro_print -P "PROD-режим: %F{red}ВКЛ%f  (prod off — выключить)" "PROD mode: %F{red}ON%f  (prod off to disable)"
         else _zpro_print "PROD-режим: выкл  (prod on — включить)" "PROD mode: off  (prod on to enable)"; fi ;;
  esac
}

zdoc guard "защита от опасных команд: guard test 'cmd' | on | off" "warn about risky commands: guard test 'cmd' | on | off"
zdoc prod  "ручной режим PROD (красная плашка + строгая защита): prod on | off" "toggle strict checks and the red PROD badge: prod on | off"
zkey "Enter, Enter" "подтвердить опасную команду (первый Enter только предупреждает)" "confirm a risky command (first Enter warns)"

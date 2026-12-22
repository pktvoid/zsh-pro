# ══════════════════════════════════════════════════════════════════
#  40-sys.zsh — серверные инструменты
#
#   sysbrief              сводка по машине: аптайм, нагрузка, память, диск, сеть, сбои
#                         (по SSH показывается сама при входе;  ZSH_NO_BRIEF=1 — отключить)
#   netcheck хост [порт]  DNS, ping, порт, TLS-сертификат и тайминги HTTP — одной командой
#   killport порт         кто занял порт; завершить после подтверждения
#   sshf [опции]          выбрать хост из ~/.ssh/config и known_hosts через fzf (с превью настроек)
#   sshm [хост]           то же, но сразу в tmux-сессию «work» на сервере (обрыв связи ничего не убьёт)
#   zshtime / zshprof     сколько стартует терминал и что именно тормозит
# ══════════════════════════════════════════════════════════════════

_ms() { printf '%.0f' $(( ${1:-0} * 1000 )); }

# ── sysbrief ─────────────────────────────────────────────────────
sysbrief() {
  local R="" B="" D="" G="" Y="" E="" C=""
  if [[ -t 1 ]]; then R=$'\e[0m' B=$'\e[1m' D=$'\e[2m' G=$'\e[32m' Y=$'\e[33m' E=$'\e[31m' C=$'\e[36m'; fi
  local -a ut la warns tmo dd
  local os up load mem disk ip dk cores lc mc dc k v rest dl dp full fu bad u2 w ws ids
  local mt=0 ma=0 st=0 sf=0
  integer s pct used
  local day=д hour=ч minute=м core_label=ядер
  local disk_warn='диски почти полны' running='запущено' docker_warn='контейнеры с проблемами'
  local service_warn='упавшие службы' reboot_warn='нужна перезагрузка (обновилось ядро или библиотеки)' updates='доступно обновлений'
  if [[ $_zpro_lang == en ]]; then
    day=d hour=h minute=m core_label=cores
    disk_warn='disks almost full' running=running docker_warn='unhealthy containers'
    service_warn='failed services' reboot_warn='restart required after kernel or library updates' updates='available updates'
  fi
  (( $+commands[timeout] )) && tmo=(timeout 2)

  os=$(. /etc/os-release 2>/dev/null && print -r -- "$PRETTY_NAME")
  [[ -n $os ]] || os="$(uname -s) $(uname -r)"

  if [[ -r /proc/uptime ]]; then
    ut=( $(</proc/uptime) ); s=${ut[1]%.*}
    if (( s >= 86400 )); then up="$(( s/86400 ))$day $(( s%86400/3600 ))$hour"; else up="$(( s/3600 ))$hour $(( s%3600/60 ))$minute"; fi
  else
    up=$(uptime | sed -E 's/.*up +([^,]+),.*/\1/')
  fi

  if [[ -r /proc/loadavg ]]; then
    la=( $(</proc/loadavg) ); cores=$(nproc 2>/dev/null || echo 1)
    local quota period
    if [[ -r /sys/fs/cgroup/cpu.max ]]; then
      read -r quota period </sys/fs/cgroup/cpu.max
      if [[ $quota == <1-> && $period == <1-> ]]; then cores=$(( (quota+period-1)/period < cores ? (quota+period-1)/period : cores )); fi
    fi
    lc=$G
    if   (( la[1] > cores ));       then lc=$E
    elif (( la[1] > cores * 0.7 )); then lc=$Y; fi
    load="${lc}${la[1]} ${la[2]} ${la[3]}${R} ${D}($core_label: $cores)${R}"
  else
    load=$(uptime | sed -E 's/.*load averages?: *//')
  fi

  if [[ -r /proc/meminfo ]]; then
    while IFS=': ' read -r k v rest; do
      case $k in MemTotal) mt=$v;; MemAvailable) ma=$v;; SwapTotal) st=$v;; SwapFree) sf=$v;; esac
    done < /proc/meminfo
    local limit current
    if [[ -r /sys/fs/cgroup/memory.max && -r /sys/fs/cgroup/memory.current ]]; then
      limit=$(</sys/fs/cgroup/memory.max); current=$(</sys/fs/cgroup/memory.current)
      if [[ $limit == <1-> && $current == <-> ]] && (( limit/1024 < mt )); then mt=$((limit/1024)); ma=$(((limit-current)/1024)); fi
    fi
    if (( mt > 0 )); then
      used=$(( mt - ma )); pct=$(( used * 100 / mt )); mc=$G
      if   (( pct > 90 )); then mc=$E
      elif (( pct > 75 )); then mc=$Y; fi
      mem="${mc}$(( used/1024 ))M${R} / $(( mt/1024 ))M (${pct}%)"
      (( st > 0 )) && mem+="  ${D}swap $(( (st-sf)/1024 ))M${R}"
    fi
  fi

  dl=$(${tmo[@]} df -hP / 2>/dev/null | awk 'NR==2{print $3, $2, $5}')
  if [[ -n $dl ]]; then
    dd=( ${=dl} ); dp=${dd[3]%\%}; dc=$G
    if   (( dp > 90 )); then dc=$E
    elif (( dp > 80 )); then dc=$Y; fi
    disk="${dc}${dd[1]}${R} / ${dd[2]} (${dp}%)"
  fi
  # образы CD/ISO и snap (squashfs) всегда «полны на 100%» — их не считаем
  full=$( { ${tmo[@]} df -hP -x squashfs -x iso9660 -x udf -x tmpfs -x devtmpfs -x overlay 2>/dev/null || ${tmo[@]} df -hP 2>/dev/null; }          | awk 'NR>1 && $5+0>=85 && $6!="/" && $1!~/^(tmpfs|devtmpfs|overlay|shm|udev)/ && $6!~/^\/(snap|media|run\/media)\// {printf "%s %s, ", $6, $5}')
  [[ -n $full ]] && warns+=("$disk_warn: ${full%, }")

  (( $+commands[ip] )) && ip=$(command ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<NF;i++) if($i=="src") print $(i+1)}')
  [[ -z $ip ]] && (( $+commands[hostname] )) && ip=$(hostname -I 2>/dev/null | awk '{print $1}')
  [[ -z $ip ]] && (( $+commands[ipconfig] )) && ip=$(ipconfig getifaddr en0 2>/dev/null)

  if (( $+commands[docker] )) && [[ -z $SYSBRIEF_NO_DOCKER ]]; then
    if ids=$(${tmo[@]} docker ps -q 2>/dev/null); then
      dk="docker: $(print -r -- "$ids" | grep -c .) $running"
      bad=$(${tmo[@]} docker ps --format '{{.Names}}|{{.Status}}' 2>/dev/null | awk -F'|' '$2 ~ /unhealthy|Restarting/ {print $1}' | paste -sd' ')
      [[ -n $bad ]] && warns+=("$docker_warn: $bad")
    fi
  fi

  if (( $+commands[systemctl] )) && [[ -d /run/systemd/system ]]; then
    fu=$(${tmo[@]} systemctl --failed --no-legend --plain 2>/dev/null | awk '{print $1}' | head -5 | paste -sd' ')
    [[ -n $fu ]] && warns+=("$service_warn: $fu")
  fi
  [[ -e /var/run/reboot-required ]] && warns+=("$reboot_warn")
  if [[ -r /var/lib/update-notifier/updates-available ]]; then
    # На LTS файл начинается со строк об ESM, число стоит в начале одной из следующих
    u2=$(awk '$1 ~ /^[0-9]+$/ {print $1; exit}' /var/lib/update-notifier/updates-available 2>/dev/null)
    [[ $u2 == <-> ]] && (( u2 > 0 )) && warns+=("$updates: $u2")
  fi
  ws=$(who 2>/dev/null | wc -l)

  print
  if [[ $_zpro_lang == en ]]; then
    print -r -- "${B}${C}${HOST}${R}  ${D}${os} · kernel $(uname -r)${R}"
    print -r -- "  ${D}uptime${R}    ${up}      ${D}load${R} ${load}"
    [[ -n $mem  ]] && print -r -- "  ${D}memory${R}    ${mem}"
    [[ -n $disk ]] && print -r -- "  ${D}disk /${R}    ${disk}"
    print -r -- "  ${D}network${R}   ${ip:-—}${dk:+      $dk}${ws:+      ${D}sessions: ${ws}${R}}"
  else
    print -r -- "${B}${C}${HOST}${R}  ${D}${os} · ядро $(uname -r)${R}"
    print -r -- "  ${D}аптайм${R}    ${up}      ${D}нагрузка${R} ${load}"
    [[ -n $mem  ]] && print -r -- "  ${D}память${R}    ${mem}"
    [[ -n $disk ]] && print -r -- "  ${D}диск /${R}    ${disk}"
    print -r -- "  ${D}сеть${R}      ${ip:-—}${dk:+      $dk}${ws:+      ${D}сессий: ${ws}${R}}"
  fi
  if (( $#warns )); then
    w="  ${E}⚠${R} "
    print; print -rl -- "${(@)warns/#/$w}"
  fi
  print
}

# ── netcheck ─────────────────────────────────────────────────────
# Parse into the caller's host, port, authority, scheme and resource.
_netcheck_target() {
  local input=$1 explicit=$2 endpoint regex
  [[ -n $input && $input != *[[:cntrl:][:space:]]* ]] || return 2
  scheme=""
  case $input in http://*|https://*) scheme=${input%%:*}; input=${input#*://} ;; *://*) return 2 ;; esac
  endpoint=${input%%[/?#]*}; resource=${input#"$endpoint"}
  [[ $resource == /* ]] || resource="/$resource"
  port=""; host=$endpoint
  if [[ $endpoint == \[* ]]; then
    regex='^\[([a-fA-F0-9:.]+)\](:([0-9]+))?$'
    [[ $endpoint =~ $regex ]] || return 2
    host=$match[1]; port=$match[3]
  elif [[ $endpoint == *:* && $endpoint != *:*:* ]]; then
    host=${endpoint%%:*}; port=${endpoint#*:}; [[ -n $port ]] || return 2
  fi
  if [[ $host == *:* ]]; then
    [[ $host != *[^a-fA-F0-9:.]* ]] || return 2
    authority="[$host]"
  else
    [[ $host =~ '^[[:alnum:]][[:alnum:].-]*$' ]] || return 2
    authority=$host
  fi
  [[ -z $explicit || -z $port || $explicit == $port ]] || return 2
  port=${explicit:-$port}
  if [[ -z $port ]]; then [[ $scheme == http ]] && port=80 || port=443; fi
  [[ $port == <1-65535> ]] || return 2
}

netcheck() {
  local host port authority scheme resource mode=${3:-} failed=0
  _netcheck_target "$1" "$2" || { _zpro_print -u2 'использование: netcheck хост|URL [порт] [tls|http]' 'usage: netcheck host|URL [port] [tls|http]'; return 2; }
  local OK=$'\e[32m✓\e[0m' NO=$'\e[31m✗\e[0m' IN=$'\e[33m•\e[0m' D=$'\e[2m' R=$'\e[0m'
  [[ -t 1 ]] || { OK='[ok]'; NO='[fail]'; IN='[-]'; D=""; R=""; }
  local -a tmo pargs f; local ips po loss avg rc t0 sc cert end endts days vr w code k url
  local -A m
  (( $+commands[timeout] )) && tmo=(timeout 6)
  print -r -- "${D}── netcheck ${host}:${port} ──${R}"

  # DNS
  local diagnostic="" tcp_error tls_error
  if [[ $host == <->.<->.<->.<-> || $host == *:*:* ]]; then ips=$host
  elif (( $+commands[getent] )); then ips=$(${tmo[@]} getent ahosts "$host" 2>/dev/null | awk '{print $1}' | sort -u | head -6 | paste -sd' ')
  elif (( $+commands[dig] ));    then ips=$(${tmo[@]} dig +short "$host" 2>/dev/null | grep -E '^[0-9a-f:.]+$' | head -6 | paste -sd' ')
  elif (( $+commands[host] ));   then ips=$(${tmo[@]} host "$host" 2>/dev/null | awk '/has (IPv6 )?address/{print $NF}' | head -6 | paste -sd' ')
  fi
  if [[ -n $ips ]]; then print -r -- "  $OK DNS        $ips"
  elif (( ! $+commands[getent] && ! $+commands[dig] && ! $+commands[host] )); then _zpro_print -r -- "  $IN DNS: нет доступного резолвера" "  $IN DNS: no resolver available"; return 1
  else _zpro_print -r -- "  $NO DNS: адрес не получен для $host" "  $NO DNS: no address found for $host"; return 1; fi

  # ping (ICMP часто закрыт — это не ошибка)
  if (( $+commands[ping] )); then
    [[ $OSTYPE == darwin* ]] && pargs=(-c 3 -t 5) || pargs=(-c 3 -W 2)
    po=$(ping $pargs "$host" 2>&1)
    loss=$(print -r -- "$po" | grep -oE '[0-9.]+% packet loss' | head -1)
    avg=$(print -r -- "$po" | awk -F'/' '/^(rtt|round-trip)/{print $5}')
    if [[ -n $avg ]]; then _zpro_print -r -- "  $OK ping       ${avg} мс (${loss:-?})" "  $OK ping       ${avg} ms (${loss:-?})"
    else _zpro_print -r -- "  $IN ping       нет ответа (ICMP может быть закрыт)" "  $IN ping       no reply (ICMP may be blocked)"; fi
  fi

  # TCP-порт
  t0=$EPOCHREALTIME
  if   (( $+commands[nc] ));      then tcp_error=$(LC_ALL=C nc -zv -w 3 "$host" "$port" 2>&1); rc=$?
  elif (( $+commands[timeout] )); then tcp_error=$(LC_ALL=C timeout 3 bash -c 'exec 3<>"/dev/tcp/$1/$2"' zsh-pro "$host" "$port" 2>&1); rc=$?
  else rc=2; fi
  if (( rc == 0 )); then
    local elapsed=$(_ms $(( EPOCHREALTIME - t0 )))
    _zpro_print -r -- "  $OK порт $port   открыт ($elapsed мс до соединения)" "  $OK port $port   open ($elapsed ms to connect)"
  elif (( ! $+commands[nc] && ! $+commands[timeout] )); then failed=1; _zpro_print -r -- "  $IN порт $port   проверить нечем (нет nc и timeout)" "  $IN port $port   cannot test without nc or timeout"
  elif [[ ${(L)tcp_error} == *refused* ]]; then _zpro_print -r -- "  $NO TCP: соединение отклонено" "  $NO TCP: connection refused"; return 1
  elif (( rc == 124 )) || [[ ${(L)tcp_error} == *'timed out'* ]]; then _zpro_print -r -- "  $NO TCP: истёк таймаут" "  $NO TCP: timed out"; return 1
  else _zpro_print -r -- "  $NO порт $port   соединение отклонено или недоступно" "  $NO port $port   connection refused or unreachable"; return 1; fi

  # TLS-сертификат
  if [[ $scheme == https || ( -z $scheme && $port == (443|8443|9443|993|995|465|636) ) || $mode == tls ]]; then
    (( $+commands[openssl] )) || { _zpro_print -u2 "TLS: нужен openssl" "TLS: openssl is required"; return 1; }
    local -a verify=(-verify_hostname "$host")
    [[ $host == *:* || $host == <->.<->.<->.<-> ]] && verify=(-verify_ip "$host")
    sc=$(print | ${tmo[@]} openssl s_client -connect "$authority:$port" -servername "$host" -verify_return_error "${verify[@]}" 2>&1) || { failed=1
      case ${(L)sc} in
        *"hostname mismatch"*|*"ip address mismatch"*) _zpro_print -r -- "  $NO TLS: имя сертификата не соответствует $host" "  $NO TLS: certificate name does not match $host" ;;
        *"verify error"*|*"certificate verify failed"*) _zpro_print -r -- "  $NO TLS: не удалось проверить цепочку сертификата" "  $NO TLS: certificate chain verification failed" ;;
      esac
    }
    cert=$(print -r -- "$sc" | openssl x509 -noout -issuer -enddate 2>/dev/null)
    if [[ -n $cert ]]; then
      end=${${(f)cert}[(r)notAfter=*]#notAfter=}
      endts=$(date -d "$end" +%s 2>/dev/null)
      vr=${${(f)sc}[(r)*Verify return code*]}; vr=${vr##*: }
      if [[ -n $endts ]]; then
        days=$(( (endts - EPOCHSECONDS) / 86400 ))
        if   (( endts < EPOCHSECONDS ));  then failed=1; _zpro_print -r -- "  $NO сертификат  ПРОСРОЧЕН ${days#-} дн. назад" "  $NO certificate  EXPIRED ${days#-} days ago"
        elif (( days < 14 )); then _zpro_print -r -- "  $IN сертификат  истекает через $days дн. ($end)" "  $IN certificate  expires in $days days ($end)"
        elif (( days < 30 )); then _zpro_print -r -- "  $IN сертификат  истекает через $days дн. ($end)" "  $IN certificate  expires in $days days ($end)"
        else _zpro_print -r -- "  $OK сертификат  ещё $days дн. (до $end)" "  $OK certificate  $days days left (until $end)"; fi
      else _zpro_print -r -- "  $IN сертификат  действует до $end" "  $IN certificate  valid until $end"; fi
      _zpro_print -r -- "  ${D}             издатель: ${${(f)cert}[(r)issuer=*]#issuer=}${R}" "  ${D}             issuer: ${${(f)cert}[(r)issuer=*]#issuer=}${R}"
      _zpro_print -r -- "  ${D}             проверка цепочки: ${vr:-?}${R}" "  ${D}             chain verification: ${vr:-?}${R}"
    else failed=1; _zpro_print -r -- "  $NO TLS         рукопожатие не удалось (порт без TLS?)" "  $NO TLS         handshake failed (non-TLS port?)"; fi
  fi

  # HTTP(S): тайминги по стадиям
  if [[ -n $scheme || $port == (80|443|8080|8443) || $mode == http ]]; then
    (( $+commands[curl] )) || { _zpro_print -u2 "HTTP: нужен curl" "HTTP: curl is required"; return 1; }
    if [[ -z $scheme ]]; then [[ $port == (443|8443) ]] && scheme=https || scheme=http; fi
    url="$scheme://$authority:$port$resource"
    [[ -z ${https_proxy:-}${HTTPS_PROXY:-}${http_proxy:-}${HTTP_PROXY:-}${ALL_PROXY:-} ]] || _zpro_print -r -- "  $IN HTTP: прямое соединение, без прокси" "  $IN HTTP: direct connection, bypassing proxy"
    w=$(curl --noproxy '*' -gso /dev/null -m 10 -w '%{http_code} dns=%{time_namelookup} tcp=%{time_connect} tls=%{time_appconnect} ttfb=%{time_starttransfer} total=%{time_total} ip=%{remote_ip} ver=%{http_version}' -- "$url" 2>/dev/null) || failed=1
    f=( ${=w} ); code=${f[1]}
    for k in ${f[2,-1]}; do m[${k%%=*}]=${k#*=}; done
    if [[ $code == [23]* ]]; then print -r -- "  $OK HTTP       $code · HTTP/${m[ver]} · $url"
    elif [[ $code == 000 || -z $code ]]; then failed=1; _zpro_print -r -- "  $NO HTTP       нет ответа от $url" "  $NO HTTP       no response from $url"
    else failed=1; print -r -- "  $NO HTTP       $code · $url"; fi
    if [[ -n $code && $code != 000 ]]; then
      local response=ответ total=всего unit=мс
      [[ $_zpro_lang == en ]] && { response=response total=total unit=ms; }
      print -r -- "  ${D}             dns $(_ms ${m[dns]}) · tcp $(_ms ${m[tcp]}) · tls $(_ms ${m[tls]}) · $response $(_ms ${m[ttfb]}) · $total $(_ms ${m[total]}) $unit${R}"
    fi
  fi
  return $failed
}

# ── killport ─────────────────────────────────────────────────────
_port_listeners() {
  local data ids
  if (( $+commands[ss] )); then
    data=$(command ss -H -ltnp "sport = :$1") || return 1
    [[ -n $data ]] || return 0
    ids=$(print -r -- "$data" | grep -oE 'pid=[0-9]+' | cut -d= -f2 | sort -u)
    [[ -n $ids ]] || { _zpro_print -u2 'PID слушателя недоступен' 'Listener PID unavailable'; return 1; }
    print -r -- "$ids"
  elif (( $+commands[lsof] )); then
    command lsof -nP -a -t -iTCP:"$1" -sTCP:LISTEN || [[ $? == 1 ]]
  else _zpro_print -u2 'нужен lsof или ss' 'lsof or ss is required'; return 1; fi
}
_port_identity() {
  local line
  if [[ $OSTYPE == darwin* ]]; then
    line=$(LC_ALL=C command ps -p "$1" -o lstart=) || return 1
    [[ -n ${line//[[:space:]]/} ]] && print -r -- "$line"
    return
  fi
  [[ -r /proc/$1/stat ]] || return 1
  line=$(</proc/$1/stat) || return 1
  local -a fields; fields=( ${=${line##*\) }} )
  [[ $fields[20] == <-> ]] && print -r -- "$fields[20]"
}
killport() {
  local port=$1 data p before
  [[ $port == <1-65535> ]] || { print -u2 'killport: 1..65535'; return 2; }
  data=$(_port_listeners "$port") || return 1
  [[ -n $data ]] || { _zpro_print "порт $port никто не слушает (среди видимых процессов)" "no visible process is listening on port $port"; return 0; }
  local -a pids; pids=( "${(f)data}" )
  local -A starts
  for p in "$pids[@]"; do
    [[ $p == <2-> ]] && starts[$p]=$(_port_identity "$p") || return 1
  done
  ps -o pid,user,etime,comm -p ${(j:,:)pids} || return 1
  local signal
  for signal in TERM KILL; do
    data=$(_port_listeners "$port") || return 1
    local -a alive; alive=()
    for p in "${(f)data}"; do
      [[ -n $p && -n ${starts[$p]} && $(_port_identity "$p") == "${starts[$p]}" ]] && alive+=("$p")
    done
    (( $#alive )) || return 0
    _ask "Отправить SIG$signal процессам ${alive[*]}?" "Send SIG$signal to processes ${alive[*]}?" || return 1
    data=$(_port_listeners "$port") || return 1
    for p in "$alive[@]"; do
      if [[ $'\n'$data$'\n' == *$'\n'"$p"$'\n'* && $(_port_identity "$p") == "${starts[$p]}" ]]; then kill -s "$signal" "$p" || return 1; fi
    done
    [[ $signal == TERM ]] && sleep 1
  done
  return 0
}

# ── SSH ──────────────────────────────────────────────────────────
_ssh_config_hosts() {
  emulate -L zsh
  local cfg=$1 depth=$2 line word pattern file
  local -a words files
  [[ -f $cfg && -r $cfg && -z ${visited[${cfg:A}]} ]] || return 0
  (( depth <= 8 && ${#visited} < 128 )) || return 0
  visited[${cfg:A}]=1
  while IFS= read -r line || [[ -n $line ]]; do
    words=( ${(z)line} )
    case ${(L)words[1]} in
      host)
        for word in "${words[@]:1}"; do
          [[ $word == \#* ]] && break
          [[ $word =~ '^[[:alnum:]_][[:alnum:].@:_-]*$' ]] && print -r -- "$word"
        done ;;
      include)
        for word in "${words[@]:1}"; do
          pattern=${(Q)word}
          [[ $pattern == \#* ]] && break
          case $pattern in '~/'*) pattern="$HOME/${pattern#\~/}";; /*) ;; *) pattern="$HOME/.ssh/$pattern";; esac
          [[ $pattern != *'('* && $pattern != *')'* && $pattern != *'**'* ]] || continue
          files=( ${~pattern}(N-.) )
          for file in "$files[@]"; do
            case ${file:A} in "$HOME"/.ssh/*|/etc/ssh/*) _ssh_config_hosts "$file" $((depth+1));; esac
          done
        done ;;
    esac
  done < "$cfg"
  return 0
}
_ssh_hosts() {
  local -A visited
  local f
  {
    for f in "$HOME/.ssh/config" "$HOME"/.ssh/config.d/*(N-.); do _ssh_config_hosts "$f" 0; done
    if [[ -r ~/.ssh/known_hosts ]]; then
      awk '$1 !~ /^[@|#]/ {print $1}' ~/.ssh/known_hosts | tr ',' '\n' |
        grep -E '^([[:alnum:]_][[:alnum:].:_-]*|\[[[:alnum:].:_-]+\]:[0-9]+)$'
    fi
  } | sort -u
}
_ssh_pick() {
  (( $+commands[fzf] )) || { _zpro_print "нужен fzf" "fzf is required" >&2; return 1; }
  _ssh_hosts | fzf --height=50% --reverse --border=rounded --prompt='ssh> '
}
_ssh_target() {
  reply=()
  if [[ $1 =~ '^[[]([^]]+)[]]:([0-9]+)$' ]]; then reply=(-p "$match[2]" -- "$match[1]")
  else reply=(-- "$1"); fi
}
sshf() { local h; local -a reply; h=$(_ssh_pick) || return 0; [[ -n $h ]] || return 0; _ssh_target "$h"; command ssh "$@" "$reply[@]"; }
sshm() {
  local h=$1; [[ -n $h ]] && shift
  [[ -n $h ]] || { h=$(_ssh_pick) || return 0; [[ -n $h ]] || return 0; }
  local -a reply; _ssh_target "$h"
  command ssh -t "$@" "$reply[@]" 'command -v tmux >/dev/null && exec tmux new-session -A -s work || exec "$SHELL" -l'
}

# ── Скорость старта терминала ────────────────────────────────────
zshtime() {
  local i TIMEFMT='%*E с'
  [[ $_zpro_lang == en ]] && TIMEFMT='%*E s'
  _zpro_print "5 запусков интерактивного zsh:" "5 interactive zsh launches:"
  for i in 1 2 3 4 5; do time (zsh -i -c exit &>/dev/null); done
}
zshprof() { ZSH_PROFILE=1 zsh -i -c exit 2>&1 | head -${1:-25}; }     # что именно тормозит (zprof)

# Заходим по SSH — показываем сводку (один раз; в tmux и вложенных оболочках — нет)
# (через ZPRO_ON_START — после ~/.zshrc.local, иначе ZSH_NO_BRIEF=1 оттуда не срабатывал)
_sys_login_brief() {
  if _is_ssh && [[ -z $ZSH_NO_BRIEF && -z $TMUX && -z $SYSBRIEF_SHOWN ]]; then
    if (( $+commands[timeout] )); then
      _zpro_lang=$_zpro_lang timeout -k 1 4 zsh -fc 'source "$1"; sysbrief' zsh "$ZSH_PLUGINS/pro/40-sys.zsh" 2>/dev/null || _zpro_print -u2 'sysbrief: неполные данные' 'sysbrief: incomplete data'
    else
      sysbrief
    fi
    export SYSBRIEF_SHOWN=1
  fi
  return 0
}
ZPRO_ON_START+=(_sys_login_brief)

zdoc sysbrief "сводка по машине: аптайм, нагрузка, память, диск, сеть, сбои" "uptime, load, memory, disk, network and failures"
zdoc netcheck "DNS+ping+порт+TLS+HTTP-тайминги: netcheck хост [порт]" "DNS, ping, port, TLS and HTTP timings: netcheck host [port]"
zdoc killport "кто слушает порт, завершить: killport 8080" "find and stop a listener: killport 8080"
zdoc sshf     "выбор SSH-хоста через fzf (с превью настроек)" "pick an SSH host with an fzf configuration preview"
zdoc sshm     "SSH сразу в tmux-сессию «work» на сервере: sshm [хост]" "connect to a remote tmux work session: sshm [host]"
zdoc zshtime  "сколько стартует терминал (5 замеров)" "measure shell startup five times"
zdoc zshprof  "профиль старта: что тормозит (zprof)" "profile startup with zprof"

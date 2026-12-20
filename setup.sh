# Bash only. A clean Ubuntu installation does not yet have Zsh or fzf.
# Keep the menu in a subshell. Only the validated choices go to stdout.
setup_menu() (
  local preset=$1 lang=$2 shell=$3 appearance=$4
  local file="$HOME/.zsh/zsh-pro-vendor/language" line saved ch seq
  local row=0 i next step height width start end title help hint confirm on off gap
  local -a labels values choices display
  values=("$lang" "$preset" nord once 1 1 1 2 "$shell" "$appearance")
  if [[ -f $file && -O $file && ! -L $file ]]; then
    {
      IFS= read -r saved || :
      if [[ -z $lang && $saved == en ]]; then values[0]=en; fi
      while IFS= read -r line; do
        case $line in
          theme=nord|theme=amber) values[2]=${line#*=} ;;
          welcome=once|welcome=always|welcome=off) values[3]=${line#*=} ;;
          suggestions=[01]) values[4]=${line#*=} ;;
          guard=[01]) values[5]=${line#*=} ;;
          history=[01]) values[6]=${line#*=} ;;
          margin=[0-5]) values[7]=${line#*=} ;;
        esac
      done
    } < "$file"
  fi
  local original_guard=${values[5]} tty
  values[0]=${values[0]:-ru}
  tty=$(stty -g) || exit 1
  trap 'stty "$tty" 2>/dev/null || :; printf "\033[0m\033[?25h\033[?1049l" >&2' EXIT
  trap 'exit 130' INT TERM HUP
  stty -echo -icanon min 1 time 0 || exit 1
  printf '\033[?1049h\033[?25l' >&2
  while :; do
    read -r height width < <(stty size) || exit 1
    if (( width < 38 || height < 9 )); then
      printf '\033[H\033[2J  38 × 9 minimum · q\n' >&2
      IFS= read -rsn1 ch || exit 130
      [[ $ch != q && $ch != $'\e' ]] || exit 130
      continue
    fi
    lang=${values[0]}
    preset=${values[1]}
    if [[ $lang == en ]]; then
      labels=(Language Preset 'Color theme' Welcome Autosuggestions 'Command guard' 'Project history' 'Bottom margin' 'Zsh as login shell' 'Fonts and Ptyxis' Install Reset Cancel)
      title=Setup on=On off=Off
      help='↑↓ Move   ←→ / Enter Change   s Install   q Cancel'
      confirm='Disable command guard? [y/N]'
      case $preset in
        full) hint='All tools, including Git, Python, tmux and Starship' ;;
        minimal) hint='Zsh, curl, jq, fzf and six plugins' ;;
        server) hint='Minimal + tmux and ripgrep. No desktop changes' ;;
        developer) hint='Git, Python, bat, fd, rg, zoxide, unzip, eza and Starship' ;;
        devops) hint='Git, Python, fd, rg, zoxide, grc, tmux and Starship' ;;
      esac
    else
      labels=(Язык Профиль 'Цветовая тема' Приветствие Автоподсказки 'Защита команд' 'История проекта' 'Отступ снизу' 'Zsh при входе' 'Шрифты и Ptyxis' Установить Сбросить Отмена)
      title=Установка on=Вкл off=Выкл
      help='↑↓ Выбор   ←→ / Enter Изменить   s Установить   q Отмена'
      confirm='Отключить защиту команд? [y/N]'
      case $preset in
        full) hint='Все программы, включая Git, Python, tmux и Starship' ;;
        minimal) hint='Zsh, curl, jq, fzf и шесть плагинов' ;;
        server) hint='Minimal + tmux и ripgrep. Без оформления терминала' ;;
        developer) hint='Git, Python, bat, fd, rg, zoxide, unzip, eza и Starship' ;;
        devops) hint='Git, Python, fd, rg, zoxide, grc, tmux и Starship' ;;
      esac
    fi
    case $row in
      2) [[ $lang == en ]] && hint='Colors for fzf, suggestions and syntax highlighting' || hint='Цвета fzf, подсказок и подсветки команд' ;;
      5) [[ $lang == en ]] && hint='Ask before running risky commands' || hint='Запрашивать подтверждение рискованных команд' ;;
      6) [[ $lang == en ]] && hint='Index commands per project for Alt+R' || hint='Сохранять команды проекта для поиска по Alt+R' ;;
      7) [[ $lang == en ]] && hint='Empty rows below the active prompt' || hint='Свободные строки под приглашением' ;;
      8) [[ $lang == en ]] && hint='Use Zsh for new login sessions' || hint='Запускать Zsh при следующем входе в систему' ;;
      9)
        if [[ $appearance == 0 || $preset == minimal || $preset == server ]]; then
          [[ $lang == en ]] && hint='Disabled by preset or --no-appearance' || hint='Отключено профилем или флагом --no-appearance'
        else
          [[ $lang == en ]] && hint='JetBrainsMono Nerd Font and Ptyxis palette' || hint='JetBrainsMono Nerd Font и палитра Ptyxis'
        fi ;;
    esac
    if (( width < 60 )); then help='↑↓  ←→  Enter   s OK   q Esc'; fi
    display=("${values[@]}" '' '' '')
    case $preset in
      full) display[1]=Full ;; minimal) display[1]=Minimal ;; server) display[1]=Server ;;
      developer) display[1]=Developer ;; devops) display[1]=DevOps ;;
    esac
    [[ $lang == en ]] && display[0]=English || display[0]=Русский
    [[ ${values[2]} == nord ]] && display[2]=Nord || display[2]=Amber
    case ${values[3]} in
      once) [[ $lang == en ]] && display[3]=Once || display[3]=Однократно ;;
      always) [[ $lang == en ]] && display[3]=Always || display[3]=Всегда ;;
      off) display[3]=$off ;;
    esac
    for i in 4 5 6 8 9; do [[ ${values[i]} == 1 ]] && display[i]=$on || display[i]=$off; done
    if [[ $shell == 0 ]]; then display[8]='—'; fi
    if [[ $appearance == 0 || $preset == minimal || $preset == server ]]; then display[9]='—'; fi
    # Keep the selection and footer visible in short terminal windows.
    gap=0
    if (( height >= 22 )); then gap=2; fi
    start=0
    if (( height < 20 && row >= height - 7 )); then start=$((row - height + 8)); fi
    end=$((start + height - 7))
    {
      printf '\033[H\033[1;36m  ZSH-PRO  /  %s\033[0m\033[K\n' "$title"
      printf '  \033[36m%s\033[0m  ·  %s\033[K\n\033[K\n' "${display[1]}" "${hint:0:width-18}"
      for ((i=start; i<13 && i<end; i++)); do
        if (( gap && (i == 2 || i == 10) )); then printf '\033[K\n'; fi
        # Erase the previous label before aligning values after a language switch.
        printf '\033[2K'
        if (( i == row )); then printf '\033[7m> '; else printf '  '; fi
        printf '%s' "${labels[i]}"
        if (( i < 10 )); then
          if (( i != row )); then printf '\033[36m'; fi
          printf '\033[25G%s' "${display[i]}"
        fi
        printf '\033[0m\n'
      done
      printf '\033[J\n  %s\n' "$help"
    } >&2
    IFS= read -rsn1 ch || exit 130
    if [[ $ch == $'\e' ]]; then
      IFS= read -rsn1 -t 0.3 seq || exit 130
      [[ $seq == '[' || $seq == O ]] || exit 130
      IFS= read -rsn1 -t 0.3 seq || exit 130
      case $seq in A) ch=k ;; B) ch=j ;; C) ch=l ;; D) ch=h ;; *) continue ;; esac
    fi
    case $ch in
      q|Q|й|Й) exit 130 ;;
      s|S|ы|Ы) row=10 ;;
      j) row=$(((row + 1) % 13)); continue ;;
      k) row=$(((row + 12) % 13)); continue ;;
      h|l) (( row < 10 )) || continue ;;
      ''|$'\r'|' ') ;;
      *) continue ;;
    esac
    case $row in
      0) choices=(ru en) ;;
      1) choices=(full minimal developer devops server) ;;
      2) choices=(nord amber) ;;
      3) choices=(once always off) ;;
      7) choices=(0 1 2 3 4 5) ;;
      10)
        if [[ $original_guard == 1 && ${values[5]} == 0 ]]; then
          printf '  \033[1;33m%s\033[0m' "$confirm" >&2
          IFS= read -rsn1 ch || exit 130
          case $ch in y|Y|д|Д) ;; *) values[5]=1; row=5; continue ;; esac
        fi
        printf '%s\n' "${values[*]}"
        exit 0 ;;
      11) values=(ru full nord once 1 1 1 2 "$shell" "$appearance"); row=0; continue ;;
      12) exit 130 ;;
      *) [[ ${display[row]} != '—' ]] || continue; choices=(0 1) ;;
    esac
    step=1
    [[ $ch != h ]] || step=-1
    for i in "${!choices[@]}"; do
      [[ ${values[row]} == "${choices[i]}" ]] || continue
      next=$(((i + step + ${#choices[@]}) % ${#choices[@]}))
      values[row]=${choices[next]}
      break
    done
  done
)

# Both entry points use the same menu before doing any work. The release
# installer forwards plain data to the verified DEB, never a shell fragment.
prepare_setup() {
  local mode=auto arg result language=${ZSH_PRO_LANG:-} shell=1 appearance=1
  local theme welcome suggestions guard history margin
  setup_args=()
  for arg in "$@"; do
    case $arg in
      --interactive) mode=yes ;;
      --non-interactive) mode=no ;;
      --lang=*) language=${arg#*=} ;;
      --preset=*) ;;
      --no-chsh) shell=0 ;;
      --no-appearance) appearance=0 ;;
      *) setup_args+=("$arg") ;;
    esac
  done
  if [[ $mode == no || ( $mode == auto && $# != 0 ) ]]; then return 0; fi
  if [[ ! -t 0 || ! -t 1 || ! -t 2 || ${TERM:-dumb} == dumb ]]; then
    [[ $mode == auto ]] && return 0
    echo 'Для меню нужен терминал / Setup requires a terminal' >&2
    return 2
  fi
  case $language in ru|en|'') ;; *) echo 'ZSH_PRO_LANG / --lang=ru|en' >&2; return 2 ;; esac
  result=$(setup_menu "$preset" "$language" "$shell" "$appearance") || return $?
  read -r lang preset theme welcome suggestions guard history margin shell appearance <<< "$result"
  setup_preferences="$theme,$welcome,$suggestions,$guard,$history,$margin"
  requested_lang=$lang
  setup_args+=("--lang=$lang" "--preset=$preset" "--preferences=$setup_preferences")
  if [[ $shell == 0 ]]; then setup_args+=(--no-chsh); CHANGE_SHELL=no; fi
  APPEARANCE=yes
  if [[ $appearance == 0 ]]; then setup_args+=(--no-appearance); fi
  select_preset "${setup_args[@]}"
}

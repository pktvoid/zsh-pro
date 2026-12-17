# Saved preferences are data. Never load a generated script or edit .zshrc.local.
zconfig() (
  emulate -L zsh
  _zpro_read_prefs
  local -a keys labels values
  keys=(language theme welcome suggestions guard history margin)
  local key ch prefix action='' on off title help value
  local -i row=1 i direction
  if [[ $# == 1 && $1 == --show ]]; then
    for key in $keys; do print -r -- "$key=$_zpro_prefs[$key]"; done
    return 0
  fi
  if (( $# )); then print -u2 'zconfig [--show]'; return 2; fi
  if [[ ! -t 0 || ! -t 1 || $TERM == dumb ]]; then
    _zpro_print -u2 'Для меню нужен терминал. Просмотр: zconfig --show' 'A terminal is required. Use zconfig --show to inspect settings.'
    return 1
  fi
  local _zpro_lang=$_zpro_prefs[language]
  local original=$_zpro_prefs[guard]
  # Discard unfinished changes on EOF or interruption. Restore the screen
  # before reporting any save error or asking to disable the command guard.
  print -n -- $'\e[?1049h\e[?25l'
  {
    while true; do
      if [[ $_zpro_lang == en ]]; then
        labels=(Language 'Color theme' Welcome Autosuggestions 'Command guard' 'Project history' 'Bottom margin' Save Reset Cancel)
        title='ZSH-PRO  /  Settings'
        help='↑ ↓ Move   ← → / Enter Change   s Save   q Cancel'
        on=On off=Off
      else
        labels=(Язык 'Цветовая тема' Приветствие Автоподсказки 'Защита команд' 'История проекта' 'Отступ снизу' Сохранить Сбросить Отмена)
        title='ZSH-PRO  /  Настройки'
        help='↑ ↓ Выбор   ← → / Enter Изменить   s Сохранить   q Отмена'
        on=Вкл off=Выкл
      fi
      print -n -- $'\e[H\e[2J'
      printf '  \e[1;36m%s\e[0m\n\n' "$title"
      for (( i=1; i <= $#labels; ++i )); do
        value=''
        if (( i <= $#keys )); then
          key=$keys[i]
          value=$_zpro_prefs[$key]
          case $key in
            language) [[ $value == ru ]] && value=Русский || value=English ;;
            theme) [[ $value == nord ]] && value=Nord || value=Amber ;;
            welcome)
              case $value in
                once) [[ $_zpro_lang == en ]] && value=Once || value=Однократно ;;
                always) [[ $_zpro_lang == en ]] && value=Always || value=Всегда ;;
                off) value=$off ;;
              esac ;;
            margin) ;;
            *) [[ $value == 1 ]] && value=$on || value=$off ;;
          esac
        fi
        (( i == 8 )) && print
        prefix='  '
        if (( i == row )); then prefix=$'\e[7m> '; fi
        printf '%s%s\e[26G%s\e[0m\n' "$prefix" "$labels[i]" "$value"
      done
      printf '\n  %s\n' "$help"
      read -rsk 1 ch || break
      if [[ $ch == $'\e' ]]; then
        read -rsk 1 -t 0.3 ch || break
        [[ $ch == '[' || $ch == O ]] || break
        read -rsk 1 -t 0.3 ch || break
        case $ch in A) ch=k ;; B) ch=j ;; C) ch=l ;; D) ch=h ;; *) continue ;; esac
      fi
      case $ch in
        q|Q|й|Й) break ;;
        s|S|ы|Ы) action=save; break ;;
        j) row=$(( row % $#labels + 1 )); continue ;;
        k) row=$(( (row + $#labels - 2) % $#labels + 1 )); continue ;;
        h|l|$'\r'|$'\n'|' ') ;;
        *) continue ;;
      esac
      case $row in
        8) [[ $ch == h || $ch == l ]] && continue; action=save; break ;;
        9) [[ $ch == h || $ch == l ]] && continue; _zpro_defaults; _zpro_lang=ru; continue ;;
        10) [[ $ch == h || $ch == l ]] && continue; break ;;
      esac
      key=$keys[row]
      case $key in
        language) values=(ru en) ;;
        theme) values=(nord amber) ;;
        welcome) values=(once always off) ;;
        margin) values=(0 1 2 3 4 5) ;;
        *) values=(0 1) ;;
      esac
      direction=1
      [[ $ch == h ]] && direction=-1
      value=$_zpro_prefs[$key]
      i=$(( (${values[(Ie)$value]} - 1 + direction + $#values) % $#values + 1 ))
      _zpro_prefs[$key]=$values[i]
      [[ $key == language ]] && _zpro_lang=$_zpro_prefs[language]
    done
  } always {
    print -n -- $'\e[0m\e[?25h\e[?1049l'
  }
  [[ $action == save ]] || return 0
  if [[ $original == 1 && $_zpro_prefs[guard] == 0 ]]; then
    _ask 'Отключить защиту команд для следующих сеансов?' 'Disable the command guard for future sessions?' || return 0
  fi
  if ! _zpro_save_prefs; then
    _zpro_print -u2 'Не удалось сохранить настройки' 'Could not save settings'
    return 1
  fi
  _zpro_print 'Настройки сохранены. Выполните exec zsh.' 'Settings saved. Run exec zsh.'
)
zdoc zconfig "настройки профиля, zconfig --show для просмотра" "profile settings, zconfig --show to inspect"
if (( $+commands[zupdate] )); then
  zdoc zupdate "обновить пакет, --check проверить, --rollback откатить профиль" "upgrade the package, --check versions, --rollback profile"
fi

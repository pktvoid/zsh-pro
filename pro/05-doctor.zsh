# Local, read-only checks. Keep option changes and helper functions in a subshell.
zdoctor() (
  emulate -L zsh
  (( $# == 0 )) || { _zpro_print -u2 'Использование: zdoctor' 'Usage: zdoctor'; return 2; }
  local -i passed=0 warnings=0 errors=0
  local version item label fonts backend=''
  local -a checksum
  local -A attrs
  _report() {
    case $1 in
      OK) (( ++passed )) ;;
      WARN) (( ++warnings )) ;;
      ERROR) (( ++errors )) ;;
    esac
    _zpro_print -r -- "[$1] $2" "[$1] $3"
  }
  _report OK "Zsh $ZSH_VERSION" "Zsh $ZSH_VERSION"
  if (( $+commands[sha256sum] )); then checksum=(sha256sum)
  elif (( $+commands[shasum] )); then checksum=(shasum -a 256)
  fi
  if (( $#checksum )); then
    for item in .managed.sha256 .plugins.sha256; do
      if [[ $item == .managed.sha256 ]]; then label=profile; else label=plugins; fi
      if [[ -s "$ZSH_PLUGINS/$item" && ! -L "$ZSH_PLUGINS/$item" ]] &&
         (builtin cd -q -- "$ZSH_PLUGINS" && command "$checksum[@]" -c "$item") >/dev/null 2>&1; then
        _report OK "$label — контрольные суммы совпадают" "$label checksums match"
      else
        _report ERROR "$label — проверьте изменения и переустановите профиль из доверенной сборки" "$label checksum check failed. Review edits and reinstall from a trusted release."
      fi
    done
  else
    _report WARN 'Для проверки файлов установите sha256sum или shasum' 'Install sha256sum or shasum to verify files.'
  fi
  if ! (( $+functions[_hist_hook] )); then
    _report WARN 'Модуль истории отключён. Проверьте 20-history.zsh' 'History module disabled. Check 20-history.zsh.'
  elif [[ ${_zpro_private:-0} == 1 ]]; then
    _report OK 'zprivate ON — история приостановлена' 'zprivate ON — history paused'
  elif [[ -z $HISTFILE ]] || ! zmodload -F zsh/stat b:zstat; then
    _report ERROR 'Проверьте HISTFILE и модуль zsh/stat' 'Check HISTFILE and the zsh/stat module.'
  else
    for item in "$HISTFILE" "$ZSH_DIRHIST"; do
      if [[ $item == "$HISTFILE" ]]; then label=HISTFILE
      else
        label=ZSH_DIRHIST
        [[ ! -e $item && ! -L $item ]] && continue
      fi
      if [[ -f $item && -O $item && ! -L $item ]] && zstat -H attrs -- "$item" &&
         (( (attrs[mode] & 8#777) == 8#600 )); then
        _report OK "$label — права 600" "$label permissions 600"
      else
        _report ERROR "$label — проверьте владельца, тип файла и права 600" "$label needs a user-owned regular file with mode 600."
      fi
    done
  fi
  if (( $+commands[fzf] )) && version=$(command fzf --version 2>/dev/null) &&
     is-at-least 0.76.0 "${version%% *}"; then
    _report OK "fzf ${version%% *}" "fzf ${version%% *}"
  else
    _report ERROR 'Установите fzf 0.76.0 или новее' 'Install fzf 0.76.0 or later.'
  fi
  if ! (( $+functions[enable-fzf-tab] )); then
    _report ERROR 'Не загружен fzf-tab. Проверьте файлы плагина' 'fzf-tab not loaded. Check plugin files.'
  elif zmodload -e aloxaf/fzftab; then
    _report OK 'fzf-tab — модуль C' 'fzf-tab native C module'
  else
    _report OK 'fzf-tab — реализация Zsh' 'fzf-tab Zsh backend'
  fi
  if (( $+commands[git] )); then _report OK 'Git доступен' 'Git available'
  else _report WARN 'Для работы с репозиториями установите Git' 'Install Git for repository commands.'; fi

  if (( $+functions[clip] && $+functions[_zpro_clip_method] )); then
    local REPLY
    _zpro_clip_method
    backend=$REPLY
    if [[ -z $backend && ${ZSH_OSC52:-1} == 1 && -t 1 ]] && (( $+commands[base64] )); then backend='OSC 52'; fi
  fi
  if [[ -n $backend ]]; then _report OK "Буфер обмена — выбран $backend" "Clipboard method selected: $backend"
  else _report WARN 'Проверьте модуль clip, терминал и настройки OSC 52' 'Check clip, the terminal and OSC 52 settings.'; fi

  fonts="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/JetBrainsMonoNerdFontMono"
  [[ $OSTYPE == darwin* ]] && fonts="$HOME/Library/Fonts"
  if [[ -s "$fonts/JetBrainsMonoNerdFontMono-Regular.ttf" ]]; then
    _report OK 'Найден файл JetBrainsMono Nerd Font Mono' 'JetBrainsMono Nerd Font Mono file found'
  else
    _report WARN 'Проверьте выбор Nerd Font в терминале' 'Check the Nerd Font setting in your terminal.'
  fi
  _zpro_print "Пройдено $passed, предупреждений $warnings, ошибок $errors" "Passed $passed, warnings $warnings, errors $errors"
  (( errors == 0 ))
)
zdoc zdoctor "проверить профиль, плагины и права файлов истории" "check profile, plugins and history file permissions"

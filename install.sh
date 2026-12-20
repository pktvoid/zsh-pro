#!/usr/bin/env bash
# Установка из распакованной копии репозитория.
set -euo pipefail

if (( EUID == 0 )); then export PATH=/usr/sbin:/usr/bin:/sbin:/bin; fi
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SUDO=""; [[ $EUID -ne 0 ]] && SUDO=sudo
# Read a language code, never source user preferences as shell code.
language_file="$HOME/.zsh/zsh-pro-vendor/language"
requested_lang=${ZSH_PRO_LANG:-}
for a in "$@"; do
  case $a in --lang=*) requested_lang=${a#*=} ;; esac
done
lang=${requested_lang:-ru}
if [[ -z $requested_lang && -f $language_file && ! -L $language_file && -O $language_file ]]; then
  if IFS= read -r -n 3 saved < "$language_file" && [[ $saved == en ]]; then lang=en; fi
fi
case $lang in ru|en) ;; *) echo 'ZSH_PRO_LANG / --lang=ru|en' >&2; exit 2 ;; esac
message() { if [[ $lang == en ]]; then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi; }
localized_printf() {
  local fmt=$1
  if [[ $lang == en ]]; then fmt=$2; fi
  shift 2
  # Only literal format strings are passed by the installer.
  # shellcheck disable=SC2059
  printf "$fmt" "$@"
}
say() {
  local line=$1
  if [[ $lang == en ]]; then line=$2; fi
  printf '\n\033[1;36m==> %s\033[0m\n' "$line"
}
die() { if [[ $lang == en ]]; then printf 'Error: %s\n' "$2"; else printf 'Ошибка: %s\n' "$1"; fi >&2; exit 1; }

WITH_ROOT=ask
APT_QUIET=keep
CHANGE_SHELL=yes
APPEARANCE=yes
ACTION=install
setup_preferences=
PROFILE_ONLY=no
SYSTEM_ONLY=no
for a in "$@"; do
  case $a in
    --lang=en|--lang=ru|--preset=*|--interactive) ;;
    --non-interactive) [[ $WITH_ROOT != ask ]] || WITH_ROOT=no ;;
    --preferences=*)
      setup_preferences=${a#*=}
      [[ $setup_preferences =~ ^(nord|amber),(once|always|off),[01],[01],[01],[0-5]$ ]] ||
        die "Неверные настройки" "Invalid preferences" ;;
    --no-chsh) CHANGE_SHELL=no ;;
    --no-appearance) APPEARANCE=no ;;
    --profile-only) PROFILE_ONLY=yes ;;
    --system-only) SYSTEM_ONLY=yes ;;
    --dry-run|--rollback|--uninstall|--prune) [[ $ACTION == install ]] || die "Выберите одно действие" "Choose one action"; ACTION=${a#--} ;;
    --apt-quiet) APT_QUIET=yes ;;
    --apt-default) APT_QUIET=no ;;
    --root) WITH_ROOT=yes ;;
    --no-root) WITH_ROOT=no ;;
    -h|--help) message "Использование: bash install.sh [--interactive|--non-interactive] [--preset=minimal|developer|devops|server|full] [--lang=ru|en] [--root|--no-root] [--apt-quiet|--apt-default] [--no-chsh] [--no-appearance] [--profile-only] [--dry-run|--rollback|--uninstall|--prune]" "Usage: bash install.sh [--interactive|--non-interactive] [--preset=minimal|developer|devops|server|full] [--lang=ru|en] [--root|--no-root] [--apt-quiet|--apt-default] [--no-chsh] [--no-appearance] [--profile-only] [--dry-run|--rollback|--uninstall|--prune]"; exit 0 ;;
    *) die "Неизвестный параметр: $a" "Unknown option: $a" ;;
  esac
done

system_dir=/usr/share/zsh-pro
account_home=$(getent passwd "$(id -u)" 2>/dev/null | cut -d: -f6) || account_home=
if [[ $(uname -s) == Darwin ]]; then account_home=$(dscl . -read "/Users/$(id -un)" NFSHomeDirectory | cut -d' ' -f2-); fi
[[ -n $account_home && $HOME == "$account_home" && -d $HOME && -O $HOME ]] || die "HOME не соответствует владельцу учётной записи" "HOME does not match the account owner"
if [[ $ACTION == dry-run ]]; then
  source "$HERE/presets.sh"
  select_preset "$@" || die "Неверный вариант --preset" "Invalid --preset"
  show_preset
  localized_printf 'Профиль: %s\nКонфигурация: %s\nСистемные пакеты: %s (profile-only=%s)\nОформление: %s\nСмена оболочки: %s\n' 'Profile: %s\nConfiguration: %s\nSystem packages: %s (profile-only=%s)\nAppearance: %s\nChange shell: %s\n' "$HOME" "${ZDOTDIR:-$HOME}" "$system_dir" "$PROFILE_ONLY" "$APPEARANCE" "$CHANGE_SHELL"
  estimated=$(LC_ALL=C tar -tzvf "$HERE/vendor/plugins/fzf-tab.tar.gz" >/dev/null &&
    for archive in "$HERE"/vendor/plugins/*.tar.gz; do LC_ALL=C tar -tzvf "$archive"; done | awk '{n+=$3} END{print int(n/1024)+1}')
  localized_printf 'Для распаковки плагинов нужно примерно %s КиБ. Свободное место (КиБ):\n' 'Plugins need about %s KiB to unpack. Free space (KiB):\n' "$estimated"
  df -Pk "$HOME" /usr; du -sk "$HERE/vendor"; exit 0
fi
if (( EUID == 0 )); then
  [[ $HERE == "$system_dir" ]] || die "Для root запустите установленный из проверенного .deb /usr/bin/zsh-pro-install" "For root, run /usr/bin/zsh-pro-install from the verified .deb"
  unset XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME XDG_STATE_HOME ZDOTDIR WSL_DISTRO_NAME
  # Only the root account may control package input and the managed root profile.
  for tree in / /usr /usr/share "$system_dir" "$HOME"; do
    [[ ! -L $tree && $(stat -c %u "$tree") == 0 && -z $(find "$tree" -maxdepth 0 -perm /022 -print) ]] || die "Недоверенный путь: $tree" "Untrusted path: $tree"
  done
  targets=("$system_dir")
  if [[ $SYSTEM_ONLY == no ]]; then
    targets+=("$HOME/.zsh" "$HOME/.config/starship.toml" "$HOME/.tmux.conf" "$HOME/.zshrc" "$HOME/.zshrc.pre" "$HOME/.zshrc.local" "$HOME/.local/bin/bat" "$HOME/.local/bin/fd" "$HOME/.cache/zsh" "$HOME/.local/share/fonts/JetBrainsMonoNerdFontMono" "$HOME/.local/share/org.gnome.Ptyxis/palettes/zsh-pro-vs-dark.palette")
  fi
  for tree in "${targets[@]}"; do
    parent=${tree%/*}
    while [[ $parent == "$HOME/"* ]]; do
      if [[ -e $parent || -L $parent ]]; then
        [[ ! -L $parent && -d $parent && $(stat -c %u "$parent") == 0 && -z $(find "$parent" -maxdepth 0 -perm /022 -print) ]] || die "Недоверенный каталог: $parent" "Untrusted directory: $parent"
      fi
      parent=${parent%/*}
    done
    [[ -e $tree || -L $tree ]] || continue
    if [[ -n $(find "$tree" ! -type l \( ! -uid 0 -o -perm /022 \) -print -quit) ]]; then die "Небезопасные права: $tree" "Unsafe permissions: $tree"; fi
    while IFS= read -r -d '' link; do
      resolved=$(realpath -m "$link")
      case $resolved in "$HOME"/*|"$system_dir"/*|"/usr/bin/batcat"|"/usr/bin/fdfind"|"/usr/lib/cargo/bin/fd") ;; *) die "Недоверенная ссылка: $link" "Untrusted link: $link";; esac
    done < <(find "$tree" -type l -print0)
  done
fi
# Оба варианта читают один и тот же формат SHA256SUMS (GNU / macOS).
if command -v sha256sum >/dev/null; then checksum=(sha256sum)
else checksum=(shasum -a 256); fi
verify_bundle() (
  cd "$1" || exit 1
  local files=() pattern
  case $2 in plugins) files=(*.tar.gz);; fonts) files=(*.ttf);; apt) files=(Packages *.deb);; esac
  diff -q <(printf '%s\n' "${files[@]}" | LC_ALL=C sort) <(cut -c67- SHA256SUMS | LC_ALL=C sort) >/dev/null &&
    "${checksum[@]}" -c SHA256SUMS >/dev/null
)

plugin_src="$HERE/vendor/plugins"
plugin_names=(fzf-linux-amd64 fzf-tab zsh-autopair zsh-autosuggestions zsh-completions zsh-history-substring-search zsh-syntax-highlighting)
for name in "${plugin_names[@]}"; do
  [[ -s "$plugin_src/$name.tar.gz" ]] || die "Отсутствует архив $name в $plugin_src" "Missing archive $name in $plugin_src"
done
verify_bundle "$plugin_src" plugins || die "Повреждён комплект плагинов." "Plugin bundle verification failed."
verify_bundle "$HERE/fonts/JetBrainsMono" fonts || die "Повреждён комплект шрифтов." "Font bundle verification failed."
if [[ $HERE == "$system_dir" && ! -s $HERE/PAYLOAD.sha256 ]]; then die "Отсутствует манифест поставки" "Missing package manifest"; fi
if [[ -f $HERE/PAYLOAD.sha256 ]]; then
  (cd "$HERE" && "${checksum[@]}" -c PAYLOAD.sha256 >/dev/null &&
    diff -q <(LC_ALL=C find . -type f ! -name PAYLOAD.sha256 | LC_ALL=C sort) <(cut -c67- PAYLOAD.sha256 | LC_ALL=C sort) >/dev/null) || die "Повреждён манифест поставки" "Package manifest verification failed"
else
  (cd "$HERE" && "${checksum[@]}" -c SOURCE.sha256 >/dev/null &&
    diff -q <(printf '%s\n' apt/90zsh-pro-output fonts/install-windows.ps1 fonts/JetBrainsMono/SHA256SUMS install.sh presets.sh setup.sh profile.sh profile-entry.zsh pro/*.zsh pro/helpers/*.zsh ptyxis/zsh-pro-vs-dark.palette starship.toml tmux.conf vendor/plugins/SHA256SUMS vendor/ubuntu-26.04-amd64/SHA256SUMS zshrc | LC_ALL=C sort) <(cut -c67- SOURCE.sha256 | LC_ALL=C sort) >/dev/null) || die "Повреждён манифест исходного дерева" "Source manifest verification failed"
fi
for f in profile.sh zshrc starship.toml tmux.conf pro/helpers/preview.zsh pro/helpers/tools.zsh pro/{00-core,05-doctor,06-config,10-guard,20-history,30-dirs,40-sys,45-welcome,50-work,60-clip,70-tools,90-palette}.zsh fonts/install-windows.ps1 apt/90zsh-pro-output ptyxis/zsh-pro-vs-dark.palette; do
  [[ -s "$HERE/$f" ]] || die "В репозитории отсутствует $f" "Missing repository file: $f"
done

source "$HERE/profile.sh"
if [[ $ACTION == install ]]; then
  source "$HERE/presets.sh"
  select_preset "$@" || die "Неверный вариант --preset" "Invalid --preset"
  if [[ $SYSTEM_ONLY == no ]]; then
    source "$HERE/setup.sh"
    prepare_setup "$@"
    if [[ -n $setup_preferences && $WITH_ROOT == ask ]]; then WITH_ROOT=no; fi
  fi
fi
if [[ $SYSTEM_ONLY == no ]] && command -v flock >/dev/null; then
  (umask 077; mkdir -p "$HOME/.zsh/zsh-pro-vendor")
  exec 8>"$HOME/.zsh/zsh-pro-vendor/install.lock"
  flock -w 60 8 || die "Другая установка ещё работает" "Another installation is still running"
fi
if [[ $ACTION != install ]]; then profile_action; [[ $ACTION != uninstall ]] || restore_settings; exit 0; fi
if [[ $SYSTEM_ONLY == no ]]; then
  show_preset
  if [[ $PROFILE_ONLY == yes ]]; then message "Установка пакетов пропущена" "Skipping system package installation"; fi
fi
install_debs() (
  set -e
  local src=$1 work
  [[ -s "$src/Packages" ]] || die "Отсутствует локальный APT-индекс: $src/Packages" "Missing local APT index: $src/Packages"
  verify_bundle "$src" apt || die "Повреждён локальный комплект Ubuntu." "Local Ubuntu bundle verification failed."
  work=$($SUDO mktemp -d /tmp/zsh-pro-apt.XXXXXXXX)
  trap '$SUDO rm -rf -- "$work"' EXIT
  $SUDO chmod 755 "$work"
  $SUDO mkdir -p "$work/repo" "$work/lists/partial" "$work/cache/partial"
  $SUDO cp "$src/Packages" "$src/SHA256SUMS" "$src"/*.deb "$work/repo/"
  verify_bundle "$work/repo" apt || die "Ошибка копирования локального комплекта" "Failed to copy the local bundle"
  # Перечисляем единственный доступный индекс, чтобы APT не искал сжатые копии.
  {
    printf 'Date: %s\nSHA256:\n' "$(LC_ALL=C date -Ru)"
    printf ' %s %s Packages\n' "$(sha256sum < "$work/repo/Packages" | cut -d' ' -f1)" "$(wc -c < "$work/repo/Packages")"
  } | $SUDO tee "$work/repo/Release" >/dev/null
  printf 'deb [trusted=yes] file:%s/repo ./\n' "$work" | $SUDO tee "$work/sources.list" >/dev/null
  # Используем только локальный индекс. Системные списки, кеш и фоновые
  # обработчики apt update (например Ubuntu Pro apt-news) здесь не нужны.
  printf '%s\n' '#clear APT::Update::Pre-Invoke;' '#clear APT::Update::Post-Invoke;' \
    '#clear APT::Update::Post-Invoke-Success;' | $SUDO tee "$work/local.conf" >/dev/null
  local opts=(-c "$work/local.conf" -o "Dir::Etc::sourcelist=$work/sources.list"
    -o Dir::Etc::sourceparts=- -o "Dir::State::lists=$work/lists"
    -o "Dir::Cache::archives=$work/cache" -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache=)
  $SUDO apt-get "${opts[@]}" -o APT::Update::Error-Mode=any -q update
  # Явные цели обновляют и уже установленные зависимости, если в комплекте
  # есть более новая версия. fzf находится в самом профиле.
  $SUDO apt-get "${opts[@]}" --no-install-recommends --no-remove -y install \
    "${packages[@]}"
)

os_id= os_version=
if [[ -r /etc/os-release ]]; then
  read -r os_id os_version < <(. /etc/os-release; printf '%s %s\n' "${ID:-}" "${VERSION_ID:-}")
fi
if [[ $os_id == ubuntu && $os_version == 26.04 && $(dpkg --print-architecture) == amd64 && $PROFILE_ONLY == no ]]; then
  if (( EUID != 0 )); then
    [[ -x /usr/bin/zsh-pro-install ]] || die "Сначала установите проверенный .deb или используйте --profile-only с установленными зависимостями" "Install the verified .deb first or install dependencies and use --profile-only"
    args=("--lang=$lang" "--preset=$preset" --system-only --no-root --no-appearance --no-chsh)
    [[ $APT_QUIET == keep ]] || { [[ $APT_QUIET == yes ]] && args+=(--apt-quiet) || args+=(--apt-default); }
    sudo -H -- /usr/bin/zsh-pro-install "${args[@]}"
  else
    say "Устанавливаю программы из локального комплекта Ubuntu 26.04 amd64" "Installing tools from the local Ubuntu 26.04 amd64 bundle"
    install_debs "$system_dir/vendor/ubuntu-26.04-amd64"
  fi
fi

# Для login shell, включая root, используем путь системного пакета.
ZSH_BIN=
for shell_path in /usr/bin/zsh /bin/zsh; do
  if [[ -x $shell_path ]]; then ZSH_BIN=$shell_path; break; fi
done
[[ -n $ZSH_BIN ]] || die "Для этой системы нужен установленный системный zsh (/usr/bin/zsh или /bin/zsh)." "Install system zsh at /usr/bin/zsh or /bin/zsh first."

if command -v apt-get >/dev/null && (( EUID == 0 )) && [[ $PROFILE_ONLY == no ]]; then
  apt_output=/etc/apt/apt.conf.d/90zsh-pro-output
  if [[ $APT_QUIET == no ]] && cmp -s "$HERE/apt/90zsh-pro-output" "$apt_output"; then
    $SUDO rm -f -- "$apt_output"
  elif [[ $APT_QUIET == yes && ! -e $apt_output ]]; then
    $SUDO install -m 644 "$HERE/apt/90zsh-pro-output" "$apt_output"
  elif [[ $APT_QUIET != keep && -e $apt_output ]] && ! cmp -s "$HERE/apt/90zsh-pro-output" "$apt_output"; then
    message "  Сохранены локальные настройки $apt_output" "  Kept local settings in $apt_output"
  fi
fi
[[ $SYSTEM_ONLY != yes ]] || exit 0

# Шрифт устанавливается рядом с терминалом пользователя, в том числе на стороне Windows в WSL.
if [[ $APPEARANCE == yes ]]; then say "Устанавливаю JetBrainsMono Nerd Font Mono" "Installing JetBrainsMono Nerd Font Mono"; fi
set_ptyxis_pair() {
  local schema=$1 old second
  old=$(gsettings get "$schema" "$2") || return 1
  second=$(gsettings get "$schema" "$4") || return 1
  # The first key in both supported pairs is a GVariant string. The second
  # is either a boolean or the double used by Ptyxis for opacity.
  local expected=$5
  if [[ $4 == opacity ]]; then expected=$(LC_ALL=C printf '%.17g' "$5") || return 1; fi
  save_setting gsettings "$schema" "$2" "$old" "'$3'" pending || return 1
  save_setting gsettings "$schema" "$4" "$second" "$expected" pending || return 1
  gsettings set "$schema" "$2" "$3" || return 1
  if ! gsettings set "$schema" "$4" "$5"; then
    gsettings set "$schema" "$2" "$old" || message "Не удалось восстановить $schema $2" "Could not restore $schema $2" >&2
    return 1
  fi
  local actual1 actual2
  actual1=$(gsettings get "$schema" "$2") && actual2=$(gsettings get "$schema" "$4") || return 1
  save_setting gsettings "$schema" "$2" "$old" "$actual1" || return 1
  save_setting gsettings "$schema" "$4" "$second" "$actual2"
}
install_terminal_font() {
  local src="$HERE/fonts/JetBrainsMono" dst style name current size
  for style in Regular Bold Italic BoldItalic; do
    [[ -s "$src/JetBrainsMonoNerdFontMono-$style.ttf" ]] || {
      message "В комплекте отсутствует начертание $style ($src)" "Missing font style $style ($src)" >&2; return 1
    }
  done
  if [[ $(uname -s) == Darwin ]]; then
    dst="$HOME/Library/Fonts"
  else
    dst="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/JetBrainsMonoNerdFontMono"
  fi
  mkdir -p "$dst" || return 1
  for style in Regular Bold Italic BoldItalic; do
    name="JetBrainsMonoNerdFontMono-$style.ttf"
    managed_asset "$src/$name" "$dst/$name" || return 1
  done
  if command -v fc-cache >/dev/null; then fc-cache "$dst" || return 1; fi
  echo "  ✓ $dst"
  if [[ -n ${WSL_DISTRO_NAME:-} ]] || grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then
    local owner
    owner=$(printf '%s\0%s' "${WSL_DISTRO_NAME:-WSL}" "$HOME" | "${checksum[@]}" | cut -d' ' -f1) || return 1
    if command -v powershell.exe >/dev/null && command -v wslpath >/dev/null &&
       save_setting windows-fonts "$owner" fonts '' "$owner" &&
       windows_fonts Install "$owner"; then
      message "  ✓ Шрифт зарегистрирован для текущего пользователя Windows" "  ✓ Registered the font for the current Windows user"
    else
      message "  Для Windows Terminal открой папку fonts/JetBrainsMono в Проводнике и установи четыре файла TTF." "  For Windows Terminal, open fonts/JetBrainsMono in File Explorer and install all four TTF files."
    fi
  fi
  if [[ -z ${SSH_CONNECTION:-} && -n ${PTYXIS_PROFILE:-}${PTYXIS_VERSION:-} ]] &&
     command -v gsettings >/dev/null; then
    if [[ $(gsettings get org.gnome.Ptyxis use-system-font 2>/dev/null) == true ]]; then
      current=$(gsettings get org.gnome.desktop.interface monospace-font-name 2>/dev/null) || current=
    else
      current=$(gsettings get org.gnome.Ptyxis font-name 2>/dev/null) || current=
    fi
    size=${current%\'}; size=${size##* }
    if [[ $size =~ ^[0-9]+([.][0-9]+)?$ ]] &&
       set_ptyxis_pair org.gnome.Ptyxis font-name "JetBrainsMono Nerd Font Mono $size" use-system-font false; then
      message "  ✓ Ptyxis использует JetBrainsMono Nerd Font Mono $size" "  ✓ Ptyxis uses JetBrainsMono Nerd Font Mono $size"
      return 0
    fi
  fi
  message "  В профиле терминала выбери JetBrainsMono Nerd Font Mono." "  Select JetBrainsMono Nerd Font Mono in your terminal profile."
}
if [[ $APPEARANCE == yes ]]; then install_terminal_font || message "Не удалось установить шрифт или обновить кеш" "Could not install the font or refresh the cache" >&2; fi

configure_ptyxis_colors() {
  local profile=${PTYXIS_PROFILE:-} palette=zsh-pro-vs-dark
  local dir="${XDG_DATA_HOME:-$HOME/.local/share}/org.gnome.Ptyxis/palettes"
  if [[ -z $profile ]]; then
    profile=$(gsettings get org.gnome.Ptyxis default-profile-uuid) || return 1
    profile=${profile#\'}; profile=${profile%\'}
  fi
  [[ $profile =~ ^[[:xdigit:]]+(-[[:xdigit:]]+)*$ ]] || return 1
  local schema="org.gnome.Ptyxis.Profile:/org/gnome/Ptyxis/Profiles/$profile/"
  mkdir -p "$dir" || return 1
  managed_asset "$HERE/ptyxis/$palette.palette" "$dir/$palette.palette" || return 1
  set_ptyxis_pair "$schema" palette "$palette" opacity 0.86
}
if [[ $APPEARANCE == yes && -z ${SSH_CONNECTION:-} && -n ${PTYXIS_PROFILE:-}${PTYXIS_VERSION:-} ]] && command -v gsettings >/dev/null; then
  if configure_ptyxis_colors; then
    message "  ✓ Ptyxis: Visual Studio Dark, прозрачность фона 14 %" "  ✓ Ptyxis: Visual Studio Dark, 14 % background transparency"
  else
    message "  ✗ Не удалось применить палитру и прозрачность к профилю Ptyxis." "  ✗ Could not apply the palette and transparency to the Ptyxis profile."
  fi
fi

say "Проверяю и активирую профиль" "Checking and activating the profile"
profile_action
if [[ $CHANGE_SHELL == yes ]]; then
  login_shell=$(account_shell "$(id -un)") || die "Не удалось определить оболочку пользователя" "Could not determine the login shell"
  if [[ ${login_shell##*/} != zsh ]]; then
    if ! grep -qx "$ZSH_BIN" /etc/shells; then message "Системный Zsh отсутствует в /etc/shells" "System zsh is missing from /etc/shells" >&2
    elif ! save_setting shell "$(id -un)" shell "$login_shell" "$ZSH_BIN" pending; then
      die "Не удалось записать прежнюю оболочку" "Could not record the previous login shell"
    elif change_login_shell "$ZSH_BIN"; then save_setting shell "$(id -un)" shell "$login_shell" "$ZSH_BIN"
    else message "Сменить оболочку вручную: chsh -s $ZSH_BIN" "Change your shell manually with chsh -s $ZSH_BIN"; fi
  fi
fi

if [[ $EUID -ne 0 ]]; then
  if [[ $WITH_ROOT == ask ]]; then
    if [[ -t 0 && -t 1 ]]; then
      message "Поставить такой же терминал и для root (sudo -i / su -)? [y/N]" "Install this profile for root as well (sudo -i / su -)? [y/N]"
      read -r -p "> " ans || ans=n
      case $ans in y|Y|[Yy][Ee][Ss]|[Дд][Аа]) WITH_ROOT=yes ;; *) WITH_ROOT=no ;; esac
    else
      WITH_ROOT=no
    fi
  fi
  if [[ $WITH_ROOT == yes ]]; then
    root_args=("--preset=$preset" --profile-only --no-appearance --no-root)
    [[ -z $requested_lang ]] || root_args+=("--lang=$lang")
    [[ $CHANGE_SHELL == yes ]] || root_args+=(--no-chsh)
    sudo -H -- /usr/bin/zsh-pro-install "${root_args[@]}"
  fi
fi

say "Готово! Открой новый терминал или выполни:  exec zsh" "Done! Open a new terminal or run  exec zsh"
message "Шпаргалка: zhelp     Палитра всех команд и клавиш: Alt+/  (или F1)" "Quick reference: zhelp     Command and shortcut palette: Alt+/  (or F1)"
[[ $EUID -eq 0 || $WITH_ROOT == yes ]] || message "Для root (sudo -i) отдельно:  bash install.sh --root" "To set up root (sudo -i) separately, run  bash install.sh --root"
message "По желанию:  devsetup git   devsetup ssh   — рекомендуемые настройки git и ssh" "Optional:  devsetup git   devsetup ssh   — recommended Git and SSH settings"

#!/usr/bin/env bash
# Установка из распакованной копии репозитория.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SUDO=""; [[ $EUID -ne 0 ]] && SUDO=sudo
say() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
die() { printf 'Ошибка: %s\n' "$*" >&2; exit 1; }

WITH_ROOT=ask
APT_QUIET=keep
for a in "$@"; do
  case $a in
    --apt-quiet) APT_QUIET=yes ;;
    --apt-default) APT_QUIET=no ;;
    --root) WITH_ROOT=yes ;;
    --no-root) WITH_ROOT=no ;;
    -h|--help) echo "Использование: bash install.sh [--root | --no-root] [--apt-quiet | --apt-default]"; exit 0 ;;
    *) die "Неизвестный параметр: $a" ;;
  esac
done

# Оба варианта читают один и тот же формат SHA256SUMS (GNU / macOS).
if command -v sha256sum >/dev/null; then checksum=(sha256sum)
else checksum=(shasum -a 256); fi
verify_bundle() ( cd "$1" && "${checksum[@]}" -c SHA256SUMS >/dev/null; )

plugin_src="$HERE/vendor/plugins"
plugin_names=(fzf-tab zsh-autopair zsh-autosuggestions zsh-completions zsh-history-substring-search zsh-syntax-highlighting)
for name in "${plugin_names[@]}"; do
  [[ -s "$plugin_src/$name.tar.gz" ]] || die "Отсутствует архив $name в $plugin_src"
done
verify_bundle "$plugin_src" || die "Повреждён комплект плагинов."
verify_bundle "$HERE/fonts/JetBrainsMono" || die "Повреждён комплект шрифтов."
for f in zshrc starship.toml tmux.conf pro/{00-core,10-guard,20-history,30-dirs,40-sys,45-welcome,50-work,60-clip,90-palette}.zsh fonts/install-windows.ps1 apt/90zsh-pro-output ptyxis/zsh-pro-vs-dark.palette; do
  [[ -s "$HERE/$f" ]] || die "В репозитории отсутствует $f"
done

install_debs() (
  set -e
  local src=$1 work
  [[ -s "$src/Packages" ]] || die "Отсутствует локальный APT-индекс: $src/Packages"
  verify_bundle "$src" || die "Повреждён локальный комплект Ubuntu."
  work=$($SUDO mktemp -d /tmp/zsh-pro-apt.XXXXXXXX)
  trap '$SUDO rm -rf -- "$work"' EXIT
  $SUDO chmod 755 "$work"
  $SUDO mkdir -p "$work/repo" "$work/lists/partial" "$work/cache/partial"
  $SUDO cp "$src/Packages" "$src"/*.deb "$work/repo/"
  # Перечисляем единственный доступный индекс, чтобы APT не искал сжатые копии.
  {
    printf 'Date: %s\nSHA256:\n' "$(LC_ALL=C date -Ru)"
    printf ' %s %s Packages\n' "$(sha256sum < "$src/Packages" | cut -d' ' -f1)" "$(wc -c < "$src/Packages")"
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
  $SUDO apt-get "${opts[@]}" --no-install-recommends --no-remove -y install \
    zsh git curl fzf bat fd-find ripgrep zoxide unzip jq grc tmux eza starship
)

os_id= os_version=
if [[ -r /etc/os-release ]]; then
  read -r os_id os_version < <(. /etc/os-release; printf '%s %s\n' "$ID" "$VERSION_ID")
fi
if [[ $os_id == ubuntu && $os_version == 26.04 && $(dpkg --print-architecture) == amd64 ]]; then
  say "Устанавливаю программы из локального комплекта Ubuntu 26.04 amd64"
  install_debs "$HERE/vendor/ubuntu-26.04-amd64"
else
  echo "Для этой платформы используются уже установленные программы. Комплект пакетов в репозитории — для Ubuntu 26.04 amd64."
fi

# Для login shell, включая root, используем путь системного пакета.
ZSH_BIN=
for shell_path in /usr/bin/zsh /bin/zsh; do
  if [[ -x $shell_path ]]; then ZSH_BIN=$shell_path; break; fi
done
[[ -n $ZSH_BIN ]] || die "Для этой системы нужен установленный системный zsh (/usr/bin/zsh или /bin/zsh)."

if command -v apt-get >/dev/null; then
  apt_output=/etc/apt/apt.conf.d/90zsh-pro-output
  if [[ $APT_QUIET == no ]] && cmp -s "$HERE/apt/90zsh-pro-output" "$apt_output"; then
    $SUDO rm -f -- "$apt_output"
  elif [[ $APT_QUIET == yes && ! -e $apt_output ]]; then
    $SUDO install -m 644 "$HERE/apt/90zsh-pro-output" "$apt_output"
  elif [[ $APT_QUIET != keep && -e $apt_output ]] && ! cmp -s "$HERE/apt/90zsh-pro-output" "$apt_output"; then
    echo "  Сохранены локальные настройки $apt_output"
  fi
  mkdir -p "$HOME/.local/bin"
  for pair in bat:batcat fd:fdfind; do
    alias_name=${pair%:*}; binary=${pair#*:}
    if ! command -v "$alias_name" >/dev/null && command -v "$binary" >/dev/null &&
       [[ ! -e "$HOME/.local/bin/$alias_name" && ! -L "$HOME/.local/bin/$alias_name" ]]; then
      ln -s "$(command -v "$binary")" "$HOME/.local/bin/$alias_name"
    fi
  done
fi

# Шрифт устанавливается рядом с терминалом пользователя, в том числе на стороне Windows в WSL.
say "Устанавливаю JetBrainsMono Nerd Font Mono"
set_ptyxis_pair() {
  local schema=$1 old
  old=$(gsettings get "$schema" "$2") || return 1
  gsettings set "$schema" "$2" "$3" || return 1
  if ! gsettings set "$schema" "$4" "$5"; then
    gsettings set "$schema" "$2" "$old" || echo "Не удалось восстановить $schema $2" >&2
    return 1
  fi
}
install_terminal_font() {
  local src="$HERE/fonts/JetBrainsMono" dst style name current size
  for style in Regular Bold Italic BoldItalic; do
    [[ -s "$src/JetBrainsMonoNerdFontMono-$style.ttf" ]] || {
      echo "В комплекте отсутствует начертание $style ($src)" >&2; return 1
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
    cmp -s "$src/$name" "$dst/$name" || install -m 644 "$src/$name" "$dst/$name" || return 1
  done
  if command -v fc-cache >/dev/null; then fc-cache "$dst" || return 1; fi
  echo "  ✓ $dst"
  if [[ -n ${WSL_DISTRO_NAME:-} ]] || grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then
    if command -v powershell.exe >/dev/null && command -v wslpath >/dev/null &&
       powershell.exe -NoProfile -NonInteractive -File "$(wslpath -w "$HERE/fonts/install-windows.ps1")"; then
      echo "  ✓ Шрифт зарегистрирован для текущего пользователя Windows"
    else
      echo "  Для Windows Terminal открой папку fonts/JetBrainsMono в Проводнике и установи четыре файла TTF."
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
      echo "  ✓ Ptyxis использует JetBrainsMono Nerd Font Mono $size"
      return 0
    fi
  fi
  echo "  В профиле терминала выбери JetBrainsMono Nerd Font Mono."
}
install_terminal_font || die "  ✗ Не удалось установить шрифт. Проверь папку fonts и запусти install.sh повторно."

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
  install -m 644 "$HERE/ptyxis/$palette.palette" "$dir/$palette.palette" || return 1
  set_ptyxis_pair "$schema" palette "$palette" opacity 0.86
}
if [[ -z ${SSH_CONNECTION:-} && -n ${PTYXIS_PROFILE:-}${PTYXIS_VERSION:-} ]] && command -v gsettings >/dev/null; then
  if configure_ptyxis_colors; then
    echo "  ✓ Ptyxis: Visual Studio Dark, прозрачность фона 14 %"
  else
    echo "  ✗ Не удалось применить палитру и прозрачность к профилю Ptyxis."
  fi
fi

# Подготавливаем полное новое дерево. Один rename переключает профиль на
# готовую версию. Старые пользовательские плагины и предыдущая копия сохраняются.
deploy_plugins() (
  set -e
  local home_dir=$1 r=$2 base stage active pointer="" name
  base="$home_dir/.zsh/zsh-pro-vendor"
  $r mkdir -p "$base"
  stage=$($r mktemp -d "$base/release.XXXXXXXX")
  trap 'if [[ -n $stage ]]; then $r rm -rf -- "$stage"; fi; if [[ -n $pointer ]]; then $r rm -f -- "$pointer"; fi' EXIT
  for name in "${plugin_names[@]}"; do
    $r tar -xzf "$plugin_src/$name.tar.gz" -C "$stage"
  done
  active=$($r cat "$base/active" 2>/dev/null) || active=
  if [[ $active =~ ^release\.[[:alnum:]]+$ ]] && $r diff -qr "$base/$active" "$stage" >/dev/null; then
    return 0
  fi
  pointer=$($r mktemp "$base/.active.XXXXXXXX")
  printf '%s\n' "${stage##*/}" | $r tee "$pointer" >/dev/null
  $r mv -f "$pointer" "$base/active"
  stage=""; pointer=""
)

# ── 4. Конфиги (с бэкапом) ───────────────────────────────────
say "Копирую конфиги"
ts="$(date +%Y%m%d-%H%M%S)"

# put <как запускать> <откуда> <куда> — копирует файл; если там уже лежит другой, делает бэкап рядом
put() (
  set -e
  local r=$1 src=$2 dst=$3 tmp backup
  if $r test -f "$dst" && $r cmp -s "$src" "$dst"; then return 0; fi
  $r test ! -d "$dst" || die "Ожидался файл: $dst"
  tmp=$($r mktemp "$dst.new.XXXXXXXX")
  trap '$r rm -f -- "$tmp"' EXIT
  $r install -m 600 "$src" "$tmp"
  if $r test -f "$dst" || $r test -L "$dst"; then
    backup=$($r mktemp "$dst.bak-$ts.XXXXXXXX")
    $r cp -pL "$dst" "$backup"
    echo "  бэкап: $backup"
  fi
  $r mv -f "$tmp" "$dst"
)

# deploy_configs <домашняя папка> [sudo] — конфиги, модули, tmux, ~/.zshrc.local, ~/notes
deploy_configs() {
  local h=$1 r=${2:-} m n
  $r mkdir -p "$h/.config" "$h/.zsh/pro" "$h/notes"
  deploy_plugins "$h" "$r"
  put "$r" "$HERE/starship.toml" "$h/.config/starship.toml"
  # Модули (защита, история проектов, sysbrief, заметки, буфер обмена, палитра)
  for m in "$HERE"/pro/*.zsh; do            # выключенные (имя.zsh.off) не включаем обратно
    n=$(basename "$m")
    if $r test -e "$h/.zsh/pro/$n.off"; then echo "  пропускаю $n (выключен)"; else put "$r" "$m" "$h/.zsh/pro/$n"; fi
  done
  echo "  модули: $(ls "$HERE"/pro/*.zsh | wc -l) шт. → $h/.zsh/pro/"
  if [[ -f "$HERE/tmux.conf" ]]; then put "$r" "$HERE/tmux.conf" "$h/.tmux.conf"; fi
  $r test -f "$h/.zshrc.local" || echo "# Личные настройки (не перезаписываются установщиком)" | $r tee "$h/.zshrc.local" >/dev/null
  put "$r" "$HERE/zshrc" "$h/.zshrc"
}

deploy_configs "$HOME"

# ── 5. zsh по умолчанию ──────────────────────────────────────
if [[ "${SHELL:-}" != "$ZSH_BIN" ]]; then
  say "Делаю zsh оболочкой по умолчанию"
  grep -qx "$ZSH_BIN" /etc/shells || echo "$ZSH_BIN" | $SUDO tee -a /etc/shells >/dev/null
  chsh -s "$ZSH_BIN" </dev/null 2>/dev/null || $SUDO chsh -s "$ZSH_BIN" "$(id -un)" || echo "Не получилось автоматически. Выполни вручную: chsh -s $ZSH_BIN"
fi

# ── 6. То же для root (sudo -i / su -) ───────────────────────
# У root свой ~/.zshrc (часто остаётся от oh-my-zsh — отсюда «plugin ... not found»), поэтому ставим и ему.
install_for_root() {
  local rh rsh
  if [[ $(uname -s) == Darwin ]]; then
    rh=$(dscl . -read /Users/root NFSHomeDirectory | cut -d' ' -f2-)
    rsh=$(dscl . -read /Users/root UserShell | cut -d' ' -f2-)
  else
    rh=$(getent passwd root | cut -d: -f6)
    rsh=$(getent passwd root | cut -d: -f7)
  fi
  [[ $rh == /* && $rh != / ]] || die "Не удалось определить домашний каталог root."
  say "Устанавливаю root-профиль из файлов репозитория ($rh)"
  deploy_configs "$rh" "$SUDO"
  if [[ ${rsh##*/} != zsh ]]; then
    $SUDO chsh -s "$ZSH_BIN" root || echo "Не удалось сменить оболочку root."
  fi
}

if [[ $EUID -ne 0 ]]; then
  if [[ $WITH_ROOT == ask ]]; then
    if [[ -t 0 && -t 1 ]]; then
      read -r -p "Поставить такой же терминал и для root (sudo -i / su -)? [y/N] " ans || ans=n
      case $ans in y|Y|[Yy][Ee][Ss]|[Дд][Аа]) WITH_ROOT=yes ;; *) WITH_ROOT=no ;; esac
    else
      WITH_ROOT=no
    fi
  fi
  if [[ $WITH_ROOT == yes ]]; then install_for_root; fi
fi

say "Готово! Открой новый терминал или выполни:  exec zsh"
echo "Шпаргалка: zhelp     Палитра всех команд и клавиш: Alt+/  (или F1)"
[[ $EUID -eq 0 || $WITH_ROOT == yes ]] || echo "Для root (sudo -i) отдельно:  bash install.sh --root"
echo "По желанию:  devsetup git   devsetup ssh   — рекомендуемые настройки git и ssh"
  # Resolve the system shell and verify its ownership and directory permissions.
  local real candidate owner mode item
  if command -v realpath >/dev/null; then real=$(realpath "$ZSH_BIN") || die "realpath: $ZSH_BIN"
  elif [[ ! -L $ZSH_BIN ]]; then real="$(cd -P "$(dirname "$ZSH_BIN")" && pwd)/${ZSH_BIN##*/}"
  else die "Не удалось проверить системную ссылку $ZSH_BIN"; fi
  for candidate in "$real" "$ZSH_BIN"; do
    item=$candidate
    while :; do
      if [[ $(uname -s) == Darwin ]]; then
        read -r owner mode < <(/usr/bin/stat -Lf '%u %Lp' "$item")
      else
        read -r owner mode < <(/usr/bin/stat -Lc '%u %a' "$item")
      fi
      [[ $owner == 0 && $mode =~ ^[0-7]+$ ]] && (( (8#$mode & 022) == 0 )) || die "Небезопасные права: $item"
      [[ $item == / ]] && break
      item=${item%/*}; item=${item:-/}
    done
  done

# Sourced by the installer after validating its distribution.
account_shell() {
  if [[ $(uname -s) == Darwin ]]; then dscl . -read "/Users/$1" UserShell | cut -d' ' -f2-
  else getent passwd "$1" | cut -d: -f7; fi
}
windows_fonts() {
  local script
  script=$(wslpath -w "$HERE/fonts/install-windows.ps1") || return 1
  powershell.exe -NoProfile -NonInteractive -File "$script" -Action "$1" -Owner "$2"
}
change_login_shell() {
  local shell_path=$1 account
  account=$(id -un) || return 1
  if (( EUID == 0 )); then /usr/bin/chsh -s "$shell_path" "$account"; return; fi
  # Reuse an existing sudo authorization on the verified package path. SSH-key
  # accounts may have no local password for PAM to request a second time.
  if [[ $HERE == "$system_dir" && -x /usr/bin/sudo ]] &&
     /usr/bin/sudo -n -- /usr/bin/chsh -s "$shell_path" "$account" </dev/null 2>/dev/null; then return 0; fi
  [[ -t 0 && -t 1 ]] || return 1
  /usr/bin/chsh -s "$shell_path"
}

replace_path() {
  if [[ $(uname -s) == Darwin ]]; then mv -fh -- "$1" "$2"
  else mv -Tf -- "$1" "$2"; fi
}

# GNU tar's escaped listing is checked before extraction. The only links in
# the published archives are documentation links internal to highlighting.
check_archive() {
  local archive=$1 name=$2
  LC_ALL=C tar -tzf "$archive" | LC_ALL=C awk -v prefix="$name/" '
    index($0,prefix)!=1 || /(^|\/)\.\.(\/|$)|[\\[:cntrl:]]/ {exit 1}' &&
  LC_ALL=C tar -tvzf "$archive" | LC_ALL=C awk '
    /^[d-]/ {next}
    /^l/ && $0 ~ / zsh-syntax-highlighting\/highlighters\/[a-z-]+\/README.md -> \.\.\/\.\.\/docs\/highlighters\/[a-z-]+\.md$/ {next}
    {exit 1}'
}

profile_action() (
  set -euo pipefail
  umask 077
  local base="$HOME/.zsh/zsh-pro-vendor" cfg=${XDG_CONFIG_HOME:-$HOME/.config} dot=${ZDOTDIR:-$HOME}
  local state="$base/profile-state" current="$base/current" stage="" smoke="" pending="" lockdir=""
  local name dir record dest target backup old="" prev="" entry count=0
  mkdir -p -- "$base"
  if command -v flock >/dev/null; then
    exec 9>"$base/profile.lock"
    flock -w 30 9 || die "Профиль занят другим установщиком" "Another installer is using this profile"
  else
    mkdir "$base/profile.lock.d" || die "Профиль занят: $base/profile.lock.d" "Profile is locked: $base/profile.lock.d"
    lockdir="$base/profile.lock.d"
  fi
  cleanup_profile() {
    [[ -z $smoke ]] || rm -rf -- "$smoke"
    [[ -z $pending ]] || rm -f -- "$pending"
    [[ -z $stage || $(readlink "$current") == "${stage##*/}" ]] || rm -rf -- "$stage"
    [[ -z $lockdir ]] || rmdir "$lockdir"
    return 0
  }
  trap cleanup_profile EXIT
  mkdir -p -- "$state"
  read_record() {
    { IFS= read -r -d '' dest && IFS= read -r -d '' target && IFS= read -r -d '' backup; } < "$1"
  }
  detach_edit() {
    local dest=$1 target=$2 rel=${2#"$current/"} expected actual tmp
    [[ -L $dest && $(readlink "$dest") == "$target" && -f $target && -f $current/.managed.sha256 ]] || return 1
    expected=$(awk -v path="$rel" '$2==path {print $1}' "$current/.managed.sha256")
    [[ -n $expected ]] || return 1
    actual=$("${checksum[@]}" < "$dest" | cut -d' ' -f1) || die "Не удалось прочитать $dest" "Could not read $dest"
    [[ $actual != "$expected" ]] || return 1
    tmp=$(mktemp "$dest.edit.XXXXXXXX") || die "Не удалось сохранить $dest" "Could not save $dest"
    cp -pL -- "$dest" "$tmp" && replace_path "$tmp" "$dest" || die "Не удалось сохранить $dest" "Could not save $dest"
    message "Сохранена пользовательская версия $dest" "Kept your version of $dest"
  }
  restore_record() {
    local item=$1
    read_record "$item" || die "Повреждена запись профиля: $item" "Invalid profile record: $item"
    detach_edit "$dest" "$target" || :
    if [[ -L $dest && $(readlink "$dest") == "$target" ]]; then
      if [[ -n $backup ]]; then
        [[ -e $backup || -L $backup ]] || die "Отсутствует резервная копия: $backup" "Missing backup: $backup"
        replace_path "$backup" "$dest"
      else rm -- "$dest"; fi
    fi
    rm -- "$item"
  }
  # Incomplete bootstrap from a previous interruption. Once current points at
  # its intended generation, all entry points have been installed.
  recover() {
    [[ -d $state/pending ]] || return 0
    local item expected
    if [[ ! -s $state/pending/generation ]]; then
      # Older installers could stop between mkdir and writing generation.
      [[ ! -e $state/pending/generation ]] || rm -- "$state/pending/generation"
      rmdir "$state/pending" || die "Неполный журнал содержит записи профиля" "Incomplete journal contains profile records"
      return 0
    fi
    expected=$(cat "$state/pending/generation")
    if [[ $(readlink "$current") == "$expected" && -f $state/pending/previous ]]; then
      mv -f -- "$state/pending/previous" "$state/previous"
    fi
    for item in "$state"/pending/record.*; do
      [[ -f $item ]] || continue
      if [[ $(readlink "$current") == "$expected" ]]; then
        mv -- "$item" "$state/"
      else restore_record "$item"; fi
    done
    rm -r -- "$state/pending"
  }
  recover
  old=$(readlink "$current") || old=""
  prev=$(cat "$state/previous" 2>/dev/null) || prev=""
  local loader="$base/loader.zsh" baseline="$state/loader.original"
  loader_edited() {
    [[ -f $loader ]] && ! cmp -s -- "$HERE/profile-entry.zsh" "$loader" &&
      ! cmp -s -- "$baseline" "$loader"
  }
  backup_loader() {
    local copy
    copy=$(cat "$state/loader.backup" 2>/dev/null) || copy=""
    if [[ -z $copy ]] || ! cmp -s -- "$loader" "$copy"; then
      copy=$(mktemp "$dot/.zshrc.bak-XXXXXXXX")
      cp -pL -- "$loader" "$copy"
      printf '%s\n' "$copy" > "$state/loader.backup"
    fi
    localized_printf 'Сохранены правки .zshrc, резервная копия в %s\n' 'Saved .zshrc edits and created a backup in %s\n' "$copy"
  }
  switch_to() {
    pending=$(mktemp "$base/.link.XXXXXXXX"); rm -- "$pending"
    ln -s -- "$1" "$pending"; replace_path "$pending" "$current"; pending=""
  }
  begin_switch() {
    local journal
    journal=$(mktemp -d "$state/.journal.XXXXXXXX")
    printf '%s\n' "$1" > "$journal/generation"
    if [[ -n $old && $old != "$1" ]]; then printf '%s\n' "$old" > "$journal/previous"; fi
    mv -- "$journal" "$state/pending"
    trap 'rc=$?; recover; cleanup_profile; exit "$rc"' EXIT
  }
  case $ACTION in
    rollback)
      [[ -n $old && -d $current ]] || die "Нет активного профиля" "No active profile"
      [[ $prev =~ ^release\.[[:alnum:]]+$ && -f $base/$prev/.generation ]] || die "Нет предыдущего поколения" "No previous generation"
      for record in "$state"/record.*; do [[ -f $record ]] && { read_record "$record"; detach_edit "$dest" "$target" || :; }; done
      begin_switch "$prev"; switch_to "$prev"; recover; return ;;
    uninstall)
      if loader_edited; then backup_loader; fi
      for record in "$state"/record.*; do [[ -f $record ]] && restore_record "$record"; done
      if [[ -L $current && $old =~ ^release\.[[:alnum:]]+$ ]]; then rm -- "$current"; fi
      rm -f -- "$state/previous"
      if cmp -s -- "$base/loader.zsh" "$HERE/profile-entry.zsh"; then rm -- "$base/loader.zsh"; fi
      return 0 ;;
    prune)
      for dir in "$base"/release.*; do
        [[ -f $dir/.generation && ! -L $dir && ${dir##*/} != "$old" && ${dir##*/} != "$prev" ]] || continue
        rm -rf -- "$dir"
      done
      return 0 ;;
  esac
  [[ ! -e $current || -L $current ]] || die "Занятый путь: $current" "Path already in use: $current"
  stage=$(mktemp -d "$base/release.XXXXXXXX")
  for name in "${plugin_names[@]}"; do
    if [[ $name == fzf-linux-amd64 && $(uname -sm) != "Linux x86_64" ]]; then continue; fi
    check_archive "$plugin_src/$name.tar.gz" "$name" || die "Недопустимый архив $name" "Invalid archive: $name"
    tar -xzf "$plugin_src/$name.tar.gz" --no-same-owner --no-same-permissions -C "$stage"
  done
  # Capture the verified, extracted plugin files before adding the profile.
  (cd "$stage" && find . -type f ! -name .plugins.sha256 -print0 | LC_ALL=C sort -z |
    xargs -0 "${checksum[@]}" > .plugins.sha256)
  cp -R -- "$HERE/pro" "$HERE/zshrc" "$HERE/tmux.conf" "$HERE/starship.toml" "$stage/"
  printf '%s\n' "$preset" > "$stage/.preset"
  (cd "$stage" && "${checksum[@]}" .preset zshrc starship.toml tmux.conf pro/*.zsh pro/helpers/*.zsh > .managed.sha256)
  printf '%s\n' "${stage##*/}" > "$stage/.generation"
  if [[ $old =~ ^release\.[[:alnum:]]+$ && -d $base/$old ]] &&
     diff -qr -x .generation -x .payload.sha256 "$base/$old" "$stage" >/dev/null; then
    rm -rf -- "$stage"; stage="$base/$old"
  fi
  for entry in "$stage"/zshrc "$stage"/pro/*.zsh "$stage"/pro/helpers/*.zsh; do "$ZSH_BIN" -n "$entry" || die "Синтаксис: $entry" "Syntax error: $entry"; done
  smoke=$(mktemp -d "$base/.smoke.XXXXXXXX")
  mkdir -p "$smoke/.zsh"
  ln -s "$stage/pro" "$smoke/.zsh/pro"
  env -i HOME="$smoke" PATH=/usr/bin:/bin TERM=xterm-256color LC_ALL=C ZSH_NO_BRIEF=1 \
    "$ZSH_BIN" -fic 'ZSH_PRO_GENERATION=$1; source "$1/zshrc"; (( $+functions[zdoc] && $+functions[_proj_root] && $+functions[zhelp] && $+functions[guard] && $+functions[_hist_hook] && $+functions[enable-fzf-tab] ))' \
    smoke "$stage" </dev/null >/dev/null || die "Новое поколение не прошло проверку загрузки" "New profile failed the startup check"
  mkdir -p -- "$dot" "$cfg" "$HOME/.zsh/pro"
  begin_switch "${stage##*/}"
  link_entry() {
    local dest=$1 target=$2 backup="" record tracked=""
    for record in "$state"/record.*; do
      [[ -f $record ]] || continue
      IFS= read -r -d '' tracked < "$record" || return 1
      if [[ $tracked == "$dest" ]]; then
        # Keep the original restoration record, including its backup.
        if [[ $dest == "$dot/.zshrc" && ! -e $dest && ! -L $dest ]]; then
          ln -s -- "$target" "$dest"
        else
          detach_edit "$dest" "$target" || :
        fi
        return 0
      fi
    done
    if [[ -L $dest && $(readlink "$dest") == "$target" ]]; then return 0; fi
    [[ ! -e $dest || -f $dest || -L $dest ]] || die "Ожидался файл: $dest" "Expected a file: $dest"
    if [[ -e $dest || -L $dest ]]; then
      backup=$(mktemp "$dest.bak-XXXXXXXX"); rm -- "$backup"; cp -a -- "$dest" "$backup"
    fi
    # Recovery must never see a partially written, NUL-delimited record.
    record=$(mktemp "$state/pending/.record.XXXXXXXX")
    printf '%s\0%s\0%s\0' "$dest" "$target" "$backup" > "$record"
    mv -- "$record" "$state/pending/${record##*/.}"
    pending=$(mktemp "$dest.new.XXXXXXXX"); rm -- "$pending"; ln -s -- "$target" "$pending"
    replace_path "$pending" "$dest"; pending=""
  }
  if command -v apt-get >/dev/null; then
    local pair alias_name binary
    mkdir -p -- "$HOME/.local/bin"
    for pair in bat:batcat fd:fdfind; do
      alias_name=${pair%:*}; binary=${pair#*:}; dest="$HOME/.local/bin/$alias_name"
      if ! command -v "$alias_name" >/dev/null && command -v "$binary" >/dev/null && [[ ! -e $dest && ! -L $dest ]]; then
        link_entry "$dest" "$(command -v "$binary")"
      fi
    done
  fi
  link_entry "$base/active" "$current/.generation"
  link_entry "$cfg/starship.toml" "$current/starship.toml"
  link_entry "$HOME/.tmux.conf" "$current/tmux.conf"
  for entry in "$stage"/pro/*.zsh; do
    name=${entry##*/}; dest="$HOME/.zsh/pro/$name"
    [[ ! -e $dest.off && ! -L $dest.off ]] || continue
    link_entry "$dest" "$current/pro/$name"
  done
  [[ -e $dot/.zshrc.local || -L $dot/.zshrc.local ]] || touch "$dot/.zshrc.local"
  # Editing ~/.zshrc in place also edits the shared loader. Only upgrade a
  # known stock copy. Older installs have no baseline, so keep unknown edits.
  local keep_loader=no
  if loader_edited; then
    backup_loader
    if [[ -L $dot/.zshrc && $(readlink "$dot/.zshrc") == "$loader" ]]; then keep_loader=yes; fi
  fi
  if [[ $keep_loader == no ]]; then
    for dest in "$loader" "$baseline"; do
      cmp -s -- "$HERE/profile-entry.zsh" "$dest" && continue
      pending=$(mktemp "$base/.loader.XXXXXXXX"); install -m 600 "$HERE/profile-entry.zsh" "$pending"
      replace_path "$pending" "$dest"; pending=""
    done
  fi
  link_entry "$dot/.zshrc" "$loader"
  if [[ ! -L $dot/.zshrc || $(readlink "$dot/.zshrc") != "$loader" ]]; then
    message "Сохранён локальный $dot/.zshrc. Автозагрузка профиля не проверена." "Kept local $dot/.zshrc. Profile startup is not verified." >&2
  fi
  if [[ $old != "${stage##*/}" ]]; then
    switch_to "${stage##*/}"
  fi
  recover
  # zupdate compares this copy with the installed package. Write it last, so an
  # interrupted installation still counts as an older profile.
  if [[ -f $HERE/PAYLOAD.sha256 ]]; then cp -- "$HERE/PAYLOAD.sha256" "$stage/.payload.sha256"
  else rm -f -- "$stage/.payload.sha256"; fi
  stage=""
  if [[ -n $requested_lang || -n $setup_preferences ]]; then
    pending=$(mktemp "$base/.language.XXXXXXXX")
    printf '%s\n' "$lang" > "$pending"
    if [[ -n $setup_preferences ]]; then
      local theme welcome suggestions guard history margin
      IFS=, read -r theme welcome suggestions guard history margin <<< "$setup_preferences"
      printf '%s\n' "theme=$theme" "welcome=$welcome" "suggestions=$suggestions" \
        "guard=$guard" "history=$history" "margin=$margin" >> "$pending"
    elif [[ -f $base/language && ! -L $base/language && -O $base/language ]]; then
      tail -n +2 "$base/language" >> "$pending"
    fi
    replace_path "$pending" "$base/language"
    pending=""
  fi
)


# Record intent before the external change. A previous committed value remains
# valid until the replacement is confirmed. All writes must also fail reliably
# from inside callers used as Bash conditions (where errexit is suppressed).
save_setting() (
  set -e
  umask 077
  local kind=$1 domain=$2 key=$3 previous=$4 installed=$5 slot=${6:-value} id dir tmp=""
  id=$(printf '%s\0%s\0%s' "$kind" "$domain" "$key" | "${checksum[@]}" | cut -d' ' -f1) || return 1
  dir="$HOME/.zsh/zsh-pro-vendor/profile-state/settings/$id"
  mkdir -p -- "$dir" || return 1
  trap '[[ -z $tmp ]] || rm -f -- "$tmp"' EXIT
  if [[ ! -f $dir/original ]]; then
    tmp=$(mktemp "$dir/.original.XXXXXXXX") || return 1
    printf '%s\0%s\0%s\0%s\0' "$kind" "$domain" "$key" "$previous" > "$tmp" || return 1
    mv -- "$tmp" "$dir/original" || return 1
  fi
  tmp=$(mktemp "$dir/.value.XXXXXXXX") || return 1
  printf '%s' "$installed" > "$tmp" && mv -- "$tmp" "$dir/$slot" || return 1
  tmp=""
  if [[ $slot == value ]]; then rm -f -- "$dir/pending"; fi
)
managed_asset() {
  local src=$1 dest=$2 old="" tmp hash
  [[ ! -d $dest ]] || return 1
  if [[ ! -L $dest ]] && cmp -s -- "$src" "$dest"; then return 0; fi
  if [[ -e $dest || -L $dest ]]; then
    old=$(mktemp "$dest.bak-XXXXXXXX") || return 1
    rm -- "$old" && cp -a -- "$dest" "$old" || return 1
  fi
  hash=$("${checksum[@]}" < "$src" | cut -d' ' -f1) || return 1
  save_setting file "$dest" content "$old" "$hash" pending || return 1
  tmp=$(mktemp "$dest.new.XXXXXXXX") || return 1
  install -m 644 -- "$src" "$tmp" && replace_path "$tmp" "$dest" || { rm -f -- "$tmp"; return 1; }
  save_setting file "$dest" content "$old" "$hash"
}
setting_owned() {
  local dir=$1 actual=$2 slot planned
  for slot in value pending; do
    [[ -f $dir/$slot ]] || continue
    planned=$(cat "$dir/$slot") || return 1
    [[ $actual != "$planned" ]] || return 0
  done
  return 1
}
restore_settings() {
  local dir kind domain key previous now
  for dir in "$HOME"/.zsh/zsh-pro-vendor/profile-state/settings/*; do
    [[ -f $dir/original && ( -f $dir/value || -f $dir/pending ) ]] || continue
    { IFS= read -r -d '' kind && IFS= read -r -d '' domain && IFS= read -r -d '' key && IFS= read -r -d '' previous; } < "$dir/original" || return 1
    case $kind in
      windows-fonts) windows_fonts Uninstall "$domain" || return 1 ;;
      gsettings)
        now=$(gsettings get "$domain" "$key") || { message "Не удалось прочитать $domain $key" "Could not read $domain $key" >&2; return 1; }
        if setting_owned "$dir" "$now"; then gsettings set "$domain" "$key" "$previous" || return 1; fi ;;
      shell)
        [[ $CHANGE_SHELL == yes ]] || continue
        now=$(account_shell "$domain") || return 1
        if [[ -n $previous ]] && setting_owned "$dir" "$now"; then change_login_shell "$previous" || return 1; fi ;;
      file)
        if [[ -f $domain && ! -L $domain ]]; then
          now=$("${checksum[@]}" < "$domain" | cut -d' ' -f1) || return 1
          if setting_owned "$dir" "$now"; then
          if [[ -n $previous ]]; then replace_path "$previous" "$domain" || return 1
          else rm -- "$domain" || return 1; fi
          fi
        fi ;;
    esac
    rm -f -- "$dir/original" "$dir/value" "$dir/pending"
    rmdir -- "$dir" 2>/dev/null || :
  done
  return 0
}

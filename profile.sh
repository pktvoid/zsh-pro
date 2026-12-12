# Sourced by the installer after validating its distribution.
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
    flock -w 30 9 || die "Профиль занят другим установщиком"
  else
    mkdir "$base/profile.lock.d" || die "Профиль занят: $base/profile.lock.d"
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
    actual=$("${checksum[@]}" < "$dest" | cut -d' ' -f1) || die "Не удалось прочитать $dest"
    [[ $actual != "$expected" ]] || return 1
    tmp=$(mktemp "$dest.edit.XXXXXXXX") || die "Не удалось сохранить $dest"
    cp -pL -- "$dest" "$tmp" && replace_path "$tmp" "$dest" || die "Не удалось сохранить $dest"
    echo "Сохранена пользовательская версия $dest"
  }
  restore_record() {
    local item=$1
    read_record "$item" || die "Повреждена запись профиля: $item"
    detach_edit "$dest" "$target" || :
    if [[ -L $dest && $(readlink "$dest") == "$target" ]]; then
      if [[ -n $backup ]]; then
        [[ -e $backup || -L $backup ]] || die "Отсутствует резервная копия: $backup"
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
    expected=$(cat "$state/pending/generation")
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
  switch_to() {
    pending=$(mktemp "$base/.link.XXXXXXXX"); rm -- "$pending"
    ln -s -- "$1" "$pending"; replace_path "$pending" "$current"; pending=""
  }
  case $ACTION in
    rollback)
      [[ -n $old && -d $current ]] || die "Нет активного профиля"
      for record in "$state"/record.*; do [[ -f $record ]] && { read_record "$record"; detach_edit "$dest" "$target" || :; }; done
      [[ $prev =~ ^release\.[[:alnum:]]+$ && -f $base/$prev/.generation ]] || die "Нет предыдущего поколения"
      switch_to "$prev"; printf '%s\n' "$old" > "$state/previous"; return ;;
    uninstall)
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
  [[ ! -e $current || -L $current ]] || die "Занятый путь: $current"
  stage=$(mktemp -d "$base/release.XXXXXXXX")
  for name in "${plugin_names[@]}"; do
    check_archive "$plugin_src/$name.tar.gz" "$name" || die "Недопустимый архив $name"
    tar -xzf "$plugin_src/$name.tar.gz" --no-same-owner --no-same-permissions -C "$stage"
  done
  cp -R -- "$HERE/pro" "$HERE/zshrc" "$HERE/tmux.conf" "$HERE/starship.toml" "$stage/"
  (cd "$stage" && "${checksum[@]}" zshrc starship.toml tmux.conf pro/*.zsh > .managed.sha256)
  printf '%s\n' "${stage##*/}" > "$stage/.generation"
  if [[ $old =~ ^release\.[[:alnum:]]+$ && -d $base/$old ]] &&
     diff -qr -x .generation "$base/$old" "$stage" >/dev/null; then
    rm -rf -- "$stage"; stage="$base/$old"
  fi
  for entry in "$stage"/zshrc "$stage"/pro/*.zsh; do "$ZSH_BIN" -n "$entry" || die "Синтаксис: $entry"; done
  smoke=$(mktemp -d "$base/.smoke.XXXXXXXX")
  mkdir -p "$smoke/.zsh"
  ln -s "$stage/pro" "$smoke/.zsh/pro"
  env -i HOME="$smoke" PATH=/usr/bin:/bin TERM=xterm-256color LC_ALL=C ZSH_NO_BRIEF=1 \
    "$ZSH_BIN" -fic 'ZSH_PRO_GENERATION=$1; source "$1/zshrc"; (( $+functions[zdoc] && $+functions[_proj_root] && $+functions[zhelp] && $+functions[guard] && $+functions[_hist_hook] && $+functions[enable-fzf-tab] ))' \
    smoke "$stage" </dev/null >/dev/null || die "Новое поколение не прошло проверку загрузки"
  mkdir -p -- "$dot" "$cfg" "$HOME/.zsh/pro"
  mkdir "$state/pending"; printf '%s\n' "${stage##*/}" > "$state/pending/generation"
  trap 'rc=$?; recover; cleanup_profile; exit "$rc"' EXIT
  link_entry() {
    local dest=$1 target=$2 backup="" record tracked=""
    for record in "$state"/record.*; do
      [[ -f $record ]] || continue
      IFS= read -r -d '' tracked < "$record" || return 1
      if [[ $tracked == "$dest" ]]; then detach_edit "$dest" "$target" || :; return 0; fi
    done
    if [[ -L $dest && $(readlink "$dest") == "$target" ]]; then return 0; fi
    [[ ! -e $dest || -f $dest || -L $dest ]] || die "Ожидался файл: $dest"
    if [[ -e $dest || -L $dest ]]; then
      backup=$(mktemp "$dest.bak-XXXXXXXX"); rm -- "$backup"; cp -a -- "$dest" "$backup"
    fi
    record=$(mktemp "$state/pending/record.XXXXXXXX")
    printf '%s\0%s\0%s\0' "$dest" "$target" "$backup" > "$record"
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
  if ! cmp -s -- "$HERE/profile-entry.zsh" "$base/loader.zsh"; then
    pending=$(mktemp "$base/.loader.XXXXXXXX"); install -m 600 "$HERE/profile-entry.zsh" "$pending"
    replace_path "$pending" "$base/loader.zsh"; pending=""
  fi
  link_entry "$dot/.zshrc" "$base/loader.zsh"
  if [[ $old != "${stage##*/}" ]]; then
    if [[ -n $old ]]; then printf '%s\n' "$old" > "$state/previous.new"; mv "$state/previous.new" "$state/previous"; fi
    switch_to "${stage##*/}"
  fi
  recover
  stage=""
)


# Prior values are recorded only once. Update the owned value independently
# so removal can preserve subsequent changes made by the account owner.
save_setting() (
  set -e
  umask 077
  local kind=$1 domain=$2 key=$3 previous=$4 installed=$5 id dir tmp
  id=$(printf '%s\0%s\0%s' "$kind" "$domain" "$key" | "${checksum[@]}" | cut -d' ' -f1)
  dir="$HOME/.zsh/zsh-pro-vendor/profile-state/settings/$id"
  mkdir -p -- "$dir"
  if [[ ! -f $dir/original ]]; then
    tmp=$(mktemp "$dir/.original.XXXXXXXX")
    printf '%s\0%s\0%s\0%s\0' "$kind" "$domain" "$key" "$previous" > "$tmp"
    mv -- "$tmp" "$dir/original"
  fi
  tmp=$(mktemp "$dir/.value.XXXXXXXX"); printf '%s' "$installed" > "$tmp"; mv -- "$tmp" "$dir/value"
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
  tmp=$(mktemp "$dest.new.XXXXXXXX") || return 1
  install -m 644 -- "$src" "$tmp" && replace_path "$tmp" "$dest" || { rm -f -- "$tmp"; return 1; }
  save_setting file "$dest" content "$old" "$hash"
}
restore_settings() {
  local dir kind domain key previous installed now
  for dir in "$HOME"/.zsh/zsh-pro-vendor/profile-state/settings/*; do
    [[ -f $dir/original && -f $dir/value ]] || continue
    { IFS= read -r -d '' kind && IFS= read -r -d '' domain && IFS= read -r -d '' key && IFS= read -r -d '' previous; } < "$dir/original" || return 1
    installed=$(cat "$dir/value")
    case $kind in
      gsettings)
        now=$(gsettings get "$domain" "$key") || { echo "Не удалось прочитать $domain $key" >&2; return 1; }
        if [[ $now == "$installed" ]]; then gsettings set "$domain" "$key" "$previous" || return 1; fi ;;
      shell)
        [[ $CHANGE_SHELL == yes ]] || continue
        now=$(getent passwd "$domain" | cut -d: -f7) || return 1
        if [[ $now == "$installed" && -n $previous ]]; then change_login_shell "$previous" || return 1; fi ;;
      file)
        if [[ -f $domain && ! -L $domain && $("${checksum[@]}" < "$domain" | cut -d' ' -f1) == "$installed" ]]; then
          if [[ -n $previous ]]; then replace_path "$previous" "$domain" || return 1
          else rm -- "$domain" || return 1; fi
        fi ;;
    esac
    rm -- "$dir/original" "$dir/value"; rmdir -- "$dir"
  done
  return 0
}

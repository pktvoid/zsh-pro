# Shared by the local installer and the standalone release script.
select_preset() {
  local arg file="$HOME/.zsh/zsh-pro-vendor/current/.preset" requested=''
  preset=full
  for arg in "$@"; do
    case $arg in
      --preset=*)
        [[ -z $requested && -n ${arg#*=} ]] || return 2
        requested=${arg#*=} ;;
      --no-appearance|--system-only) APPEARANCE=no ;;
    esac
  done
  if [[ -n $requested ]]; then
    preset=$requested
  elif [[ -e $file || -L $file ]]; then
    [[ -f $file && -O $file && ! -L $file ]] && IFS= read -r -n 16 preset < "$file" || return 2
  fi
  packages=(zsh curl jq)
  local git_tools=(git perl libexpat1) search=(fd-find ripgrep zoxide)
  case $preset in
    minimal) APPEARANCE=no ;;
    developer) packages+=("${git_tools[@]}" "${search[@]}" python3 python3.14 bat unzip eza starship) ;;
    devops) packages+=("${git_tools[@]}" "${search[@]}" python3.14 grc tmux starship) ;;
    server) packages+=(tmux ripgrep); APPEARANCE=no ;;
    full) packages+=("${git_tools[@]}" "${search[@]}" python3.14 bat unzip grc tmux eza starship) ;;
    *) return 2 ;;
  esac
}
show_preset() {
  printf 'zsh-pro [%s] · Ubuntu 26.04 amd64: %s\n' "$preset" "${packages[*]}"
  printf '%s\n' 'fzf + fzf-tab, autopair, autosuggestions, completions, history-substring-search, syntax-highlighting'
  if [[ $APPEARANCE == yes ]]; then printf '%s\n' 'JetBrainsMono Nerd Font Mono + Ptyxis'; fi
  return 0
}

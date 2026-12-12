  # This binary is built against the Ubuntu Zsh headers recorded in abi.txt.
  local native="$FZF_TAB_HOME/native"
  if [[ ${ZSH_PRO_FZF_TAB_NATIVE:-1} == 1 && -r "$native/abi.txt" &&
        -r "$native/aloxaf/fzftab.so" &&
        "$MACHTYPE/$OSTYPE/$ZSH_VERSION/$ZSH_PATCHLEVEL" == "$(<"$native/abi.txt")" ]]; then
    () {
      local -a module_path=("$native")
      zmodload aloxaf/fzftab 2>/dev/null
    } || :
  fi

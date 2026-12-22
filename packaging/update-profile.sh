    # Inlined into zupdate by render-installer.sh. The package may already be
    # current while this account runs an older profile: after an interrupted
    # update, or when another user of this machine upgraded the package.
    profile="$HOME/.zsh/zsh-pro-vendor/current"
    if [[ -d $profile ]] && ! cmp -s /usr/share/zsh-pro/PAYLOAD.sha256 "$profile/.payload.sha256"; then
      if [[ ${1:-} == --check ]]; then
        msg 'Ваш профиль собран не из этого пакета. Чтобы обновить его, выполните zupdate.' \
            'Your profile was not built from this package. Run zupdate to refresh it.'
        exit 0
      fi
      msg 'Обновляю ваш профиль из установленного пакета.' 'Refreshing your profile from the installed package.'
      unset ZSH_PRO_LANG
      profile_args=(--no-root --no-chsh --no-appearance)
      # An account without sudo can still refresh its own profile.
      (( EUID == 0 )) || [[ " $(id -nG) " == *' sudo '* ]] || profile_args+=(--profile-only)
      zsh-pro-install "${profile_args[@]}"
    fi

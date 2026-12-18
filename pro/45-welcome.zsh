zwelcome() { _zpro_lazy zwelcome "$@"; }
_zpro_first_welcome() {
  emulate -L zsh
  [[ -o interactive && -t 0 && -t 1 && $TERM != dumb && -z $ZSH_NO_WELCOME ]] || return 0
  if [[ $_zpro_prefs[welcome] == always ]]; then zwelcome; return; fi
  local state="${XDG_STATE_HOME:-$HOME/.local/state}/zsh-pro"
  [[ -e "$state/welcome-shown" ]] && return 0
  # Атомарный mkdir: из двух одновременно открытых вкладок рисует только одна.
  command \mkdir -p "$state" && command \mkdir "$state/welcome-shown" 2>/dev/null || return 0
  zwelcome
}
ZPRO_ON_START+=(_zpro_first_welcome)
zdoc zwelcome "заставка с енотом и сведения о системе" "raccoon welcome screen and system information"

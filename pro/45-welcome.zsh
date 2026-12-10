# Первый экран терминала. Команда zwelcome повторяет его в любой момент.
zwelcome() {
  emulate -L zsh
  local -a logo rows
  # Два размера знака учитывают прямоугольную ячейку терминального шрифта.
  if (( ${COLUMNS:-80} >= 92 )); then
    logo=(
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⡀⠀⢠⠀⠀⢰⠀⠀⣶⠀⠀⡆⠀⠀⡄⠀⠀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⠀⠀⢢⠀⠀⢣⠀⠀⡇⠀⢸⡀⠀⣿⠀⠀⡇⠀⢸⠁⠀⡼⠁⠀⡴⠀⠀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢄⠀⠈⢣⡀⠀⢧⡀⠸⣦⠀⢻⡄⢸⣇⠀⣿⠀⢰⡇⠀⡎⠀⢰⠃⠀⡼⠁⠀⡴⠁⠀⡠⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢦⡀⠀⠳⣄⠈⠻⣆⠈⢿⡄⢹⣆⠘⣧⠀⣿⠀⣿⠀⣾⠃⣼⠇⢠⡇⢀⡼⠁⢠⠞⠀⣠⠞⠁⢀⡴⠂⠀⠀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠈⠲⣄⡀⠙⢷⣄⠈⢳⣄⠙⣧⡈⢿⡄⢻⡄⢻⡆⣿⡄⣿⠀⣿⢠⡿⢠⡿⢀⡾⢁⣴⠇⢀⠔⠁⢀⡔⠋⠀⣠⠔⠁⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠑⢦⣄⠀⠙⢦⣄⠙⠳⣄⠙⢦⡈⢷⣌⢿⡌⢷⡘⣷⢸⡇⣿⢸⡟⣼⢇⣾⢡⡾⣡⡾⢃⣾⠟⣠⡔⠁⢀⠴⠊⠀⣀⠤⠚⠁⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠘⠲⢦⣄⠈⠙⠶⣄⡈⠳⢦⡈⠳⣄⠹⣦⠻⣮⠻⠘⠃⠉⠈⠁⠉⠈⠁⠉⠘⠃⠿⣵⣟⣵⢟⣥⡾⣋⣴⠞⠁⣠⠔⠊⠁⣀⡤⠖⠋⠀⠀⠀⠀'
      '⠀⠀⠀⠒⠶⢤⣀⡈⠙⠳⢦⣄⡙⠳⣤⣙⠳⣌⡳⠌⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠻⢿⣫⡾⣋⣵⡾⢋⣀⡤⠖⠋⠁⣀⡠⠴⠒⠀⠀⠀'
      '⠀⠀⠲⠦⣤⣄⣈⠉⠛⠲⢦⣌⣙⠓⠦⣍⡓⠎⠁⠀⠀⠀⣠⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣤⠀⠀⠀⠀⠙⢿⣯⣷⠾⣛⣥⡤⠖⠚⠉⢀⣀⡠⠤⠖⠀⠀'
      '⠀⠤⢤⣤⣀⣀⣉⠉⠛⠲⠦⢤⣍⣙⡳⠦⠁⠀⠀⠀⠀⣾⣿⣿⣦⣤⣤⣤⣤⣤⣤⣤⣴⣿⣿⣷⡀⠀⠀⠀⠈⠿⣾⣛⣯⣥⡦⠒⠚⠉⠁⣀⣀⣀⠤⠤⠀'
      '⢀⣄⣀⣀⣀⣈⣉⠉⠛⠓⠲⠶⠦⢬⣭⠁⠀⠀⠀⠀⣸⣿⣿⣿⠿⠟⠻⣿⣿⣿⡟⠻⠿⣿⣿⣿⣇⠀⠀⠀⠀⠈⣯⣭⡷⠶⠶⠒⠋⠉⠉⢀⣀⣀⣀⣀⡀'
      '⢀⣀⣀⣀⣉⣉⣉⣉⣉⣙⣛⣛⣓⣒⡒⠀⠀⠀⢠⣾⣿⡿⠋⠀⣶⡆⠀⣿⣿⣿⠁⢰⣶⠀⠙⢿⣿⣷⡆⠀⠀⠀⢰⣟⣛⣛⣛⣋⣉⣉⣉⣉⣀⣀⣀⣀⡀'
      '⠈⠉⠉⠉⠉⠉⣉⣉⣉⣉⣭⣭⣭⣭⡥⠀⠀⠀⠘⣿⠏⠀⠀⢀⣠⣶⣿⣿⣿⣿⣿⣶⣤⡀⠀⠀⠹⣿⠃⠀⠀⠀⠨⠭⣭⣭⣭⣉⣉⣉⣉⣉⡉⠉⠉⠉⠁'
      '⠀⠉⠉⠉⠉⠉⢁⣀⣀⡤⢴⠶⠶⣟⣻⡀⠀⠀⠀⠈⠀⠀⢀⣾⣿⣿⣿⣧⣀⣴⣿⣿⣿⣿⡄⠀⠀⠁⠀⠀⠀⢀⣛⡒⠲⠶⠤⣤⣤⣉⣉⡉⠉⠉⠙⠛⠃'
      '⠀⠒⠒⠊⠉⠉⢁⣀⡠⠤⠴⠟⣛⣯⣽⢷⡀⠀⠀⠀⠀⠀⠸⢿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠇⠀⠀⠀⠀⠀⢀⠲⢬⣍⣙⠓⠶⠦⣤⣀⣉⠉⠙⠛⠓⠒⠀'
      '⠀⠀⠤⠖⠒⠉⠉⢀⣠⠤⠒⢛⣫⣵⠾⣻⣵⢄⠀⠀⠀⠀⠀⠀⠈⠉⠛⠛⠛⠛⠛⠉⠁⠀⠀⠀⠀⠀⠀⡠⢬⣙⠲⢤⣍⡙⠳⠦⣤⣈⠉⠙⠓⠲⠦⠀⠀'
      '⠀⠀⠀⡠⠴⠒⠉⠁⣀⠤⠒⠉⣩⣶⠟⣫⡿⢟⣵⢆⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⡀⢦⡙⢦⣍⠛⢦⣌⠙⠳⢦⣄⡈⠙⠓⠶⢤⠀⠀⠀'
      '⠀⠀⠀⠀⢀⠤⠒⠉⠀⣠⠴⠊⢁⡰⠿⣫⣶⢟⣵⠟⣵⠟⣴⢠⡄⣀⢀⡀⣀⢀⡀⣀⢠⡄⣦⡸⣦⠻⣦⠙⢦⡈⠳⢦⡈⠙⠶⣄⡈⠙⠳⠦⣄⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⡠⠔⠋⠀⣠⠔⠉⢀⡴⠛⣡⡾⢋⣾⢋⣾⢃⣾⢡⡿⢸⡇⣿⢸⣧⢻⡎⢿⡘⣷⡘⢷⡈⠳⣄⠙⢦⣄⠙⠳⣄⠀⠙⠳⢄⡀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⢀⡴⠊⠁⢀⠔⠁⢀⡴⠉⢀⠿⢁⣼⠃⣼⠇⣼⠇⣿⠃⣿⠀⣿⠘⣷⠘⣷⠈⢷⡈⢻⣄⠙⢧⡀⠉⢷⣄⠈⠙⠦⡀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠔⠁⠀⡠⠋⠀⡠⠋⠀⡼⠁⢸⠏⢠⡟⠀⣿⠀⣿⠀⣿⡄⢻⡆⠹⣧⠈⢷⡄⠹⣧⡀⠙⢦⠀⠈⠳⠄⠀⠀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠚⠀⢀⡴⠁⠀⡜⠁⢀⠏⠀⢸⠁⠈⡏⠀⣿⠀⢸⡇⠈⣷⠀⠻⡆⠈⢿⡀⠈⢣⡀⠀⠑⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠀⠀⠜⠀⠀⡜⠀⠀⡇⠀⢸⠃⠀⣿⠀⠀⡇⠀⢸⡀⠀⢳⠀⠀⠳⠀⠀⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠁⠀⠘⠁⠀⠸⠀⠀⠿⠀⠀⠇⠀⠀⠃⠀⠀⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀'
    )
  else
    logo=(
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⠠⡀⢢⠀⡄⠀⢀⠂⡐⢀⠄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⢀⠐⣄⠣⡈⣆⢳⡸⡆⡇⣶⢸⢠⡇⡌⡠⢁⠜⢠⠆⡀⠀⠀⠀⠀⠀'
      '⠀⠀⠀⢀⠐⢄⡓⢌⠣⡙⣌⢧⢧⢷⣿⣿⣾⣼⡼⣱⣣⢎⠔⡡⠊⡠⠒⣀⠀⠀⠀'
      '⠀⢀⠐⠤⣙⡲⢍⡢⣕⢜⣮⠯⠟⠛⠘⠉⠋⠓⠳⢿⣷⣿⣾⢔⡩⠔⣈⠤⠂⡀⠀'
      '⠀⠤⢍⣑⡲⠭⣓⡯⣖⠕⠁⢀⣀⠀⠀⠀⠀⠀⣀⡀⠈⠻⣿⣿⣒⠭⠐⣊⡩⠤⠀'
      '⢈⣑⣒⣒⠮⠭⠷⣚⠁⠀⠀⣾⣿⡷⢿⣿⡿⠾⣿⣷⡀⠀⠘⣿⣿⠭⠅⢒⣒⣂⡁'
      '⠰⠶⠶⠾⠿⣿⣿⣯⠀⠀⢾⠟⠁⣛⣼⣿⣧⣛⠈⠻⣿⠀⠀⣿⣿⣿⣿⠶⠶⠶⠆'
      '⠈⡉⠭⠭⠐⣒⣾⣿⡆⠀⠀⠀⣼⣿⣿⣤⣿⣿⣧⠀⠀⠀⢀⡽⢖⣒⡺⠭⠭⣍⡁'
      '⠀⠒⢂⡩⠥⢒⠯⣿⣿⣦⡀⠀⠀⠉⠙⠛⠋⠉⠀⠀⢀⢔⠽⣺⢭⣒⠮⢍⣓⠒⠀'
      '⠀⠀⠠⠐⣈⠄⢊⠵⣫⣿⢿⣷⣤⣤⢀⣀⡀⡤⣴⡲⡻⡕⢝⠪⣑⠮⣝⠲⠌⠁⠀'
      '⠀⠀⠀⠈⠠⠊⡠⢊⠔⢩⢏⡞⡞⡾⣾⣿⢿⢳⢳⡳⡝⣎⢢⡑⢮⠑⠄⠁⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠈⠠⠊⡐⢁⠎⡸⢡⠃⡇⠿⢸⠘⡎⢧⠹⡌⢣⠙⠄⠁⠀⠀⠀⠀⠀'
      '⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠀⠁⠜⠀⠃⠀⠈⠄⠡⠈⠂⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀'
    )
  fi
  local os= model=$HOST cpu= memory= up= packages= gpu= resolution= theme= icons=
  local terminal=${TERM_PROGRAM:-${TERM:-tty}}
  if [[ -r /etc/os-release ]]; then
    os=$(source /etc/os-release && print -r -- "$PRETTY_NAME")
  elif (( $+commands[sw_vers] )); then
    os="macOS $(sw_vers -productVersion)"
  fi
  [[ -s /sys/class/dmi/id/product_name ]] && model=$(</sys/class/dmi/id/product_name)
  if [[ -r /proc/uptime ]]; then
    local seconds other
    read -r seconds other < /proc/uptime
    local -i minutes=$(( ${seconds%.*} / 60 ))
    up="$(( minutes / 60 ))h $(( minutes % 60 ))m"
  else
    up=$(LC_ALL=C uptime | sed -nE 's/^.* up +(.+), +[0-9]+ users?,.*$/\1/p')
  fi
  if [[ -r /proc/cpuinfo ]]; then
    cpu=$(awk -F ': *' '/^(model name|Hardware)[[:space:]]*:/ {print $2; exit}' /proc/cpuinfo)
  elif [[ $OSTYPE == darwin* ]]; then
    cpu=$(sysctl -n machdep.cpu.brand_string 2>/dev/null)
    model=$(sysctl -n hw.model 2>/dev/null)
  fi
  if [[ -r /proc/meminfo ]]; then
    memory=$(LC_ALL=C awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2}
      END {if (t && a) printf "%.2f GiB / %.2f GiB", (t-a)/1048576, t/1048576}' /proc/meminfo)
  elif [[ $OSTYPE == darwin* ]]; then
    memory=$(sysctl -n hw.memsize | awk '{printf "%.1f GiB", $1/1073741824}')
  fi
  if [[ -r /var/lib/dpkg/status ]]; then
    packages=$(awk '/^Status: .* ok installed$/ {n++} END {print n+0, "(dpkg)"}' /var/lib/dpkg/status)
  fi
  [[ -n $PTYXIS_VERSION || -n $PTYXIS_PROFILE ]] && terminal=Ptyxis
  [[ -n $WT_SESSION ]] && terminal='Windows Terminal'
  if (( $+commands[lspci] )); then
    gpu=$(LC_ALL=C lspci 2>/dev/null | sed -nE 's/^.*(VGA compatible controller|3D controller|Display controller): //p' | head -n 1)
  fi
  if [[ -n $DISPLAY && -z $SSH_CONNECTION ]] && (( $+commands[xrandr] )); then
    resolution=$(xrandr --current 2>/dev/null | awk '/\*/ {print $1; exit}')
  fi
  if [[ $XDG_CURRENT_DESKTOP == *GNOME* ]] && (( $+commands[gsettings] )); then
    theme=$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)
    icons=$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null)
  fi
  rows=("OS: ${os:-$(uname -s)} $(uname -m)" "Host: ${model:-$HOST}" "Kernel: $(uname -r)")
  [[ -n $up ]] && rows+=("Uptime: $up")
  [[ -n $packages ]] && rows+=("Packages: $packages")
  rows+=("Shell: zsh $ZSH_VERSION")
  [[ -n $resolution ]] && rows+=("Resolution: $resolution")
  [[ -n $XDG_CURRENT_DESKTOP ]] && rows+=("DE: $XDG_CURRENT_DESKTOP")
  [[ -n $theme ]] && rows+=("Theme: ${theme//\'/}")
  [[ -n $icons ]] && rows+=("Icons: ${icons//\'/}")
  rows+=("Terminal: $terminal")
  [[ -n $cpu ]] && rows+=("CPU: $cpu")
  [[ -n $gpu ]] && rows+=("GPU: $gpu")
  [[ -n $memory ]] && rows+=("Memory: $memory")

  local -i width=${COLUMNS:-80} pad=4 gap=6
  (( width < 24 )) && pad=$(( width / 8 ))
  local -i art_width=${#logo[1]} available=$(( width-pad-1 ))
  local -i side_by_side=$(( available >= art_width+gap+24 ))
  local -i info_width=$available
  (( side_by_side )) && info_width=$(( available-art_width-gap ))
  (( info_width < 1 )) && info_width=1

  local -a ink=(81 80 79 78 114 149 185 221 215 209 211 212 213 177)
  local -a info
  local reset='' silver='' bars='' label value hue row
  local -i i j color
  if [[ -t 1 && $TERM != dumb && -z $NO_COLOR ]]; then
    reset=$'\e[0m'
    silver=$'\e[38;2;204;202;209m'
    for color in {0..7}; do bars+=$'\e['"$((40+color))m   "; done
    bars+=$reset
  fi
  for ((i=1; i<=$#rows; i++)); do
    row=${rows[i][1,info_width]}
    label=${row%%:*}
    value=${row#"$label"}
    hue=''
    [[ -n $reset ]] && hue=$'\e[1;38;5;'"${ink[i]}m"
    if [[ $value == :* ]]; then label+=:; value=${value#:}; fi
    info+=("$hue$label$reset$value")
  done
  [[ -n $bars && info_width -ge 24 ]] && info+=('' "$bars")

  print
  print
  if (( side_by_side )); then
    # Центрируем по высоте обе колонки, даже если на машине доступно меньше полей.
    local -i height=$(( $#logo > $#info ? $#logo : $#info ))
    local -i logo_top=$(( (height-$#logo)/2 )) info_top=$(( (height-$#info)/2 ))
    for ((i=1; i<=height; i++)); do
      printf '%*s' $pad ''
      j=$((i-logo_top))
      if (( j>=1 && j<=$#logo )); then
        printf '%s%s%s' "$silver" "${logo[j]}" "$reset"
      else
        printf '%*s' $art_width ''
      fi
      j=$((i-info_top))
      if (( j>=1 && j<=$#info )); then printf '%*s%s' $gap '' "${info[j]}"; fi
      print
    done
  else
    if (( art_width <= available )); then
      for row in "${logo[@]}"; do printf '%*s%s%s%s\n' $pad '' "$silver" "$row" "$reset"; done
      print
    fi
    for row in "${info[@]}"; do printf '%*s%s\n' $pad '' "$row"; done
  fi
  print
}

_zpro_first_welcome() {
  emulate -L zsh
  [[ -o interactive && -t 0 && -t 1 && $TERM != dumb && -z $ZSH_NO_WELCOME ]] || return 0
  local state="${XDG_STATE_HOME:-$HOME/.local/state}/zsh-pro"
  [[ -e "$state/welcome-shown" ]] && return 0
  # Атомарный mkdir: из двух одновременно открытых вкладок рисует только одна.
  command \mkdir -p "$state" && command \mkdir "$state/welcome-shown" 2>/dev/null || return 0
  zwelcome
}
ZPRO_ON_START+=(_zpro_first_welcome)
zdoc zwelcome "заставка с енотом и сведения о системе"

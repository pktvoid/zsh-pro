#!/usr/bin/env bash
# Build with gcc, libc6-dev, libcap-dev, libncurses-dev and matching zsh-dev.
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
out=${1:?pass an output directory}
. /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 26.04 && $(dpkg --print-architecture) == amd64 ]]
[[ $(dpkg-query -W -f='${Version}' zsh-dev) == "$(dpkg-query -W -f='${Version}' zsh)" ]]
mkdir -p "$out/aloxaf"
gcc -std=gnu11 -O2 -Wall -Wextra -Werror=implicit-function-declaration \
  -fPIC -shared -fstack-protector-strong -D_FORTIFY_SOURCE=3 \
  -Wl,-z,relro,-z,now -s "$src/fzftab.c" -o "$out/aloxaf/fzftab.so"
zsh -fc 'module_path=("$1"); zmodload aloxaf/fzftab || exit 1
  print -r -- "$MACHTYPE/$OSTYPE/$ZSH_VERSION/$ZSH_PATCHLEVEL"' zsh "$out" > "$out/abi.txt"

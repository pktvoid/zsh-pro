#!/usr/bin/env bash
# Run only in the same disposable Ubuntu environment as the Valgrind check.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/aloxaf"
gcc -std=gnu11 -O1 -g -Wall -Wextra -Werror=implicit-function-declaration \
  -fPIC -shared -fno-omit-frame-pointer -fsanitize=address,undefined \
  -fno-sanitize-recover=all packaging/fzf-tab/fzftab.c -o "$tmp/aloxaf/fzftab.so"
# The host Zsh executable is uninstrumented. Load ASan before the module,
# without injecting it into external commands. Valgrind checks leaks separately.
LD_PRELOAD="$(gcc -print-file-name=libasan.so)" ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 \
  UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 \
  zsh -fc 'unset LD_PRELOAD; source tests/fzf-tab-native.zsh "$1"' zsh "$tmp"

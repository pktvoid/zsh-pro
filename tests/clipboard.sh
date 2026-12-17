#!/usr/bin/env bash
# Inspect terminal bytes without changing the host clipboard.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
export TERM=xterm-256color ZSH_NO_BRIEF=1 ZSH_NO_WELCOME=1
export CLIP_FIXTURE="$tmp/input" CLIP_TMP="$tmp"
printf 'Привет\0\n' > input
cat > inner <<'SH'
#!/bin/sh
sleep 0.3
SSH_CONNECTION=fixture zsh -ic 'clip "$CLIP_FIXTURE"' || exit 1
sleep 0.3
touch "$CLIP_TMP/finished"
SH
cat > outer <<'SH'
#!/bin/sh
unset TMUX
exec tmux -L "clip-inner-$$" -f /src/tmux.conf new-session "$CLIP_TMP/inner"
SH
chmod +x inner outer
# Keep stdin open while the pseudo-terminal is attached.
wait_for_clip() {
  for ((i=0; i<550; i++)); do
    [[ ! -f $tmp/finished ]] || return 0
    sleep .1
  done
  return 1
}
wait_for_clip | timeout 60 script -qec "tmux -L clip-outer-$$ -f /src/tmux.conf new-session '$tmp/outer'" /dev/null > wire
encoded=$(base64 -w0 input)
grep -aFq -- "$encoded" wire
head -c 65537 /dev/zero > input
if SSH_CONNECTION=fixture script -qec 'zsh -ic '\''clip "$CLIP_FIXTURE"'\''' /dev/null > oversize; then exit 1; fi
if grep -aFq $'\033]52;' oversize; then exit 1; fi

# Exercise the Windows text encoding without writing to a host clipboard.
cat > clip.exe <<'SH'
#!/bin/sh
cat > "$CLIP_TMP/utf16"
SH
chmod +x clip.exe
printf 'Привет 😀\n' > input
env -u SSH_CONNECTION -u SSH_TTY -u DISPLAY -u WAYLAND_DISPLAY \
  zsh -ic 'path=("$CLIP_TMP" "$path[@]"); clip "$CLIP_FIXTURE"'
iconv -f UTF-8 -t UTF-16LE input | cmp - utf16

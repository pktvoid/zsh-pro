# Run with zsh -f against the installed Linux amd64 bundle.
emulate -L zsh
setopt errexit pipefail
module_path=("$1/fzf-tab/native" $module_path)
zmodload aloxaf/fzftab
zmodload zsh/datetime
[[ $FZF_TAB_MODULE_VERSION == 0.2.4-zsh-pro ]] || exit 1
typeset -a words descs group_colors tcandidates _ftb_compcap empty
words=(item-{000001..100000})
descs=() group_colors=() empty=()
prefix='' default_color='' opts=$'<\0>'
start=$EPOCHREALTIME
fzf-tab-compcap-generate -i
fzf-tab-compcap-generate words descs opts
fzf-tab-compcap-generate -o
fzf-tab-candidates-generate -i empty
fzf-tab-candidates-generate
elapsed=$(( (EPOCHREALTIME - start) * 1000 ))
(( $#tcandidates == 100000 && $#_ftb_compcap == 100000 && !same_word )) || exit 1
[[ $tcandidates[1] == *item-000001* && $tcandidates[-1] == *item-100000* ]] || exit 1
# Read the generating process's high-water mark before spawning the selector.
while read -r label value unit; do
  if [[ $label == VmHWM: ]]; then rss=$value; break; fi
done < /proc/self/status
(( rss > 0 )) || exit 1
unset FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE
picked=$(print -rl -- "${tcandidates[@]}" | tr -d '\000' |
  "$1/fzf-linux-amd64/bin/fzf" --filter='^item-097531$')
[[ $picked == item-097531 && $_ftb_compcap[97531] == *$'\0word\0'$picked ]] || exit 1
printf 'NATIVE candidates=100000 generate_ms=%.2f zsh_peak_KiB=%d selected=%s\n' "$elapsed" "$rss" "$picked"

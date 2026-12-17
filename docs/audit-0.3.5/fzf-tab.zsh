# Run with zsh -f from the checkout. The only argument is the extracted fzf-tab directory.
emulate -L zsh
setopt extended_glob list_types
export LC_ALL=C.UTF-8
plugin=${1:A}
[[ -f $plugin/lib/-ftb-generate-complist && -f $plugin/native/abi.txt ]] || exit 2
[[ "$MACHTYPE/$OSTYPE/$ZSH_VERSION/$ZSH_PATCHLEVEL" == "$(<$plugin/native/abi.txt)" ]] || exit 2
module_path=("$plugin/native" $module_path)
zmodload -F zsh/stat b:zstat || exit 2
source "$plugin/lib/zsh-ls-colors/ls-colors.zsh" fzf-tab-lscolors || exit 2
fpath=("$plugin/lib" $fpath)
autoload -Uz -- -ftb-colorize -ftb-generate-complist
function -ftb-zstyle() { return 1 }
tmp=$(mktemp -d) || exit 2
trap 'cd /; command rm -rf -- "$tmp"' EXIT
cd "$tmp" || exit 2
touch hello x.txt 'ёж.txt' || exit 2
ln -s $'abc\nother' multilink || exit 2
typeset -a _ftb_groups _ftb_group_colors words descs _ftb_compcap
_ftb_groups=(first second)
_ftb_group_colors=(one two)
_ftb_curcontext=audit
integer failures=0
probe() {
  local label=$1 expected=$2 opts=$'<\0>\0realdir\0./\0group\0'2
  local -a _ftb_complist
  local i dscr word
  _ftb_compcap=()
  if [[ $backend == native ]]; then
    fzf-tab-compcap-generate -i || exit 2
    fzf-tab-compcap-generate words descs opts || exit 2
    fzf-tab-compcap-generate -o || exit 2
  else
    # Keep the insertion word intact and encode control characters for display.
    for ((i=1; i <= $#words; ++i)); do
      word=$words[i] dscr=$descs[i]
      [[ -n $dscr ]] || dscr=$word
      dscr=${(V)dscr}
      _ftb_compcap+=$dscr$'\2'$opts$'\0word\0'$word
    done
  fi
  -ftb-generate-complist
  local rc=$? result=OK
  if (( rc || $#_ftb_complist != expected )) ||
      [[ $label == colors-* && "${(j::)_ftb_complist}" != *$'\e[32m'* ]]; then
    result=FAIL
    (( ++failures ))
  fi
  print -r -- "$result $backend $label captures=$#_ftb_compcap menu=$#_ftb_complist expected=$expected rc=$rc"
  [[ $result == OK ]] || print -rl -- "${(@qqqq)_ftb_complist}"
  return 0
}
for backend in shell native; do
  if [[ $backend == native ]]; then zmodload aloxaf/fzftab || exit 2; fi
  zstyle ':completion:*' list-colors 'fi=35' '*.txt=32' 'ln=36' 'or=31'
  words=(hello x.txt 'ёж.txt'); descs=(); probe colors-array 3
  words=(hello multilink x.txt); probe link-newline 3
  words=(hello x.txt); descs=(same same); probe duplicate 2
  descs=(same $'sa\nme'); probe newline-collision 2
  descs=(normal $'bad\2key'); probe separator 2
  descs=(normal good); probe recovery 2
  zstyle ':completion:*' list-colors 'fi=35:*.txt=32'
  descs=(); probe colors-string 2
done
print -r -- "failed=$failures"
(( failures == 0 ))

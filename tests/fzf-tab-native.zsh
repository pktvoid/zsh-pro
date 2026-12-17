# Run with zsh -f, passing the directory that contains aloxaf/fzftab.so.
emulate -L zsh
setopt err_exit pipe_fail list_types
module_path=("${1:A}" $module_path)
dir=$(mktemp -d)
trap 'command rm -rf -- "$dir"' EXIT
cd "$dir"
mkdir folder
touch 'report 1.txt'
ln -s 'report 1.txt' report-link
ln -s missing dangling
typeset -a list_colors words descs group_colors tcandidates _ftb_compcap
list_colors=('di=34' '*.txt=32' 'ln=36' 'or=31')
group_colors=(one two)
prefix=':' default_color=''
words=('report\ 1.txt' folder report-link dangling)
descs=('file' 'directory' 'link' 'broken link')
opts=$'<\0>\0realdir\0./\0group\0'2
for pass in 1 2 3; do
  zmodload aloxaf/fzftab
  [[ $FZF_TAB_MODULE_VERSION == 0.2.4-zsh-pro ]] || exit 1
  fzf-tab-compcap-generate -i
  fzf-tab-compcap-generate words descs opts
  fzf-tab-compcap-generate -o
  fzf-tab-candidates-generate -i list_colors
  fzf-tab-candidates-generate
  (( $#tcandidates == 4 && !same_word )) || exit 1
  [[ $tcandidates[1] == *two:*$'\e[32m'*file* ]] || exit 1
  [[ $tcandidates[2] == *$'\e[34m'*directory*/ ]] || exit 1
  [[ $tcandidates[3] == *' -> '*'report 1.txt'* ]] || exit 1
  [[ $tcandidates[4] == *$'\e[31m'*'broken link'*missing* ]] || exit 1
  empty=()
  fzf-tab-candidates-generate -i empty
  fzf-tab-candidates-generate
  [[ $tcandidates[1] != *$'\e['* ]] || exit 1
  zmodload -u aloxaf/fzftab
done
zmodload aloxaf/fzftab
words=(item-{1..2048})
descs=()
opts=$'<\0>'
fzf-tab-compcap-generate -i
fzf-tab-compcap-generate words descs opts
fzf-tab-compcap-generate -o
fzf-tab-candidates-generate -i empty
fzf-tab-candidates-generate
(( $#tcandidates == 2048 )) && [[ $tcandidates[-1] == *item-2048* ]] || exit 1
words=(normal $'raw\2word\nnext')
descs=(normal $'a\2b\nc')
fzf-tab-compcap-generate -i
fzf-tab-compcap-generate words descs opts
fzf-tab-compcap-generate -o
fzf-tab-candidates-generate
(( $#tcandidates == 2 )) || exit 1
[[ $_ftb_compcap[2] == *$'\0word\0'$words[2] && $tcandidates[2] != *[$'\2\n']* ]] || exit 1
_ftb_compcap=(broken)
if fzf-tab-candidates-generate; then exit 1; fi
zmodload -u aloxaf/fzftab
print -r -- 'PASS: native file colours, group index, links, reset and reload'

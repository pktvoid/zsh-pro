# Invoked as a script by fzf. Never source interactive configuration here.
emulate -L zsh
(( $# == 1 )) && [[ -n $1 && ! -L $1 ]] || exit 0
file=${1:a}
for candidate in "$file" "${file:A}"; do
  case ${(L)candidate} in
    */.ssh/*|*/.aws/*|*/.gnupg/*|*/.kube/*|*/.docker/config.json|*/.config/gh/hosts.yml|\
    */.env*|*/.netrc|*/.npmrc|*/.pypirc|*/.git-credentials|*/.git/config|*/.pgpass|\
    */id_rsa*|*/id_ed25519*|*/id_ecdsa*|*/id_dsa*|*.key|*.pem|*.p12|*.pfx|*.kdbx|\
    */credentials*|*/secrets*|*/.secrets*|*/kubeconfig|*/.zsh_history|*/.bash_history)
      exit 0 ;;
  esac
done
if [[ -d $file ]]; then
  command ls -1 -- "$file"
  exit
fi
[[ -f $file && -r $file ]] || exit 0
# Treat unlabelled private keys as sensitive as well.
header=$(LC_ALL=C command head -c 4096 -- "$file") || exit 0
[[ $header == *'-----BEGIN '*'PRIVATE KEY-----'* ]] && exit 0
unset header
for viewer in bat batcat; do
  if (( $+commands[$viewer] )); then
    command "$viewer" --paging=never --color=always --style=numbers --line-range=:120 -- "$file"
    exit
  fi
done
command head -n 120 -- "$file"

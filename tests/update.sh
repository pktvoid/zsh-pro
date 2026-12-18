#!/usr/bin/env bash
# Exercise the packaged command with local network, attestation and sudo doubles.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp LOG=$tmp/log PATH="$tmp:$PATH" ZSH_PRO_LANG=en
export PACKAGE=/src/dist/zsh-pro_amd64.deb
export RELEASE="v$(dpkg-deb -f "$PACKAGE" Version)"
cat > "$tmp/curl" <<'STUB'
#!/usr/bin/env bash
set -eu
url=${!#}
case $url in
  https://api.github.com/repos/pktvoid/zsh-pro/releases/latest)
    [[ -z ${OFFLINE:-} ]] || exit 6
    printf '{"tag_name":"%s","draft":false,"prerelease":%s}\n' "$RELEASE" "${PRE:-false}" ;;
  https://github.com/pktvoid/zsh-pro/releases/download/"$RELEASE"/*)
    echo download >> "$LOG"
    case ${url##*/} in
      zsh-pro_amd64.deb) cp "$PACKAGE" zsh-pro_amd64.deb ;;
      provenance.jsonl) touch provenance.jsonl ;;
      *) exit 2 ;;
    esac ;;
  *) exit 1 ;;
esac
STUB
cat > "$tmp/gh" <<'STUB'
#!/usr/bin/env bash
set -eu
if [[ $* == 'attestation verify --help' ]]; then echo --source-ref; exit; fi
[[ $* == "attestation verify zsh-pro_amd64.deb --bundle provenance.jsonl --repo pktvoid/zsh-pro --signer-workflow pktvoid/zsh-pro/.github/workflows/test.yml --source-ref refs/tags/$RELEASE --deny-self-hosted-runners" ]]
echo verify >> "$LOG"
[[ -z ${REJECT:-} ]]
STUB
cat > "$tmp/dpkg-query" <<'STUB'
#!/bin/sh
echo "${INSTALLED:-0.3.7}"
STUB
for tool in sudo zsh-pro-install; do
  cat > "$tmp/$tool" <<'STUB'
#!/bin/sh
echo "${0##*/} $*" >> "$LOG"
STUB
done
chmod 700 "$tmp"/{curl,gh,dpkg-query,sudo,zsh-pro-install}
for arg in --help --check; do zupdate "$arg"; done
if OFFLINE=1 zupdate; then exit 1; fi
if PRE=true zupdate; then exit 1; fi
if RELEASE=v1.0.0-rc1 zupdate; then exit 1; fi
if zupdate --unknown; then exit 1; fi
INSTALLED=${RELEASE#v} zupdate
INSTALLED=999.0.0 zupdate
test ! -e "$LOG"
OFFLINE=1 zupdate --rollback
grep -Fxq 'zsh-pro-install --rollback' "$LOG"
for bad in REJECT=1 RELEASE=v999.0.0; do
  : > "$LOG"
  if env "$bad" zupdate; then exit 1; fi
  test "$(tail -n1 "$LOG")" = verify
  if grep -Eq 'sudo|zsh-pro-install' "$LOG"; then exit 1; fi
done
# Reuse the per-user selection without reading another account's preset.
mkdir -p "$HOME/.zsh/zsh-pro-vendor/current"
printf '%s\n' server > "$HOME/.zsh/zsh-pro-vendor/current/.preset"
: > "$LOG"
zupdate > "$HOME/upgrade-plan"
grep -Fq '[server] · Ubuntu 26.04 amd64: zsh curl jq tmux ripgrep' "$HOME/upgrade-plan"
diff -u - "$LOG" <<'EXPECTED'
download
download
verify
sudo dpkg -i zsh-pro_amd64.deb
zsh-pro-install --no-root --no-chsh --no-appearance
EXPECTED
echo 'PASS: offline, check, rollback, version guards and verification before sudo'

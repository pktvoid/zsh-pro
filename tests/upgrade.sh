#!/usr/bin/env bash
# Run only inside the network-disabled Ubuntu container from the release job.
set -euo pipefail
[[ -f /.dockerenv && -f /previous.deb && $EUID -eq 0 ]] || exit 2
trap 'echo "Upgrade test failed at line $LINENO" >&2' ERR
export DEBIAN_FRONTEND=noninteractive TERM=xterm-256color SHELL=/usr/bin/zsh
cd /tmp
dpkg -i /previous.deb
test "$(dpkg-query -W -f='${Version}' zsh-pro)" = 0.6.0
zsh-pro-install --system-only --no-root --no-appearance --no-chsh
useradd -m qa-upgrade
as_user() { runuser -u qa-upgrade -- "$@"; }
base=/home/qa-upgrade/.zsh/zsh-pro-vendor
as_user bash -c 'echo "export QA_PERSONAL=preserved" > "$HOME/.zshrc.local"'
as_user zsh-pro-install --no-root --no-appearance --no-chsh --profile-only --lang=en
as_user python3.14 /src/tests/startup.py > /tmp/performance.txt
previous=$(readlink "$base/current")
as_user zsh -ic '[[ $QA_PERSONAL == preserved && $_zpro_lang == en ]] && [[ $(<"$ZSH_PLUGINS/.preset") == full ]] && (( !$+functions[_guard_confirm] )) && zconfig --show'
dpkg -i /src/dist/zsh-pro_amd64.deb
zsh-pro-install --system-only --no-root --no-appearance --no-chsh
as_user zsh-pro-install --no-root --no-appearance --no-chsh --profile-only
as_user python3.14 /src/tests/startup.py >> /tmp/performance.txt
as_user zsh -f /src/tests/completion-load.zsh "$base/current" >> /tmp/performance.txt
cat /tmp/performance.txt
current=$(readlink "$base/current")
# zupdate recognizes a profile built from an older package by this copy.
test ! -e "$base/$previous/.payload.sha256"
cmp /usr/share/zsh-pro/PAYLOAD.sha256 "$base/current/.payload.sha256"
[[ $previous != "$current" && $(cat "$base/current/.preset") == full ]]
as_user zsh -ic '[[ $QA_PERSONAL == preserved && $_zpro_lang == en ]] && (( $+functions[_guard_confirm] )) && zconfig --show && zdoctor'
as_user zupdate --rollback
test "$(readlink "$base/current")" = "$previous"
test "$(dpkg-query -W -f='${Version}' zsh-pro)" = "$(cat /src/packaging/version)"
as_user zsh -ic '[[ $QA_PERSONAL == preserved && $_zpro_lang == en ]] && [[ $(<"$ZSH_PLUGINS/.preset") == full ]] && (( !$+functions[_guard_confirm] )) && zconfig --show'
as_user zupdate --rollback
test "$(readlink "$base/current")" = "$current"
as_user zsh -ic '[[ $QA_PERSONAL == preserved ]] && zconfig --show'
echo 'PASS: v0.6.0 upgrade, previous profile, return to new profile and local overrides'

#!/usr/bin/env bash
# Verified online installer for Ubuntu 26.04 amd64.
set -euo pipefail
mode=install
version=@RELEASE_TAG@
if [[ $version == @RELEASE_TAG@ ]]; then
  version="v$(cat "$(dirname "${BASH_SOURCE[0]}")/version")"
fi
repo=pktvoid/zsh-pro
if [[ $mode == update ]]; then
  lang=ru
  preferences="$HOME/.zsh/zsh-pro-vendor/language"
  if [[ -f $preferences && -O $preferences && ! -L $preferences ]] &&
     IFS= read -r saved < "$preferences" && [[ $saved == en ]]; then lang=en; fi
  lang=${ZSH_PRO_LANG:-$lang}
  msg() { if [[ $lang == en ]]; then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi; }
  usage() {
    msg 'zupdate [--check | --rollback] — обновить, проверить версию или вернуть предыдущий профиль' \
        'zupdate [--check | --rollback] — update, check versions or restore the previous profile'
  }
  (( $# <= 1 )) || { usage >&2; exit 2; }
  case ${1:-} in
    --help|-h) usage; exit 0 ;;
    --rollback)
      zsh-pro-install --rollback
      msg 'Профиль восстановлен. Системные пакеты сохранены. Выполните exec zsh.' \
          'Profile restored. System packages are unchanged. Run exec zsh.'
      exit 0 ;;
    ''|--check) ;;
    *) usage >&2; exit 2 ;;
  esac
  if ! latest=$(curl -q -fsS --proto '=https' --connect-timeout 8 --max-time 25 \
      "https://api.github.com/repos/$repo/releases/latest" |
      jq -er 'select(.draft == false and .prerelease == false) | .tag_name') ||
      [[ ! $latest =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    msg 'Не удалось получить стабильную версию с GitHub. Проверьте сеть, curl и jq.' \
        'Could not get the stable version from GitHub. Check the network, curl and jq.' >&2
    exit 1
  fi
  installed=$(dpkg-query -W -f='${Version}' zsh-pro)
  msg "Пакет установлен: v$installed · стабильная версия: $latest" \
      "Installed package: v$installed · stable release: $latest"
  if dpkg --compare-versions "$installed" ge "${latest#v}"; then
    msg 'Обновление пакета не требуется.' 'No package upgrade needed.'
    exit 0
  else
    [[ $? == 1 ]] || exit 1
  fi
  [[ ${1:-} != --check ]] || exit 0
  version=$latest
  # Updating a profile must not change the login shell or terminal appearance.
  set -- --no-chsh --no-appearance
  unset ZSH_PRO_LANG
fi
plan=no
for arg in "$@"; do
  case $arg in
    --help|-h)
      echo 'Usage: bash install-release.sh [--interactive|--non-interactive] [--preset=minimal|developer|devops|server|full] [--dry-run] [--lang=en|ru] [--no-chsh] [--no-appearance] [--root|--no-root] [--apt-quiet|--apt-default]'
      echo 'For profile maintenance use the installed zsh-pro-install command.'
      exit 0 ;;
    --dry-run) plan=yes ;;
    --interactive|--non-interactive|--preset=*|--lang=en|--lang=ru|--no-chsh|--no-appearance|--root|--no-root|--apt-quiet|--apt-default) ;;
    *) printf 'Unsupported release installer option %s\n' "$arg" >&2; exit 2 ;;
  esac
done
source "$(dirname "${BASH_SOURCE[0]}")/../presets.sh"
APPEARANCE=yes
select_preset "$@" || { echo 'Choose one --preset=minimal|developer|devops|server|full' >&2; exit 2; }
source "$(dirname "${BASH_SOURCE[0]}")/../setup.sh"
setup_preferences=
if [[ $mode == install && $plan == no ]]; then
  prepare_setup "$@"
  if [[ -n $setup_preferences ]]; then set -- "${setup_args[@]}"; fi
fi
show_preset
if [[ $plan == yes ]]; then
  printf 'Would verify and install %s %s (Ubuntu 26.04 amd64) and run zsh-pro-install --no-root' "$repo" "$version"
  for arg in "$@"; do [[ $arg == --dry-run ]] || printf ' %s' "$arg"; done
  printf '\n'
  exit 0
fi
base="https://github.com/$repo/releases/download/$version"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
get() {
  if command -v curl >/dev/null; then
    curl -q -fsSL --proto '=https' --retry 2 --connect-timeout 10 --max-time 600 -o "$1" "$base/$1"
  else
    wget --https-only -q -O "$1" "$base/$1"
  fi
}
get zsh-pro_amd64.deb
get provenance.jsonl
verifier=gh
if ! gh attestation verify --help 2>/dev/null | grep -F -- --source-ref >/dev/null; then
  get gh-verifier.tar.gz
  echo '3ff57ee1d323cf8ccb836f8fa4e59b9490aec0ebf596478e90f2ddd796bbb270  gh-verifier.tar.gz' | sha256sum -c -
  tar -xzf gh-verifier.tar.gz gh_2.107.0_linux_amd64/bin/gh
  verifier="$work/gh_2.107.0_linux_amd64/bin/gh"
fi
"$verifier" attestation verify zsh-pro_amd64.deb --bundle provenance.jsonl --repo "$repo" \
  --signer-workflow "$repo/.github/workflows/test.yml" --source-ref "refs/tags/$version" --deny-self-hosted-runners
[[ $(dpkg-deb -f zsh-pro_amd64.deb Package) == zsh-pro &&
   $(dpkg-deb -f zsh-pro_amd64.deb Version) == "${version#v}" &&
   $(dpkg-deb -f zsh-pro_amd64.deb Architecture) == amd64 ]] || {
  echo 'Unexpected package, version or architecture' >&2
  exit 1
}
sudo dpkg -i zsh-pro_amd64.deb
cd "$HOME"
zsh-pro-install --no-root "$@"

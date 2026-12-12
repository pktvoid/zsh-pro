#!/usr/bin/env bash
# Maintainer task. Use a clean Ubuntu 26.04 amd64 builder with current signed
# Ubuntu package lists. The output is a new directory for inspection and CI.
set -euo pipefail
export LC_ALL=C
source /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 26.04 && $(dpkg --print-architecture) == amd64 ]] || exit 2
root=$(cd "$(dirname "$0")/.." && pwd -P)
src="$root/vendor/ubuntu-26.04-amd64"
out=${1:?pass a new output directory}
mkdir -- "$out"
out=$(cd "$out" && pwd -P)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
(cd "$src" && sha256sum -c SHA256SUMS >/dev/null)
for deb in "$src"/*.deb; do
  name=$(dpkg-deb -f "$deb" Package)
  old=$(dpkg-deb -f "$deb" Version)
  candidate=$(apt-cache madison "$name" | awk 'NR==1 {print $3}')
  if [[ -n $candidate ]] && dpkg --compare-versions "$candidate" gt "$old"; then
    (cd "$work" && apt-get -o APT::Get::AllowUnauthenticated=false download "$name=$candidate")
    files=("$work"/*.deb)
    [[ ${#files[@]} == 1 && $(dpkg-deb -f "${files[0]}" Package) == "$name" &&
       $(dpkg-deb -f "${files[0]}" Version) == "$candidate" ]]
    expected=$(apt-cache show "$name=$candidate" | awk '/^SHA256:/ && !seen++ {print $2}')
    actual=$(sha256sum < "${files[0]}"); [[ ${actual%% *} == "$expected" ]]
    mv -- "${files[0]}" "$out/${deb##*/}"
  else cp -- "$deb" "$out/"; fi
done
cd "$out"
for deb in *.deb; do
  dpkg-deb -f "$deb"
  digest=$(sha256sum < "$deb")
  printf 'Filename: ./%s\nSize: %s\nSHA256: %s\n\n' "$deb" "$(stat -c %s "$deb")" "${digest%% *}"
done > Packages
sha256sum *.deb Packages > SHA256SUMS
sha256sum -c SHA256SUMS >/dev/null

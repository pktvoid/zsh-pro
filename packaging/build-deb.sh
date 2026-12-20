#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
out=${1:-dist}
version=$(cat packaging/version)
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct 2>/dev/null || echo 1797033600)}
export LC_ALL=C TZ=UTC
dpkg --validate-version "$version"
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT

install -d "$stage/DEBIAN" "$stage/usr/bin" "$stage/usr/share/zsh-pro"
cp -R apt fonts pro ptyxis vendor install.sh presets.sh setup.sh profile.sh profile-entry.zsh zshrc tmux.conf starship.toml "$stage/usr/share/zsh-pro/"
install -Dm644 README.md "$stage/usr/share/doc/zsh-pro/README.md"
install -m644 README.ru.md "$stage/usr/share/doc/zsh-pro/README.ru.md"
install -m644 README.txt "$stage/usr/share/doc/zsh-pro/README.ru.txt"
install -d "$stage/usr/share/doc/zsh-pro/docs"
install -m644 docs/maintainers.md "$stage/usr/share/doc/zsh-pro/docs/"
cp -R docs/images docs/performance-*.md "$stage/usr/share/doc/zsh-pro/docs/"
cat > "$stage/usr/bin/zsh-pro-install" <<'WRAPPER'
#!/bin/sh
exec /bin/bash /usr/share/zsh-pro/install.sh "$@"
WRAPPER
chmod 755 "$stage/usr/bin/zsh-pro-install"
bash packaging/render-installer.sh update > "$stage/usr/bin/zupdate"
chmod 755 "$stage/usr/bin/zupdate"
cat > "$stage/DEBIAN/control" <<CONTROL
Package: zsh-pro
Version: $version
Architecture: amd64
Maintainer: pktvoid <pktvoid@users.noreply.github.com>
Section: shells
Priority: optional
Depends: apt
Homepage: https://github.com/pktvoid/zsh-pro
Description: Offline Zsh terminal setup for Ubuntu 26.04 LTS
 Bundled Ubuntu packages, plugins, fonts and a Ptyxis theme.
 Run zsh-pro-install as the user whose terminal you want to configure.
CONTROL
payload="$stage/usr/share/zsh-pro"
chmod 755 "$payload/install.sh"
install -d "$stage/usr/share/man/man1"
gzip -n -9 < packaging/zsh-pro-install.1 > "$stage/usr/share/man/man1/zsh-pro-install.1.gz"
gzip -n -9 < packaging/zupdate.1 > "$stage/usr/share/man/man1/zupdate.1.gz"
(cd "$payload" && find . -type f ! -name PAYLOAD.sha256 -print0 | sort -z | xargs -0 sha256sum > PAYLOAD.sha256)
install -m644 packaging/copyright "$stage/usr/share/doc/zsh-pro/copyright"
gzip -n -9 < packaging/changelog > "$stage/usr/share/doc/zsh-pro/changelog.gz"
find "$stage" -type d -exec chmod 755 {} +
find "$stage" -type f -exec chmod go-w {} +
find "$stage" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
mkdir -p "$out"
bash packaging/render-installer.sh > "$out/install-release.sh"
grep -Fxq "version=v$version" "$out/install-release.sh"
dpkg-deb --threads-max=1 --root-owner-group -Zxz -z1 --build "$stage" "$out/zsh-pro_amd64.deb"
(cd "$out" && sha256sum zsh-pro_amd64.deb > zsh-pro_amd64.deb.sha256)

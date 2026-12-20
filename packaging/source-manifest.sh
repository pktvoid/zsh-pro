#!/usr/bin/env bash
# The checkout manifest binds runtime configuration and the three nested manifests.
set -euo pipefail
cd "$(dirname "$0")/.."
LC_ALL=C; export LC_ALL
sha256sum -b apt/90zsh-pro-output fonts/install-windows.ps1 fonts/JetBrainsMono/SHA256SUMS \
  install.sh presets.sh setup.sh profile.sh profile-entry.zsh pro/*.zsh pro/helpers/*.zsh ptyxis/zsh-pro-vs-dark.palette starship.toml tmux.conf \
  vendor/plugins/SHA256SUMS vendor/ubuntu-26.04-amd64/SHA256SUMS zshrc | sed 's/ \*/  /'

# zsh-pro

[![Tests](https://github.com/pktvoid/zsh-pro/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/pktvoid/zsh-pro/actions/workflows/test.yml)
[Русская инструкция](README.txt) · [Release v0.5.1](https://github.com/pktvoid/zsh-pro/releases/tag/v0.5.1) · [Roadmap](https://github.com/pktvoid/zsh-pro/blob/main/ROADMAP.md)

A Zsh profile for Ubuntu 26.04 LTS on amd64, including WSL. Search the current project's history with **Alt+R**, find commands with **F1**, and use **Tab** to preview completions. The Debian package includes Zsh, Starship, fzf, tmux, six plugins and JetBrainsMono Nerd Font Mono.

[Install](#install-on-ubuntu-with-one-command) · [Update or roll back](#updates-and-settings) · [Configure](#configure-your-shell) · [Offline install](#offline-installation-and-updates) · [Troubleshooting](#troubleshooting)

![Ubuntu terminal with the zsh-pro welcome screen, raccoon and system summary](docs/images/ubuntu-ptyxis.png)

## Install on Ubuntu with one command

**First install or upgrading from v0.3.7 or earlier?** Paste the entire line into Bash as your regular user on Ubuntu 26.04 amd64. You need internet access, `wget` and `sudo`. If v0.4.0 or later is installed, use [`zupdate`](#updates-and-settings).

```bash
(d=$(mktemp -d) && cd "$d" && wget -q https://github.com/pktvoid/zsh-pro/releases/download/v0.5.1/install-release.sh && echo '0aae65a8962d2039df6c7716d42e752dcb031ce4bd0bbb038bb9e09e7f998fd0  install-release.sh' | sha256sum -c - && bash install-release.sh) && exec zsh
```

The command checks the installer’s SHA-256. The installer verifies the package’s GitHub attestation, repository, workflow, tag, package name, version and architecture before invoking `sudo`. APT installs dependencies from a temporary local repository and may upgrade existing packages. The installer configures your account, attempts to set Zsh as your login shell and starts Zsh on success.

**Interactive setup** opens in a terminal when you run the installer without arguments. Choose your language and preset, then adjust the theme, welcome screen, suggestions, command guard, project history and bottom margin. You can keep your login shell and skip terminal styling. Move with **↑ ↓**, change values with **← →** or **Enter**, then press **s** or select **Install**. Disabling the command guard requires confirmation. **q** or **Esc** cancels before the DEB download.

Reopen the menu with `zsh-pro-install --interactive` to start from your current preset and saved preferences. Use `zconfig` to change preferences alone. Updates, non-terminal runs and commands with options skip the menu by default. Use `--non-interactive` for scripts or `--interactive --lang=en --no-chsh` for an English menu with login shell changes disabled.

Russian is the default language. To start in English, replace `bash install-release.sh` in the line above with `bash install-release.sh --lang=en`. For a server, use `bash install-release.sh --preset=server --no-chsh` to skip fonts and terminal styling and keep your login shell.

**First session** — run `zdoctor` to check the installation, `zconfig` to adjust preferences and `zhelp` for the built-in guide. Press **F1** or **Alt+/** for a searchable command palette.

## Choose the installation preset

The same offline DEB serves all five presets. On first install, Full is the default. To choose another, replace `bash install-release.sh` in the verified command with, for example, `bash install-release.sh --preset=developer`. The installer lists its selection before making changes.

Every preset includes Zsh, curl, jq, bundled fzf and the six plugins. APT also resolves dependencies from the bundle.

| Preset | Additional tools | Fonts and Ptyxis setup |
| --- | --- | --- |
| `minimal` | None | Skip |
| `developer` | Git, Python, bat, fd, ripgrep, zoxide, unzip, eza, Starship | Yes |
| `devops` | Git, Python, fd, ripgrep, zoxide, grc, tmux, Starship | Yes |
| `server` | tmux, ripgrep | Skip |
| `full` | All tools above | Yes |

With the DEB installed, preview and switch using these commands.

```bash
zsh-pro-install --dry-run --preset=developer
zsh-pro-install --no-root --no-chsh --preset=developer && exec zsh
```

Omit `--preset` to reuse the active selection. Updates retain it and rollback restores the previous generation’s selection. Switching leaves previously installed packages in place. Add `--no-appearance` to skip new styling. Tools already on PATH remain available. With `--profile-only`, the installer skips APT.

## Updates and settings

The DEB supplies `zupdate` starting with v0.4.0. Run it as your regular user. It never runs automatically at shell startup.

| Command | What happens |
| --- | --- |
| `zupdate --check` | Compare the installed DEB with the latest stable GitHub release. Requires internet access, `curl` and `jq`. |
| `zupdate` | Verify and install a newer DEB, then update your profile. Keep the current login shell and terminal appearance. |
| `zupdate --rollback` | Switch to the previous profile offline. Requires a previous generation. System packages and personal settings stay in place. |
| `exec zsh` | Load the selected profile in the current terminal after an update, rollback or settings change. |

After a rollback, `zupdate --check` still reports the **installed package version**. Run `zupdate --rollback` again to switch back to the other saved profile. For a profile installed from source only, [repeat the profile installation](#install-from-source) from a newer trusted checkout.

## Configure your shell

Run `zconfig` in an interactive terminal. Move with **↑ ↓** and change a value with **← →** or **Enter**. Press **s** to save or **q** to cancel. To restore the defaults, choose **Reset** and then **Save**. Disabling the command guard requires confirmation.

| Setting | Default | Choices |
| --- | --- | --- |
| Language | Russian | Russian or English |
| Color theme | Nord | Nord or Amber for fzf, command highlighting and suggestions |
| Welcome | Once | Once per user, every session or off |
| Autosuggestions | On | On or off |
| Command guard | On | Ask for confirmation before recognized risky commands, or disable prompts |
| Project history | On | Keep or disable the per-project index |
| Bottom margin | 2 | 0–5 rows below the prompt |

Run `zconfig --show` to see saved preferences. The menu replaces `~/.zsh/zsh-pro-vendor/language` atomically. The first line holds the language code for older versions. Personal overrides can change the active settings.

Switch languages directly with `zlang en` or `zlang ru`, then run `exec zsh`. Use `zlang` to see the active language, or `ZSH_PRO_LANG=en zsh` for one session. External programs keep their own locale.

## In the terminal

| Command or key | Action |
| --- | --- |
| **Tab** | Move through completions with the arrows or mouse wheel. Press Enter to insert one item. |
| **Ctrl+Space** | Accept an autosuggestion. |
| **Ctrl+R** / **Alt+R** | Search all shell history or just the current project. |
| **Ctrl+T** / **Alt+C** | Insert a file path or change directory. |
| **Ctrl+G** | Insert a snippet for editing. |
| **Alt+S** | Add or remove `sudo` on the input line. |
| `fcd` / `fe` / `fgb` | Pick a directory, file to edit or Git branch. |
| `sysbrief` / `zwelcome` | Show system status or replay the welcome screen. |
| `zshtime` / `zshprof` | Measure five shell starts or inspect startup time by function. |

![Zsh highlighting commands, paths and quoted text, with an unknown command in red](docs/images/syntax-highlighting.png)

`serve [port]` serves the current directory on loopback. `serve --lan [port]` allows LAN access. `extract archive` extracts into the current directory. `extract --safe archive` checks supported tar and ZIP entries and uses a new private directory. `note` requires mode 700 for the notes directory and 600 for existing monthly files.

## Diagnostics and privacy

`zdoctor` checks the installed profile and plugins against local manifests, history permissions, the completion backend, fzf, Git, the clipboard method and the font file. It runs offline and makes no repairs. Exit code 1 means an error. Warnings alone return 0. Font and clipboard checks cannot confirm the settings of a remote terminal.

Run `zprivate on` **on a separate line before the private command**. Check with `zprivate status` and resume with `zprivate off`. This pauses Zsh and project history in the current shell only. Other shells, terminal scrollback, external tools and system logs are independent.

- `ZSH_HISTORY_PRIVATE_DIRS=("$HOME/private")` excludes directories from the project index. `ZSH_HISTORY_STRICT=1` also omits recognized secrets from session history. Pattern matching can miss credentials.
- File previews in Tab, Ctrl+T and `fe` skip symlinks, common credential paths such as `.env` and `*.pem`, and private key headers in the first 4 KiB. Files remain selectable. Unrecognized secrets can still appear.
- `guard test 'git push --force'` shows how the command guard would respond without running the command. `please` puts the previous eligible command on the input line for review.
- Set `ZSH_OSC52=0` to disable OSC 52 clipboard transfers. The limit is 64 KiB per request.

## Appearance and local settings

| Environment | Setup |
| --- | --- |
| Ubuntu 26.04 amd64 | The DEB includes the tools and dependencies. Local Ptyxis sessions use Visual Studio Dark at 86% opacity and keep the existing font size. |
| Ubuntu 26.04 amd64 in WSL | With Windows interop enabled, the installer also registers the fonts for the Windows user. Select **JetBrainsMono Nerd Font Mono** in Windows Terminal. |
| SSH | Choose the font on the client machine. Use `--no-appearance` on the server. |
| Other Linux releases, architectures and macOS | Install system Zsh and any required tools first, then use the source profile below. |

Use the `zshrc` alias to open `~/.zshrc.local`. If you set `ZDOTDIR`, both `.zshrc.local` and `.zshrc.pre` live there. Set `ZSH_PRO_ALIASES=0` in `.zshrc.pre` to keep standard command names. Put interactive overrides in `.zshrc.local`.

```zsh
ZSH_TRUSTED_PROJECTS=("$HOME/src/my-app")  # Only directories you control
ZSH_AUTO_VENV=1                            # Use the project virtual environment
ZSH_REPO_BRIEF=                            # Skip the Git summary on directory changes
ZSH_PRO_BOTTOM_MARGIN=2                    # Override the menu's bottom margin
```

Automatic virtual environments are off by default. When enabled in trusted projects, the shell sets `VIRTUAL_ENV` and adjusts `PATH` without running activation scripts. Capistrano and Bundler use file completion outside trusted directories. Set `ZSH_GLOBAL_ALIASES=1` to enable single-letter pipeline aliases.

## Offline installation and updates

1. On a trusted connected machine, run `gh attestation trusted-root > trusted-root.jsonl`. Transfer this file through a trusted channel.
2. Copy [zsh-pro_amd64.deb](https://github.com/pktvoid/zsh-pro/releases/download/v0.5.1/zsh-pro_amd64.deb) and [provenance.jsonl](https://github.com/pktvoid/zsh-pro/releases/download/v0.5.1/provenance.jsonl) from the same release to the offline Ubuntu machine.
3. Put all three files in one directory. With a GitHub CLI that supports the flags below, run the entire block there.

```bash
gh attestation verify zsh-pro_amd64.deb \
  --bundle provenance.jsonl --custom-trusted-root trusted-root.jsonl \
  --repo pktvoid/zsh-pro --signer-workflow pktvoid/zsh-pro/.github/workflows/test.yml \
  --source-ref refs/tags/v0.5.1 --deny-self-hosted-runners &&
sudo dpkg -i ./zsh-pro_amd64.deb &&
zsh-pro-install --no-root && exec zsh
```

## Install from source

From the root of a trusted checkout or the [v0.5.1 source archive](https://github.com/pktvoid/zsh-pro/archive/refs/tags/v0.5.1.zip), build and install on Ubuntu 26.04 amd64 as your regular user.

```bash
bash tests/run.sh --check &&
bash packaging/build-deb.sh &&
(cd dist && sha256sum -c zsh-pro_amd64.deb.sha256) &&
sudo dpkg -i ./dist/zsh-pro_amd64.deb &&
zsh-pro-install --no-root && exec zsh
```

If you already have system Zsh and the tools you need, install only the profile from the checkout. This skips system package installation.

```bash
bash install.sh --no-root --profile-only && exec zsh
```

## Troubleshooting

| Situation | What to do |
| --- | --- |
| `zupdate` is missing | Install the v0.5.1 DEB using the command above. A source-only profile does not install `/usr/bin/zupdate`. |
| The DEB installed but profile setup was interrupted | Run `zsh-pro-install --no-root --no-appearance --no-chsh`, then `exec zsh`. |
| The shell fails to start | Run `zsh -f` to bypass startup files. If a previous profile exists, run `zsh-pro-install --rollback` and reopen Zsh. |
| Icons show as squares | Select JetBrainsMono Nerd Font Mono in the terminal profile and restart the terminal application. |
| A setting differs from `zconfig --show` | Check `.zshrc.pre`, `.zshrc.local` and environment variables for overrides. |

The installer backs up replaced files beside the originals with a `.bak-XXXXXXXX` suffix. Managed generations live in `~/.zsh/zsh-pro-vendor/`. Use the following commands as the profile owner.

| Command | Effect |
| --- | --- |
| `zsh-pro-install --dry-run` | Show target paths and disk space. The downloaded `install-release.sh --dry-run` only prints its plan. |
| `zsh-pro-install --prune` | Remove old generations while keeping the current and previous profiles. |
| `zsh-pro-install --uninstall` | Restore managed files and settings where possible. APT dependencies stay installed. |
| `zsh-pro-install --root` | Also configure the root account. The one-line installer defaults to the current account only. |

`--apt-quiet` changes APT output for **all users**. `--apt-default` removes the project's unchanged APT setting. `devsetup undo git` and `devsetup undo ssh` restore settings still managed by those commands.

## Run the tests

- `bash tests/run.sh --check` runs quick checks on scripts, manifests, plugin archives and installer options.
- `bash tests/run.sh` builds the DEB and tests installation without network access in an Ubuntu 26.04 amd64 container. It requires Linux, `dpkg-deb` and Docker. Docker may need the network to pull the image.
- [GitHub Actions](.github/workflows/test.yml) also tests all five presets, upgrading from v0.4.0 and rolling back, compares two package builds byte for byte, runs Lintian and checks the C module with Valgrind, ASan and UBSan. A weekly scan compares dependencies with the v0.3.6 baseline. High and Critical findings in the primary scan block publication. Linked NVD ratings appear separately.

See the [component inventory](vendor/SOURCES.txt) and the [release files](https://github.com/pktvoid/zsh-pro/releases/tag/v0.5.1) for package versions, the SBOM, scan report, checksums and attestation.

### Startup performance

The profile loads `zdoctor`, `zconfig` and `zwelcome` on demand. A private completion cache under `$ZSH_CACHE` is keyed by Zsh version, profile generation and completion directories. Root skips this cache. Run `zshtime` for five starts or `zshprof` for per-function costs. See the [benchmark method and results](docs/performance-0.5.0.md). CI records measurements in `performance.txt`.

### Completion backends

On Linux x86_64 the profile supplies fzf 0.76.0 built with golang.org/x/text v0.45.0 and the matching fzf-tmux. It prefers a system fzf at 0.76.1 or later. Check with `command -v fzf` and `fzf --version`. Other platforms need fzf 0.76.0 or later for the bundled key bindings.

The native fzf-tab module loads when the Zsh ABI matches. Otherwise the profile uses the Zsh implementation. Check with `zmodload -e aloxaf/fzftab && echo native`. To try the Zsh backend for one session, run `ZSH_PRO_FZF_TAB_NATIVE=0 zsh`.

To rebuild the module on Ubuntu 26.04 amd64, install `gcc libc6-dev libcap-dev libncurses-dev zsh zsh-dev`. The bundled build used GCC 15.2.0-16ubuntu1, binutils 2.46-3ubuntu2 and zsh-dev 5.9-8ubuntu3. From the checkout, run the following with the pinned upstream source path.

```bash
bash packaging/fzf-tab/build.sh dist/native
zsh -f tests/fzf-tab-native.zsh dist/native
bash packaging/bundle-fzf-tab.sh /path/to/fzf-tab dist/native
```

The bundler applies `packaging/fzf-tab/integration.patch`. Regenerate the archive after changes to either backend. `tests/deb-install.sh` exercises both implementations.

### Publishing a release

Update `packaging/version` and `packaging/changelog`. Build with `bash packaging/build-deb.sh` and update the release links and SHA-256 of `dist/install-release.sh` in both guides. After the checks pass, push the matching `vX.Y.Z` tag. The workflow verifies and publishes the tested package.

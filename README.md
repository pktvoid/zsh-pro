# zsh-pro

[![Tests](https://github.com/pktvoid/zsh-pro/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/pktvoid/zsh-pro/actions/workflows/test.yml)

A Zsh terminal setup for Ubuntu 26.04 LTS (amd64), with a Starship prompt, searchable history, a command palette and a first-run system summary.

![The WELCOME ZSH - PRO pixel banner, raccoon and system summary in a translucent Ubuntu terminal](docs/images/ubuntu-ptyxis.png)

[Version 0.4.0](https://github.com/pktvoid/zsh-pro/releases/tag/v0.4.0) adds verified updates with `zupdate` and an interactive settings menu with `zconfig`. [Release roadmap](https://github.com/pktvoid/zsh-pro/blob/main/ROADMAP.md).

## Install on Ubuntu with one command

Paste this line into Bash as your **normal user**. It downloads and verifies the Debian package, installs the bundle, configures your account and opens Zsh.

```bash
(d=$(mktemp -d) && cd "$d" && wget -q https://github.com/pktvoid/zsh-pro/releases/download/v0.4.0/install-release.sh && echo '16c79a105993a8f4fe1a22881ceffd35a7dc4a6a561ef75eeac5b113927db945  install-release.sh' | sha256sum -c - && bash install-release.sh) && exec zsh
```

The initial download and Sigstore trust-root retrieval need internet access. Each [release](https://github.com/pktvoid/zsh-pro/releases) includes a SHA-256 checksum. The package puts the installer in `/usr/share/zsh-pro`; running `zsh-pro-install` selects the account to configure. The default language is Russian. For English, replace `bash install-release.sh` in the command above with `bash install-release.sh --lang=en`.

## Updates and settings

**Coming from 0.3.7 or earlier?** Run the installation command above once. The DEB provides `zupdate` starting with 0.4.0. After that, run these commands as your regular user.

| Command | Result |
| --- | --- |
| `zupdate --check` | Compare the installed DEB with the latest stable GitHub release. Requires curl, jq and a network connection. |
| `zupdate` | Download a newer package, verify its GitHub attestation, version, name and architecture before sudo, then update this account without changing the login shell or appearance. |
| `zupdate --rollback` | Restore the previous profile offline. System packages and personal settings stay in place. |
| `zconfig` | Edit language, theme, welcome screen, suggestions, command guard, project history and bottom margin. |
| `zconfig --show` | Print saved preferences without opening the menu. |

Use ↑ ↓ to move and ← → or Enter to change a setting. Press **s** to save or **q** to cancel. Reset changes the menu values until you save. Disabling the command guard requires confirmation. Run `exec zsh` after saving, upgrading or rolling back. If a package upgrade completed but profile setup was interrupted, run `zsh-pro-install --no-root --no-appearance --no-chsh` to finish.

Nord and Amber change fzf colors, command highlighting and suggestion colors. Welcome can run once, on every start or never. The menu stores preferences atomically in `~/.zsh/zsh-pro-vendor/language`, with the language code on the first line for compatibility. It leaves `.zshrc.local` untouched. Personal startup overrides can change the effective settings.

## Offline installation and updates

On a trusted connected machine, run `gh attestation trusted-root > trusted-root.jsonl`. Transfer this root over a trusted channel, and copy the release package and `provenance.jsonl` to the offline machine. With a recent GitHub CLI installed, run:

```bash
gh attestation verify zsh-pro_amd64.deb --bundle provenance.jsonl --custom-trusted-root trusted-root.jsonl --repo pktvoid/zsh-pro --signer-workflow pktvoid/zsh-pro/.github/workflows/test.yml --source-ref refs/tags/v0.4.0 && sudo dpkg -i zsh-pro_amd64.deb && zsh-pro-install --no-root
```

### Install from source

On a clean Ubuntu 26.04 amd64 system, start in the root of a trusted checkout or extracted [source ZIP](https://github.com/pktvoid/zsh-pro/archive/refs/heads/main.zip). Build the Debian package as your normal user. The installer uses the bundled packages to install Zsh and its tools.

```bash
bash tests/run.sh --check && bash packaging/build-deb.sh && sudo dpkg -i ./dist/zsh-pro_amd64.deb && zsh-pro-install --no-root && exec zsh
```

If system Zsh and the desired tools are already installed, you can update only the profile from the source directory.

```bash
bash install.sh --no-root --profile-only && exec zsh
```

To install a trusted local build on Ubuntu 26.04 amd64, run the following from the build's `dist` directory.

```bash
sha256sum -c zsh-pro_amd64.deb.sha256 && sudo dpkg -i ./zsh-pro_amd64.deb && zsh-pro-install --no-root && exec zsh
```

The source checkout’s release wrapper handles --help and --dry-run before downloading files or invoking sudo. Use the installed zsh-pro-install command for profile maintenance.

Use `--dry-run` to see destinations and space, `--no-appearance` for servers and `--no-chsh` to keep your login shell. A checkout can install a profile with `--profile-only` when dependencies are already installed. Privileged setup uses the verified system package. A profile update keeps the preceding generation for `--rollback`. Use `--prune` to remove older managed generations and `--uninstall` to restore files replaced by the profile. APT dependencies stay installed. Personal startup options go in `.zshrc.pre` under ZDOTDIR (default HOME), and interactive overrides in `.zshrc.local`. Set `ZSH_PRO_ALIASES=0` in the early file to keep standard command names. The optional modules share `00-core.zsh` and use Zsh’s datetime and system modules. Launch `zsh -f` for recovery. `devsetup undo git` and `devsetup undo ssh` restore settings still owned by those commands.

Use `serve [port]` for loopback HTTP and `serve --lan [port]` for LAN access. `extract archive` uses the working directory. `extract --safe archive` validates supported tar/ZIP members and unpacks into a new private directory. Use `ZSH_PROJECT_HISTORY=0` to disable the project index, `ZSH_HISTORY_PRIVATE_DIRS=(...)` to exclude directories and `ZSH_HISTORY_STRICT=1` to omit recognized secrets from session history as well as disk. The filter uses patterns and cannot recognize every credential. Keep secrets out of command lines. The note command requires private permissions on both the notes directory (700) and existing monthly files (600). Set `ZSH_OSC52=0` to disable terminal clipboard transfers. OSC 52 accepts at most 64 KiB per request.

Run the installer as your **normal user**. It uses `sudo` to install system packages and configure APT. Use `--root` if you also want the Zsh profile for root.

| Platform | What the installer supplies |
| --- | --- |
| Ubuntu 26.04 amd64 | Local Debian packages for Zsh, Starship, eza, tmux and the other terminal tools, plus plugins, fonts and configuration. |
| Ubuntu 26.04 amd64 under WSL | The same package bundle. When Windows interop is available, the installer also registers the fonts for the current Windows user. Select **JetBrainsMono Nerd Font Mono** in Windows Terminal. |
| Other Linux releases, architectures and macOS | Plugins, fonts and configuration. Install a system Zsh first. Features that use external tools need those tools to be present. |

On Linux x86_64, each profile includes fzf 0.76.0 rebuilt with golang.org/x/text v0.45.0 and the matching fzf-tmux. The profile selects this build unless fzf 0.76.1 or later is available. It leaves system files intact. Run `command -v fzf` and `fzf --version` in a new Zsh to check. Other platforms need fzf 0.76.0 or later for the bundled Zsh key bindings.

APT uses a temporary file-based repository for this installation. The script checks the bundled packages, plugins and fonts with SHA-256. To update the profile, copy a newer checkout and run the installer again. Package versions and plugin revisions are listed in the [bundle inventory](vendor/SOURCES.txt).

## In the terminal

| Command or key | What it does |
| --- | --- |
| `zhelp` | Show the built-in guide. |
| `zdoctor` | Check installed profile and plugin checksums, history permissions, completion backend, tools, clipboard method and font file. |
| `zprivate on` / `off` / `status` | Pause, restore or check history recording in this shell. |
| `Tab` | Open completions. Move with the arrow keys or mouse wheel and press Enter to insert one item. |
| `Alt+/` or `F1` | Search commands, key bindings, aliases and snippets. |
| `Ctrl+R` / `Alt+R` | Search shell history or just the current project's history. |
| `Ctrl+G` | Pick a snippet and insert it into the command line for editing. |
| `sysbrief` | Show memory, disk, network and service status. |
| `zwelcome` | Display the welcome screen using the current terminal width. |

Suggestions appear as you type. Syntax highlighting distinguishes commands, paths and quoted text. The example below comes from the bundled [zsh-syntax-highlighting plugin](https://github.com/zsh-users/zsh-syntax-highlighting/tree/e6683f20e5c38d3e5447f45845d04ddda75d0f23).

![Zsh highlighting a command, a glob, a file path and quoted arguments, with a mistyped command in red](docs/images/syntax-highlighting.png)

## Diagnostics and privacy

`zdoctor` runs offline and makes no repairs. It returns 1 for errors and 0 for a clean check or warnings alone. It compares files with local installation manifests. The clipboard and font checks report the selected method and the installed file. They cannot verify the settings of a remote terminal.

Enter `zprivate on` on a line of its own **before** typing a private command. Run `zprivate off` on another line to restore the previous history. The pause applies to Zsh and project history in this shell only. Other shells, terminal scrollback, external tools and system logs are independent.

Tab file previews, Ctrl+T and `fe` skip symlinks, common credentials such as `.env` and `*.pem`, and files with a private key header near the start. This is a heuristic. Files remain selectable and unrecognised secrets can still appear.

## Appearance and local settings

The welcome screen appears once per user. Run `zwelcome` to see it again after an update or a window resize. The pixel lettering uses Unicode block symbols. In a narrow window the title switches to a single line.

When run from a local Ptyxis session, the installer selects **Visual Studio Dark**, sets background opacity to **86%**, and keeps the existing font size. The shell keeps two rows free below the prompt after scrolling. Set `ZSH_PRO_BOTTOM_MARGIN` to a number from 0 to 5 in `~/.zshrc.local` to adjust the gap. The clock stays on the active input line and disappears when you submit a command, so old timestamps do not wrap when the terminal gets narrower. Other terminal applications can use the bundled font through their own profile settings.

Run `zlang en` for English or `zlang ru` for Russian, then open a new terminal or run `exec zsh`. Run `zlang` to see the active language. The installer accepts `--lang=en` and `--lang=ru` and remembers your choice across upgrades. `ZSH_PRO_LANG=en zsh` overrides the saved language for that shell. External programs keep their own locale.

Put personal settings in `~/.zshrc.local`.

```zsh
ZSH_NO_WELCOME=1                           # Skip the automatic first welcome screen
ZSH_TRUSTED_PROJECTS=("$HOME/src/my-app")  # Directories you control
ZSH_AUTO_VENV=1                            # Add a trusted project's virtualenv bin directory to PATH
ZSH_REPO_BRIEF=                            # Skip the Git summary when entering a directory
```

Automatic virtualenv selection is off by default. When enabled, it sets `VIRTUAL_ENV` and adjusts `PATH` for the listed projects and their subdirectories. Activation scripts are never sourced. Capistrano and Bundler use file completion outside trusted directories. Commit subjects appear as literal text. The command guard asks for confirmation interactively, and `please` places the previous command in the input line for review. Set `ZSH_GLOBAL_ALIASES=1` to enable the optional single-letter pipeline aliases.

The installer backs up changed Zsh modules and configuration files. Plugin releases live in `~/.zsh/zsh-pro-vendor/`. To reduce APT progress redraws when resizing a terminal, install with `--apt-quiet`. This setting applies to every APT user and subcommand. Upgrading preserves the existing setting. Use `--apt-default` to remove the project's unmodified configuration. The [Russian guide](README.txt) covers additional switches and modules.

Tab completion on Ubuntu 26.04 amd64 uses the bundled native fzf-tab module when the running Zsh build matches. The installer copies the prebuilt module from the verified plugin archive. Other builds use the Zsh implementation. Run `zmodload -e aloxaf/fzftab && echo native` in the terminal to check which backend loaded. Use `ZSH_PRO_FZF_TAB_NATIVE=0 zsh` for a session with the Zsh backend.

## Run the tests

From a checkout, run:

```bash
bash tests/run.sh
```

The full suite requires Linux, `dpkg-deb` and Docker. It builds the release package, installs it in a disposable Ubuntu 26.04 amd64 container with networking disabled, checks repeat installation and rejection of a damaged archive, compares installed fonts, and exercises shell functions and interactive key bindings. Docker needs the Ubuntu image locally or an internet connection to pull it first.

For the quick checks alone, run `bash tests/run.sh --check`. The [GitHub Actions workflow](.github/workflows/test.yml) runs the full suite on pushes and pull requests.

To build the package locally, run `bash packaging/build-deb.sh`. The package and checksum appear in `dist/`. For a release, update `packaging/version` and push the matching `vX.Y.Z` tag. The workflow publishes the exact package that passed the tests. High and Critical scanner findings block the build. The native check compares the ABI and the shared object extracted from the tested package byte for byte with the Ubuntu build and runs Valgrind against the packaged module.

To rebuild the accelerator on Ubuntu 26.04 amd64, install `gcc libc6-dev libcap-dev libncurses-dev zsh zsh-dev`. Build with `bash packaging/fzf-tab/build.sh dist/native`, then run `zsh -f tests/fzf-tab-native.zsh dist/native`. Repack the pinned upstream checkout with `bash packaging/bundle-fzf-tab.sh /path/to/fzf-tab dist/native`.

The native module in this checkout was built with GCC 15.2.0-16ubuntu1, binutils 2.46-3ubuntu2 and zsh-dev 5.9-8ubuntu3 on Ubuntu 26.04 amd64. Keep the build tools aligned when regenerating it. The bundler applies packaging/fzf-tab/integration.patch to the pinned plugin. Regenerate the archive after changes to either backend. The menu regression test covers both backends and runs from tests/deb-install.sh.

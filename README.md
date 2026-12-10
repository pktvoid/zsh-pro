# zsh-pro

[![Tests](https://github.com/pktvoid/zsh-pro/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/pktvoid/zsh-pro/actions/workflows/test.yml)

A Zsh terminal setup for Ubuntu 26.04 LTS (amd64), with a Starship prompt, searchable history, a command palette and a first-run system summary.

## Install on Ubuntu with one command

Paste this line into Bash as your **normal user**, in a directory where you want to keep the project. It downloads the repository, installs the bundled packages using `sudo`, and opens your new shell:

```bash
git clone --depth 1 https://github.com/pktvoid/zsh-pro.git && bash zsh-pro/install.sh --no-root && exec zsh
```

<details>
<summary>Fresh Ubuntu without Git? Install with wget instead.</summary>

```bash
(d=$(mktemp -d) && trap 'rm -rf -- "$d"' EXIT && wget -qO "$d/zsh-pro.tgz" https://github.com/pktvoid/zsh-pro/archive/refs/heads/main.tar.gz && tar -xzf "$d/zsh-pro.tgz" -C "$d" && bash "$d/zsh-pro-main/install.sh" --no-root) && exec zsh
```

</details>

Only the initial GitHub download needs internet access. This command installs the profile for your account. The installer and the built-in command guide use Russian.

![The raccoon welcome screen and system information in a translucent Visual Studio Dark Ptyxis window on Ubuntu 26.04](docs/images/ubuntu-ptyxis.png)

## Offline installation and updates

Download and extract the [repository ZIP](https://github.com/pktvoid/zsh-pro/archive/refs/heads/main.zip), or clone it once. You can then copy the entire directory to an offline machine. From the directory containing `install.sh` and `vendor/`, run:

```bash
bash install.sh --no-root
exec zsh
```

Run the installer as your **normal user**. It uses `sudo` to install system packages and configure APT. Use `--root` if you also want the Zsh profile for root. Installation messages and the built-in command guide are in Russian.

| Platform | What the installer supplies |
| --- | --- |
| Ubuntu 26.04 amd64 | Local Debian packages for Zsh, Starship, fzf, eza, tmux and the other terminal tools, plus plugins, fonts and configuration. |
| Ubuntu 26.04 amd64 under WSL | The same package bundle. When Windows interop is available, the installer also registers the fonts for the current Windows user. Select **JetBrainsMono Nerd Font Mono** in Windows Terminal. |
| Other Linux releases, architectures and macOS | Plugins, fonts and configuration. Install a system Zsh first. Features that use external tools need those tools to be present. |

APT uses a temporary file-based repository for this installation. The script checks the bundled packages, plugins and fonts with SHA-256. To update the profile, copy a newer checkout and run the installer again. Package versions and plugin revisions are listed in the [bundle inventory](vendor/SOURCES.txt).

## In the terminal

| Command or key | What it does |
| --- | --- |
| `zhelp` | Show the built-in guide. |
| `Alt+/` or `F1` | Search commands, key bindings, aliases and snippets. |
| `Ctrl+R` / `Alt+R` | Search shell history or just the current project's history. |
| `Ctrl+G` | Pick a snippet and insert it into the command line for editing. |
| `sysbrief` | Show memory, disk, network and service status. |
| `zwelcome` | Display the welcome screen using the current terminal width. |

Suggestions appear as you type. Syntax highlighting distinguishes commands, paths and quoted text. The example below comes from the bundled [zsh-syntax-highlighting plugin](https://github.com/zsh-users/zsh-syntax-highlighting/tree/e6683f20e5c38d3e5447f45845d04ddda75d0f23).

![Zsh highlighting a command, a glob, a file path and quoted arguments, with a mistyped command in red](docs/images/syntax-highlighting.png)

## Appearance and local settings

When run from a local Ptyxis session, the installer selects **Visual Studio Dark**, sets background opacity to **86%**, and keeps the existing font size. Other terminal applications can use the bundled font through their own profile settings.

Put personal settings in `~/.zshrc.local`. For example:

```zsh
ZSH_NO_WELCOME=1     # Skip the automatic first welcome screen
ZSH_AUTO_VENV=       # Skip sourcing a project's virtualenv activation script
ZSH_REPO_BRIEF=      # Skip the Git summary when entering a directory
```

By default, entering a project can source its virtualenv activation script and display its latest commit subject using Zsh prompt formatting. Disable the last two features above when working with untrusted checkouts. The command guard is an interactive confirmation aid.

The installer backs up changed Zsh, Starship and tmux configuration files. Its own plugin releases live in `~/.zsh/zsh-pro-vendor/`. On APT systems it also installs `/etc/apt/apt.conf.d/90zsh-pro-output` to reduce progress-line redraws during terminal resizing. The [Russian guide](README.txt) covers additional switches and modules.

## Run the tests

From a checkout, run:

```bash
bash tests/run.sh
```

The suite checks the installer arguments, Bash syntax and bundle checksums, then starts a disposable Ubuntu 26.04 amd64 Docker container with networking disabled. It installs twice, checks that personal settings survive, compares installed fonts, and exercises the shell functions and interactive key bindings. Docker needs the Ubuntu image locally or an internet connection to pull it first.

For the quick checks alone, run `bash tests/run.sh --check`. The [GitHub Actions workflow](.github/workflows/test.yml) runs the full suite on pushes and pull requests.

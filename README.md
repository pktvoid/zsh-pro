<h1 align="center">zsh-pro</h1>

<p align="center">
  <strong>A Zsh workspace for moving between projects, commands and services</strong><br>
  Ubuntu 26.04 LTS · amd64 · WSL
</p>

<p align="center">
  <a href="https://github.com/pktvoid/zsh-pro/actions/workflows/test.yml"><img alt="Tests" src="https://github.com/pktvoid/zsh-pro/actions/workflows/test.yml/badge.svg?branch=main"></a>
  <a href="https://github.com/pktvoid/zsh-pro/releases/tag/v0.6.1"><img alt="v0.6.1" src="https://img.shields.io/badge/release-v0.6.1-5E81AC"></a>
  <a href="https://github.com/pktvoid/zsh-pro/releases/download/v0.6.1/zsh-pro_amd64.deb"><img alt="DEB" src="https://img.shields.io/badge/DEB-amd64-434C5E"></a>
</p>

<p align="center">
  <a href="README.ru.md">Русский</a> ·
  <a href="#install">Install</a> ·
  <a href="#presets">Presets</a> ·
  <a href="#daily-use">Commands</a> ·
  <a href="#settings">Settings</a> ·
  <a href="#recovery">Recovery</a>
</p>

![The zsh-pro welcome screen and Starship prompt in Ubuntu Ptyxis](docs/images/ubuntu-ptyxis.png)

Pick a repository with `zproject`, review changes with `zgit` and recall the last command you ran there with **Alt+R**. Press **F1** to search the command palette. Selecting a command puts it on the input line for review.

**Already using the DEB from v0.4.0 or later?** Run `zupdate && exec zsh`. Your preset and shell preferences carry over. [What's new in v0.6.1 →](https://github.com/pktvoid/zsh-pro/releases/tag/v0.6.1)

## Install

On **Ubuntu 26.04 amd64**, paste the block into Bash as your regular user. You need internet access, `wget` and `sudo`. For an isolated machine, use the [offline instructions](#offline-install).

```bash
(
  work=$(mktemp -d) && cd "$work" || exit 1
  trap 'rm -rf -- "$work"' EXIT
  wget -q https://github.com/pktvoid/zsh-pro/releases/download/v0.6.1/install-release.sh &&
  echo 'a16c9f70d369338998bdbd2079180d54accc31195604237a1663260bb328f6e8  install-release.sh' | sha256sum -c - &&
  bash install-release.sh
) && exec zsh
```

1. **Choose a language.** The first row is `Язык`. Press **→** for English. The whole menu switches immediately.
2. **Choose a preset.** Move with **↑ ↓**, change values with **← →** or **Enter**. Keep **Full** for the complete toolset. You can leave the login shell and terminal appearance unchanged.
3. **Press s to install** or **q** to cancel before the package download. When Zsh opens, run `zdoctor` to check the profile.

The block checks the installer’s SHA-256. Before calling `sudo`, the installer verifies GitHub provenance, the workflow, release tag and Debian package metadata. APT resolves dependencies from the bundle and can upgrade installed packages. Replaced configuration files are backed up beside the originals.

## Presets

Every preset includes Zsh, curl, jq, fzf and six plugins for completion, suggestions, pairing, highlighting and history search. The same DEB supports every preset.

| Preset | Tools added to the base | Fonts and Ptyxis |
| --- | --- | --- |
| **Minimal** | Base only | Skipped |
| **Server** | tmux, ripgrep | Skipped |
| **Developer** | Git, Python, fd, ripgrep, zoxide, bat, unzip, eza, Starship | Optional |
| **DevOps** | Git, Python, fd, ripgrep, zoxide, grc, tmux, Starship | Optional |
| **Full** · default | All the tools above | Optional |

Run `zsh-pro-install --interactive` to change presets. Switching to a smaller preset leaves installed packages in place.

<details>
<summary>Preview a preset, install unattended or keep your current login shell</summary>

With the DEB installed, preview the package list before applying it.

```bash
zsh-pro-install --dry-run --preset=developer
zsh-pro-install --non-interactive --preset=developer --lang=en --no-root --no-chsh --no-appearance
```

For the initial installation, append these options to `bash install-release.sh` in the verified block above. Options skip the menu unless you include `--interactive`. Authentication for `sudo` may still be required. Use `--profile-only` when dependencies are already installed.

</details>

## Daily use

| I want to… | Run | Then choose |
| --- | --- | --- |
| Open a project | `zproject ~/src` | A child directory. The current shell moves there. |
| Review a repository | `zgit` | Status, working tree or staged diff, recent commits or a local branch |
| Find a local listener | `zports` | A TCP or UDP socket by port, address or visible process |
| Inspect a container | `zdocker` | Logs, published ports, resource use, start, stop or restart |
| Read a log | `zlogs` or `zlogs "app log.txt"` | A systemd service or file, then the last 100 lines or live output |
| Connect to a host | `zssh` | Print the SSH command, connect, or attach to a remote tmux session |
| Change colors | `ztheme` | Nord or Amber. Apply with `exec zsh`. |
| Export preferences | `zbackup "my settings.conf"` | A new private file. Existing files are never overwritten. |

Press **Esc** to leave a picker. Branch switches and container state changes require confirmation. Use **Ctrl+C** to stop following a log. The menus use your existing permissions. Docker, SSH, `ss` and systemd tools must be available for their respective actions.

**Try a project workflow**

```zsh
zproject "$HOME/Work projects"
zgit
```

Press **Alt+R** to search this project's commands. Use **Ctrl+R** when the command might belong to another project.

| Key | Action | Key | Action |
| --- | --- | --- | --- |
| **F1** or **Alt+/** | Search the palette | **Tab** | Browse completions |
| **Ctrl+T** | Insert a file path | **Alt+C** | Change directory |
| **Ctrl+Space** | Accept a suggestion | **Ctrl+G** | Insert a snippet |
| **Alt+S** | Toggle `sudo` | **Ctrl+X Ctrl+E** | Edit the line in your editor |

## Settings

Run `zconfig` for language, theme, welcome screen, suggestions, command guard, project history and bottom margin. Press **s** to save, then run `exec zsh`. Inspect saved values with `zconfig --show`. **Nord** and **Amber** affect fzf, suggestions and syntax highlighting. The terminal palette is separate.

Use `zshrc` to edit `~/.zshrc.local`. For example, set the parent directories searched by `zproject` and always show the hostname.

```zsh
ZSH_PROJECT_DIRS=("$HOME/src" "$HOME/Work projects")
ZSH_PROMPT_HOST=1
```

By default `zproject` looks under `~/src`, `~/projects` and `~/work`. If none exist it lists the current directory's children. Put early overrides such as `ZSH_PRO_ALIASES=0` in `~/.zshrc.pre`. When `ZDOTDIR` is set, both files live there.

<details>
<summary>Fonts, Windows Terminal and SSH</summary>

Select **JetBrainsMono Nerd Font Mono** in the application that displays the terminal. With WSL interop enabled, the installer can register the fonts for the Windows user. Over SSH, configure the font on the client. On local Ptyxis, appearance setup applies Visual Studio Dark at 86% opacity. Use `--no-appearance` to skip these changes.

</details>

<details>
<summary>History, command guard and backup contents</summary>

- Run `zprivate on` on its own line **before** entering a private command. Check with `zprivate status` and resume with `zprivate off`. This affects Zsh and project history in this shell only. Scrollback and external logging remain independent.
- `guard test 'git push --force'` previews a warning without running Git. Recognized risky commands require a second Enter. The guard and file preview filters cannot identify every sensitive command or file.
- `zbackup` writes a new file in the current directory with mode `0600`. It exports the format version, preset and seven validated preferences. It excludes history, SSH keys, tokens and shell overrides. Use the file as a reference when configuring another machine.

</details>

## Recovery

| Situation | Next step |
| --- | --- |
| Check for an update | `zupdate --check` compares the installed package with the latest stable release. |
| Restore the last working profile | `zupdate --rollback && exec zsh` works offline. Run it again to switch back. Packages and personal preferences stay installed. |
| Zsh fails during startup | Start `zsh -f`, then run `zsh-pro-install --rollback` if a previous profile exists. |
| Setup stopped after installing the DEB | Run `zsh-pro-install --interactive`, then `exec zsh`. |
| Icons appear as squares | Select the Nerd Font in your terminal, then restart the terminal application. |
| Undo profile installation | Run `zsh-pro-install --uninstall` as the profile owner. Managed files and settings are restored where possible. APT dependencies remain. |

`zdoctor` checks local manifests, plugins, permissions and optional tools without changing files. Warnings alone return success. A failed check returns exit code 1.

## Offline install

1. On a trusted connected machine, run `gh attestation trusted-root > trusted-root.jsonl`. Transfer the trust root through a trusted channel.
2. Copy the [DEB](https://github.com/pktvoid/zsh-pro/releases/download/v0.6.1/zsh-pro_amd64.deb) and [attestation](https://github.com/pktvoid/zsh-pro/releases/download/v0.6.1/provenance.jsonl) from **the same release**.
3. In the directory containing all three files, use a GitHub CLI with offline attestation support.

```bash
gh attestation verify zsh-pro_amd64.deb \
  --bundle provenance.jsonl --custom-trusted-root trusted-root.jsonl \
  --repo pktvoid/zsh-pro --signer-workflow pktvoid/zsh-pro/.github/workflows/test.yml \
  --source-ref refs/tags/v0.6.1 --deny-self-hosted-runners &&
sudo dpkg -i ./zsh-pro_amd64.deb &&
zsh-pro-install --interactive --no-root && exec zsh
```

## Development

From a trusted checkout, run `bash tests/run.sh --check` for quick checks or `bash tests/run.sh` for the full offline Docker suite. Measure startup with `zshtime` and inspect functions with `zshprof`.

[Build and test](docs/maintainers.md) · [Benchmark method](docs/performance-0.5.0.md) · [Release measurements](https://github.com/pktvoid/zsh-pro/releases/download/v0.6.1/performance.txt) · [Components](https://github.com/pktvoid/zsh-pro/blob/v0.6.1/vendor/SOURCES.txt) · [Roadmap](https://github.com/pktvoid/zsh-pro/blob/main/ROADMAP.md)

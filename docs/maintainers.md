# Building and maintaining zsh-pro

[English guide](../README.md) · [Русское руководство](../README.ru.md) · [Release workflow](https://github.com/pktvoid/zsh-pro/blob/main/.github/workflows/test.yml)

## Local builds

Use a trusted checkout on Ubuntu 26.04 amd64. The quick checks require Bash, Git, tar and the usual GNU utilities. Building the package requires `dpkg-deb` and gzip.

```bash
bash tests/run.sh --check &&
bash packaging/build-deb.sh &&
(cd dist && sha256sum -c zsh-pro_amd64.deb.sha256)
```

To install this build, run `sudo dpkg -i ./dist/zsh-pro_amd64.deb`, then `zsh-pro-install --interactive` as the profile owner. A locally built DEB has no GitHub release attestation.

With system Zsh and your tools already installed, you can instead run `bash install.sh --profile-only --no-root --no-chsh --no-appearance`. The source profile alone does not provide `zupdate`. On other Linux distributions or macOS you must supply compatible dependencies yourself. The packaged offline installation targets Ubuntu 26.04 amd64.

## What loads at startup

The loader selects a generation under `~/.zsh/zsh-pro-vendor/`. Ordered modules live in `pro/`. The loader keeps existing personal overrides in `.zshrc.pre` and `.zshrc.local`. To skip a module on subsequent installs, keep its `.off` marker in `~/.zsh/pro/`.

| Files | Responsibility |
| --- | --- |
| `00-core`, `05-doctor`, `06-config` | Command descriptions, diagnostics, lazy loading and settings |
| `10-guard`, `20-history`, `30-dirs` | Command confirmation, project history and directory hooks |
| `40-sys`, `45-welcome`, `50-work`, `60-clip` | System status, SSH, welcome screen, work helpers and clipboard |
| `70-tools`, `helpers/tools.zsh` | Eight command entry points and their shared, lazily loaded menus |
| `90-palette` | F1 search across commands, shortcuts, snippets and aliases |

Register bilingual help with `zdoc`. Keep interactive work out of startup hooks. When changing a managed file, regenerate `SOURCE.sha256` with `bash packaging/source-manifest.sh > SOURCE.sha256` and inspect the diff. The DEB builder also generates the payload manifest.

## Local policy and privacy

- In `.zshrc.pre`, `ZSH_PRO_ALIASES=0` keeps standard names and `ZSH_GLOBAL_ALIASES=1` enables single-letter pipeline aliases.
- In `.zshrc.local`, `ZSH_TRUSTED_PROJECTS=("$HOME/src/my-app")` with `ZSH_AUTO_VENV=1` enables automatic virtual environments only inside trusted trees. This changes `PATH` and `VIRTUAL_ENV` without sourcing the activation script.
- `ZSH_HISTORY_PRIVATE_DIRS=("$HOME/private")` excludes directories from the project index. `ZSH_HISTORY_STRICT=1` filters recognized secrets from session history. Review terminal scrollback and external logging separately.
- File previews in Tab, Ctrl+T and `fe` skip symbolic links, common credential paths and private key headers found in the first 4 KiB. Files remain selectable. Set `ZSH_OSC52=0` to disable OSC 52 clipboard transfers.
- `zsh-pro-install --prune` keeps the current and previous generations. `--root` also configures the root account. `--apt-quiet` and `--apt-default` affect APT output system-wide. `devsetup undo git` and `devsetup undo ssh` restore settings still managed by those commands.

## Tests and performance

Run `bash tests/run.sh` to build the package and test all presets inside disposable containers. Docker may need network access to pull `ubuntu:26.04`. The installation tests themselves use `--network none`. Never run the package tests directly on your workstation.

The suite uses real Zsh, Git, tmux and fzf. Command doubles exercise Docker operations, journals, local listeners and SSH without opening a connection or changing a host service. The [workflow](https://github.com/pktvoid/zsh-pro/blob/main/.github/workflows/test.yml) separately checks upgrade and rollback from v0.5.1, reproducibility, Lintian, Valgrind, ASan and UBSan. The primary vulnerability scan blocks High and Critical findings. Inspect linked NVD ratings separately in the [release report](https://github.com/pktvoid/zsh-pro/releases/download/v0.6.0/vulnerability-report.json).

Run `zshtime` for five shell launches or `zshprof` for function-level timings. A private completion cache under `$ZSH_CACHE` is keyed by Zsh version, profile generation and completion directories. Root skips the cache. Read the [benchmark methodology](performance-0.5.0.md) before comparing measurements from different machines.

## Completion backends

On Linux x86_64 the profile bundles fzf 0.76.0 and fzf-tmux. It prefers a system fzf at 0.76.1 or later. Check with `command -v fzf` and `fzf --version`. Other platforms need fzf 0.76.0 or later for the key bindings.

The native fzf-tab module requires a matching Zsh ABI. Check with `zmodload -e aloxaf/fzftab && echo native`. Use `ZSH_PRO_FZF_TAB_NATIVE=0 zsh` to test the Zsh fallback.

To rebuild the module, install `gcc libc6-dev libcap-dev libncurses-dev zsh zsh-dev`. Use the upstream checkout pinned in the [component inventory](https://github.com/pktvoid/zsh-pro/blob/main/vendor/SOURCES.txt).

```bash
bash packaging/fzf-tab/build.sh dist/native
zsh -f tests/fzf-tab-native.zsh dist/native
bash packaging/bundle-fzf-tab.sh /path/to/fzf-tab dist/native
```

The bundler applies `packaging/fzf-tab/integration.patch`. Rebuild the archive after changing either backend and run both paths in the package suite.

## Release checklist

1. Set the version and changelog in `packaging/`. Pin the previous release URL and checksum in the upgrade job.
2. Build the installer. Update the versioned download links, attestation references and SHA-256 in `README.md`, `README.ru.md` and `README.txt`.
3. Run the tests on the candidate commit. Compare two builds with the same `SOURCE_DATE_EPOCH`. Inspect the SBOM and scan results.
4. Tag the tested commit. Verify the published DEB, attestation, installer checksum and release notes.

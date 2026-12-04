# Contributing to AuralisOS

Thank you for your interest in AuralisOS! This guide explains how to set up the project, build and test it safely, and send your first pull request. New contributors, including participants of Kharagpur Winter of Code (KWoC) 2026, are very welcome.

## Table of Contents

- [Ways to contribute](#ways-to-contribute)
- [Communication](#communication)
- [Project layout](#project-layout)
- [Setting up your environment](#setting-up-your-environment)
- [Building](#building)
- [Testing safely in a virtual machine](#testing-safely-in-a-virtual-machine)
- [Making a change](#making-a-change)
- [Commit messages](#commit-messages)
- [Pull request checklist](#pull-request-checklist)
- [Picking an issue](#picking-an-issue)
- [Code of conduct](#code-of-conduct)
- [License](#license)

## Ways to contribute

- Fix a bug or implement a feature from the [issue tracker](https://github.com/Swatikantamishra8/AuralisOS/issues)
- Improve documentation (README, build guides, comments)
- Test an ISO in a virtual machine and report what breaks
- Review open pull requests and share feedback

You do not need to know everything about operating systems to start. Issues labelled `good first issue` are chosen so that you can finish them in a few hours.

## Communication

- **Chat, questions and ideas:** [AuralisOS Discord](https://discord.gg/FN86undGS3). Use `#help` for build and setup problems, `#kwoc-2026` for KWoC questions and `#dev` for code and pull request discussion. Important updates are posted in `#announcements`.
- **Bugs and tasks:** [GitHub Issues](https://github.com/Swatikantamishra8/AuralisOS/issues)

Please keep project conversations public so that everyone can learn from them. Before starting work on an issue, comment on it and wait until a maintainer assigns it to you. This avoids two people doing the same work.

## Project layout

| Path | What it contains |
| :--- | :--- |
| `src/auralis-shell` | Taskbar, launcher and Control Center (C, GTK4, gtk4-layer-shell) |
| `src/auralis-taskmgr` | Task manager (C, GTK4) |
| `src/auralis-store` | App store and subsystem hydration (C, GTK4) |
| `src/auralis-dashboard` | System telemetry dashboard (C, GTK4) |
| `src/auralis-welcome` | First boot welcome and onboarding (C, GTK4) |
| `src/auralis-installer` | Graphical installer (C, GTK4 plus `backend.sh`) |
| `src/auralis-router` | Multi-world binary router (Go) |
| `build/debian` | Debian 13 (Trixie) live-build configuration |
| `overlay` | Files copied into the root filesystem of the ISO |
| `profiles` | Alpine ISO profiles (legacy build) |
| `installer/windows` | Windows loopback installer |
| `scripts` | Build scripts and the QEMU test runner |
| `.github/workflows` | CI that builds the ISOs on every pull request |
| `BRANDING.md` | Colors, typography and the Liquid Glass design language |
| `ISSUES.md` | History and status of UX issues |

AuralisOS has two builds. The **Debian 13 (Trixie) build** is the current main platform. The **Alpine build** (`iso-vm`, `iso-metal`) is the original ultra-light variant and is still built by CI.

## Setting up your environment

You need a Linux machine (a native install, a VM or WSL2 on Windows).

1. Install the basic tools. On Debian, Ubuntu or Linux Mint:

   ```bash
   sudo apt install git make docker.io qemu-system-x86 ovmf
   sudo usermod -aG docker "$USER"   # log out and back in after this
   ```

2. To build the desktop apps outside Docker, also install the C toolchain and GTK4:

   ```bash
   sudo apt install build-essential pkg-config libgtk-4-dev libgtk4-layer-shell-dev golang
   ```

3. Fork the repository on GitHub, then clone your fork:

   ```bash
   git clone https://github.com/<your-username>/AuralisOS.git
   cd AuralisOS
   git remote add upstream https://github.com/Swatikantamishra8/AuralisOS.git
   ```

## Building

Run `make help` to see every target.

### Desktop applications only

This is the fastest way to work on the C apps:

```bash
make -C src/auralis-taskmgr          # builds one app
./src/auralis-taskmgr/auralis-taskmgr
```

`auralis-shell` uses layer shell, so it only shows up correctly inside a Wayland compositor such as Wayfire. The other apps also run on a normal GNOME or KDE desktop for quick testing.

### Debian ISO (main build)

```bash
make builder-debian    # one time: builds the Docker image with live-build
make iso-debian        # output: dist/auralis-os-debian-x86_64.iso
```

### Alpine ISO (legacy build)

```bash
make builder           # one time
make iso-vm            # output: dist/auralis-os-vm-x86_64.iso
```

An ISO build downloads packages and can take 15 to 40 minutes the first time. You do not need to build an ISO for documentation changes or for most app changes.

## Testing safely in a virtual machine

> **Important:** never run the AuralisOS installer, `Auralis-Installer.exe` or `make iso-metal` images on your own computer. The installer writes to disks. Always test inside a virtual machine.

The test runner boots the ISO from a virtual CD-ROM with **no virtual hard disk attached**, so nothing can be overwritten:

```bash
make test-vm                                                # Alpine VM ISO
bash scripts/test-qemu.sh dist/auralis-os-debian-x86_64.iso # Debian ISO
bash scripts/test-qemu.sh dist/auralis-os-debian-x86_64.iso --uefi
```

Inside the live session you can open apps and check your change. If you test the installer, do it only in a throwaway VM and never click the final install button on a VM disk that holds data you care about.

## Making a change

1. Sync your fork and create a branch:

   ```bash
   git fetch upstream
   git switch -c fix-short-description upstream/main
   ```

2. Make your change. Keep each pull request focused on one issue.
3. Build what you touched and test it (see the sections above).
4. For C code, make sure it compiles without new warnings (`-Wall -Wextra` is already enabled) and follows the style of the surrounding code: 4 space indentation and GTK4 APIs (no deprecated GTK3 calls).
5. For shell scripts, keep `set -euo pipefail` and quote variables. If you have `shellcheck`, run it on the files you changed.
6. For UI changes, follow the colors and spacing in [BRANDING.md](BRANDING.md) and add a screenshot to your pull request.

## Commit messages

We use short [Conventional Commits](https://www.conventionalcommits.org/) style messages, the same style already used in the history:

```
type(scope): short summary in present tense
```

| Type | Use it for |
| :--- | :--- |
| `feat` | A new feature |
| `fix` | A bug fix |
| `docs` | Documentation only |
| `ci` | GitHub Actions and build automation |
| `refactor` | Code change that neither fixes a bug nor adds a feature |
| `chore` | Maintenance such as `.gitignore` |

Examples: `fix(taskmgr): keep sort order after refresh`, `docs(readme): add Debian build steps`.

## Pull request checklist

Before you open a pull request, please check that:

- [ ] The pull request links the issue it solves (for example `Fixes #12`)
- [ ] The change is focused and does not include unrelated files or built binaries
- [ ] The code builds and you tested it as described above
- [ ] You added screenshots for visible UI changes
- [ ] The CI checks pass (the ISO build workflows run automatically)

A maintainer will review your pull request. Reviews may ask for changes. This is normal and part of learning, so please do not worry.

## Picking an issue

- `good first issue` and `easy`: small, well described tasks, ideal for your first contribution
- `moderate`: needs some knowledge of C, GTK4, shell scripting or Linux internals
- `KWoC`: tasks reserved for Kharagpur Winter of Code 2026 participants

Comment on the issue to ask for it. If you are assigned and cannot continue, please say so, so that someone else can pick it up.

## Code of conduct

Be respectful, patient and helpful. Harassment, insults or discrimination of any kind are not accepted. Maintainers may remove comments or contributors that do not follow this.

## License

AuralisOS is released under the [MIT License](LICENSE). By contributing, you agree that your contributions are licensed under the same license.

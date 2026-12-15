<div align="center">

<img src="docs/images/banner.png" alt="AuralisOS: Ultra-Low-Memory Linux Distribution" width="100%">

# AuralisOS: Ultra-Low-Memory Linux Distribution

[![Architecture](https://img.shields.io/badge/Architecture-x86__64-blue.svg)](#)
[![Init System](https://img.shields.io/badge/Init-OpenRC-green.svg)](#)
[![C Library](https://img.shields.io/badge/LibC-musl-red.svg)](#)
[![Idle Memory](https://img.shields.io/badge/Idle%20RAM-%3C95%20MB-brightgreen.svg)](#)
[![Compositor](https://img.shields.io/badge/Wayland-Wayfire-purple.svg)](#)
[![Multi-World](https://img.shields.io/badge/Universal%20Router-4--World%20(Win%2FAndroid%2FLinux%2FmacOS)-orange.svg)](#)
[![Hydration](https://img.shields.io/badge/Subsystems-On--Demand%20SquashFS-success.svg)](#)
[![Bare-Metal](https://img.shields.io/badge/Auto--Tuner-Intel%2FAMD%2FNVIDIA%20GPU-blueviolet.svg)](#)
[![Windows Co-Existence](https://img.shields.io/badge/Installer-Zero%20Repartitioning%20Loopback-red.svg)](#)
[![Boot](https://img.shields.io/badge/Boot-Hybrid%20BIOS%2FUEFI-orange.svg)](#)
[![Base](https://img.shields.io/badge/Base-Debian%2013%20(Trixie)-A81D33.svg)](#build-pipeline--quick-start)
[![Debian ISO CI](https://github.com/Swatikantamishra8/AuralisOS/actions/workflows/build-iso-debian.yml/badge.svg)](https://github.com/Swatikantamishra8/AuralisOS/actions/workflows/build-iso-debian.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![KWoC 2026](https://img.shields.io/badge/KWoC-2026-1d76db.svg)](#kwoc-2026)
[![Discord](https://img.shields.io/badge/Discord-Join%20chat-5865F2.svg?logo=discord&logoColor=white)](https://discord.gg/FN86undGS3)

**[Architecture](#architectural-highlights)** · **[Phase 5](#phase-5-bare-metal-hardware-auto-tuner--windows-co-existence)** ·**[Screenshots](#screenshots)** · **[Quick Start](#build-pipeline--quick-start)** · **[Contributing](#contributing)** · **[KWoC 2026](#kwoc-2026)** · **[Discord](https://discord.gg/FN86undGS3)**

</div>

**AuralisOS** is an ultra-low-memory, multi-architecture execution platform based on Alpine Linux (x86_64, musl libc, OpenRC init). It boots in under 5 seconds, maintains an **idle memory footprint under 95 MB RAM with a full Wayland graphical desktop running**, routes binaries across four execution ecosystems (Windows PE, Android APK, Debian/Fedora Linux, and Apple macOS), and features a zero-repartitioning Windows loopback installer allowing it to co-exist inside a single `C:\AuralisOS\rootfs.img` file next to Windows.

> **Current base:** AuralisOS now builds on **Debian 13 (Trixie)** with glibc ([UX-25](ISSUES.md)). The Alpine Linux pipeline described in parts of this README is kept as the legacy build. New contributors should start with the Debian build in the [Quick Start](#build-pipeline--quick-start).

---

## Architectural Highlights

<p align="center"><img src="docs/images/architecture.png" alt="AuralisOS runtime: five layers from the kernel baseline to bare-metal tuning" width="100%"></p>

<details>
<summary><b>Text version of the runtime diagram</b></summary>

```
+-------------------------------------------------------------------------------------------------+
|                                        AURALISOS RUNTIME                                        |
+-------------------------------------------------------------------------------------------------+
|  Phase 5: Bare-Metal Auto-Tuner & Windows Co-Existence (Zero-Repartitioning)                   |
|  - auralis-hwdetect (OpenRC 'boot' service): inspects lspci -nn, exports optimal Wayland GPU    |
|    flags into /etc/profile.d/auralis-gpu.sh (Intel iHD/iris, AMD radeonsi, NVIDIA, llvmpipe).   |
|  - Wi-Fi Stack: iwd + dhcpcd with rfkill unblocking for instant Control Center wireless scans. |
|  - Custom mkinitfs 'ntfsloop' hook: mounts Windows NTFS C: partition with ntfs3 and boots from  |
|    \AuralisOS\rootfs.img via loopback (/dev/loop0) with zero disk repartitioning.               |
|  - Windows Installer (Auralis-Installer.exe): creates 24GB NTFS sparse file (FSCTL_SET_SPARSE),|
|    mounts ESP (mountvol X: /S), writes signed GRUB2 dual-boot entry, 1-click clean uninstall.   |
+-------------------------------------------------------------------------------------------------+
|  Phase 4: On-Demand Subsystem Hydration & Auralis Store                                         |
|  - auralis-store (Native GTK4 C application, Liquid Glass UI): Subsystem toggles & Catalog.    |
|  - auralis-hydrate: Privileged SquashFS download & loop-mount helper (/var/lib/auralis/).      |
|  - auralis-router v2.0: On double-clicking unhydrated apps, auto-prompts to download & activate  |
|    the required engine on the spot (GUI modal dialog via auralis-store --prompt or CLI).        |
+-------------------------------------------------------------------------------------------------+
|  Phase 3: Universal 4-World Binary Router & Idle Memory Reaper                                  |
|  - auralis-router (Zero-dependency Go static binary): PE, APK, deb/rpm, Mach-O/DMG routing.    |
|  - Kernel Integration: /etc/binfmt.d/auralis.conf registers PE (MZ) & Mach-O (\xcf\xfa\xed\xfe)|
|  - Desktop Integration: auralis-router.desktop associates all 6 MIME types for file pickers     |
|  - auralis-reaper (OpenRC daemon, 45s interval): detects zero active Wine/Waydroid windows via  |
|    Wayfire IPC, triggers 'wineserver -k' + 'waydroid session stop' + cache drop (echo 3 > RAM). |
+-------------------------------------------------------------------------------------------------+
|  Phase 2: "Liquid Glass" Wayland Desktop (<95MB RAM Idle with GUI)                              |
|  - Compositor: Wayfire with Dual-Kawase Blur, rounded window corners (12px), zoom animations.  |
|  - Seat Manager: seatd daemon running in 'boot' runlevel (zero systemd/elogind).                |
|  - Desktop Shell: auralis-shell (single native C binary, GTK4 + gtk4-layer-shell).             |
|  - Task Manager: auralis-taskmgr (single native C binary, GTK4, bound to <Ctrl><Shift><Esc>).   |
|  - Hypervisor Fallback: Auto-detects VirtualBox without 3D acceleration and sets                |
|    WLR_RENDERER_ALLOW_SOFTWARE=1 and Mesa llvmpipe software rasterizer.                         |
+-------------------------------------------------------------------------------------------------+
|  Kernel & Memory Baseline (Phase 1 Subsystems)                                                  |
|  - musl libc + OpenRC + eudev/kmod dynamic modalias driver loading.                             |
|  - zram-init: 150% physical RAM swap (zstd) + vm.swappiness=180.                                |
|  - Android binder.devices="binder,hwbinder,vndbinder" & binderfs auto-mount.                    |
+-------------------------------------------------------------------------------------------------+
```

</details>

### How one double-click reaches the right world

<p align="center"><img src="docs/images/router.png" alt="auralis-router sends Windows, Android, Linux and macOS apps to Wine, Waydroid, Distrobox and Darling" width="100%"></p>

---

## File Structure

<details>
<summary><b>Show the repository file tree</b></summary>

```
.
├── .github/                                # GitHub Actions workflows and contribution templates
│   ├── ISSUE_TEMPLATE/                     # Bug and feature request templates
│   ├── PULL_REQUEST_TEMPLATE.md            # Pull request checklist
│   └── workflows/                          # ISO build automation
│       ├── build-iso-debian.yml            # Debian live ISO build
│       └── build-iso.yml                   # Legacy Alpine ISO build
├── .gitignore                              # Ignore build outputs, scratch files and editor metadata
├── BRANDING.md                             # Liquid Glass visual identity, typography and CLI style
├── CONTRIBUTING.md                         # Development setup and contribution workflow
├── Dockerfile.builder                      # Legacy Alpine ISO builder and desktop toolchain
├── Dockerfile.builder.debian               # Debian 13 live-build container
├── ISSUES.md                               # History and status of UX issues
├── LICENSE                                 # MIT license
├── Makefile                                # Build, test and clean targets for ISOs and apps
├── PROJECT_STATUS.md                       # Architecture status report and roadmap
├── README.md                               # Project overview, architecture and build guide
├── build/                                  # ISO build configuration
│   └── debian/                             # Debian 13 (Trixie) live-build configuration
├── docs/                                   # Documentation assets
│   ├── KWOC_GUIDE.md                       # KWoC onboarding and contribution guide
│   └── images/                             # Diagrams and screenshots used in the README
├── genapkovl-auralis.sh                    # Legacy Alpine root filesystem overlay generator
├── installer/                              # Standalone installer tooling
│   └── windows/                            # Windows Loopback Co-Existence Installer
│       ├── Makefile                        # Windows PE executable build recipe
│       └── main.go                         # Sparse disk image creation and Windows boot registration
├── mkimg.auralis.sh                        # Legacy Alpine mkimage profile for the ISO
├── overlay/                                # Configuration and assets copied into the live system
│   ├── etc/                                # System and desktop configuration
│   │   ├── auralis/                        # AuralisOS application configuration
│   │   │   └── catalog.json                # Curated cross-platform application store catalog
│   │   ├── binfmt.d/                       # Executable format registrations
│   │   │   └── auralis.conf                # Kernel binfmt_misc PE (MZ) and Mach-O magic bytes registration
│   │   ├── init.d/                         # Legacy Alpine OpenRC services
│   │   │   ├── auralis-hwdetect            # Bare-Metal Hardware Auto-Tuner & Driver Optimizer service
│   │   │   └── auralis-reaper              # OpenRC service definition for auralis-reaper daemon
│   │   ├── mkinitfs/                       # Legacy Alpine initramfs configuration
│   │   │   └── features.d/                 # Legacy Alpine initramfs feature definitions
│   │   │       ├── ntfsloop.files          # Initramfs files list for Windows loopback boot
│   │   │       └── ntfsloop.modules        # Kernel storage & NTFS drivers (ntfs3, loop, nvme)
│   │   ├── wayfire/                        # Wayfire compositor configuration
│   │   │   └── wayfire.ini                 # Wayfire compositor configuration (Dual-Kawase blur, keybindings)
│   │   └── xdg/                            # Desktop-wide defaults
│   │       └── mimeapps.list               # Default MIME associations for auralis-router in file managers
│   └── usr/                                # System tools and shared assets
│       ├── bin/                            # System executables
│       │   └── auralis-reaper              # 45s idle memory reclamation supervisor daemon
│       ├── local/bin/                      # AuralisOS helper scripts
│       │   ├── auralis-hydrate             # Privileged SquashFS download & loop-mount helper script
│       │   ├── auralis-session             # Wayland session wrapper with VirtualBox software fallback
│       │   └── auralis-wallpaper           # Wallpaper selector script
│       └── share/                          # Desktop assets and integration files
│           ├── applications/               # Desktop launchers and MIME handler entries
│           ├── backgrounds/                # AuralisOS wallpapers
│           ├── icons/                      # Application icons for the hicolor theme
│           ├── mkinitfs/                   # Legacy Alpine initramfs hooks
│           │   └── hooks/                  # Legacy Alpine initramfs boot hooks
│           │       └── ntfsloop.sh         # Pre-root initramfs loopback mount hook
│           └── pixmaps/                    # Application icons in the shared pixmap directory
├── profiles/                               # Legacy Alpine ISO profile scripts
│   ├── genapkovl-auralis.sh                # Legacy Alpine root filesystem overlay generator
│   └── mkimg.auralis.sh                    # Legacy Alpine mkimage profile
├── scripts/                                # ISO build and QEMU test scripts
│   ├── build-in-wsl.sh                     # Legacy Alpine build wrapper for WSL
│   ├── build-iso-debian.sh                 # Debian live ISO build script
│   ├── build-iso.sh                        # Legacy Alpine ISO builder and post-processor
│   └── test-qemu.sh                        # QEMU live ISO test runner
└── src/                                    # AuralisOS desktop applications and binary router
    ├── README.md                           # Overview and build notes for native apps
    ├── auralis-dashboard/                  # C / GTK4 system telemetry dashboard
    ├── auralis-installer/                  # C / GTK4 graphical installer and shell backend
    ├── auralis-router/                     # Go router for binaries from multiple runtimes
    ├── auralis-shell/                      # C / GTK4 desktop shell with gtk4-layer-shell
    ├── auralis-store/                      # C / GTK4 app store and subsystem hydration
    ├── auralis-taskmgr/                    # C / GTK4 task manager
    └── auralis-welcome/                    # C / GTK4 first-boot welcome and onboarding app
```

</details>

---

## Phase 5: Bare-Metal Hardware Auto-Tuner & Windows Co-Existence

### 1. Bare-Metal Auto-Tuner (`auralis-hwdetect`)

<p align="center"><img src="docs/images/hwdetect.png" alt="auralis-hwdetect picks GPU settings for Intel, AMD, NVIDIA and VirtualBox" width="100%"></p>

An OpenRC service running in the `boot` runlevel (`/etc/init.d/auralis-hwdetect`):
- **GPU Profiling**: Scans `lspci -nn` for VGA/Display controllers:
  - **Intel GPU**: Sets `LIBVA_DRIVER_NAME=iHD` and `MESA_LOADER_DRIVER_OVERRIDE=iris` (or `i965`/`crocus` for legacy Gen 4-7 Intel) and `WLR_DRM_NO_ATOMIC=0`.
  - **AMD Radeon**: Sets `LIBVA_DRIVER_NAME=radeonsi`, `VDPAU_DRIVER=radeonsi`, `MESA_LOADER_DRIVER_OVERRIDE=radeonsi`, and `AMD_VULKAN_ICD=RADV`.
  - **NVIDIA GPU**: Enables proprietary `nvidia-drm` GBM backend or open Nouveau drivers with `WLR_NO_HARDWARE_CURSORS=1`.
  - **VirtualBox**: Detects `80ee:*` and enforces `WLR_RENDERER_ALLOW_SOFTWARE=1` with Mesa `llvmpipe`.
  - **Exports**: Persists variables into `/etc/profile.d/auralis-gpu.sh`.
- **Wi-Fi Subsystem (`iwd` + `dhcpcd`)**:
  - Detects wireless interfaces (PCI `0280` or USB Wi-Fi adapters).
  - Unblocks radio transmitters using `rfkill unblock wifi`.
  - Generates `/etc/iwd/main.conf` with `EnableNetworkConfiguration=true` so Wi-Fi networks scan and connect directly from the `auralis-shell` Control Center.

### 2. Windows NTFS Loopback Boot Hook (`ntfsloop`)

<p align="center"><img src="docs/images/ntfsloop.png" alt="The ntfsloop hook boots AuralisOS from rootfs.img on the Windows drive in six steps" width="100%"></p>

Eliminates the risk and complexity of repartitioning the Windows disk:
- **Kernel Drivers**: Uses high-performance `ntfs3` driver and `loop` driver.
- **Boot Hook**: `/usr/share/mkinitfs/hooks/ntfsloop.sh` runs inside the initramfs:
  - Scans all block devices (`blkid -t TYPE=ntfs`).
  - Mounts the Windows partition at `/media/host_windows`.
  - Probes for `\AuralisOS\rootfs.img` (or `/AuralisOS/rootfs.img`).
  - Binds to `/dev/loop0` (`losetup -P /dev/loop0 /media/host_windows/AuralisOS/rootfs.img`).
  - Mounts `/dev/loop0` as `/sysroot`, bind-mounts the Windows partition to `/media/windows_c` inside the new root, and switches root.

### 3. Windows Loopback Installer (`Auralis-Installer.exe`)

<p align="center"><img src="docs/images/installer.png" alt="Auralis-Installer.exe writes GRUB2 to the EFI partition and a sparse rootfs.img to C: without repartitioning" width="100%"></p>

Located in `installer/windows/`:
- **NTFS Sparse Allocation**: Creates `C:\AuralisOS\rootfs.img` as a **24 GB sparse file** using the Windows `FSCTL_SET_SPARSE` IOCTL. It takes <1 ms to create and consumes virtually 0 MB physical disk space on day one, growing only as files are written.
- **ESP Bootloader Deployment**:
  - Mounts the hidden EFI System Partition via `mountvol X: /S`.
  - Writes signed GRUB2 UEFI binary (`X:\EFI\AuralisOS\grubx64.efi`), `vmlinuz-lts`, and `initramfs-lts`.
  - Generates a dual-boot `grub.cfg` presenting "AuralisOS" and "Windows Boot Manager".
- **BCD Registration**: Registers an entry in the Windows Boot Configuration Data store (`bcdedit`), configuring a 5-second selection menu at boot.
- **1-Click Clean Uninstall**:
  - Deletes the BCD boot application GUID.
  - Mounts ESP and deletes `X:\EFI\AuralisOS`.
  - Deletes `C:\AuralisOS` and `rootfs.img`, restoring Windows boot defaults with zero residual files.

---
## Screenshots

Explore the AuralisOS desktop environment, system dashboard, terminal, and first-boot experience.

### Desktop Environment

<p align="center">   <img src="docs/images/screenshots/home.png" alt="AuralisOS desktop environment" width="100%"> </p>

### System Dashboard

<p align="center">   <img src="docs/images/screenshots/dashboard.png" alt="AuralisOS system monitoring dashboard" width="100%"> </p>

### Terminal

<p align="center">
<img src="docs/images/screenshots/terminal.png" alt="AuralisOS terminal" width="100%">
</p>

### Welcome Tour

<p align="center">   <img src="docs/images/screenshots/tour.png" alt="AuralisOS welcome and onboarding tour" width="100%"> </p>



## Build Pipeline & Quick Start

### Debian 13 (Trixie) build (current)

Requirements: Linux (or WSL2), `git`, `docker`, `make`, `qemu-system-x86_64` and about 15 GB of free disk space.

<p align="center"><img src="docs/images/build-debian.png" alt="Build pipeline: make builder-debian, make iso-debian, then test in QEMU" width="100%"></p>

**Step 1**

```bash
make builder-debian
```

Build the hermetic Debian builder container.

**Step 2**

```bash
make iso-debian
```

Build the Debian 13 live ISO → `dist/auralis-os-debian-x86_64.iso`

**Step 3**

```bash
bash scripts/test-qemu.sh dist/auralis-os-debian-x86_64.iso
```

Boot it in QEMU from the CD-ROM only (2048 MB RAM by default, no virtual disk). Use `make test-vm RAM=4096` to change the memory.

> **Safety:** always test in a virtual machine. Do not run the installer or `Auralis-Installer.exe` on your real machine while developing.

### Testing UEFI boot

Most modern computers start in UEFI mode. Install the OVMF firmware once (`sudo apt install ovmf` on Debian, Ubuntu or Mint), then:

```bash
make test-uefi              # Alpine VM ISO
make test-uefi ISO=debian   # Debian ISO
```

The same thing without `make`: `UEFI=1 bash scripts/test-qemu.sh debian`. The ISO boots from a virtual CD-ROM with no disk attached. It uses 2048 MB of RAM by default, like the other test targets; set `RAM=<MB>` to change it.

In VirtualBox, create a VM with no hard disk, tick **Enable EFI** under **Settings > System**, give it at least 2048 MB of RAM and attach the ISO as the optical drive.

### Legacy Alpine build

**Step 1**

```bash
make desktop-bins
```

Compile all native applications and Windows installer.

**Step 2**

```bash
make builder
```

Build the hermetic builder container.

**Step 3**

```bash
make iso-vm
```

Build the Slim VM ISO (<95MB RAM Idle with GUI, Store & 4-World Router).

**Step 4**

```bash
make test-vm
```

Boot inside QEMU with 2048 MB RAM (change it with `RAM=<MB>`, for example `make test-vm RAM=4096`).

**Step 5**

```bash
bash scripts/test-qemu.sh vm --vbox
```

Boot inside VirtualBox (verifies software rendering fallback).

**Step 6**

```bat
installer\windows\Auralis-Installer.exe --install
```

Windows Co-Existence: Run Auralis-Installer.exe as Administrator on Windows.

---


## Translations

The desktop apps use gettext. To add or improve a language, see [po/README.md](po/README.md). In short: `make -C po pot`, `make -C po new LANG_CODE=<code>`, fill in the `.po` file, and test with `make -C po mo` and `LANGUAGE=<code> AURALIS_LOCALEDIR=$PWD/po/build ./src/auralis-welcome/auralis-welcome`.

## Contributing

Contributions of all sizes are welcome: code, documentation, testing, icons and ideas.

- Read the **[Contributing Guide](CONTRIBUTING.md)** for setup, building, safe VM testing and the pull request checklist.
- New here? Pick an issue labelled [`good first issue`](https://github.com/Swatikantamishra8/AuralisOS/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22) and comment that you would like to work on it.
- The detailed backlog and design notes live in [ISSUES.md](ISSUES.md). The visual style is described in [BRANDING.md](BRANDING.md).

## Community

- **Chat, questions and help:** [AuralisOS Discord](https://discord.gg/FN86undGS3) (channels: `#help`, `#kwoc-2026`, `#dev`, `#announcements`)
- **Bugs and tasks:** [GitHub Issues](https://github.com/Swatikantamishra8/AuralisOS/issues)

## KWoC 2026

AuralisOS is participating in **[Kharagpur Winter of Code 2026](https://kwoc.kossiitkgp.org)** (10 December 2026 to 31 January 2027). Our goals for the program:

| Area | Goal | Level |
| --- | --- | --- |
| Developer experience | Clean build outputs, complete `make clean`, a `make test-debian` target, per-app docs | Easy |
| Code quality | ShellCheck CI for all build scripts | Moderate |
| Desktop | Wi-Fi network list in the Control Center ([#1](https://github.com/Swatikantamishra8/AuralisOS/issues/1)) | Moderate |
| App store | Download progress for subsystem hydration ([#2](https://github.com/Swatikantamishra8/AuralisOS/issues/2)) | Moderate |
| Virtual machines | Automatic resolution and clipboard in QEMU and VirtualBox ([#5](https://github.com/Swatikantamishra8/AuralisOS/issues/5)) | Moderate |
| Packaging | `.deb` packages for the AuralisOS apps ([#3](https://github.com/Swatikantamishra8/AuralisOS/issues/3)) | Advanced |

Issues open for KWoC participants carry the [`KWoC`](https://github.com/Swatikantamishra8/AuralisOS/issues?q=is%3Aissue+is%3Aopen+label%3AKWoC) label. Please ask in the [`#kwoc-2026` channel on Discord](https://discord.gg/FN86undGS3) or comment on the issue before starting larger work.

## License

AuralisOS is released under the [MIT License](LICENSE).

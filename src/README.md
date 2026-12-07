# AuralisOS Native Applications (`src/`)

All native user-space applications in AuralisOS are written in **C (GTK4)** or **Go** for minimal memory overhead (< 95 MB idle RAM for the full desktop).

## Applications Overview

| Directory | Binary | Language / Toolkit | Purpose |
| :--- | :--- | :--- | :--- |
| `auralis-shell/` | `auralis-shell` | C / GTK4 + `gtk4-layer-shell` | Translucent Liquid Glass bottom taskbar, Start Menu, Quick Settings, and RAM/clock tray |
| `auralis-store/` | `auralis-store` | C / GTK4 | On-demand Subsystem Hydrator (Wine, Waydroid, Distrobox, Darling) & curated App Store |
| `auralis-taskmgr/` | `auralis-taskmgr` | C / GTK4 | Real-time process & memory monitor reading `/proc/meminfo` and `/proc/[pid]/stat` |
| `auralis-dashboard/` | `auralis-dashboard` | C / GTK4 | System overview & hardware telemetry dashboard |
| `auralis-welcome/` | `auralis-welcome` | C / GTK4 | First-boot onboarding & Apprenticeship Tour |
| `auralis-installer/` | `auralis-installer` | C / GTK4 + `backend.sh` | Live Graphical Installer (Windows NTFS Loopback Dual-Boot & Native GPT/ext4) |
| `auralis-router/` | `auralis-router` | Go (static `CGO_ENABLED=0`) | Universal 4-World Binary Router (`.exe`/`.msi`, `.apk`, `.deb`/`.rpm`, `.dmg`/`.app`) |

## Building Individually

```bash
# Build all C + Go desktop binaries (uses Docker builder if not on Alpine)
make desktop-bins

# Build a single C application locally (requires gtk4.0-dev, gcc, make)
make -C src/auralis-shell
make -C src/auralis-shell clean

# Build the static Go binary router
make router-bin
```

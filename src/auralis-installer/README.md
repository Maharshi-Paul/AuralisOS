# Auralis Installer

The installer guides you through installing AuralisOS from a live session. It offers a Windows loopback option and a native disk installation.

## Build

With Make, a C compiler, pkg-config and GTK4 development files installed, run this from the repository root.

```sh
make -C src/auralis-installer all
```

## Main files

- [main.c](main.c) collects installation settings and starts the backend.
- [style.css](style.css) defines the GTK widget styles.
- [backend.sh](backend.sh) performs disk and system changes. Building the app does not run this script.
- [Makefile](Makefile) builds the GTK application.

See [ISSUES.md](../../ISSUES.md) for UX-08 to UX-11 and UX-27 (installer safeguards and deployment).

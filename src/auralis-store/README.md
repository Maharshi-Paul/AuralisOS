# Auralis Store

Browse the app catalog and search for software to install. The Store also manages the compatibility environments used to run apps from other platforms.

## Build

With Make, a C compiler, pkg-config and GTK4 development files installed, run this from the repository root.

```sh
make -C src/auralis-store all
```

## Main files

- [main.c](main.c) loads the catalog and handles subsystem controls.
- [style.css](style.css) defines the GTK widget styles.
- [Makefile](Makefile) builds the GTK application.

See [ISSUES.md](../../ISSUES.md) for UX-06, UX-07 and UX-18 (search and installation feedback).

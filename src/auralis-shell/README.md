# Auralis Shell

The bottom panel opens the Start menu and quick settings. It also shows the clock and memory usage.

## Build

With Make, a C compiler, pkg-config and GTK4 development files plus the gtk4-layer-shell development files installed, run this from the repository root.

```sh
make -C src/auralis-shell all
```

## Main files

- [main.c](main.c) builds the panel, menus and tray.
- [style.css](style.css) defines the GTK widget styles.
- [Makefile](Makefile) builds the GTK application.

See [ISSUES.md](../../ISSUES.md) for UX-01 to UX-03 (launcher and quick settings).

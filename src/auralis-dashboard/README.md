# Auralis Dashboard

The dashboard shows CPU load, RAM, disk space and compressed memory usage. It also offers shortcuts to apps and a wallpaper switcher.

## Build

With Make, a C compiler, pkg-config and GTK4 development files installed, run this from the repository root.

```sh
make -C src/auralis-dashboard all
```

## Main files

- [main.c](main.c) samples system statistics and refreshes the display.
- [style.css](style.css) defines the GTK widget styles.
- [Makefile](Makefile) builds the GTK application.

See [ISSUES.md](../../ISSUES.md) for UX-22 and UX-23 (telemetry and wallpapers).

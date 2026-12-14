# Auralis Welcome

The first-boot tour introduces the desktop and its keyboard shortcuts. Use the navigation buttons to step through the tour and finish setup.

## Build

With Make, a C compiler, pkg-config and GTK4 development files installed, run this from the repository root.

```sh
make -C src/auralis-welcome all
```

## Main files

- [main.c](main.c) creates the tour pages and handles navigation.
- [style.css](style.css) defines the GTK widget styles.
- [Makefile](Makefile) builds the GTK application.

See [ISSUES.md](../../ISSUES.md) for UX-16 (onboarding tour).

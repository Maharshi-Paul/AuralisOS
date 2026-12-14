# Auralis Task Manager

Task Manager lists running processes and shows memory usage. Select a process to inspect it or request termination.

## Build

With Make, a C compiler, pkg-config and GTK4 development files installed, run this from the repository root.

```sh
make -C src/auralis-taskmgr all
```

## Main files

- [main.c](main.c) reads Linux process data from `/proc` and updates the process list.
- [style.css](style.css) defines the GTK widget styles.
- [Makefile](Makefile) builds the GTK application.

See [ISSUES.md](../../ISSUES.md) for UX-04 and UX-05 (selection and process protection).

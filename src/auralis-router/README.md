# Auralis Binary Router

The router examines a file and selects a handler for its platform. For example, it routes Windows executables and Android packages to different compatibility environments.

## Build

With Make and Go installed, run this from the repository root.

```sh
make -C src/auralis-router static
```

## Main files

- [main.go](main.go) detects file types and dispatches them to the appropriate handler.
- [Makefile](Makefile) builds the static Linux amd64 binary.

See [ISSUES.md](../../ISSUES.md) for UX-24 (router icon).

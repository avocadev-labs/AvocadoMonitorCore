# CLAUDE.md — AvocadoMonitorCore

Shared Swift core of the Rytm, Octatrack and DLG monitor apps (see README.md). Plain `swiftc`, no SwiftPM.
Team rules come from the global `CLAUDE.md`. Coding guidelines: @~/private-projects/claude-infra/global/guidelines/swift.md

## Commands

| Task | Command |
|---|---|
| Gate (typecheck core alone) | `scripts/check.sh` (exit 0 = pass; no environment variables) |
| Land a branch | `scripts/land.sh <branch>` (gate, merge into main, push, remove branch + worktree) |

The gate only typechecks: the core has no machine, so it is linked and self-tested (`--self-test`) in each app repo.

## How apps consume it

- `git submodule add https://github.com/avocadev-labs/AvocadoMonitorCore Core` in the app repo.
- The app's `build.sh` lists `Core/*.swift` explicitly (copy `Core/MonitorMain.swift` to `main.swift`),
  plus its own machine files, and copies `Core/Fonts`, `Core/Buttons` into the bundle's Resources.
- Bump the core: commit here and land, then in the app `git submodule update --remote Core` and commit the new pointer.
- A fresh clone of an app repo needs `git clone --recurse-submodules` (or `git submodule update --init`).

## Conventions

- Core must name no machine type (Rytm/Octa/Deluge): machines plug in through `MonitorMachineRegistry.swift`.
- Host-neutral: `monitorDefaults`, `MonitorHost.resourceBundle`, never `UserDefaults.standard`/`Bundle.main`.
- New `.swift` file here: every app's `build.sh` must list it.

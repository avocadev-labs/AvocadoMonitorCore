# Decisions

## 2026-12-13: split the shared core out of USBInstrumentMonitor
Rytm, Octatrack and DLG become three repos so each has its own release, version and Avocado Sync
entry. The code they share (host, menu-bar app, MIDI clock, panel look, fonts, button sprites)
lives here once instead of being copied three times. Created with `git filter-repo` from
USBInstrumentMonitor so the shared files keep their history.

## 2026-12-13: consumed as a git submodule, not a Swift package
The apps build with plain `swiftc` (no Xcode project, no SwiftPM), so each app repo vendors this
repo as a submodule and adds its files to its explicit `swiftc` list. A submodule pins an exact
core commit per app, so a core change reaches an app only when that app moves its pointer.

## 2026-12-13: Buttons/ stays in the core
The MKII button sprites are listed as shared in the split plan, although only Rytm draws them today.

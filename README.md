# AvocadoMonitorCore

Shared Swift core of the Avocado USB instrument monitor apps (Rytm.app, Octatrack.app, DLG.app):
menu-bar status items and lanes (`Monitor.swift`), host abstraction (`MonitorHost.swift`), machine
registry and self-test runner, 24 PPQN MIDI clock, hardware key art, panel style and controls,
machine badge and Elektron logo, plus `Fonts/` (Elektron Pixel Font) and `Buttons/` (MKII sprites).

It names no machine: each app registers its machines through `MonitorMachineRegistry.swift`.
`MonitorMain.swift` is the app entry; app builds copy it to `main.swift`.

Not an app on its own. Use it as a submodule (see CLAUDE.md) and check it with `scripts/check.sh`.
Split from avocadev-labs/USBInstrumentMonitor with its history.

#!/bin/zsh
# Gate: typechecks the shared core on its own (no machine files). Warnings are not errors yet: Monitor.swift uses deprecated AVCaptureDevice APIs.
# Proves the core names no Rytm/Octa/Deluge type and is internally consistent. It does not link
# or run: the app repos build the core together with their machine and run --self-test there.
# Needs AvocadoLiveLoader (LiveDeviceLoader.swift); AVOCADO_LIVE_LOADER overrides its path.
set -uo pipefail
src=${0:A:h:h}
live_loader=${AVOCADO_LIVE_LOADER:-$HOME/github/AvocadoLiveLoader}
[[ -f $live_loader/Swift/LiveDeviceLoader.swift ]] || { echo "check: missing $live_loader/Swift/LiveDeviceLoader.swift"; exit 1 }
work=$(mktemp -d /private/tmp/monitor-core.XXXXXX)
trap 'rm -rf "$work"' EXIT
cp "$src/MonitorMain.swift" "$work/main.swift"
all=("$src"/*.swift); core=("$work/main.swift" "${(@)all:#*/MonitorMain.swift}" "$live_loader/Swift/LiveDeviceLoader.swift")
xcrun swiftc -typecheck "${core[@]}" -target arm64-apple-macosx13.0 \
  -module-cache-path /private/tmp/deluge-swift-cache >"$work/core.log" 2>&1
code=$?
errors=$(grep -c ' error: ' "$work/core.log")
echo "core typecheck: exit $code, $errors errors, ${#core} files"
(( code == 0 )) || { grep ' error: ' "$work/core.log" | head -n 20; exit 1 }

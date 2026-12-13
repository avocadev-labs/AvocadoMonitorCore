#!/bin/zsh
# Gate: typechecks the shared core on its own (no machine files). Warnings are not errors yet: Monitor.swift uses deprecated AVCaptureDevice APIs.
# Proves the core names no Rytm/Octa/Deluge type and is internally consistent. It does not link
# or run: the app repos build the core together with their machine and run --self-test there.
set -uo pipefail
src=${0:A:h:h}
work=$(mktemp -d /private/tmp/monitor-core.XXXXXX)
trap 'rm -rf "$work"' EXIT
cp "$src/MonitorMain.swift" "$work/main.swift"
all=("$src"/*.swift); core=("$work/main.swift" "${(@)all:#*/MonitorMain.swift}")
xcrun swiftc -typecheck "${core[@]}" -target arm64-apple-macosx13.0 \
  -module-cache-path /private/tmp/deluge-swift-cache >"$work/core.log" 2>&1
code=$?
errors=$(grep -c ' error: ' "$work/core.log")
echo "core typecheck: exit $code, $errors errors, ${#core} files"
(( code == 0 )) || { grep ' error: ' "$work/core.log" | head -n 20; exit 1 }

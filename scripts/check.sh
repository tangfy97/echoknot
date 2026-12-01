#!/bin/bash
# Generates the Xcode project and runs the iOS unit tests on an available iPhone simulator.
# Usage: scripts/check.sh
set -euo pipefail
cd "$(dirname "$0")/../ios/Echoknot"

command -v xcodegen >/dev/null || { echo "xcodegen is missing: brew install xcodegen" >&2; exit 1; }
xcodegen generate --spec project.yml --quiet

device=$(xcrun simctl list devices available -j | python3 -I -c '
import json, sys
devices = [d for runtime in json.load(sys.stdin)["devices"].values() for d in runtime]
phones = [d for d in devices if d["name"].startswith("iPhone")]
print(phones[0]["udid"] if phones else "")')
[ -n "$device" ] || { echo "No iPhone simulator is installed." >&2; exit 1; }

xcodebuild test \
  -project EchoknotIOS.xcodeproj \
  -scheme EchoknotIOS \
  -destination "id=$device" \
  -derivedDataPath "${DERIVED_DATA:-../../build/DerivedData}" \
  CODE_SIGNING_ALLOWED=NO \
  | grep -E "error:|Test Case .*failed|Executed [0-9]+ tests|\*\* TEST"

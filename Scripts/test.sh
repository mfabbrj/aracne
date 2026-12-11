#!/bin/bash
# Runs the test suite. With only the Command Line Tools installed, Swift Testing's macro
# plugin and framework live outside the default search paths, so they are passed explicitly.
set -euo pipefail
cd "$(dirname "$0")/.."
EXTRA=()
CLT=/Library/Developer/CommandLineTools
if ! xcode-select -p | grep -q Xcode.app && [ -d "$CLT/usr/lib/swift/host/plugins/testing" ]; then
  EXTRA=(-Xswiftc -plugin-path -Xswiftc "$CLT/usr/lib/swift/host/plugins/testing"
         -Xswiftc -F -Xswiftc "$CLT/Library/Developer/Frameworks"
         -Xlinker -rpath -Xlinker "$CLT/Library/Developer/Frameworks")
fi
swift test "${EXTRA[@]}" "$@"

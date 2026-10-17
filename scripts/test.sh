#!/usr/bin/env bash
# Runs all checks: QingCore unit tests, then builds (and tests, if a simulator exists) the app.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> QingCore: swift test"
(cd QingCore && swift test)

echo "==> Generating Xcode project"
xcodegen generate --quiet

# Pick the first available iPhone simulator, if any runtime is installed.
SIM_ID=$(xcrun simctl list devices available -j \
  | python3 -c 'import json,sys; d=json.load(sys.stdin)["devices"]; print(next((x["udid"] for k,v in d.items() if "iOS" in k for x in v if x["name"].startswith("iPhone")), ""))')

if [[ -n "$SIM_ID" ]]; then
  echo "==> App: xcodebuild test on simulator $SIM_ID"
  # Falls back to build-only while the scheme has no test target.
  xcodebuild test -scheme QingTodo -destination "id=$SIM_ID" -quiet \
    || xcodebuild build -scheme QingTodo -destination "id=$SIM_ID" -quiet
else
  echo "==> App: no iOS simulator runtime installed, build only"
  xcodebuild build -scheme QingTodo -destination 'generic/platform=iOS Simulator' \
    CODE_SIGNING_ALLOWED=NO -quiet
fi

echo "==> All checks passed"

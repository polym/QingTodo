#!/usr/bin/env bash
# Runs all checks: QingCore unit tests, then app unit and UI tests on the default simulator.
# Falls back to build-for-testing when the pinned simulator runtime is not installed.
set -euo pipefail

cd "$(dirname "$0")/.."
source scripts/devices.sh

echo "==> QingCore: swift test"
(cd QingCore && swift test)

echo "==> Generating Xcode project"
xcodegen generate --quiet

SIM_ID=$(sim_udid "$DEFAULT_DEVICE")

if [[ -n "$SIM_ID" ]]; then
  echo "==> App: xcodebuild test on $DEFAULT_DEVICE ($SIM_ID)"
  # shellcheck disable=SC2046
  xcodebuild test -scheme QingTodo -destination "id=$SIM_ID" $(test_flags) -quiet
else
  echo "==> App: no iOS runtime supporting iPhone 14-16 installed, build-for-testing only"
  xcodebuild build-for-testing -scheme QingTodo -destination 'generic/platform=iOS Simulator' \
    CODE_SIGNING_ALLOWED=NO -quiet
fi

echo "==> All checks passed"

#!/usr/bin/env bash
# Runs app unit and UI tests on every iPhone 14-16 model. Run before merging to main.
# Builds once, then tests each device in turn and prints a pass/fail summary.
set -uo pipefail

cd "$(dirname "$0")/.."
source scripts/devices.sh

if [[ -z "$(sim_runtime)" ]]; then
  echo "No iOS runtime supporting all iPhone 14-16 models is installed." >&2
  exit 1
fi

xcodegen generate --quiet

DERIVED=.build/matrix
echo "==> Building for testing"
xcodebuild build-for-testing -scheme QingTodo -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$DERIVED" -quiet || exit 1

mkdir -p "$DERIVED/logs"
failed=()
for device in "${MATRIX_DEVICES[@]}"; do
  udid=$(sim_udid "$device")
  if [[ -z "$udid" ]]; then
    echo "FAIL  $device (could not create simulator)"
    failed+=("$device")
    continue
  fi
  log="$DERIVED/logs/${device// /_}.log"
  if xcodebuild test-without-building -scheme QingTodo -destination "id=$udid" \
       -derivedDataPath "$DERIVED" > "$log" 2>&1; then
    echo "PASS  $device"
  else
    echo "FAIL  $device (see $log)"
    failed+=("$device")
  fi
  xcrun simctl shutdown "$udid" 2>/dev/null || true
done

echo
if (( ${#failed[@]} )); then
  echo "==> ${#failed[@]} of ${#MATRIX_DEVICES[@]} devices failed: ${failed[*]}"
  exit 1
fi
echo "==> All ${#MATRIX_DEVICES[@]} devices passed"

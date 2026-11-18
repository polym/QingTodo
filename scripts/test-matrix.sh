#!/usr/bin/env bash
# Runs app unit and UI tests on every device in MATRIX_DEVICES. Run before merging to main.
# Builds once, then tests all devices at the same time and prints a pass/fail summary.
set -uo pipefail

cd "$(dirname "$0")/.."
source scripts/devices.sh

if [[ -z "$(sim_runtime)" ]]; then
  echo "No iOS runtime supporting all matrix devices is installed." >&2
  exit 1
fi

xcodegen generate --quiet

DERIVED=.build/matrix
echo "==> Building for testing"
xcodebuild build-for-testing -scheme QingTodo -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$DERIVED" -quiet || exit 1

mkdir -p "$DERIVED/logs"
failed=()
pids=()
udids=()
for device in "${MATRIX_DEVICES[@]}"; do
  udid=$(sim_udid "$device")
  udids+=("$udid")
  if [[ -z "$udid" ]]; then
    pids+=("")
    continue
  fi
  log="$DERIVED/logs/${device// /_}.log"
  # shellcheck disable=SC2046
  xcodebuild test-without-building -scheme QingTodo -destination "id=$udid" \
    -derivedDataPath "$DERIVED" $(test_flags) > "$log" 2>&1 &
  pids+=("$!")
done

for i in "${!MATRIX_DEVICES[@]}"; do
  device="${MATRIX_DEVICES[$i]}"
  log="$DERIVED/logs/${device// /_}.log"
  if [[ -z "${pids[$i]}" ]]; then
    echo "FAIL  $device (could not create simulator)"
    failed+=("$device")
  elif wait "${pids[$i]}"; then
    echo "PASS  $device"
  else
    echo "FAIL  $device (see $log)"
    failed+=("$device")
  fi
  [[ -n "${udids[$i]}" ]] && xcrun simctl shutdown "${udids[$i]}" 2>/dev/null || true
done

echo
if (( ${#failed[@]} )); then
  echo "==> ${#failed[@]} of ${#MATRIX_DEVICES[@]} devices failed: ${failed[*]}"
  exit 1
fi
echo "==> All ${#MATRIX_DEVICES[@]} devices passed"

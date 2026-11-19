#!/usr/bin/env bash
# Runs app unit and UI tests on every device in MATRIX_DEVICES. Run before merging to main.
# Builds once, then tests each device in turn and prints a pass/fail summary.
#
# Resumes by device: a device that already passed on exactly this app code (see code_key)
# is skipped, so a run cut short only redoes what is left.
# `scripts/test-matrix.sh --fresh` ignores earlier passes and tests every device.
set -uo pipefail

cd "$(dirname "$0")/.."
source scripts/devices.sh

DERIVED=.build/matrix
PASSED="$DERIVED/passed"
if [[ "${1:-}" == "--fresh" ]]; then
  rm -rf "$PASSED"
fi

if [[ -z "$(sim_runtime)" ]]; then
  echo "No iOS runtime supporting all matrix devices is installed." >&2
  exit 1
fi

# What the passes are tied to: the committed App, QingCore and project.yml trees plus any
# uncommitted or untracked changes in them. Script and doc commits keep earlier passes.
CODE_PATHS=(App QingCore project.yml)
code_key() {
  {
    git rev-parse "${CODE_PATHS[@]/#/HEAD:}"
    git diff HEAD -- "${CODE_PATHS[@]}"
    git ls-files --others --exclude-standard -- "${CODE_PATHS[@]}" | while read -r f; do shasum "$f"; done
  } | shasum | cut -c1-12
}
KEY=$(code_key)
mkdir -p "$PASSED" "$DERIVED/logs"
stamp() { echo "$PASSED/$KEY-${1// /_}"; }

todo=()
for device in "${MATRIX_DEVICES[@]}"; do
  if [[ -e "$(stamp "$device")" ]]; then
    echo "SKIP  $device (already passed on $KEY)"
  else
    todo+=("$device")
  fi
done

if (( ${#todo[@]} == 0 )); then
  echo
  echo "==> All ${#MATRIX_DEVICES[@]} devices passed (nothing left to run; use --fresh to rerun)"
  exit 0
fi

xcodegen generate --quiet

echo "==> Building for testing"
xcodebuild build-for-testing -scheme QingTodo -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$DERIVED" -quiet || exit 1

failed=()
# ponytail: one device at a time. Running both at once on a 16 GB Mac slowed every test
# and turned most of them into timeouts.
for device in "${todo[@]}"; do
  udid=$(sim_udid "$device")
  if [[ -z "$udid" ]]; then
    echo "FAIL  $device (could not create simulator)"
    failed+=("$device")
    continue
  fi
  log="$DERIVED/logs/${device// /_}.log"
  # shellcheck disable=SC2046
  if xcodebuild test-without-building -scheme QingTodo -destination "id=$udid" \
       -derivedDataPath "$DERIVED" $(test_flags) > "$log" 2>&1; then
    echo "PASS  $device"
    touch "$(stamp "$device")"
  else
    echo "FAIL  $device (see $log)"
    failed+=("$device")
  fi
  xcrun simctl shutdown "$udid" 2>/dev/null || true
done

echo
if (( ${#failed[@]} )); then
  echo "==> ${#failed[@]} of ${#MATRIX_DEVICES[@]} devices failed: ${failed[*]} (rerun to retry only those)"
  exit 1
fi
echo "==> All ${#MATRIX_DEVICES[@]} devices passed"

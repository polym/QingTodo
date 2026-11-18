#!/usr/bin/env bash
# Shared simulator configuration. Source this file; do not run it directly.

# Device used by scripts/test.sh on every slice.
DEFAULT_DEVICE="iPhone 16 Pro"

# Devices used by scripts/test-matrix.sh: the two supported test devices.
MATRIX_DEVICES=("iPhone 14" "iPhone 16 Pro")

# Extra xcodebuild test flags. A failed test is retried once, so a one-off simulator hiccup
# does not fail the run; a real failure still fails twice.
# ponytail: no parallel clones. On a 16 GB / 10-core Mac, 3 clones of one simulator made the
# run slower (36 min vs 21) and broke app launches and keyboard focus. Set QT_TEST_WORKERS=N
# to try clones again on a bigger machine.
test_flags() {
  local workers="${QT_TEST_WORKERS:-1}"
  if (( workers > 1 )); then
    echo "-parallel-testing-enabled YES -parallel-testing-worker-count $workers"
  else
    echo "-parallel-testing-enabled NO"
  fi
  echo "-retry-tests-on-failure -test-iterations 2"
}

# Newest installed iOS runtime that supports every device in MATRIX_DEVICES, or empty.
# Runtimes that only support newer hardware (e.g. iOS 27.1 / iPhone Duo) are skipped.
sim_runtime() {
  xcrun simctl list runtimes -j | python3 -c '
import json, sys
wanted = set(sys.argv[1:])
best = None
for r in json.load(sys.stdin)["runtimes"]:
    if r.get("platform") != "iOS" or not r["isAvailable"]:
        continue
    supported = {d["name"] for d in r.get("supportedDeviceTypes", [])}
    if wanted <= supported:
        key = tuple(int(p) for p in r["version"].split("."))
        if best is None or key > best[0]:
            best = (key, r["identifier"])
print(best[1] if best else "")
' "${MATRIX_DEVICES[@]}"
}

# UDID of the simulator named "$1" on the selected runtime, creating it if needed.
# Prints nothing if the runtime is not installed.
sim_udid() {
  local name="$1" runtime udid
  runtime=$(sim_runtime)
  [[ -z "$runtime" ]] && return 0
  udid=$(xcrun simctl list devices -j | python3 -c '
import json, sys
name, runtime = sys.argv[1], sys.argv[2]
for d in json.load(sys.stdin)["devices"].get(runtime, []):
    if d["name"] == name and d["isAvailable"]:
        print(d["udid"]); break
' "$name" "$runtime")
  if [[ -z "$udid" ]]; then
    udid=$(xcrun simctl create "$name" "com.apple.CoreSimulator.SimDeviceType.${name// /-}" "$runtime")
  fi
  echo "$udid"
}

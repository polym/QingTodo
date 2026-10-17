#!/usr/bin/env bash
# Shared simulator configuration. Source this file; do not run it directly.

# Runtime used for app tests. iOS 27 only supports the newest hardware, so we pin iOS 26.
SIM_RUNTIME_PREFIX="com.apple.CoreSimulator.SimRuntime.iOS-26"

# Device used by scripts/test.sh on every slice.
DEFAULT_DEVICE="iPhone 16"

# Devices used by scripts/test-matrix.sh: every iPhone 14, 15 and 16 model.
MATRIX_DEVICES=(
  "iPhone 14" "iPhone 14 Plus" "iPhone 14 Pro" "iPhone 14 Pro Max"
  "iPhone 15" "iPhone 15 Plus" "iPhone 15 Pro" "iPhone 15 Pro Max"
  "iPhone 16" "iPhone 16 Plus" "iPhone 16 Pro" "iPhone 16 Pro Max" "iPhone 16e"
)

# Newest installed runtime matching SIM_RUNTIME_PREFIX, or empty.
sim_runtime() {
  xcrun simctl list runtimes -j | python3 -c '
import json, sys
prefix = sys.argv[1]
rs = [r["identifier"] for r in json.load(sys.stdin)["runtimes"]
      if r["identifier"].startswith(prefix) and r["isAvailable"]]
print(sorted(rs)[-1] if rs else "")
' "$SIM_RUNTIME_PREFIX"
}

# UDID of the simulator named "$1" on the pinned runtime, creating it if needed.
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

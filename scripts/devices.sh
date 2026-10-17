#!/usr/bin/env bash
# Shared simulator configuration. Source this file; do not run it directly.

# Device used by scripts/test.sh on every slice.
DEFAULT_DEVICE="iPhone 16"

# Devices used by scripts/test-matrix.sh: every iPhone 14, 15 and 16 model.
MATRIX_DEVICES=(
  "iPhone 14" "iPhone 14 Plus" "iPhone 14 Pro" "iPhone 14 Pro Max"
  "iPhone 15" "iPhone 15 Plus" "iPhone 15 Pro" "iPhone 15 Pro Max"
  "iPhone 16" "iPhone 16 Plus" "iPhone 16 Pro" "iPhone 16 Pro Max" "iPhone 16e"
)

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

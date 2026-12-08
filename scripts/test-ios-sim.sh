#!/usr/bin/env bash
# Cross-compile MoonBit packages for a Simulator slice and execute their test
# binaries inside a booted Simulator via `xcrun simctl spawn`.
#
# Usage:
#   ./scripts/test-ios-sim.sh [opraying/objc2/UIKit opraying/objc2/Foundation ...]
#   OBJC2_TARGET=tvos-sim ./scripts/test-ios-sim.sh opraying/objc2/TVServices
#
# OBJC2_TARGET: ios-sim (default) | tvos-sim | watchos-sim | visionos-sim.
# The Simulator is picked from the matching runtime: OBJC2_SIM_UDID, else a
# booted device, else a shutdown one (booted), else a new device is created
# on the newest available runtime of that platform.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

if [[ $# -eq 0 ]]; then
  PKGS=("opraying/objc2/UIKit")
else
  # Full package paths: `moon test -p Network` is a fuzzy match that also
  # builds CFNetwork / NetworkExtension / ThreadNetwork (and fails to link
  # packages whose framework this platform lacks).
  PKGS=()
  for p in "$@"; do
    case "${p}" in
      */*) PKGS+=("${p}") ;;
      *) PKGS+=("opraying/objc2/${p}") ;;
    esac
  done
fi

SIM_TARGET="${OBJC2_TARGET:-ios-sim}"
case "${SIM_TARGET}" in
  ios-sim|iphonesimulator|ios-simulator)
    SIM_TARGET="ios-sim"; SIM_OS="iOS"; SIM_PREFER="iPhone"; SIM_PLATFORM="7|IOSSIMULATOR" ;;
  tvos-sim|appletvsimulator|tvos-simulator)
    SIM_TARGET="tvos-sim"; SIM_OS="tvOS"; SIM_PREFER="Apple TV"; SIM_PLATFORM="8|TVOSSIMULATOR" ;;
  watchos-sim|watchsimulator|watchos-simulator)
    SIM_TARGET="watchos-sim"; SIM_OS="watchOS"; SIM_PREFER="Apple Watch"; SIM_PLATFORM="9|WATCHOSSIMULATOR" ;;
  visionos-sim|xrsimulator|visionos-simulator)
    SIM_TARGET="visionos-sim"; SIM_OS="xrOS"; SIM_PREFER="Apple Vision"; SIM_PLATFORM="12|XROS_SIMULATOR|VISIONOSSIMULATOR" ;;
  *)
    echo "error: test-ios-sim.sh: unsupported OBJC2_TARGET='${SIM_TARGET}' (want ios-sim|tvos-sim|watchos-sim|visionos-sim)" >&2
    exit 1 ;;
esac

TARGET_DIR="${OBJC2_SIM_TARGET_DIR:-${OBJC2_IOS_SIM_TARGET_DIR:-_build/${SIM_TARGET}}}"
export MOON_CC="${REPO_ROOT}/scripts/apple-cc/cc"
export OBJC2_TARGET="${SIM_TARGET}"

resolve_sim_udid() {
  if [[ -n "${OBJC2_SIM_UDID:-}" ]]; then
    echo "${OBJC2_SIM_UDID}"
    return 0
  fi
  python3 - "${SIM_OS}" "${SIM_PREFER}" <<'PY'
import json, subprocess, sys

os_name, prefer = sys.argv[1], sys.argv[2]
# Runtime identifiers: com.apple.CoreSimulator.SimRuntime.iOS-27-2, ...tvOS-..., ...watchOS-..., ...xrOS-...
key = f"SimRuntime.{os_name}-"

def run_json(*args):
    return json.loads(subprocess.check_output(["xcrun", "simctl", "list", *args, "-j"]))

data = run_json("devices", "available")
booted, preferred, other = [], [], []
for runtime, devs in data.get("devices", {}).items():
    if key not in runtime:
        continue
    for d in devs:
        if not d.get("isAvailable", False):
            continue
        if d.get("state", "") == "Booted":
            booted.append(d["udid"])
        elif prefer in d.get("name", ""):
            preferred.append(d["udid"])
        else:
            other.append(d["udid"])

def boot(udid):
    subprocess.check_call(["xcrun", "simctl", "boot", udid])
    # Wait until the device finished booting (spawn fails before that).
    subprocess.call(["xcrun", "simctl", "bootstatus", udid], stdout=subprocess.DEVNULL)
    return udid

if booted:
    print(booted[0])
elif preferred or other:
    print(boot((preferred or other)[0]))
else:
    # No device yet: create one on the newest runtime of this platform.
    runtimes = [
        r for r in run_json("runtimes").get("runtimes", [])
        if r.get("isAvailable") and key in r.get("identifier", "")
    ]
    if not runtimes:
        sys.exit(f"error: no {os_name} Simulator runtime installed "
                 f"(xcodebuild -downloadPlatform {os_name.replace('xrOS', 'visionOS')})")
    rt = sorted(runtimes, key=lambda r: [int(x) for x in r.get("version", "0").split(".") if x.isdigit()])[-1]
    types = rt.get("supportedDeviceTypes", [])
    pick = next((t for t in types if prefer in t.get("name", "")), types[0] if types else None)
    if pick is None:
        sys.exit(f"error: runtime {rt['identifier']} lists no device types")
    udid = subprocess.check_output([
        "xcrun", "simctl", "create", f"objc2 {pick['name']}", pick["identifier"], rt["identifier"],
    ], text=True).strip()
    print(boot(udid))
PY
}

SIM_UDID="$(resolve_sim_udid)"
echo "${SIM_TARGET}: using Simulator UDID=${SIM_UDID} MOON_CC=${MOON_CC}"

TOTAL_PASS=0
TOTAL_FAIL=0

for pkg in "${PKGS[@]}"; do
  rel_pkg="${pkg#opraying/objc2/}"
  rel_pkg="${rel_pkg#objc2/}"
  echo "==> Building ${pkg} for ${SIM_TARGET} (${TARGET_DIR})"
  build_out="$(moon test --build-only -p "${pkg}" --target native --target-dir "${TARGET_DIR}")"
  printf '%s\n' "${build_out}"

  # Resolve the exact artifact directory emitted by `moon test --build-only`
  # so a stale tree from an older `moon` layout is never executed.
  # `-p Network` also builds CFNetwork / NetworkExtension / ThreadNetwork:
  # take the artifact directory named after this package, not the first one.
  pkg_test_dir="$(python3 - "${build_out}" "${rel_pkg}" <<'PY'
import json, os, sys
want = sys.argv[2]
for line in reversed(sys.argv[1].splitlines()):
    line = line.strip()
    if not line.startswith("{"):
        continue
    try:
        obj = json.loads(line)
    except ValueError:
        continue
    paths = obj.get("artifacts_path")
    if isinstance(paths, list) and paths:
        dirs = [os.path.dirname(p) for p in paths]
        exact = [d for d in dirs if os.path.basename(d) == os.path.basename(want)]
        print(exact[0] if exact else dirs[0])
        break
PY
)"
  if [[ -z "${pkg_test_dir}" || ! -d "${pkg_test_dir}" ]]; then
    pkg_test_dir="${REPO_ROOT}/${TARGET_DIR}/native/debug/test/${rel_pkg}"
  fi
  if [[ ! -d "${pkg_test_dir}" ]]; then
    pkg_test_dir="${REPO_ROOT}/${TARGET_DIR}/native/debug/test/${pkg}"
  fi
  ran_suite=0
  for kind in internal whitebox blackbox; do
    driver="${pkg_test_dir}/__generated_driver_for_${kind}_test.mbt"
    exe="${pkg_test_dir}/${rel_pkg}.${kind}_test.exe"
    if [[ ! -f "${driver}" || ! -x "${exe}" ]]; then
      continue
    fi
    if ! otool -l "${exe}" | grep -Eq "platform (${SIM_PLATFORM})\$"; then
      echo "error: ${exe} is not a ${SIM_TARGET} Mach-O binary (platform ${SIM_PLATFORM})" >&2
      exit 1
    fi
    spec_and_names="$(python3 - "${driver}" <<'PY'
import json, re, sys

text = open(sys.argv[1], encoding="utf-8").read()
# Extract file -> test indices and names from MoonBit generated test maps.
file_entries = {}
# Test names may contain braces (`{?=[3C]}`): slice per file key instead of
# matching a brace-free body.
keys = list(re.finditer(r'"([^"]+\.mbt)"\s*:\s*\{', text))
for i, m in enumerate(keys):
    fname = m.group(1)
    body = text[m.end(): keys[i + 1].start() if i + 1 < len(keys) else len(text)]
    items = re.findall(r'(\d+)\s*:\s*\([^,]+,\s*\["((?:\\.|[^"\\])*)"\]\)', body)
    if items:
        bucket = file_entries.setdefault(fname, {})
        for idx_s, tname in items:
            bucket[int(idx_s)] = bytes(tname, "utf-8").decode("unicode_escape")

specs = []
meta = {}
for fname, bucket in file_entries.items():
    count = max(bucket.keys()) + 1
    specs.append(f"{fname}:0-{count}")
    meta[fname] = {str(k): v for k, v in bucket.items()}

print(json.dumps({"spec": "/".join(specs), "meta": meta}))
PY
)"
    spec="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["spec"])' "${spec_and_names}")"
    if [[ -z "${spec}" ]]; then
      continue
    fi
    ran_suite=1
    set +e
    # stdout only: CF / os_log diagnostics on stderr would interleave with
    # the result blocks. stderr is shown when the process fails.
    err_file="$(mktemp)"
    raw_out="$(xcrun simctl spawn "${SIM_UDID}" "${exe}" "${spec}" 2>"${err_file}")"
    rc=$?
    if [[ "${rc}" != 0 ]]; then
      raw_out="${raw_out}
$(cat "${err_file}")"
    fi
    rm -f "${err_file}"
    set -e
    summary="$(python3 - "${pkg}" "${rc}" "${spec_and_names}" "${raw_out}" <<'PY'
import json, re, sys

pkg = sys.argv[1]
rc = int(sys.argv[2])
meta = json.loads(sys.argv[3])["meta"]
raw = sys.argv[4]

blocks = re.findall(
    r"----- BEGIN MOON TEST RESULT -----\r?\n(.*?)\r?\n----- END MOON TEST RESULT -----",
    raw,
    re.S,
)
passed = 0
failed = 0
for b in blocks:
    try:
        obj = json.loads(b)
    except ValueError:
        # stdout/stderr of the test (NSLog, os_log) can interleave with
        # the result block; count it as a failure and show it.
        print(f"[{pkg}] unparsable result block:\n{b}")
        failed += 1
        continue
    if obj.get("type") != "result":
        continue
    fname = obj.get("file", "")
    idx = str(obj.get("index", ""))
    msg = obj.get("message", "")
    tname = meta.get(fname, {}).get(idx, f"#{idx}")
    if msg == "" or msg == "skipped test":
        print(f"[{pkg}] test {fname}:{idx} (\"{tname}\") ok")
        passed += 1
    else:
        print(f"[{pkg}] test {fname}:{idx} (\"{tname}\") FAILED:\n{msg}")
        failed += 1

# Tests that skip on this platform say so on stdout (`skip: <reason>`).
for line in raw.splitlines():
    if line.startswith("skip:"):
        print(f"[{pkg}] {line}")

if rc != 0:
    print(f"[{pkg}] process exited with code {rc}:\n{raw}")
    if failed == 0:
        failed = 1

print(f"__SUMMARY__ {passed} {failed}")
PY
)"
    echo "${summary}" | grep -v '^__SUMMARY__ ' || true
    counts="$(echo "${summary}" | awk '/^__SUMMARY__ / { print $2, $3 }')"
    p_cnt="${counts%% *}"
    f_cnt="${counts##* }"
    TOTAL_PASS=$((TOTAL_PASS + p_cnt))
    TOTAL_FAIL=$((TOTAL_FAIL + f_cnt))
  done
  if [[ "${ran_suite}" -eq 0 ]]; then
    if ls "${pkg_test_dir}"/__generated_driver_for_*_test.mbt >/dev/null 2>&1; then
      echo "error: ${pkg}: test driver present but no tests discovered" >&2
      TOTAL_FAIL=$((TOTAL_FAIL + 1))
    else
      echo "warn: ${pkg}: no tests found"
    fi
  fi
done

echo "${SIM_TARGET} total: passed=${TOTAL_PASS} failed=${TOTAL_FAIL}"
if [[ "${TOTAL_FAIL}" -ne 0 ]]; then
  exit 1
fi
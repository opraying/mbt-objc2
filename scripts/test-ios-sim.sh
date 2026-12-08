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
  node "${SCRIPT_DIR}/lib/sim-udid.mjs" "${SIM_OS}" "${SIM_PREFER}"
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
  pkg_test_dir="$(node "${SCRIPT_DIR}/lib/sim-test.mjs" artifact-dir "${build_out}" "${rel_pkg}")"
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
    spec_and_names="$(node "${SCRIPT_DIR}/lib/sim-test.mjs" driver "${driver}")"
    spec="$(node "${SCRIPT_DIR}/lib/sim-test.mjs" spec "${spec_and_names}")"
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
    summary="$(node "${SCRIPT_DIR}/lib/sim-test.mjs" summary "${pkg}" "${rc}" "${spec_and_names}" "${raw_out}")"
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
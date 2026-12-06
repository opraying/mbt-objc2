#!/usr/bin/env bash
# PR / release gate for opraying/objc2.
# Default (fast host gate — no simulators or sanitizers):
#   1. ./scripts/check-tree.sh
#   1b. node ./scripts/check-c-extern-abi.mjs
#   2. ./scripts/objc2-build.sh test (host unit tests)
#   3. ./scripts/objc2-build.sh check --target macos (ONE moon process)
#   4. examples/hello (objc2-build.sh run: built at the deployment floor)
#
# Opt-in Apple extras:
#   --apple     native stubs compile, min-OS check, tier-1/2 macOS tests, Mac
#               Catalyst tests, tvOS/visionOS Simulator link, and iOS/tvOS/
#               watchOS/visionOS Simulator runs
#   --no-sim    skip booted Simulator runs when --apple is enabled
#   --sanitize  run ASan + TSan (./scripts/sanitize.sh)
#   --all       enable both --apple and --sanitize
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

RUN_APPLE=0
RUN_SANITIZE=0
NO_SIM=0

for arg in "$@"; do
  case "${arg}" in
    --apple) RUN_APPLE=1 ;;
    --sanitize) RUN_SANITIZE=1 ;;
    --all) RUN_APPLE=1; RUN_SANITIZE=1 ;;
    --no-sim) NO_SIM=1 ;;
    -h|--help)
      sed -n '2,15p' "$0"
      exit 0
      ;;
    *)
      echo "ci.sh: unknown arg '${arg}'" >&2
      exit 1
      ;;
  esac
done

MAC_PKGS=(Objc2Encode Objc2Tools Objc2Runtime Foundation CoreFoundation Dispatch Sqlite3 AppKit UIKit WebKit
  QuartzCore Metal SceneKit SpriteKit GameKit AudioToolbox AVFoundation MapKit IntentsUI PassKit
  GameplayKit ModelIO CoreMIDI CoreGraphics CoreText CoreVideo IOSurface Security Network)
SIM_PKGS=(Objc2Runtime Foundation CoreFoundation Dispatch Sqlite3 CoreGraphics CoreText CoreVideo IOSurface UIKit WebKit QuartzCore Metal SceneKit SpriteKit
  GameKit AudioToolbox AVFoundation Security Network MapKit GameplayKit ModelIO CoreMIDI)
TV_SIM_PKGS=(Objc2Runtime Foundation Sqlite3 AudioToolbox Security Network UIKit TVServices TVUIKit TVMLKit DeviceDiscoveryUI)
WATCH_SIM_PKGS=(Objc2Runtime Foundation Sqlite3 Security Network WatchKit)
VISION_SIM_PKGS=(Objc2Runtime Foundation CoreFoundation Dispatch Sqlite3 AudioToolbox AVFoundation Security Network UIKit)

fail=0

echo "==> 1. check-tree"
./scripts/check-tree.sh || fail=1

echo "==> 1b. check-c-extern-abi"
node ./scripts/check-c-extern-abi.mjs || fail=1

echo "==> 1c. check-mbt-idioms"
node ./scripts/check-mbt-idioms.mjs || fail=1

echo "==> 1d. moonfmt (tracked MoonBit sources)"
./scripts/check-fmt.sh || fail=1

echo "==> 2. host unit tests"
./scripts/objc2-build.sh test || fail=1

echo "==> 3. whole-module moon check (one moon process)"
./scripts/objc2-build.sh check --target macos || fail=1

API_BASELINE_DIR="${OBJC2_API_BASELINE:-}"
if [[ -z "${API_BASELINE_DIR}" ]]; then
  BASELINE_PARENT="${PWD}/../../mbt-platforms/api-baselines/objc2"
  if [[ -d "${BASELINE_PARENT}" ]]; then
    API_BASELINE_DIR="$(ls -1d "${BASELINE_PARENT}"/*/ 2>/dev/null | sort -V | tail -n 1 || true)"
    API_BASELINE_DIR="${API_BASELINE_DIR%/}"
  fi
fi
if [[ -n "${API_BASELINE_DIR}" && -d "${API_BASELINE_DIR}" ]]; then
  echo "==> 3b. api-snapshot diff (${API_BASELINE_DIR})"
  ./scripts/api-snapshot.sh diff "${API_BASELINE_DIR}" || fail=1
fi

echo "==> 4. examples/hello"
./scripts/objc2-build.sh run examples/hello >/dev/null || fail=1

if [[ "${RUN_SANITIZE}" -eq 1 ]]; then
  echo "==> ASan + TSan (tier-1 packages)"
  ./scripts/sanitize.sh || fail=1
fi

if [[ "${RUN_APPLE}" -eq 1 ]]; then
  echo "==> native stubs compile (macOS, iOS, iOS/tvOS/visionOS/watchOS Simulator, Mac Catalyst)"
  ./scripts/check-stubs.sh macos ios ios-sim tvos-sim visionos-sim watchos-sim maccatalyst || fail=1

  echo "==> deployment floor (scripts/min-os.env): unguarded APIs, guards, binary minos"
  ./scripts/check-min-os.sh || fail=1

  echo "==> macOS tier-1/2 tests"
  ./scripts/objc2-build.sh test --target macos "${MAC_PKGS[@]}" || fail=1

  # Mac Catalyst binaries run on the host; tvOS / visionOS Simulator are link-only
  # (no simulator runtime required).
  CAT_PKGS=(Objc2Runtime Foundation CoreFoundation Dispatch Sqlite3 AudioToolbox AVFoundation Security Network UIKit)
  LINK_PKGS=(Objc2Runtime Foundation CoreFoundation Dispatch Sqlite3 CoreGraphics QuartzCore Metal AudioToolbox AVFoundation Security Network UIKit)
  echo "==> Mac Catalyst tests"
  ./scripts/objc2-build.sh test --target maccatalyst "${CAT_PKGS[@]}" || fail=1

  echo "==> tvOS / visionOS Simulator link"
  for t in tvos-sim visionos-sim; do
    if ./scripts/objc2-build.sh test --target "${t}" --build-only "${LINK_PKGS[@]}"; then
      echo "$t: ${#LINK_PKGS[@]} packages linked"
    else
      echo "$t: LINK FAIL"
      fail=1
    fi
  done

  if [[ "${NO_SIM}" -eq 0 ]]; then
    echo "==> iOS Simulator"
    ./scripts/objc2-build.sh test --target ios-sim "${SIM_PKGS[@]}" | grep -E 'total|FAILED' || fail=1
    runtimes="$(xcrun simctl list runtimes 2>/dev/null || true)"
    if echo "${runtimes}" | grep -q "SimRuntime.tvOS-"; then
      echo "==> tvOS Simulator"
      ./scripts/objc2-build.sh test --target tvos-sim "${TV_SIM_PKGS[@]}" | grep -E 'total|FAILED' || fail=1
    fi
    if echo "${runtimes}" | grep -q "SimRuntime.watchOS-"; then
      echo "==> watchOS Simulator"
      ./scripts/objc2-build.sh test --target watchos-sim "${WATCH_SIM_PKGS[@]}" | grep -E 'total|FAILED' || fail=1
    fi
    if echo "${runtimes}" | grep -q "SimRuntime.xrOS-"; then
      echo "==> visionOS Simulator"
      ./scripts/objc2-build.sh test --target visionos-sim "${VISION_SIM_PKGS[@]}" | grep -E 'total|FAILED' || fail=1
    fi
  fi
fi

exit "${fail}"
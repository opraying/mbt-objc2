#!/usr/bin/env bash
# Release gate: translator tests, every package type-checks, macOS tests for
# the tier-1/2 set, and the same set inside an iOS Simulator.
# Usage: ./scripts/ci.sh [--no-sim]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

MAC_PKGS=(Objc2Encode Objc2Tools Objc2Runtime Foundation CoreFoundation Dispatch AppKit UIKit WebKit
  QuartzCore Metal SceneKit SpriteKit GameKit AudioToolbox MapKit IntentsUI PassKit
  GameplayKit ModelIO CoreMIDI CoreGraphics CoreText CoreVideo IOSurface)
SIM_PKGS=(Objc2Runtime Foundation CoreFoundation Dispatch CoreGraphics CoreText CoreVideo IOSurface UIKit WebKit QuartzCore Metal SceneKit SpriteKit
  GameKit AudioToolbox MapKit GameplayKit ModelIO CoreMIDI)
TV_SIM_PKGS=(Foundation UIKit TVServices TVUIKit TVMLKit DeviceDiscoveryUI)
WATCH_SIM_PKGS=(Foundation WatchKit)

echo "==> check-tree"
./scripts/check-tree.sh
echo "==> check (all packages)"
./scripts/objc2-build.sh check --target macos
echo "==> native stubs compile (macOS, iOS/tvOS/visionOS Simulator, Mac Catalyst)"
fail_stubs=0
./scripts/check-stubs.sh macos ios-sim tvos-sim visionos-sim maccatalyst || fail_stubs=1

fail=0
for p in "${MAC_PKGS[@]}"; do
  out="$(moon test -p "opraying/objc2/${p}" --target native 2>&1 || true)"
  line="$(echo "${out}" | grep -E 'Total tests' | tail -1)"
  echo "macos ${p}: ${line:-ERROR}"
  if [[ -z "${line}" || "${line}" != *"failed: 0."* ]]; then
    echo "${out}" | tail -20
    fail=1
  fi
done
moon run examples/hello --target native >/dev/null || fail=1
echo "==> ASan + TSan (tier-1 packages)"
./scripts/sanitize.sh || fail=1

# Mac Catalyst binaries run on the host; tvOS / visionOS Simulator are link-only
# (no simulator runtime required).
CAT_PKGS=(Objc2Runtime Foundation CoreFoundation Dispatch)
LINK_PKGS=(Objc2Runtime Foundation CoreFoundation Dispatch CoreGraphics QuartzCore Metal UIKit)
echo "==> Mac Catalyst tests"
for p in "${CAT_PKGS[@]}"; do
  out="$(OBJC2_TARGET=maccatalyst MOON_CC="$PWD/scripts/apple-cc/cc" \
    moon test -p "opraying/objc2/${p}" --target native --target-dir _build/maccatalyst 2>&1 || true)"
  line="$(echo "${out}" | grep -E 'Total tests' | tail -1)"
  echo "maccatalyst ${p}: ${line:-ERROR}"
  [[ -z "${line}" || "${line}" != *"failed: 0."* ]] && { echo "${out}" | tail -20; fail=1; }
done
echo "==> tvOS / visionOS Simulator link"
for t in tvos-sim visionos-sim; do
  for p in "${LINK_PKGS[@]}"; do
    out="$(OBJC2_TARGET=$t MOON_CC="$PWD/scripts/apple-cc/cc" \
      moon test --build-only -p "opraying/objc2/${p}" --target native --target-dir "_build/$t" 2>&1 || true)"
    if ! echo "${out}" | grep -q artifacts_path; then
      echo "$t ${p}: LINK FAIL"; echo "${out}" | grep -E 'error|Undefined' | head -10; fail=1
    fi
  done
  echo "$t: ${#LINK_PKGS[@]} packages linked"
done

if [[ "${1:-}" != "--no-sim" ]]; then
  echo "==> iOS Simulator"
  ./scripts/objc2-build.sh test --target ios-sim "${SIM_PKGS[@]}" | grep -E 'total|FAILED' || fail=1
  # tvOS / watchOS Simulator runs when the runtime is installed
  # (xcodebuild -downloadPlatform tvOS|watchOS); otherwise link-only above.
  runtimes="$(xcrun simctl list runtimes 2>/dev/null || true)"
  if echo "${runtimes}" | grep -q "SimRuntime.tvOS-"; then
    echo "==> tvOS Simulator"
    ./scripts/objc2-build.sh test --target tvos-sim "${TV_SIM_PKGS[@]}" | grep -E 'total|FAILED' || fail=1
  fi
  if echo "${runtimes}" | grep -q "SimRuntime.watchOS-"; then
    echo "==> watchOS Simulator"
    ./scripts/objc2-build.sh test --target watchos-sim "${WATCH_SIM_PKGS[@]}" | grep -E 'total|FAILED' || fail=1
  fi
fi
[[ "${fail_stubs}" == 1 ]] && fail=1
exit "${fail}"

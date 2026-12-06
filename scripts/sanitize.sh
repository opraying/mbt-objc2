#!/usr/bin/env bash
# Run package tests under ASan and TSan (macOS host). Separate target dirs.
# Usage: ./scripts/sanitize.sh [pkg ...]   (default: the tier-1 packages)
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
pkgs=("$@")
[[ ${#pkgs[@]} -eq 0 ]] && pkgs=(Objc2Runtime CoreFoundation Foundation Dispatch Sqlite3 CoreGraphics QuartzCore CoreText CoreVideo IOSurface Metal AppKit UIKit CoreAudio AudioToolbox AVFoundation CoreServices ScreenCaptureKit Network Security ApplicationServices CoreLocation Darwin IOKit)
# Bound each run: a test waiting on a callback that never comes must fail,
# not hang the gate (OBJC2_SANITIZE_TIMEOUT seconds, default 900).
limit=()
if command -v timeout >/dev/null 2>&1; then
  limit=(timeout -k 10 "${OBJC2_SANITIZE_TIMEOUT:-900}")
fi
fail=0
for san in address thread; do
  for p in "${pkgs[@]}"; do
    out="$(OBJC2_SANITIZE=$san MOON_CC="$PWD/scripts/sanitize-cc/cc" \
      ${limit[@]+"${limit[@]}"} moon test -p "opraying/objc2/$p" --target native --target-dir "_build/san-$san" 2>&1)"
    [[ $? -eq 124 ]] && out+=$'\n'"timed out after ${OBJC2_SANITIZE_TIMEOUT:-900}s"
    total="$(echo "$out" | grep -E 'Total tests' | tail -1)"
    reports="$(echo "$out" | grep -cE 'WARNING: ThreadSanitizer|ERROR: AddressSanitizer')"
    echo "$san $p: ${total:-ERROR} reports=${reports}"
    if [[ -z "$total" || "$total" != *"failed: 0."* || "$reports" != 0 ]]; then
      echo "$out" | grep -E -A25 'WARNING: ThreadSanitizer|ERROR: AddressSanitizer|timed out after|Failure\(|Error:|FAILED' | head -60
      fail=1
    fi
  done
done
exit "$fail"

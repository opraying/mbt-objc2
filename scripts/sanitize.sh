#!/usr/bin/env bash
# Run package tests under ASan and TSan (macOS host). Separate target dirs.
# Usage: ./scripts/sanitize.sh [pkg ...]   (default: the tier-1 packages)
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
pkgs=("$@")
[[ ${#pkgs[@]} -eq 0 ]] && pkgs=(Objc2Runtime CoreFoundation Foundation Dispatch CoreGraphics QuartzCore CoreText CoreVideo IOSurface Metal)
fail=0
for san in address thread; do
  for p in "${pkgs[@]}"; do
    out="$(OBJC2_SANITIZE=$san MOON_CC="$PWD/scripts/sanitize-cc/cc" \
      moon test -p "opraying/objc2/$p" --target native --target-dir "_build/san-$san" 2>&1)"
    total="$(echo "$out" | grep -E 'Total tests' | tail -1)"
    reports="$(echo "$out" | grep -cE 'WARNING: ThreadSanitizer|ERROR: AddressSanitizer')"
    echo "$san $p: ${total:-ERROR} reports=${reports}"
    if [[ -z "$total" || "$total" != *"failed: 0."* || "$reports" != 0 ]]; then
      echo "$out" | grep -E -A25 'WARNING: ThreadSanitizer|ERROR: AddressSanitizer' | head -60
      fail=1
    fi
  done
done
exit "$fail"

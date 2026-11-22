#!/usr/bin/env bash
# Compile every package's native-stub .m/.c (-fsyntax-only) for each target
# (default: macos ios-sim). `moon check` type-checks MoonBit only; a broken generated
# stub in a package without tests would otherwise ship unnoticed.
# Usage: ./scripts/check-stubs.sh [macos|ios-sim|tvos-sim|visionos-sim|watchos-sim|maccatalyst ...]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

MOON_INC="$(cd "$(dirname "$(command -v moon)")/../include" && pwd)"
targets=("$@")
[[ ${#targets[@]} -eq 0 ]] && targets=(macos ios-sim)

# Exactly the files each package lists under "native-stub" in moon.pkg.
stubs=()
while IFS= read -r f; do stubs+=("$f"); done < <(python3 - <<'PY'
import glob, os, re
for pkg in sorted(glob.glob('*/moon.pkg')):
    d = os.path.dirname(pkg)
    if d in ('Objc2Tools', 'Objc2Encode'):
        continue
    m = re.search(r'"native-stub"\s*:\s*\[([^\]]*)\]', open(pkg).read())
    if m:
        for name in re.findall(r'"([^"]+)"', m.group(1)):
            print(os.path.join(d, name))
PY
)

# shellcheck source=min-os.env
source scripts/min-os.env

fail=0
for t in "${targets[@]}"; do
  case "$t" in
    macos) sdk=macosx; triple=arm64-apple-macos${OBJC2_MIN_MACOS} ;;
    ios-sim) sdk=iphonesimulator; triple=arm64-apple-ios${OBJC2_MIN_IOS}-simulator ;;
    tvos-sim) sdk=appletvsimulator; triple=arm64-apple-tvos${OBJC2_MIN_TVOS}-simulator ;;
    visionos-sim) sdk=xrsimulator; triple=arm64-apple-xros${OBJC2_MIN_VISIONOS}-simulator ;;
    watchos-sim) sdk=watchsimulator; triple=arm64-apple-watchos${OBJC2_MIN_WATCHOS}-simulator ;;
    maccatalyst) sdk=macosx; triple=arm64-apple-ios${OBJC2_MIN_MACCATALYST}-macabi ;;
    *) echo "unknown target $t" >&2; exit 2 ;;
  esac
  sysroot="$(xcrun --sdk "$sdk" --show-sdk-path)"
  log="$(mktemp)"
  printf '%s\n' "${stubs[@]}" | xargs -P 8 -I{} sh -c \
    'xcrun clang -fsyntax-only -target "$1" -isysroot "$2" -I"$3" -IObjc2Runtime -Wno-everything "$4" 2>&1 || echo "STUBFAIL $4"' \
    _ "$triple" "$sysroot" "$MOON_INC" {} >"$log"
  n="$(grep -c '^STUBFAIL' "$log" || true)"
  echo "stubs $t: ${#stubs[@]} files, ${n} failed"
  if [[ "$n" != "0" ]]; then
    grep -E 'error:|^STUBFAIL' "$log" | head -40
    fail=1
  fi
  rm -f "$log"
done
exit "$fail"
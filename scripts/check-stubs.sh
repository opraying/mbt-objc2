#!/usr/bin/env bash
# Compile every package's native-stub .m/.c (-fsyntax-only) for each target
# (default: macos ios ios-sim tvos-sim visionos-sim watchos-sim maccatalyst).
# `moon check` type-checks MoonBit only; a broken generated or hand-written
# stub in a package without tests would otherwise ship unnoticed.
# Hand-written .c/.m stubs are checked with `-Wunguarded-availability` and
# `-Wavailability` promoted to errors so unavailable SDK APIs fail fast.
# Usage: ./scripts/check-stubs.sh [macos|ios|ios-sim|tvos|tvos-sim|visionos|visionos-sim|watchos|watchos-sim|maccatalyst ...]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

MOON_BIN_DIR="$(dirname "$(command -v moon)")"
if [[ -d "${MOON_BIN_DIR}/../include" ]]; then
  MOON_INC="$(cd "${MOON_BIN_DIR}/../include" && pwd)"
elif [[ -d "${MOON_HOME:-$HOME/.moon}/include" ]]; then
  MOON_INC="$(cd "${MOON_HOME:-$HOME/.moon}/include" && pwd)"
else
  echo "error: cannot locate moon include directory" >&2
  exit 1
fi
targets=("$@")
[[ ${#targets[@]} -eq 0 ]] && targets=(macos ios ios-sim tvos-sim visionos-sim watchos-sim maccatalyst)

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
  extra_flags=()
  case "$t" in
    macos)
      sdk=macosx
      triple=arm64-apple-macos${OBJC2_MIN_MACOS}
      ;;
    ios)
      sdk=iphoneos
      triple=arm64-apple-ios${OBJC2_MIN_IOS}
      extra_flags=(-isystem scripts/ios-shims)
      ;;
    ios-sim)
      sdk=iphonesimulator
      triple=arm64-apple-ios${OBJC2_MIN_IOS}-simulator
      extra_flags=(-isystem scripts/ios-shims)
      ;;
    tvos)
      sdk=appletvos
      triple=arm64-apple-tvos${OBJC2_MIN_TVOS}
      extra_flags=(-isystem scripts/ios-shims)
      ;;
    tvos-sim)
      sdk=appletvsimulator
      triple=arm64-apple-tvos${OBJC2_MIN_TVOS}-simulator
      extra_flags=(-isystem scripts/ios-shims)
      ;;
    visionos)
      sdk=xros
      triple=arm64-apple-xros${OBJC2_MIN_VISIONOS}
      extra_flags=(-isystem scripts/ios-shims)
      ;;
    visionos-sim)
      sdk=xrsimulator
      triple=arm64-apple-xros${OBJC2_MIN_VISIONOS}-simulator
      extra_flags=(-isystem scripts/ios-shims)
      ;;
    watchos)
      sdk=watchos
      triple=arm64-apple-watchos${OBJC2_MIN_WATCHOS}
      extra_flags=(-isystem scripts/ios-shims)
      ;;
    watchos-sim)
      sdk=watchsimulator
      triple=arm64-apple-watchos${OBJC2_MIN_WATCHOS}-simulator
      extra_flags=(-isystem scripts/ios-shims)
      ;;
    maccatalyst)
      sdk=macosx
      triple=arm64-apple-ios${OBJC2_MIN_MACCATALYST}-macabi
      extra_flags=(-isystem scripts/catalyst-shims)
      ;;
    *) echo "unknown target $t" >&2; exit 2 ;;
  esac
  sysroot="$(xcrun --sdk "$sdk" --show-sdk-path)"
  if [[ "$t" == "maccatalyst" ]]; then
    extra_flags+=(
      -isystem "${sysroot}/System/iOSSupport/usr/include"
      -iframework "${sysroot}/System/iOSSupport/System/Library/Frameworks"
    )
  fi
  extra_joined="${extra_flags[*]:-}"
  log="$(mktemp)"
  printf '%s\n' "${stubs[@]}" | xargs -P 8 -I{} sh -c '
    triple="$1"; sysroot="$2"; moon_inc="$3"; extra="$4"; file="$5"
    case "$file" in
      *.generated.m|*.generated.c)
        diag="-Wno-everything"
        ;;
      *)
        diag="-Wno-everything -Wunguarded-availability -Wunguarded-availability-new -Wavailability -Werror=unguarded-availability -Werror=unguarded-availability-new -Werror=availability"
        ;;
    esac
    # shellcheck disable=SC2086
    xcrun clang -fsyntax-only -target "$triple" -isysroot "$sysroot" -I"$moon_inc" -IObjc2Runtime $extra $diag "$file" 2>&1 || echo "STUBFAIL $file"
  ' _ "$triple" "$sysroot" "$MOON_INC" "$extra_joined" {} >"$log"
  n="$(grep -c '^STUBFAIL' "$log" || true)"
  echo "stubs $t: ${#stubs[@]} files, ${n} failed"
  if [[ "$n" != "0" ]]; then
    grep -E 'error:|^STUBFAIL' "$log" | head -40
    fail=1
  fi
  rm -f "$log"
done
exit "$fail"
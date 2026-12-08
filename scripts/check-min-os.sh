#!/usr/bin/env bash
# Fail when code that ships in every binary uses an Apple API above the
# deployment floor (scripts/min-os.env) without a guard.
#   check-min-os.sh [macos ios-sim tvos-sim visionos-sim watchos-sim maccatalyst ...]
# 1. Hand-written native stubs (every "native-stub" file that is not a
#    *.generated.* symlink) compile at the floor triple with
#    -Werror=unguarded-availability(-new): a call to an API introduced later
#    needs @available / __builtin_available, or it aborts at load or call
#    time on the floor OS. (Generated stubs declare their own prototypes;
#    their MoonBit side carries require_os guards and weak symbols instead.)
# 2. Generated bindings: every "/// Since ..." member that says older systems
#    raise has its @Objc2Runtime.require_os guard.
# 3. A macOS binary built through objc2-build.sh records minos = the floor.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=min-os.env
source scripts/min-os.env

targets=("$@")
[[ ${#targets[@]} -eq 0 ]] && targets=(macos ios-sim tvos-sim visionos-sim watchos-sim maccatalyst)
MOON_BIN_DIR="$(dirname "$(command -v moon)")"
if [[ -d "${MOON_BIN_DIR}/../include" ]]; then
  MOON_INC="$(cd "${MOON_BIN_DIR}/../include" && pwd)"
elif [[ -d "${MOON_HOME:-$HOME/.moon}/include" ]]; then
  MOON_INC="$(cd "${MOON_HOME:-$HOME/.moon}/include" && pwd)"
else
  echo "error: cannot locate moon include directory" >&2
  exit 1
fi

stubs=()
while IFS= read -r f; do stubs+=("$f"); done < <(node scripts/lib/native-stubs.mjs --hand-written)

fail=0
for t in "${targets[@]}"; do
  case "$t" in
    macos) sdk=macosx; triple=arm64-apple-macos${OBJC2_MIN_MACOS}; extra=() ;;
    ios-sim) sdk=iphonesimulator; triple=arm64-apple-ios${OBJC2_MIN_IOS}-simulator; extra=(-isystem scripts/ios-shims) ;;
    tvos-sim) sdk=appletvsimulator; triple=arm64-apple-tvos${OBJC2_MIN_TVOS}-simulator; extra=(-isystem scripts/ios-shims) ;;
    visionos-sim) sdk=xrsimulator; triple=arm64-apple-xros${OBJC2_MIN_VISIONOS}-simulator; extra=(-isystem scripts/ios-shims) ;;
    watchos-sim) sdk=watchsimulator; triple=arm64-apple-watchos${OBJC2_MIN_WATCHOS}-simulator; extra=(-isystem scripts/ios-shims) ;;
    maccatalyst) sdk=macosx; triple=arm64-apple-ios${OBJC2_MIN_MACCATALYST}-macabi; extra=(-isystem scripts/catalyst-shims) ;;
    *) echo "check-min-os: unknown target $t" >&2; exit 2 ;;
  esac
  sysroot="$(xcrun --sdk "$sdk" --show-sdk-path)"
  if [[ "$t" == maccatalyst ]]; then
    extra+=(-isystem "$sysroot/System/iOSSupport/usr/include" -iframework "$sysroot/System/iOSSupport/System/Library/Frameworks")
  fi
  log="$(mktemp)"
  for f in "${stubs[@]}"; do
    # A package whose framework is absent on this platform cannot compile
    # there at all (IOSurface on watchOS); only availability errors count.
    xcrun clang -fsyntax-only -target "$triple" -isysroot "$sysroot" ${extra[@]+"${extra[@]}"} \
      -I"$MOON_INC" -IObjc2Runtime -Werror=unguarded-availability \
      -Werror=unguarded-availability-new "$f" >>"$log" 2>&1 || true
  done
  n="$(grep -c 'error:.*is only available on' "$log" || true)"
  echo "min-os $t (${triple}): ${#stubs[@]} hand-written stubs, ${n} unguarded API uses"
  if [[ "$n" != "0" ]]; then
    grep -B1 -A2 'is only available on' "$log" | head -40
    fail=1
  fi
  rm -f "$log"
done

if compgen -G "generated/*/*.mbt" >/dev/null; then
  read -r since guards < <(node scripts/lib/min-os-guards.mjs)
  echo "min-os generated: ${since} members above the floor, ${guards} guarded"
  [[ "$since" == "$guards" ]] || fail=1
fi

if [[ "${CHECK_MIN_OS_BINARY:-1}" == 1 ]] && command -v otool >/dev/null; then
  if ./scripts/objc2-build.sh build examples/hello >/dev/null 2>&1; then
    exe=""
    for cand in \
      _build/native/debug/build/examples/hello/hello.exe \
      _build/native/debug/build/opraying/objc2/examples/hello/hello.exe; do
      if [[ -f "$cand" ]]; then
        exe="$cand"
        break
      fi
    done
    if [[ -n "$exe" ]]; then
      minos="$(otool -l "$exe" | awk '/LC_BUILD_VERSION/{f=1} f&&/minos/{print $2; exit}')"
      echo "min-os binary: examples/hello minos ${minos} (floor ${OBJC2_MIN_MACOS})"
      [[ "$minos" == "${OBJC2_MIN_MACOS}" ]] || fail=1
    else
      echo "min-os binary: examples/hello executable not found" >&2
      fail=1
    fi
  else
    echo "min-os binary: examples/hello failed to build" >&2
    fail=1
  fi
fi
exit "$fail"
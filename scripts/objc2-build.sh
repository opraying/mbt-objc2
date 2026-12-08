#!/usr/bin/env bash
# Unified cross-platform generate, check, test, and publish-check tool for objc2.
#
# Supported Apple targets:
#   macos | ios | ios-sim | visionos | visionos-sim | tvos | tvos-sim | watchos | watchos-sim | maccatalyst
#
# Usage:
#   ./scripts/objc2-build.sh generate [--slices macos,ios-sim]
#
# Generation is platform-neutral (union of SDK slices), so switching targets
# never rewrites moon.pkg or generated/. The target only selects:
#   OBJC2_TARGET  -> scripts/prebuild.mjs link flags (frameworks in that SDK)
#   MOON_CC       -> scripts/apple-cc/cc cross compiler (non-macOS targets)
#   --target-dir  -> _build/<target> so slices never share objects
#   ./scripts/objc2-build.sh check [--target <target>] [Pkg ...]
#   ./scripts/objc2-build.sh test [--target <target>] [Pkg ...]
#   ./scripts/objc2-build.sh publish-check [--target <target>] [Pkg ...]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

usage() {
  cat <<'EOF'
Usage:
  ./scripts/objc2-build.sh <command> [--target <platform>] [Pkg ...]

Commands:
  generate [Pkg ...] [--with-deps] [--slices L] [-j N|--jobs N] [--force]
                           Run Objc2Tools (union of SDK slices; default macos,ios-sim,tvos-sim,visionos-sim,watchos-sim).
                           With Pkg: regenerate only those (plus required-crates with
                           --with-deps), reusing everything else.
                           With no Pkg: all configured packages (defaults to -j 8 waves).
                           With --force: ignore _cache/run.stamp and _cache/emit-stamps/.
  env                      Print the exports for --target (eval "$(... env -t ios-sim)")
  build|run <path>         moon build/run <path> for --target
  bundle <path> [opts]     Assemble and codesign an Apple .app bundle (see scripts/bundle-app.sh --help)
  check [Pkg ...]          Run ONE `moon check --deny-warn` (whole module or named Pkg ...)
  test [--build-only] [Pkg ...]
                           Build/run package tests on host (macos/maccatalyst) or in a Simulator
                           (ios-sim|tvos-sim|watchos-sim|visionos-sim; device targets or --build-only: build only)
  publish-check [Pkg ...]  Verify stubs exist (resolved symlinks) + 0-warning check
  pack [--generate] [--check] [-j N]
                           Stage a consumer SDK tarball under _release/ (includes generated/)

Platforms:
  macos | ios | ios-sim | visionos | visionos-sim | tvos | tvos-sim | watchos | watchos-sim | maccatalyst
EOF
}

if [[ $# -eq 0 ]]; then
  usage
  exit 1
fi

CMD="$1"
shift

case "${CMD}" in
  -h|--help|help)
    usage
    exit 0
    ;;
  bundle)
    exec "${REPO_ROOT}/scripts/bundle-app.sh" "$@"
    ;;
esac

TARGET="${OBJC2_TARGET:-macos}"
SLICES=""
WITH_DEPS=0
FORCE=0
BUILD_ONLY=0
JOBS="${OBJC2_GEN_JOBS:-}"
PACK_GENERATE=0
PACK_CHECK=0
PKGS=()
RUN_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target|-t)
      if [[ $# -lt 2 ]]; then
        echo "error: $1 requires a platform name" >&2
        exit 1
      fi
      TARGET="$2"
      shift 2
      ;;
    --target=*)
      TARGET="${1#--target=}"
      shift
      ;;
    --with-deps)
      WITH_DEPS=1
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --build-only)
      BUILD_ONLY=1
      shift
      ;;
    --slices)
      if [[ $# -lt 2 ]]; then
        echo "error: $1 requires a slice list" >&2
        exit 1
      fi
      SLICES="$2"
      shift 2
      ;;
    --slices=*)
      SLICES="${1#--slices=}"
      shift
      ;;
    -j|--jobs)
      if [[ $# -lt 2 ]]; then
        echo "error: $1 requires an integer" >&2
        exit 1
      fi
      JOBS="$2"
      shift 2
      ;;
    -j*)
      JOBS="${1#-j}"
      shift
      ;;
    --jobs=*)
      JOBS="${1#--jobs=}"
      shift
      ;;
    --generate)
      PACK_GENERATE=1
      shift
      ;;
    --check)
      PACK_CHECK=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    --)
      shift
      RUN_ARGS=("$@")
      break
      ;;
    *)
      pkg_arg="${1#opraying/objc2/}"
      pkg_arg="${pkg_arg#objc2/}"
      PKGS+=("${pkg_arg}")
      shift
      ;;
  esac
done

case "${TARGET}" in
  macosx) TARGET="macos" ;;
  iphoneos) TARGET="ios" ;;
  iphonesimulator|ios-simulator) TARGET="ios-sim" ;;
  xros) TARGET="visionos" ;;
  xrsimulator|visionos-simulator) TARGET="visionos-sim" ;;
  appletvos) TARGET="tvos" ;;
  appletvsimulator|tvos-simulator) TARGET="tvos-sim" ;;
  watchsimulator|watchos-simulator) TARGET="watchos-sim" ;;
  catalyst|macabi) TARGET="maccatalyst" ;;
esac

# One environment for every moon invocation below.
export OBJC2_TARGET="${TARGET}"
# Deployment floor (scripts/min-os.env). Host macOS builds use the default
# cc, so the floor goes in through MACOSX_DEPLOYMENT_TARGET (compile + link);
# other slices get it from scripts/apple-cc/cc's -target triple.
# shellcheck source=min-os.env
source "${REPO_ROOT}/scripts/min-os.env"
export OBJC2_MIN_MACOS OBJC2_MIN_IOS OBJC2_MIN_TVOS OBJC2_MIN_WATCHOS OBJC2_MIN_VISIONOS OBJC2_MIN_MACCATALYST
if [[ "${TARGET}" == "macos" ]]; then
  export MACOSX_DEPLOYMENT_TARGET="${OBJC2_MIN_MACOS}"
fi
TARGET_DIR_ARGS=()
if [[ "${TARGET}" != "macos" ]]; then
  export MOON_CC="${REPO_ROOT}/scripts/apple-cc/cc"
  TARGET_DIR_ARGS=(--target-dir "_build/${TARGET}")
fi
TARGET_DIR="_build/${TARGET}"

# moon does not fingerprint MACOSX_DEPLOYMENT_TARGET or MOON_CC's -target
# triple: after a floor change (scripts/min-os.env) drop this slice's C
# objects / archives once so they are rebuilt at the new floor (MoonBit
# outputs are kept). The stamp is the floor line set.
refresh_min_os_objects() {
  local dir="_build"
  [[ "${TARGET}" != "macos" ]] && dir="${TARGET_DIR}"
  local stamp="${dir}/.objc2-min-os"
  local want="${OBJC2_MIN_MACOS} ${OBJC2_MIN_IOS} ${OBJC2_MIN_TVOS} ${OBJC2_MIN_WATCHOS} ${OBJC2_MIN_VISIONOS} ${OBJC2_MIN_MACCATALYST}"
  if [[ -d "${dir}/native" && "$(cat "${stamp}" 2>/dev/null || true)" != "${want}" ]]; then
    echo "==> deployment floor changed (${want}): rebuilding C objects in ${dir}/native"
    find "${dir}/native" \( -name '*.o' -o -name '*.a' \) -delete 2>/dev/null || true
  fi
  mkdir -p "${dir}"
  printf '%s\n' "${want}" >"${stamp}"
}

run_generate() {
  local jobs="${JOBS}"
  if [[ -z "${jobs}" ]]; then
    if [[ ${#PKGS[@]} -eq 0 ]]; then
      jobs=8
    else
      jobs=1
    fi
  fi
  if ! [[ "${jobs}" =~ ^[0-9]+$ ]]; then
    echo "error: jobs must be a non-negative integer (got: ${jobs})" >&2
    exit 1
  fi
  if [[ "${FORCE}" -eq 1 ]]; then
    rm -f _cache/run.stamp
    if [[ ${#PKGS[@]} -eq 0 || "${WITH_DEPS}" -eq 1 ]]; then
      rm -f _cache/emit-stamps/*.stamp
    else
      for p in "${PKGS[@]}"; do
        rm -f "_cache/emit-stamps/${p}.stamp"
      done
    fi
  fi
  echo "==> Generating platform-neutral objc2 bindings (slices=${SLICES:-default} pkgs=${PKGS[*]:-all} jobs=${jobs})"
  local args=()
  if [[ -n "${SLICES}" ]]; then
    args+=(--slices "${SLICES}")
  fi
  if [[ ${#PKGS[@]} -gt 0 ]]; then
    local joined
    joined="$(IFS=,; echo "${PKGS[*]}")"
    args+=(--only "${joined}")
  fi
  if [[ "${WITH_DEPS}" -eq 1 ]]; then
    args+=(--with-deps)
  fi
  # Generation always runs on the host.
  if [[ "${jobs}" -gt 1 && ${#PKGS[@]} -eq 0 ]]; then
    args+=(--jobs "${jobs}")
  fi
  env -u MOON_CC OBJC2_TARGET=macos moon run Objc2Tools --target native --release -- ${args[@]+"${args[@]}"}
  # moon is layout-sensitive: the formatter's output is the canonical form.
  # Normalise everything the generator wrote (moon.pkg files and
  # generated/**/*.generated.mbt) with moonfmt.
  ./scripts/check-fmt.sh write >/dev/null
}

run_check() {
  local check_pkgs=("$@")
  if [[ ${#check_pkgs[@]} -eq 0 ]]; then
    echo "==> Checking whole module for target='${TARGET}' (one moon process)..."
    moon check --deny-warn --target native ${TARGET_DIR_ARGS[@]+"${TARGET_DIR_ARGS[@]}"}
  else
    echo "==> Checking ${#check_pkgs[@]} package(s) for target='${TARGET}' (one moon process)..."
    moon check --deny-warn --target native ${TARGET_DIR_ARGS[@]+"${TARGET_DIR_ARGS[@]}"} "${check_pkgs[@]}"
  fi
}

run_test() {
  local test_pkgs=("$@")
  if [[ ${#test_pkgs[@]} -eq 0 ]]; then
    if [[ "$(uname -s)" == "Darwin" ]]; then
      test_pkgs=("Objc2Encode" "Objc2Tools" "Objc2Runtime" "Foundation")
    else
      test_pkgs=("Objc2Encode" "Objc2Tools")
    fi
  fi

  local build_only_args=()
  if [[ "${BUILD_ONLY}" -eq 1 ]]; then
    build_only_args=(--build-only)
  fi

  case "${TARGET}" in
    macos)
      local test_args=()
      for pkg in "${test_pkgs[@]}"; do
        test_args+=(-p "opraying/objc2/${pkg}")
      done
      echo "==> Testing ${test_pkgs[*]} on macOS"
      moon test ${build_only_args[@]+"${build_only_args[@]}"} --target native "${test_args[@]}"
      ;;
    maccatalyst)
      local test_args=()
      for pkg in "${test_pkgs[@]}"; do
        test_args+=(-p "opraying/objc2/${pkg}")
      done
      echo "==> Testing ${test_pkgs[*]} on Mac Catalyst (${TARGET_DIR})"
      moon test ${build_only_args[@]+"${build_only_args[@]}"} --target native --target-dir "${TARGET_DIR}" "${test_args[@]}"
      ;;
    ios-sim|tvos-sim|watchos-sim|visionos-sim)
      if [[ "${BUILD_ONLY}" -eq 1 ]]; then
        local test_args=()
        for pkg in "${test_pkgs[@]}"; do
          test_args+=(-p "opraying/objc2/${pkg}")
        done
        echo "==> Cross-building tests for ${test_pkgs[*]} (target=${TARGET}, dir=${TARGET_DIR})"
        moon test --build-only --target native --target-dir "${TARGET_DIR}" "${test_args[@]}"
      else
        # Built for the slice, run inside a booted Simulator of that platform.
        local qualified=()
        for pkg in "${test_pkgs[@]}"; do
          qualified+=("opraying/objc2/${pkg}")
        done
        OBJC2_SIM_TARGET_DIR="${TARGET_DIR}" "${REPO_ROOT}/scripts/test-ios-sim.sh" "${qualified[@]}"
      fi
      ;;
    ios|visionos|tvos|watchos)
      local test_args=()
      for pkg in "${test_pkgs[@]}"; do
        test_args+=(-p "opraying/objc2/${pkg}")
      done
      echo "==> Cross-building tests for ${test_pkgs[*]} (target=${TARGET}, dir=${TARGET_DIR})"
      moon test --build-only --target native --target-dir "${TARGET_DIR}" "${test_args[@]}"
      ;;
    *)
      echo "error: unknown target '${TARGET}'" >&2
      exit 1
      ;;
  esac
}

run_publish_check() {
  local pub_pkgs=("$@")
  if [[ ! -f "moon.mod" && ! -f "moon.mod.json" ]]; then
    echo "error: moon.mod not found in repo root" >&2
    exit 1
  fi
  # Default to the CI / shippable tier when no packages named.
  if [[ ${#pub_pkgs[@]} -eq 0 ]]; then
    # Objc2Tools is absent from a packed SDK (.moonignore / pack-sdk.sh).
    for p in Objc2Encode Objc2Tools Objc2Runtime Foundation CoreFoundation Darwin Dispatch Sqlite3 \
      CoreGraphics CoreText CoreVideo IOSurface QuartzCore Metal \
      AppKit UIKit WebKit; do
      if [[ -f "${p}/moon.pkg" ]]; then pub_pkgs+=("${p}"); fi
    done
  fi
  python3 - "${pub_pkgs[@]}" <<'PY'
import glob, os, sys

pkgs = sys.argv[1:]
missing = []
broken = []
for pkg in pkgs:
    mp = f"{pkg}/moon.pkg"
    if not os.path.isfile(mp):
        missing.append(mp)
        continue
    gens = glob.glob(f"{pkg}/*.generated.*")
    core = {"Objc2Encode", "Objc2Tools", "Objc2Runtime", "Darwin", "Dispatch", "Sqlite3"}
    if not gens and pkg not in core:
        missing.append(f"{pkg}/*.generated.*")
    for g in gens:
        if not os.path.exists(g):
            broken.append(g)
        elif os.path.islink(g) and not os.path.exists(os.path.realpath(g)):
            broken.append(g)

if missing or broken:
    for m in missing:
        print(f"error: missing: {m}", file=sys.stderr)
    for b in broken:
        print(f"error: broken generated symlink: {b}", file=sys.stderr)
    sys.exit(1)
print(f"==> Verified {len(pkgs)} packages (moon.pkg + resolved generated stubs).")
PY
  run_check "${pub_pkgs[@]}"
  echo "==> publish-check ok (${#pub_pkgs[@]} packages)"
  echo "note: moon publish --dry-run requires moon login; use ./scripts/pack-sdk.sh for a path-dep tarball."
}

case "${CMD}" in
  generate)
    run_generate
    ;;
  switch)
    echo "note: 'switch' is obsolete; bindings are platform-neutral. Use --target on build/test." >&2
    ;;
  env)
    echo "export OBJC2_TARGET=${TARGET}"
    if [[ "${TARGET}" == "macos" ]]; then
      echo "export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET}"
    fi
    if [[ -n "${MOON_CC:-}" && "${TARGET}" != "macos" ]]; then
      echo "export MOON_CC=${MOON_CC}"
    else
      echo "unset MOON_CC"
    fi
    ;;
  build)
    if [[ ${#PKGS[@]} -eq 0 ]]; then
      echo "error: build requires at least one <path>" >&2
      usage >&2
      exit 1
    fi
    refresh_min_os_objects
    for pkg in "${PKGS[@]}"; do
      moon build "${pkg}" --target native ${TARGET_DIR_ARGS[@]+"${TARGET_DIR_ARGS[@]}"}
    done
    ;;
  run)
    if [[ ${#PKGS[@]} -eq 0 ]]; then
      echo "error: run requires a <path>" >&2
      usage >&2
      exit 1
    fi
    refresh_min_os_objects
    moon run "${PKGS[0]}" --target native ${TARGET_DIR_ARGS[@]+"${TARGET_DIR_ARGS[@]}"} ${RUN_ARGS[@]+-- "${RUN_ARGS[@]}"}
    ;;
  check)
    run_check "${PKGS[@]}"
    ;;
  test)
    refresh_min_os_objects
    run_test "${PKGS[@]}"
    ;;
  publish-check)
    run_publish_check "${PKGS[@]}"
    ;;
  pack)
    args=()
    [[ -n "${JOBS}" && "${JOBS}" -gt 0 ]] && args+=(-j "${JOBS}")
    [[ "${PACK_GENERATE}" -eq 1 ]] && args+=(--generate)
    [[ "${PACK_CHECK}" -eq 1 ]] && args+=(--check)
    exec ./scripts/pack-sdk.sh "${args[@]+"${args[@]}"}"
    ;;
  fmt)
    ./scripts/check-fmt.sh write
    ;;
  fmt-check)
    ./scripts/check-fmt.sh check
    ;;
  *)
    echo "error: unknown command '${CMD}'" >&2
    usage
    exit 1
    ;;
esac
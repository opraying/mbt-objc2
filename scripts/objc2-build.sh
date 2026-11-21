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
#   OBJC2_TARGET  -> scripts/prebuild.py link flags (frameworks in that SDK)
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
  generate [Pkg ...] [--with-deps] [--slices L] [-j N|--jobs N]
                           Run Objc2Tools (union of SDK slices; default macos,ios-sim,tvos-sim,visionos-sim,watchos-sim).
                           With Pkg: regenerate only those (plus required-crates with
                           --with-deps), reusing everything else (seconds, not minutes).
                           With -j N: parallelize full generate by dependency waves.
  env                      Print the exports for --target (eval "$(... env -t ios-sim)")
  build|run <pkg>          moon build/run <pkg> for --target
  check [Pkg ...]          Run per-package `moon check` with 0-warning/0-error verification
  test [Pkg ...]           Build/run package tests on host (macos/maccatalyst) or in a Simulator
                           (ios-sim|tvos-sim|watchos-sim|visionos-sim; device targets: build only)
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

TARGET="${OBJC2_TARGET:-macos}"
SLICES=""
WITH_DEPS=0
JOBS=0
PACK_GENERATE=0
PACK_CHECK=0
PKGS=()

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
    --slices)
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
TARGET_DIR_ARGS=()
if [[ "${TARGET}" != "macos" ]]; then
  export MOON_CC="${REPO_ROOT}/scripts/apple-cc/cc"
  TARGET_DIR_ARGS=(--target-dir "_build/${TARGET}")
fi
TARGET_DIR="_build/${TARGET}"

collect_all_pkgs() {
  python3 - <<'PY'
import glob, os
pkgs = ["Objc2Encode", "Objc2Runtime", "Objc2Tools"]
if os.path.isfile("Dispatch/moon.pkg"):
    pkgs.append("Dispatch")
fw = sorted(
    os.path.dirname(p)
    for p in glob.glob("*/translation-config.toml")
    if os.path.isfile(f"{os.path.dirname(p)}/moon.pkg")
)
pkgs.extend(fw)
print("\n".join(pkgs))
PY
}

run_generate() {
  echo "==> Generating platform-neutral objc2 bindings (slices=${SLICES:-default} pkgs=${PKGS[*]:-all} jobs=${JOBS})"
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
  if [[ "${JOBS}" -gt 1 && ${#PKGS[@]} -eq 0 ]]; then
    args+=(--jobs "${JOBS}")
  fi
  env -u MOON_CC OBJC2_TARGET=macos moon run Objc2Tools --target native -- ${args[@]+"${args[@]}"}
}

run_generate_parallel() {
  local slice_args=("$@")
  local known="_cache/known.tsv"
  local waves_file
  waves_file="$(mktemp -t objc2-waves.XXXXXX)"
  mkdir -p _cache
  echo "==> Parallel generate jobs=${JOBS}"
  echo "==> Dependency waves"
  env -u MOON_CC OBJC2_TARGET=macos moon run Objc2Tools --target native -- --print-waves | tee "${waves_file}"
  local wave_i=0
  local fails=0
  while IFS= read -r line; do
    [[ "${line}" == wave*:* ]] || continue
    local pkgs_csv="${line#*:}"
    [[ -n "${pkgs_csv}" ]] || continue
    echo "==> Wave ${wave_i}: ${pkgs_csv}"
    # Known classes from the current tree. Each package only uses entries of
    # packages before it in serial order (Objc2Tools add_known_externals), so
    # the result matches a serial run whether or not generated/ was empty.
    env -u MOON_CC OBJC2_TARGET=macos moon run Objc2Tools --target native -- --write-known "${known}" >/dev/null
    # Batch packages into ${JOBS} moon processes (startup dominates per-pkg).
    local -a pkgs=()
    IFS=',' read -r -a pkgs <<< "${pkgs_csv}"
    local n="${#pkgs[@]}"
    if [[ "${n}" -eq 0 ]]; then
      wave_i=$((wave_i + 1))
      continue
    fi
    local chunk=$(( (n + JOBS - 1) / JOBS ))
    [[ "${chunk}" -lt 1 ]] && chunk=1
    local pids=()
    local start=0
    while [[ "${start}" -lt "${n}" ]]; do
      local end=$((start + chunk))
      [[ "${end}" -gt "${n}" ]] && end="${n}"
      local batch=""
      local i
      for ((i=start; i<end; i++)); do
        if [[ -n "${batch}" ]]; then
          batch+=",${pkgs[i]}"
        else
          batch="${pkgs[i]}"
        fi
      done
      echo "    batch: ${batch}"
      env -u MOON_CC OBJC2_TARGET=macos moon run Objc2Tools --target native -- \
        --only "${batch}" --skip-opaques --skip-moon-pkg --known-file "${known}" \
        ${slice_args[@]+"${slice_args[@]}"} &
      pids+=("$!")
      start="${end}"
    done
    local pid
    for pid in "${pids[@]}"; do
      if ! wait "${pid}"; then
        fails=$((fails + 1))
      fi
    done
    wave_i=$((wave_i + 1))
  done < "${waves_file}"
  rm -f "${waves_file}"
  echo "==> Finalizing opaques / stamps"
  env -u MOON_CC OBJC2_TARGET=macos moon run Objc2Tools --target native -- ${slice_args[@]+"${slice_args[@]}"}
  if [[ "${fails}" -ne 0 ]]; then
    echo "error: ${fails} parallel wave(s) reported failures" >&2
    exit 1
  fi
}

run_check() {
  local check_pkgs=("$@")
  if [[ ${#check_pkgs[@]} -eq 0 ]]; then
    while IFS= read -r line; do
      [[ -n "${line}" ]] && check_pkgs+=("${line}")
    done < <(collect_all_pkgs)
  fi

  python3 - "${TARGET}" "${check_pkgs[@]}" <<'PY'
import subprocess, sys

target = sys.argv[1]
pkgs = sys.argv[2:]
print(f"==> Checking {len(pkgs)} package(s) for target='{target}'...")

ok = 0
warns = []
errs = []

for i, pkg in enumerate(pkgs, 1):
    cmd = ["moon", "check", pkg, "--target", "native"]
    if target != "macos":
        cmd.extend(["--target-dir", f"_build/{target}"])
    p = subprocess.run(cmd, capture_output=True, text=True)
    out = (p.stdout or "") + (p.stderr or "")
    if p.returncode != 0 or "Error:" in out:
        errs.append((pkg, out))
        print(f"FAIL [{i}/{len(pkgs)}] {pkg}")
    elif "Warning:" in out:
        warns.append((pkg, out))
        print(f"WARN [{i}/{len(pkgs)}] {pkg}")
        ok += 1
    else:
        ok += 1

print(f"==> Check summary (target={target}): total={len(pkgs)} ok={ok} warnings={len(warns)} errors={len(errs)}")
for pkg, out in warns:
    print(f"--- WARN {pkg} ---\n{out}")
for pkg, out in errs:
    print(f"--- ERR {pkg} ---\n{out}")
if warns or errs:
    sys.exit(1)
PY
}

run_test() {
  local test_pkgs=("$@")
  if [[ ${#test_pkgs[@]} -eq 0 ]]; then
    test_pkgs=("Foundation")
  fi

  case "${TARGET}" in
    macos)
      for pkg in "${test_pkgs[@]}"; do
        echo "==> Testing opraying/objc2/${pkg} on macOS"
        moon test -p "opraying/objc2/${pkg}" --target native
      done
      ;;
    maccatalyst)
      for pkg in "${test_pkgs[@]}"; do
        echo "==> Testing opraying/objc2/${pkg} on Mac Catalyst (${TARGET_DIR})"
        moon test -p "opraying/objc2/${pkg}" --target native --target-dir "${TARGET_DIR}"
      done
      ;;
    ios-sim|tvos-sim|watchos-sim|visionos-sim)
      # Built for the slice, run inside a booted Simulator of that platform.
      local qualified=()
      for pkg in "${test_pkgs[@]}"; do
        qualified+=("opraying/objc2/${pkg}")
      done
      OBJC2_SIM_TARGET_DIR="${TARGET_DIR}" "${REPO_ROOT}/scripts/test-ios-sim.sh" "${qualified[@]}"
      ;;
    ios|visionos|tvos|watchos)
      for pkg in "${test_pkgs[@]}"; do
        echo "==> Cross-building tests for opraying/objc2/${pkg} (target=${TARGET}, dir=${TARGET_DIR})"
        moon test --build-only -p "opraying/objc2/${pkg}" --target native --target-dir "${TARGET_DIR}"
      done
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
    for p in Objc2Encode Objc2Tools Objc2Runtime Foundation CoreFoundation Dispatch \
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
    core = {"Objc2Encode", "Objc2Tools", "Objc2Runtime", "Dispatch"}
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
    if [[ -n "${MOON_CC:-}" && "${TARGET}" != "macos" ]]; then
      echo "export MOON_CC=${MOON_CC}"
    else
      echo "unset MOON_CC"
    fi
    ;;
  build)
    for pkg in "${PKGS[@]}"; do
      moon build "${pkg}" --target native ${TARGET_DIR_ARGS[@]+"${TARGET_DIR_ARGS[@]}"}
    done
    ;;
  run)
    moon run "${PKGS[0]}" --target native ${TARGET_DIR_ARGS[@]+"${TARGET_DIR_ARGS[@]}"}
    ;;
  check)
    run_check "${PKGS[@]}"
    ;;
  test)
    run_test "${PKGS[@]}"
    ;;
  publish-check)
    run_publish_check "${PKGS[@]}"
    ;;
  pack)
    args=()
    [[ "${JOBS}" -gt 0 ]] && args+=(-j "${JOBS}")
    [[ "${PACK_GENERATE}" -eq 1 ]] && args+=(--generate)
    [[ "${PACK_CHECK}" -eq 1 ]] && args+=(--check)
    exec ./scripts/pack-sdk.sh "${args[@]+"${args[@]}"}"
    ;;
  *)
    echo "error: unknown command '${CMD}'" >&2
    usage
    exit 1
    ;;
esac
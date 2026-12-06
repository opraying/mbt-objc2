#!/usr/bin/env bash
# Assemble and code-sign an Apple .app bundle (macOS, Mac Catalyst, iOS/tvOS/visionOS)
# from a MoonBit executable package or pre-linked binary.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

usage() {
  cat <<'EOF'
Usage:
  ./scripts/bundle-app.sh <pkg-path> [options] [-- <run-args...>]
  ./scripts/bundle-app.sh --bin <executable> [options] [-- <run-args...>]

Options:
  -t, --target <platform>   Target slice: macos (default), maccatalyst, ios-sim, ios,
                            tvos-sim, tvos, visionos-sim, visionos, watchos-sim, watchos
  -o, --out <App.app>       Output .app bundle path (default: _build/bundles/<target>/<Name>.app)
      --bin <path>          Package an existing Mach-O executable instead of running moon build
      --release             Build with --release (when packaging <pkg-path>)
      --name <DisplayName>  Bundle display/app name (default: PascalCase basename)
      --bundle-id <id>      CFBundleIdentifier (default: dev.opraying.objc2.<slug>)
      --version <ver>       CFBundleShortVersionString (default: 0.1.0)
      --build-number <n>    CFBundleVersion (default: 1)
      --icon <path>         Icon file (.icns / .png) copied into bundle resources
      --resource <path>     Extra resource file or directory (repeatable)
      --lsuielement         Set LSUIElement=true (menu-bar / agent app, no Dock icon)
      --entitlements <file> Entitlements plist passed to codesign
      --sign <id|-|none>    Codesign identity (default: '-' ad-hoc; 'none' skips codesign)
      --run                 Launch the bundled app after assembly/signing
  -h, --help                Show this help message
EOF
}

if [[ $# -eq 0 ]]; then
  usage >&2
  exit 1
fi

PKG_PATH=""
BIN_PATH=""
TARGET="${OBJC2_TARGET:-macos}"
OUT_APP=""
APP_NAME=""
BUNDLE_ID=""
APP_VERSION="0.1.0"
BUILD_NUMBER="1"
ICON_PATH=""
RESOURCES=()
LS_UI_ELEMENT=0
ENTITLEMENTS=""
SIGN_ID="-"
RELEASE_MODE=0
RUN_AFTER=0
RUN_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    -t|--target)
      [[ $# -ge 2 ]] || { echo "error: $1 requires a platform name" >&2; exit 1; }
      TARGET="$2"; shift 2
      ;;
    --target=*)
      TARGET="${1#--target=}"; shift
      ;;
    -o|--out)
      [[ $# -ge 2 ]] || { echo "error: $1 requires an output .app path" >&2; exit 1; }
      OUT_APP="$2"; shift 2
      ;;
    --out=*)
      OUT_APP="${1#--out=}"; shift
      ;;
    --bin)
      [[ $# -ge 2 ]] || { echo "error: --bin requires a path" >&2; exit 1; }
      BIN_PATH="$2"; shift 2
      ;;
    --bin=*)
      BIN_PATH="${1#--bin=}"; shift
      ;;
    --release)
      RELEASE_MODE=1; shift
      ;;
    --name)
      [[ $# -ge 2 ]] || { echo "error: --name requires a value" >&2; exit 1; }
      APP_NAME="$2"; shift 2
      ;;
    --name=*)
      APP_NAME="${1#--name=}"; shift
      ;;
    --bundle-id)
      [[ $# -ge 2 ]] || { echo "error: --bundle-id requires a value" >&2; exit 1; }
      BUNDLE_ID="$2"; shift 2
      ;;
    --bundle-id=*)
      BUNDLE_ID="${1#--bundle-id=}"; shift
      ;;
    --version)
      [[ $# -ge 2 ]] || { echo "error: --version requires a value" >&2; exit 1; }
      APP_VERSION="$2"; shift 2
      ;;
    --version=*)
      APP_VERSION="${1#--version=}"; shift
      ;;
    --build-number)
      [[ $# -ge 2 ]] || { echo "error: --build-number requires a value" >&2; exit 1; }
      BUILD_NUMBER="$2"; shift 2
      ;;
    --build-number=*)
      BUILD_NUMBER="${1#--build-number=}"; shift
      ;;
    --icon)
      [[ $# -ge 2 ]] || { echo "error: --icon requires a path" >&2; exit 1; }
      ICON_PATH="$2"; shift 2
      ;;
    --icon=*)
      ICON_PATH="${1#--icon=}"; shift
      ;;
    --resource)
      [[ $# -ge 2 ]] || { echo "error: --resource requires a path" >&2; exit 1; }
      RESOURCES+=("$2"); shift 2
      ;;
    --resource=*)
      RESOURCES+=("${1#--resource=}"); shift
      ;;
    --lsuielement)
      LS_UI_ELEMENT=1; shift
      ;;
    --entitlements)
      [[ $# -ge 2 ]] || { echo "error: --entitlements requires a path" >&2; exit 1; }
      ENTITLEMENTS="$2"; shift 2
      ;;
    --entitlements=*)
      ENTITLEMENTS="${1#--entitlements=}"; shift
      ;;
    --sign)
      [[ $# -ge 2 ]] || { echo "error: --sign requires an identity, '-', or 'none'" >&2; exit 1; }
      SIGN_ID="$2"; shift 2
      ;;
    --sign=*)
      SIGN_ID="${1#--sign=}"; shift
      ;;
    --run)
      RUN_AFTER=1; shift
      ;;
    --)
      shift
      RUN_ARGS=("$@")
      break
      ;;
    -*)
      echo "error: unknown option '$1'" >&2
      usage >&2
      exit 1
      ;;
    *)
      if [[ -z "${PKG_PATH}" ]]; then
        PKG_PATH="${1%/}"
      else
        echo "error: unexpected positional argument '$1'" >&2
        exit 1
      fi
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

if [[ -z "${PKG_PATH}" && -z "${BIN_PATH}" ]]; then
  echo "error: provide a <pkg-path> or --bin <executable>" >&2
  usage >&2
  exit 1
fi

# shellcheck source=min-os.env
source "${REPO_ROOT}/scripts/min-os.env"

BASE_STEM=""
if [[ -n "${PKG_PATH}" ]]; then
  BASE_STEM="$(basename "${PKG_PATH}")"
else
  BASE_STEM="$(basename "${BIN_PATH}")"
  BASE_STEM="${BASE_STEM%.exe}"
fi

SLUG="$(printf '%s' "${BASE_STEM}" | tr '[:upper:]_' '[:lower:]-' | sed -E 's/[^a-z0-9.-]+/-/g; s/^-+//; s/-+$//')"
[[ -n "${SLUG}" ]] || SLUG="app"

if [[ -z "${APP_NAME}" ]]; then
  APP_NAME="$(python3 - "${BASE_STEM}" <<'PY'
import re, sys
parts = [p for p in re.split(r"[^a-zA-Z0-9]+", sys.argv[1]) if p]
print("".join(p[:1].upper() + p[1:] for p in parts) or "App")
PY
)"
fi

if [[ -z "${BUNDLE_ID}" ]]; then
  BUNDLE_ID="dev.opraying.objc2.${SLUG}"
fi

if [[ -z "${OUT_APP}" ]]; then
  OUT_APP="_build/bundles/${TARGET}/${APP_NAME}.app"
fi
if [[ "${OUT_APP}" != *.app ]]; then
  OUT_APP="${OUT_APP}.app"
fi

# Build the MoonBit package when --bin is not provided.
if [[ -z "${BIN_PATH}" ]]; then
  BUILD_MODE="debug"
  BUILD_ARGS=()
  if [[ "${RELEASE_MODE}" -eq 1 ]]; then
    BUILD_MODE="release"
    BUILD_ARGS+=(--release)
  fi
  echo "==> Building ${PKG_PATH} (target=${TARGET}, mode=${BUILD_MODE})"
  if [[ "${RELEASE_MODE}" -eq 1 ]]; then
    if [[ "${TARGET}" == "macos" ]]; then
      MACOSX_DEPLOYMENT_TARGET="${OBJC2_MIN_MACOS}" OBJC2_TARGET=macos \
        moon build "${PKG_PATH}" --target native --release
    else
      OBJC2_TARGET="${TARGET}" MOON_CC="${REPO_ROOT}/scripts/apple-cc/cc" \
        moon build "${PKG_PATH}" --target native --release --target-dir "_build/${TARGET}"
    fi
  else
    "${REPO_ROOT}/scripts/objc2-build.sh" build --target "${TARGET}" "${PKG_PATH}"
  fi

  TARGET_ROOT="_build"
  [[ "${TARGET}" != "macos" ]] && TARGET_ROOT="_build/${TARGET}"
  CANDIDATES=(
    "${TARGET_ROOT}/native/${BUILD_MODE}/build/${PKG_PATH}/${BASE_STEM}.exe"
    "${TARGET_ROOT}/native/${BUILD_MODE}/build/opraying/objc2/${PKG_PATH}/${BASE_STEM}.exe"
  )
  for cand in "${CANDIDATES[@]}"; do
    if [[ -f "${cand}" ]]; then
      BIN_PATH="${cand}"
      break
    fi
  done
  if [[ -z "${BIN_PATH}" ]]; then
    echo "error: built executable not found for ${PKG_PATH} (checked: ${CANDIDATES[*]})" >&2
    exit 1
  fi
fi

if [[ ! -f "${BIN_PATH}" ]]; then
  echo "error: executable not found: ${BIN_PATH}" >&2
  exit 1
fi

EXEC_NAME="${BASE_STEM}"
IS_MAC_LAYOUT=0
case "${TARGET}" in
  macos|maccatalyst) IS_MAC_LAYOUT=1 ;;
esac

rm -rf "${OUT_APP}"
if [[ "${IS_MAC_LAYOUT}" -eq 1 ]]; then
  EXEC_DIR="${OUT_APP}/Contents/MacOS"
  RES_DIR="${OUT_APP}/Contents/Resources"
  PLIST_PATH="${OUT_APP}/Contents/Info.plist"
  mkdir -p "${EXEC_DIR}" "${RES_DIR}"
  printf 'APPL????' >"${OUT_APP}/Contents/PkgInfo"
else
  EXEC_DIR="${OUT_APP}"
  RES_DIR="${OUT_APP}"
  PLIST_PATH="${OUT_APP}/Info.plist"
  mkdir -p "${EXEC_DIR}"
fi

cp "${BIN_PATH}" "${EXEC_DIR}/${EXEC_NAME}"
chmod +x "${EXEC_DIR}/${EXEC_NAME}"

ICON_FILE=""
if [[ -n "${ICON_PATH}" ]]; then
  if [[ ! -e "${ICON_PATH}" ]]; then
    echo "error: icon not found: ${ICON_PATH}" >&2
    exit 1
  fi
  cp -R "${ICON_PATH}" "${RES_DIR}/"
  ICON_FILE="$(basename "${ICON_PATH}")"
fi

if [[ ${#RESOURCES[@]} -gt 0 ]]; then
  for res in "${RESOURCES[@]}"; do
    if [[ ! -e "${res}" ]]; then
      echo "error: resource not found: ${res}" >&2
      exit 1
    fi
    cp -R "${res}" "${RES_DIR}/"
  done
fi

MIN_OS="${OBJC2_MIN_MACOS}"
case "${TARGET}" in
  ios|ios-sim) MIN_OS="${OBJC2_MIN_IOS}" ;;
  tvos|tvos-sim) MIN_OS="${OBJC2_MIN_TVOS}" ;;
  watchos|watchos-sim) MIN_OS="${OBJC2_MIN_WATCHOS}" ;;
  visionos|visionos-sim) MIN_OS="${OBJC2_MIN_VISIONOS}" ;;
  maccatalyst)
    # LaunchServices validates LSMinimumSystemVersion against macOS version
    # (iOS/Catalyst major N maps to macOS major N - 3, e.g. 17.0 -> 14.0).
    MIN_OS="$(python3 -c 'import sys; p=sys.argv[1].split("."); maj=max(11, int(p[0])-3); print(f"{maj}.{p[1]}" if len(p)>1 else f"{maj}.0")' "${OBJC2_MIN_MACCATALYST}")"
    ;;
esac

python3 - "${PLIST_PATH}" "${TARGET}" "${EXEC_NAME}" "${BUNDLE_ID}" "${APP_NAME}" \
  "${APP_VERSION}" "${BUILD_NUMBER}" "${MIN_OS}" "${LS_UI_ELEMENT}" "${ICON_FILE}" <<'PY'
import plistlib, sys

(
    plist_path,
    target,
    exec_name,
    bundle_id,
    app_name,
    version,
    build_num,
    min_os,
    lsui,
    icon_file,
) = sys.argv[1:]

data = {
    "CFBundleDevelopmentRegion": "en",
    "CFBundleExecutable": exec_name,
    "CFBundleIdentifier": bundle_id,
    "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundleName": app_name,
    "CFBundleDisplayName": app_name,
    "CFBundlePackageType": "APPL",
    "CFBundleShortVersionString": version,
    "CFBundleVersion": build_num,
}

if icon_file:
    data["CFBundleIconFile"] = icon_file

if target in ("macos", "maccatalyst"):
    data["LSMinimumSystemVersion"] = min_os
    data["NSHighResolutionCapable"] = True
    data["NSSupportsAutomaticGraphicsSwitching"] = True
    if lsui == "1":
        data["LSUIElement"] = True
else:
    plat_map = {
        "ios": "iPhoneOS",
        "ios-sim": "iPhoneSimulator",
        "tvos": "AppleTVOS",
        "tvos-sim": "AppleTVSimulator",
        "visionos": "XROS",
        "visionos-sim": "XRSimulator",
        "watchos": "WatchOS",
        "watchos-sim": "WatchSimulator",
    }
    data["CFBundleSupportedPlatforms"] = [plat_map.get(target, "iPhoneSimulator")]
    data["MinimumOSVersion"] = min_os
    if target in ("ios", "ios-sim"):
        data["LSRequiresIPhoneOS"] = True
        data["UIDeviceFamily"] = [1, 2]
        data["UILaunchScreen"] = {}
        data["UIApplicationSceneManifest"] = {
            "UIApplicationSupportsMultipleScenes": False,
            "UISceneConfigurations": {},
        }
        data["UISupportedInterfaceOrientations"] = [
            "UIInterfaceOrientationPortrait",
            "UIInterfaceOrientationLandscapeLeft",
            "UIInterfaceOrientationLandscapeRight",
        ]
        data["UISupportedInterfaceOrientations~ipad"] = [
            "UIInterfaceOrientationPortrait",
            "UIInterfaceOrientationPortraitUpsideDown",
            "UIInterfaceOrientationLandscapeLeft",
            "UIInterfaceOrientationLandscapeRight",
        ]
    elif target in ("tvos", "tvos-sim"):
        data["UIDeviceFamily"] = [3]
    elif target in ("visionos", "visionos-sim"):
        data["UIDeviceFamily"] = [7]
        data["UIApplicationSceneManifest"] = {
            "UIApplicationPreferredDefaultSceneSessionRole": "UIWindowSceneSessionRoleApplication",
            "UIApplicationSupportsMultipleScenes": True,
            "UISceneConfigurations": {},
        }
    elif target in ("watchos", "watchos-sim"):
        data["UIDeviceFamily"] = [4]
        data["WKApplication"] = True

with open(plist_path, "wb") as f:
    plistlib.dump(data, f, fmt=plistlib.FMT_XML, sort_keys=True)
PY

if command -v plutil >/dev/null 2>&1; then
  plutil -lint -s "${PLIST_PATH}"
fi

if [[ "${SIGN_ID}" != "none" ]] && command -v codesign >/dev/null 2>&1; then
  SIGN_ARGS=(--force --sign "${SIGN_ID}")
  if [[ -n "${ENTITLEMENTS}" ]]; then
    if [[ ! -f "${ENTITLEMENTS}" ]]; then
      echo "error: entitlements file not found: ${ENTITLEMENTS}" >&2
      exit 1
    fi
    SIGN_ARGS+=(--entitlements "${ENTITLEMENTS}")
  fi
  codesign "${SIGN_ARGS[@]}" "${OUT_APP}"
  codesign --verify --verbose=1 "${OUT_APP}"
fi

echo "==> Bundled ${OUT_APP} (target=${TARGET}, id=${BUNDLE_ID}, sign=${SIGN_ID})"

if [[ "${RUN_AFTER}" -eq 1 ]]; then
  case "${TARGET}" in
    macos)
      exec "${EXEC_DIR}/${EXEC_NAME}" ${RUN_ARGS[@]+"${RUN_ARGS[@]}"}
      ;;
    maccatalyst)
      if [[ ${#RUN_ARGS[@]} -gt 0 ]]; then
        exec open -W -n "${OUT_APP}" --args "${RUN_ARGS[@]}"
      else
        exec open -W -n "${OUT_APP}"
      fi
      ;;
    ios-sim|tvos-sim|visionos-sim|watchos-sim)
      xcrun simctl install booted "${OUT_APP}"
      exec xcrun simctl launch --console-pty booted "${BUNDLE_ID}" ${RUN_ARGS[@]+"${RUN_ARGS[@]}"}
      ;;
    *)
      echo "error: --run is not supported for device target '${TARGET}'" >&2
      exit 1
      ;;
  esac
fi

#!/usr/bin/env bash
# Build a consumer-facing source SDK tarball that includes generated stubs.
#
# Consumers should NOT need to run Objc2Tools / have libclang. They still need
# a macOS host + Xcode to *link* Apple frameworks.
#
# Usage:
#   ./scripts/pack-sdk.sh              # pack current tree (requires generated/)
#   ./scripts/pack-sdk.sh --generate   # generate -j8 first, then pack
#   ./scripts/pack-sdk.sh --check      # pack then publish-check tier packages
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

DO_GENERATE=0
DO_CHECK=0
JOBS="${OBJC2_PACK_JOBS:-8}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --generate) DO_GENERATE=1; shift ;;
    --check) DO_CHECK=1; shift ;;
    -j|--jobs)
      if [[ $# -lt 2 ]]; then
        echo "error: $1 requires an integer" >&2
        exit 1
      fi
      JOBS="$2"
      shift 2
      ;;
    -j*) JOBS="${1#-j}"; shift ;;
    --jobs=*) JOBS="${1#--jobs=}"; shift ;;
    -h|--help)
      sed -n '2,12p' "$0"
      exit 0
      ;;
    *)
      echo "unknown arg: $1" >&2
      exit 1
      ;;
  esac
done

VERSION="$(python3 - <<'PY'
import re
text=open("moon.mod").read()
m=re.search(r'version\s*=\s*"([^"]+)"', text)
print(m.group(1) if m else "0.0.0")
PY
)"
NAME="objc2-${VERSION}"
OUT_ROOT="_release"
TARBALL="${OUT_ROOT}/${NAME}.tar.gz"
mkdir -p "${OUT_ROOT}"
TMP="$(mktemp -d "${OUT_ROOT}/.pack.XXXXXX")"
STAGE="${TMP}/${NAME}"
trap 'rm -rf "${TMP}"' EXIT

if [[ "${DO_GENERATE}" -eq 1 ]]; then
  echo "==> generate -j ${JOBS}"
  ./scripts/objc2-build.sh generate -j "${JOBS}"
fi

if [[ ! -d generated/Foundation ]]; then
  echo "error: generated/ missing; run with --generate or: ./scripts/objc2-build.sh generate -j ${JOBS}" >&2
  exit 1
fi

echo "==> staging ${STAGE}"
mkdir -p "${STAGE}"

# Keep the repo layout: package *.generated.* stay symlinks into generated/.
# Do NOT dereference — that would duplicate ~200MB of stubs.
# Mirrors .moonignore (the registry archive filter): the generator toolchain
# and the example apps are not part of the consumer SDK.
rsync -a \
  --exclude '/Objc2Tools/' \
  --exclude '/examples/' \
  --exclude '/moon.work' \
  --exclude '.git/' \
  --exclude '.direnv/' \
  --exclude '_build/' \
  --exclude '_cache/' \
  --exclude '_release/' \
  --exclude '.worktrees/' \
  --exclude 'scratchpad/' \
  --exclude '**/src/**/*.rs' \
  --exclude '**/tests/**/*.rs' \
  --exclude '**/src/generated/' \
  --exclude '.DS_Store' \
  ./ "${STAGE}/"

rm -rf \
  "${STAGE}/.cursor" \
  "${STAGE}/docs" \
  2>/dev/null || true

# Only require generated stubs to resolve; leftover Rust port-ref symlinks may be absent.
broken=0
while IFS= read -r -d '' link; do
  base="$(basename "${link}")"
  case "${base}" in
    *.generated.m|*.generated.mbt|*.generated.c) ;;
    *) continue ;;
  esac
  if [[ ! -e "${link}" ]]; then
    echo "error: broken generated symlink in stage: ${link}" >&2
    broken=1
  fi
done < <(find "${STAGE}" -type l -print0)
if [[ "${broken}" -ne 0 ]]; then
  exit 1
fi

ngen="$(find "${STAGE}/generated" -type f \( -name '*.generated.mbt' -o -name '*.generated.m' \) | wc -l | tr -d ' ')"
echo "==> packaged generated stubs: ${ngen}"
if [[ "${ngen}" -lt 100 ]]; then
  echo "error: expected hundreds of generated stubs, found ${ngen}" >&2
  exit 1
fi

echo "==> writing ${TARBALL}"
mkdir -p "${OUT_ROOT}"
rm -rf "${OUT_ROOT}/${NAME}"
mv "${STAGE}" "${OUT_ROOT}/${NAME}"
STAGE="${OUT_ROOT}/${NAME}"
trap - EXIT
rm -rf "${TMP}"
if command -v pigz >/dev/null 2>&1; then
  tar -C "${OUT_ROOT}" -cf - "${NAME}" | pigz -1 > "${TARBALL}"
else
  GZIP=-1 tar -C "${OUT_ROOT}" -czf "${TARBALL}" "${NAME}"
fi
ls -lh "${TARBALL}"

cat > "${OUT_ROOT}/INSTALL.md" <<EOF
# Install objc2 ${VERSION} (source SDK)

This tarball includes pre-generated Apple framework facades under \`generated/\`.
You do **not** need libclang / Objc2Tools to use it.

## Requirements

- macOS with Xcode (to link \`-framework Foundation\` etc.)
- MoonBit toolchain (\`moon\`)
- Python 3 (for \`scripts/prebuild.py\` link flags)
- Deployment floor: macOS 14 / iOS 17 / tvOS 17 / watchOS 10 / visionOS 1.0 /
  Mac Catalyst 17 (\`scripts/min-os.env\`). APIs introduced later raise
  \`CocoaError\` (\`is_unavailable()\`) on older systems. Build host apps with
  \`MACOSX_DEPLOYMENT_TARGET=14.0\` (\`eval "\$(./scripts/objc2-build.sh env)"\`)
  so the binary's \`minos\` matches.

## Use as a path dependency

\`\`\`bash
tar -xzf ${NAME}.tar.gz
\`\`\`

Path deps in \`moon.mod\` do not parse. Put the unpacked SDK and your app in
one \`moon.work\` (version pin is ignored for workspace members):

\`\`\`
// moon.work
members = [
  "${NAME}",
  "hello-app",
]
\`\`\`

\`\`\`
// hello-app/moon.mod
name = "demo/hello-app"
version = "0.1.0"
import {
  "opraying/objc2@${VERSION}",
}
preferred_target = "native"
supported_targets = "native"
\`\`\`

Import packages from \`hello-app/moon.pkg\` (\`"opraying/objc2/Foundation"\`, …).
See \`scripts/test-sdk-consumer.sh\` for a complete consumer workspace.

## Verify

\`\`\`bash
cd ${NAME}
./scripts/objc2-build.sh publish-check
moon test -p opraying/objc2/Foundation --target native
\`\`\`
EOF

echo "==> wrote ${OUT_ROOT}/INSTALL.md"

if [[ "${DO_CHECK}" -eq 1 ]]; then
  echo "==> publish-check (tier sample) inside stage"
  (
    cd "${STAGE}"
    ./scripts/objc2-build.sh publish-check
  )
fi

echo "==> pack done: ${TARBALL}"

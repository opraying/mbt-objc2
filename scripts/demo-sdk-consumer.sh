#!/usr/bin/env bash
# Unpack a packed SDK and run a tiny app via moon.work.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

ROOT="$(pwd)"
WORK="${TMPDIR:-/tmp}/objc2-sdk-demo-$$"
mkdir -p _release
TARBALL="$(ls -1 "${ROOT}"/_release/objc2-*.tar.gz 2>/dev/null | tail -1 || true)"

if [[ -z "${TARBALL}" || ! -f "${TARBALL}" ]]; then
  echo "==> packing SDK"
  ./scripts/pack-sdk.sh
  TARBALL="$(ls -1 "${ROOT}"/_release/objc2-*.tar.gz | tail -1)"
fi

SDK="$(basename "${TARBALL}" .tar.gz)"
rm -rf "${WORK}"
mkdir -p "${WORK}"
tar -xzf "${TARBALL}" -C "${WORK}"

DEMO="${WORK}/hello-app"
mkdir -p "${DEMO}"

cat > "${WORK}/moon.work" <<EOF
members = [
  "${SDK}",
  "hello-app",
]
EOF

cat > "${DEMO}/moon.mod" <<EOF
name = "demo/hello-app"
version = "0.1.0"
import {
  "objc2@0.1.0",
}
preferred_target = "native"
supported_targets = "native"
EOF

cat > "${DEMO}/moon.pkg" <<'EOF'
import {
  "objc2/Objc2Runtime",
  "objc2/Foundation",
  "objc2/CoreFoundation",
}
pkgtype(kind: "executable")
supported_targets = "native"
EOF

cat > "${DEMO}/main.mbt" <<'EOF'
fn main {
  let s = @Foundation.NSString::of("packed-sdk demo")
  println("NSString=\{s.to_str()} len=\{s.length()}")
  match @CoreFoundation.cfstring_from_str(b"cf") {
    None => println("CF none")
    Some(cf) => println("CF len=\{@CoreFoundation.cfstring_length(cf)}")
  }
  ignore(@Objc2Runtime.class_get(b"NSObject"))
  println("demo: ok")
}
EOF

echo "==> tarball $(ls -lh "${TARBALL}" | awk '{print $5,$9}')"
du -sh "${WORK}/${SDK}" "${WORK}/${SDK}/generated"

echo "==> moon run via workspace"
(
  cd "${DEMO}"
  moon run . --target native
)

BIN="$(find "${WORK}/_build" -type f -name 'hello-app.exe' ! -path '*.dSYM/*' | head -1 || true)"
if [[ -n "${BIN}" ]]; then
  echo "==> linked frameworks"
  otool -L "${BIN}" | rg -i 'Foundation|CoreFoundation|objc|AppKit|UIKit' || true
fi
echo "==> workspace ${WORK}"

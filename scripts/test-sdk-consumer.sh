#!/usr/bin/env bash
# Unpack a packed SDK tarball into a temporary workspace and run a minimal consumer app via moon.work.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

ROOT="$(pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/objc2-sdk-consumer.XXXXXX")"
trap 'rm -rf "${WORK}"' EXIT

mkdir -p _release
TARBALL="$(ls -1 "${ROOT}"/_release/objc2-*.tar.gz 2>/dev/null | tail -1 || true)"

# Repack by default so the consumer sees the current tree (a stale tarball
# would hide packaging regressions). OBJC2_SDK_REUSE=1 keeps an existing one.
if [[ "${OBJC2_SDK_REUSE:-0}" != 1 || -z "${TARBALL}" || ! -f "${TARBALL}" ]]; then
  echo "==> packing SDK"
  ./scripts/pack-sdk.sh
  TARBALL="$(ls -1 "${ROOT}"/_release/objc2-*.tar.gz | tail -1)"
fi

SDK="$(basename "${TARBALL}" .tar.gz)"
tar -xzf "${TARBALL}" -C "${WORK}"
for d in Objc2Tools examples; do
  if [[ -e "${WORK}/${SDK}/${d}" ]]; then
    echo "error: packed SDK contains ${d}/ (see .moonignore / pack-sdk.sh)" >&2
    exit 1
  fi
done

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
  "opraying/objc2@0.1.0",
}
preferred_target = "native"
supported_targets = "native"
EOF

cat > "${DEMO}/moon.pkg" <<'EOF'
import {
  "opraying/objc2/Objc2Runtime",
  "opraying/objc2/Foundation",
  "opraying/objc2/CoreFoundation",
}
pkgtype(kind: "executable")
supported_targets = "native"
EOF

cat > "${DEMO}/main.mbt" <<'EOF'
fn main {
  let s = @Foundation.NSString::of("packed-sdk demo")
  println("NSString=\{s.to_string()} len=\{s.length()}")
  match @CoreFoundation.cf_string_from_utf8(b"cf") {
    None => println("CF none")
    Some(cf) => println("CF len=\{@CoreFoundation.cfstring_length(cf.raw())}")
  }
  ignore(@Objc2Runtime.class_get(b"NSObject"))
  // CFRetained implements Eq / Hash / Show (CFEqual / CFHash / CFCopyDescription).
  let a = @Objc2Runtime.cfstring_from_string("cf-show").unwrap()
  let b = @Objc2Runtime.cfstring_from_string("cf-show").unwrap()
  if a != b || a.hash() != b.hash() || !a.to_string().contains("cf-show") {
    abort("CFRetained Eq / Hash / Show")
  }
  // Typed collections: lazy iter() and arr[i].
  let arr = @Foundation.NSArrayOf::from_array([s, @Foundation.NSString::of("two")])
  let joined = arr.iter().map(fn(x) { x.to_string() }).collect().join(",")
  println("NSArrayOf iter=\{joined} first=\{arr[0].unwrap().to_string()}")
  // ToNSString: generated NSString parameters take string literals.
  let m = @Foundation.NSMutableString::of("to")
  m.append_string("-nsstring")
  if !s.has_prefix("packed") || m.to_string() != "to-nsstring" {
    abort("ToNSString literal arguments")
  }
  println("ToNSString=\{m.to_string()}")
  println("demo: ok")
}
EOF

echo "==> tarball $(ls -lh "${TARBALL}" | awk '{print $5,$9}')"
du -sh "${WORK}/${SDK}" "${WORK}/${SDK}/generated"

echo "==> moon run via workspace"
(
  cd "${DEMO}"
  # The SDK's deployment floor (scripts/min-os.env), as an app would set it.
  # shellcheck source=min-os.env
  source "${WORK}/${SDK}/scripts/min-os.env"
  MACOSX_DEPLOYMENT_TARGET="${OBJC2_MIN_MACOS}" moon run . --target native
)

BIN="$(find "${WORK}/_build" -type f -name 'hello-app.exe' ! -path '*.dSYM/*' | head -1 || true)"
if [[ -n "${BIN}" ]]; then
  echo "==> linked frameworks"
  otool -L "${BIN}" | rg -i 'Foundation|CoreFoundation|objc|AppKit|UIKit' || true
  minos="$(otool -l "${BIN}" | awk '/LC_BUILD_VERSION/{f=1} f&&/minos/{print $2; exit}')"
  floor="$(source "${WORK}/${SDK}/scripts/min-os.env"; echo "${OBJC2_MIN_MACOS}")"
  echo "==> minos ${minos} (SDK floor ${floor})"
  [[ "${minos}" == "${floor}" ]] || { echo "error: app minos ${minos} != SDK floor ${floor}" >&2; exit 1; }
fi
echo "==> test-sdk-consumer: ok"

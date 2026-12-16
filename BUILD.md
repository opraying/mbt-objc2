# Build & generate

How to regenerate bindings and run tests **without rebuilding the world**.
Translator internals: `Objc2Tools/TRANSLATOR.md`.

## Two different jobs

| Job | Command surface | What it does | Cost |
| --- | --- | --- | --- |
| **Generate** | `objc2-build.sh generate …` / `moon run Objc2Tools` | clang → `.hir` cache → emit `generated/<Fw>/*.{m,mbt}` | See table below |
| **Compile / test** | `moon test -p opraying/objc2/<Pkg>` / `objc2-build.sh test` | Build **one** package’s `moon.pkg` import closure | Seconds–tens of s |

`moon test -p opraying/objc2/Foundation` does **not** compile AppKit/UIKit.  
A bare `moon run Objc2Tools` **does** walk every framework (use `-j` or `--only`).

Link flags: `scripts/prebuild.mbtx` + `OBJC2_TARGET` (default `macos`). Switching platforms does **not** require regenerating. For end-user macOS/iOS app bundling, signing, notarization, and Simulator/device deployment, use **`mx`** (`opraying/xtool`: `mx pack`, `mx run`, `mx dev`, `mx check`) rather than manual `bundle-app.sh` invocations.


### Apple documentation links (optional)

```bash
node scripts/fetch-doc-links.mjs        # ~40 s, writes Objc2Tools/doc-links.tsv (gitignored)
./scripts/objc2-build.sh generate -j 8  # links appear in every generated package
```

## Generate: single / batch / full

```bash
# Single package + forward required-crates (day to day)
./scripts/objc2-build.sh generate WebKit --with-deps

# Batch
./scripts/objc2-build.sh generate Foundation CoreFoundation AppKit --with-deps

# Full (emitter or SDK change). Parallel by dependency waves:
./scripts/objc2-build.sh generate -j 8

# Equivalent moon forms (note `--` before Objc2Tools flags)
moon run Objc2Tools --target native -- --only WebKit --with-deps
moon run Objc2Tools --target native -- --only Foundation --slices macos   # debug one slice
```

Default slices: `macos,ios-sim,tvos-sim,visionos-sim,watchos-sim` (one
platform-neutral tree; C functions absent from a slice resolve at run time).
Stub compile check per platform: `./scripts/check-stubs.sh macos ios-sim
tvos-sim visionos-sim maccatalyst` (`watchos-sim`: `CoreVideo` passes
10/10 with Metal-only tests guarded; handwritten `IOSurface` C fails there
because `IOSurface` does not exist on watchOS).

| Mode | When | Measured wall (this machine) |
| --- | --- | --- |
| `./scripts/objc2-build.sh check` (warm, 1 moon process) | Inner-loop type-check (R3) | **~0.33s** (cold 412 tasks: ~21s) |
| `./scripts/objc2-build.sh check Foundation AppKit` (1 moon process) | Named subset check | **~0.14s** |
| `./scripts/objc2-build.sh generate Foundation --force` (1 pkg, HIR warm) | Single-pkg inner loop (R1/R14) | **~1.96s** (stamp hit: **~0.44s**) |
| `./scripts/objc2-build.sh generate -j 8` (warm run-stamp fast path) | Accidental full run | **~0.44s** (22 MB RSS) |
| `./scripts/objc2-build.sh generate -j 8 --force` (HIR warm, stamps cold, release) | Emitter change, all packages (R2) | **~23.3s** |
| `./scripts/objc2-build.sh test` (host unit tests) | Unit test gate (R4) | **~1.84s** |
| `./scripts/objc2-build.sh pack --check` (stage + tar + publish-check) | Consumer SDK tarball (R7) | **~15.1s** |
| Cold `_cache/` (clang) | New machine / SDK upgrade | **~10 min** once |
| `./scripts/ci.sh` (default host gate: tree + 567 tests + 1 check + hello) | PR gate once at end (R6) | **~9.2s** |

`--with-deps` is **forward** only (Pkg → its deps). It does **not** rebuild dependents.
Pass `--force` (R14) to ignore `_cache/run.stamp` and `_cache/emit-stamps/` without deleting `_cache/clang-ir/`.
When no packages are named, `./scripts/objc2-build.sh generate` defaults to `-j 8` waves.

### Caches (`_cache/`, gitignored)

| Cache | Role | Bust when |
| --- | --- | --- |
| `_cache/run.stamp` | Whole-run fast-path stamp for default `generate` (skips wave launch when inputs unchanged) | Pass `--force` (R14) or edit any config / emitter / SDK |
| `_cache/clang-ir/vhir1/*.hir` | Compact IR (no `@json.parse` on hit) | SDK upgrade; bump `IR_CACHE_SCHEMA` |
| `_cache/emit-stamps/*.stamp` | Skip emit/write if inputs unchanged | Emitter change; bump `EMIT_SCHEMA` |
| `_cache/known.tsv` | Class→pkg map for parallel workers (each worker only sees packages before it in serial order, never its own) | Rewritten by `-j` before every wave; safe with a non-empty `generated/` |

```bash
OBJC2_IR_CACHE=0 …          # disable IR cache
OBJC2_GEN_TIMING=1 …        # per-package emit timings
OBJC2_FSYNC=1 …             # fsync each written file (default off)
rm -rf _cache               # full cold rebuild next generate
```

## Test / check (forced recipes)

| # | Situation | Command |
| --- | --- | --- |
| R1 | Inner loop (one package) | `./scripts/objc2-build.sh generate <Pkg> --with-deps` then `./scripts/objc2-build.sh check` |
| R2 | Regenerate all | `./scripts/objc2-build.sh generate -j 8` then `./scripts/objc2-build.sh check` |
| R3 | Type-check whole module (1 moon process) | `./scripts/objc2-build.sh check` |
| R4 | Host unit tests (`Objc2Encode`, `Objc2Tools`, `Objc2Runtime`, `Foundation` on macOS) | `./scripts/objc2-build.sh test` |
| R5 | Tree invariants | `./scripts/check-tree.sh` |
| R6 | PR gate (once; add `--apple` / `--sanitize` / `--all` when needed) | `./scripts/ci.sh` |
| R7 | Consumer SDK tarball | `./scripts/objc2-build.sh pack --check` |
| R13 | Non-macOS slice check/test | `./scripts/objc2-build.sh check --target ios-sim Foundation` / `./scripts/objc2-build.sh test --target ios-sim Foundation UIKit` |
| R14 | Ignore generate stamps | `./scripts/objc2-build.sh generate … --force` |
| R15 | Refresh package READMEs only | `moon run Objc2Tools --target native -- --readmes` |

On Ubuntu Cloud hosts without an Xcode SDK, run `./scripts/objc2-build.sh test` (`Objc2Encode` + `Objc2Tools` only) instead of Apple framework tests or `examples/hello`. On a Mac with Xcode, R3 is always one whole-module `./scripts/objc2-build.sh check`.

## Minimum OS (deployment floor)

`scripts/min-os.env` is the single setting (one line per platform; defaults
macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, visionOS 1.0, Mac Catalyst
17.0; an `OBJC2_MIN_MACOS=15.0`-style env var overrides). `objc2-build.sh`
exports it (`MACOSX_DEPLOYMENT_TARGET` on macOS, the `-target` triple of
`scripts/apple-cc/cc` elsewhere), `Objc2Tools` parses at it and guards
newer APIs (`Objc2Tools/TRANSLATOR.md` § Availability). After changing it:
`generate -j 8` (R2) when lowering; build/test drop stale C objects once
(`_build/.objc2-min-os` stamp) because moon does not fingerprint the
floor. Plain `moon test` without `objc2-build.sh env` builds at the host
OS version (ld then warns "built for newer macOS"). `./scripts/check-min-os.sh`
is the floor check (part of `ci.sh --apple`).

## Swift-only frameworks (Swift bridge)

Frameworks (or parts of frameworks) with no Objective-C or C API (`CryptoKit`,
`FoundationModels`, `ActivityKit`, `WidgetKit`, StoreKit 2 in `StoreKit/`) get a
hand-written Swift bridge: `<Pkg>/*.swift` with `@_cdecl("objc2_…")`
functions that take and return C types (byte buffers in, caller-owned
buffers out, negative return codes for errors), plus a MoonBit overlay that
binds them with `extern "C"`.

- `scripts/prebuild.mbtx` compiles every package's `*.swift` with
  `xcrun swiftc -emit-library -static` for the selected `OBJC2_TARGET` at
  the deployment floor (`scripts/min-os.env`) into
  `$MOON_BUILD_DIR/swift/<target>/lib<Pkg>Swift.a`, rebuilding when a source (or the hook) is
  newer. Registry consumers build it on first use (needs Xcode's Swift
  toolchain).
- Link flags: the archive, `-L<sdk>/usr/lib/swift`, the toolchain's
  compatibility-library directory and `-Wl,-rpath,/usr/lib/swift`. The
  object files carry their own `-lswiftCore` / `-framework` autolink
  entries; the Swift runtime is the OS copy (macOS 10.14.4+, iOS 12.2+).
- `scripts/check-c-extern-abi.mjs` accepts an `extern "C"` whose symbol
  is a `@_cdecl` in a co-located `.swift` file.
- Objects and async: a bridge takes Objc2Runtime handles (`Object`, `Block`)
  and turns them into raw `id`s with `objc2_unwrap`; it returns a +1 `id` as
  a new handle with `objc2_wrap_claimed` (both declared in Swift with
  `@_silgen_name`). An `async` Swift API completes an `AsyncBox` block
  `(id, NSError *)` from a `Task`; the MoonBit side is a `pub async fn` that
  awaits `box.wait_id_error()` and raises `CocoaError`
  (`FoundationModels/`).
- Frameworks newer than the floor go in `swift_weak_frameworks`
  (`scripts/prebuild.mbtx`): autolinking off, `-weak_framework`, every use behind
  `if #available` (and `#if canImport` for platforms without it).
- Swift values (`Product`, `VerificationResult<Transaction>`, `Activity<T>`)
  live in small `NSObject` boxes returned as handles; MoonBit wraps each in a
  struct with a private `Object` field. Fields are read through one
  `@_cdecl` per kind (`…_string(box, field)`, `…_date(box, field)`);
  string maps cross as JSON (`ActivityKit`).
- Repeating Swift streams (`Transaction.updates`, `Activity.pushTokenUpdates`)
  run in a `Task` owned by a listener box and call a MoonBit block on the
  **main queue** (MoonBit runs on the main thread). Cancelling the listener
  or dropping its last reference ends the task.
- A bridge can sit next to a generated ObjC package (`StoreKit/`): prebuild
  adds the Swift archive wherever that framework links.
- Generic Swift types the app must also compile (ActivityKit's
  `Objc2ActivityAttributes`, shared with the app's SwiftUI widget extension)
  live in their own `.swift` file in the package.
- Scope: system services only. Swift language / UI libraries (SwiftUI,
  Combine, Observation, SwiftData) are out of scope.
- Not generated yet: the bridge and its bindings are written by hand.

## Shipping (user-installable SDK)

### How an app uses it

One MoonBit module (`opraying/objc2`), many packages. Depend once; import the packages you need.

```bash
# in-repo demo
moon run examples/sdk-consumer --target native

# against a packed tarball
./scripts/test-sdk-consumer.sh
```

See `examples/sdk-consumer/`. It is a package in this module. `./scripts/test-sdk-consumer.sh` unpacks the tarball into a temporary `moon.work` and builds a separate consumer there.

Linking is **not** a per-framework download. `scripts/prebuild.mbtx` adds `-framework` flags only for the import closure of the executable. Verified: a binary that imports Foundation + CoreFoundation links those two frameworks and `libobjc`, not AppKit/UIKit.

Packed artifact (`objc2-0.1.0.tar.gz`): **~17MB compressed / ~240MB unpacked**. `generated/` is stored once; package `*.generated.*` are symlinks. You do not duplicate stubs per consumer.

### What works now

```bash
# Verify shippable tier (resolved stubs + 0-warning check)
./scripts/objc2-build.sh publish-check

# Pack a source SDK tarball (keeps package symlinks into generated/)
./scripts/objc2-build.sh pack --check -j 8
# → _release/objc2-<ver>.tar.gz + INSTALL.md
```

| Mode | Command |
| --- | --- |
| Single / batch generate | `generate Pkg… [--with-deps]` |
| Full generate | `generate -j 8` (workers use `--skip-moon-pkg`) |
| Gate | `publish-check` [Pkg…] (default = CI tier) |
| Consumer artifact | `pack [--generate] [--check]` |
| Apple `.app` bundle | `bundle <pkg-path> [--target macos\|ios-sim\|...] [--lsuielement] [--run -- args...]` |

### Apple `.app` bundles

Bare `moon run` executables have no `Info.plist` or `CFBundleIdentifier` (so APIs such as `UNUserNotificationCenter` reject them). Assemble, validate (`plutil -lint`), and ad-hoc sign a macOS or Simulator `.app` bundle with:

```bash
./scripts/objc2-build.sh bundle examples/counter --run -- --smoke
./scripts/objc2-build.sh bundle examples/menubar --lsuielement --run -- --smoke
./scripts/objc2-build.sh bundle examples/hello --target ios-sim
```

See `./scripts/bundle-app.sh --help` for `--bin`, `--bundle-id`, `--icon`, `--resource`, `--entitlements`, and `--sign` flags.

### Registry metadata (written vs remaining)

Written now:

- `name = "opraying/objc2"` and `repository = "https://github.com/opraying/mbt-objc2"` in `moon.mod`.
- `supported_targets = "native"` on the module (`preferred_target` still selects the default).
- `.moonignore` replaces `.gitignore` for `moon package` / `moon publish`. It repeats the junk and Rust-port exclusions and **includes** `generated/**` and `*.generated.{c,m,mbt}`. Git continues to ignore those stubs.

Remaining before a public registry release:

| Item | Notes |
| --- | --- |
| `moon package --list` | Verify the archived file list against `.moonignore`. |
| `moon login` then `moon publish` | Run when ready to publish to mooncakes.io. |
| Release notes for the smoke tier | Most packages are still smoke, not accepted. |
| Docs site / hosted CI | Not started. |

Non-macOS still cannot link Apple frameworks. The pack is a macOS source SDK.

### Cut a release

Bump `version` in `moon.mod`. Generate (`generate -j 8`), `publish-check`, then `pack --check` and `./scripts/test-sdk-consumer.sh`. Tag:

```bash
git tag -a "v$(node -e 'console.log(/version\s*=\s*"([^"]+)"/.exec(require("fs").readFileSync("moon.mod", "utf8"))[1])')" -m "opraying/objc2 release"
```

Attach `_release/objc2-*.tar.gz` to the release.

Skip triage: `Objc2Tools/TRANSLATOR.md`. A package is `accepted` only when its test says so.
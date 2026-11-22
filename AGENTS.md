# objc2

MoonBit bindings to Apple's Objective-C runtime. **No Rust as a dependency.** libobjc, CoreFoundation, clang, and (later) libffi are the reusable C libraries. objc2 `framework-crates` are copied in (Rust kept) as the port reference.

## Layout

| Path | Role |
| --- | --- |
| `Objc2Runtime/` | Hand-written C/ObjC: wrap/unwrap, typed sends, Blocks, `define_class` |
| `Objc2Encode/` | Apple `@encode` table |
| `Objc2Tools/` | clang → `.generated.m` stub + `.mbt`; `moon run Objc2Tools` writes `generated/` (union of SDK slices) |
| `scripts/prebuild.py` | moon prebuild: per-`OBJC2_TARGET` framework link flags |
| `scripts/apple-cc/`, `scripts/objc2-build.sh` | `MOON_CC` cross compiler; per-target check / test / build front end |
| `scripts/check-tree.sh`, `scripts/test-sdk-consumer.sh`, `scripts/new-app.sh` | Tree invariant check (symlinks + imports), packed-SDK consumer test, example app scaffold |
| `Foundation/` `AppKit/` `AccessoryAccess/` … | Apple frameworks. Directory and `@` alias are the Apple name (`@AppKit`). Every pkg has `moon.pkg`. |
| `generated/` | Translator output. Gitignored. `moon run Objc2Tools`. |
| `examples/hello/` | macOS smoke (prints and exits; CI) |
| `examples/showcase/` | macOS window: AppKit list/controls + Metal shader |
| `BUILD.md` | Generate / test cookbook (incremental vs full) |
| `README.md` | Human introduction. Not the command reference |
| `Objc2Tools/TRANSLATOR.md` | What the emitter can and cannot do |

MoonBit never calls `objc_msgSend` directly. Common ABIs share typed ObjC trampolines in `Objc2Runtime` (`msg_send_*`), and per-method long-tail stubs are emitted as Objective-C `.generated.m` files wrapped in `OBJC2_TRY` / `@catch` so Objective-C exceptions never unwind across MoonBit FFI. Every emitted class and protocol implements `ObjCObject` (`Eq`, `Hash`, `Show`, `@Objc2Runtime.cast[T, U]`), genuine CF types implement `IsCFType` (managed via `CFRetained[T]`), known Apple structs (`CGRect`, `NSRange`, `CMTime`, …) are named structs in `Objc2Runtime/values.mbt` (other structs are tuples), and `NSError **` methods `raise @Objc2Runtime.CocoaError`. Block args (`@?`) are `Block` and share the `id` trampoline ABI (`objc2_clone_gc_handle`). Block returns use `_Block_copy` (`msg_send_block` / `objc2_wrap_block_returned`). `-init*` methods retain `self` before send (`objc2_unwrap_init`) to balance Clang ARC `ns_consumes_self`. MoonBit's RC is single-threaded: a process-wide MoonBit lock (`objc2_gil_*`, `runtime.h`) is held while MoonBit runs; `OBJC2_TRY` / send.m trampolines and blocking C functions (`fn_releases_gil`) release it, callbacks (Blocks, IMPs) and heap-touching helpers take it (`OBJC2_GIL_HOLD_SCOPE`). New hand-written C that calls ObjC uses `OBJC2_TRY`; new C that touches the MoonBit heap takes the hold scope.

**Port loop:** what the translator can / cannot / has not yet done is `Objc2Tools/TRANSLATOR.md`. A crate that needs a new ABI or IR shape extends the translator (plus a tools test); it does not grow a private emitter.

`/* skip */` in `generated/` is a **triage list**, not permission to ignore the API. For each skip: **Cannot** (NSZone, IMP, va_list, bitfields) → leave skipped; **Not yet** (multi-out `id *`, Block signatures) → extend emit / trampolines, then regenerate; do **not** rewrite tests to dodge a general hole. `NSRange` / CFRange / `CGRect` / `CMTime` (args, single-call tuple getters & C-function returns) / any-position `NSError **` / single-slot `id *` (`Out[T]`) / `@sym:` `extern` constants / SIMD vector pointers / Block args (`@?`) / Block returns / C-function `@` args (`dispatch_queue_t`, `nw_*`, `id`) / named CF opaques (`TRef` / `^{T=}`) / `f`/`s`/`S`/`C` already emit. Long-tail `.generated.m` (`numberWithDouble:`) is already emitted — add a `send_name` key if that ABI is common, do not skip it.

Tests are black-box `*_test.mbt` and white-box `*_wbtest.mbt`. Do not add a white-box test next to an Apple `moon.pkg`. Generate/test recipes: **`BUILD.md`** (prefer incremental `generate <Pkg> --with-deps`; do not default to full `moon run Objc2Tools`).

## Forced recipes (pick the closest row; do not invent moon loops)

| # | Situation | Command (run from repo root) | Forbidden substitutes |
| --- | --- | --- | --- |
| R1 | Inner loop: one package after a translator / allowlist / `translation-config.toml` edit | `./scripts/objc2-build.sh generate <Pkg> --with-deps` then `./scripts/objc2-build.sh check` | `for p in …; generate $p`; raw `moon run Objc2Tools` without `--only`; `ci.sh` |
| R2 | Emitter schema bump, IR schema bump, or regenerate everything | `./scripts/objc2-build.sh generate -j 8` then `./scripts/objc2-build.sh check` | serial `generate` with no `-j`; per-package generate; `rm -rf _cache` unless schema changed |
| R3 | “Did I break types?” after a small MoonBit edit, no generate | `./scripts/objc2-build.sh check` | per-package `moon check` loop; whole `ci.sh` |
| R4 | Host unit tests for Tools / Runtime / Foundation | `./scripts/objc2-build.sh test` | bare `moon test` (whole module) |
| R5 | Tree / symlink / import invariants | `./scripts/check-tree.sh` | — |
| R6 | PR / release gate (**once**, at the end) | `./scripts/ci.sh` (add `--apple` / `--sanitize` / `--all` only when needed) | `ci.sh` after every file save; booting simulators in inner loop |
| R7 | Consumer SDK tarball | `./scripts/objc2-build.sh pack --check` | packing without `--check` when preparing a release |
| R13 | Apple non-macOS slice | `./scripts/objc2-build.sh check --target ios-sim Foundation` | `rm -rf _build` to switch slices (`--target-dir _build/<slice>` isolates) |
| R14 | Ignore generate caches (debug skip logic) | `./scripts/objc2-build.sh generate … --force` | deleting `_cache/` as the first move |
| R15 | README-only refresh | `moon run Objc2Tools --target native -- --readmes` | a full generate |

Platform extras: `./scripts/objc2-build.sh env --target ios-sim`, `./scripts/objc2-build.sh test --target ios-sim Foundation UIKit`, `./scripts/objc2-build.sh run examples/hello`, `./scripts/new-app.sh <name>`, `./scripts/test-sdk-consumer.sh`.

### Loop bans (do not)

- Do **not** loop `for p in …; moon check "$p"` or `for p in …; generate "$p"`. `objc2-build.sh check` is ONE `moon check` process.
- Do **not** wrap commands in `direnv exec <repo>` when `.envrc` is already allowed.
- Do **not** `rm -rf _build` or `_cache` to “make sure”; slices already isolate via `--target-dir _build/<target>`.
- Do **not** run `ci.sh` in a watch/save loop (run once at the end of a change).
- Do **not** put `timeout 60` around a gate that cannot finish in 60 s.

### Emitter & performance guardrails (ongoing development)

- **Write-if-changed & symlink preservation**: `Objc2Tools` must only write `generated/<Pkg>/*`, `moon.pkg`, or `<Pkg>/README.md` when content differs, and must check `readlink` before touching `<Pkg>/*.generated.*` symlinks so warm `moon check` stays incremental (~0.33s).
- **`--release` Tools & stamps**: `scripts/objc2-build.sh generate` runs `Objc2Tools` with `moon run --target native --release` (and `--jobs 8` wave parallelism on full runs); keep `_cache/run.stamp` fast-path and `_cache/emit-stamps/` intact.
- **Regression check**: After editing `scripts/{objc2-build,ci,pack-sdk}.sh` or `Objc2Tools/` emitters/caches, run `../../mbt-platforms/verify-script-ux.sh` and `../../mbt-platforms/bench-platforms.py --only objc2 --compare ../../mbt-platforms/.bench/after-opt.json`.
- **Integration sessions**: Follow R1–R15 strictly; keep machine-local paths/credentials out of this repo.

`.m` stubs compile with Xcode clang. Nix clang stays off `PATH` (see `flake.nix`).

**Multi-platform:** `generated/` and every `moon.pkg` are platform-neutral (union of SDK slices; `Objc2Tools/union.mbt`). `moon.pkg` carries **no link flags**: `scripts/prebuild.py` (module prebuild, needs `python3`) emits per-package `-framework` flags for `OBJC2_TARGET` (default `macos`) and moon propagates them to executables and tests. Other platforms: `OBJC2_TARGET=<t>` + `MOON_CC=scripts/apple-cc/cc` + `--target-dir _build/<t>` (`scripts/objc2-build.sh` sets all three). Never regenerate to switch platforms. Deployment floors: `scripts/min-os.env` only (never hard-code a `-target …NN` / `-m*-version-min`); lowering one needs R2. Details: `BUILD.md`, `Objc2Tools/TRANSLATOR.md` § Multi-platform.

## Cursor Cloud specific instructions (Ubuntu / no-SDK hosts ONLY)

This section applies **only** on Ubuntu Cloud images without an Xcode SDK. **On a Mac with Xcode, the inner loop is R1/R3 (one whole-module `./scripts/objc2-build.sh check`) — never loop 199 packages on macOS.**

- Verify with `moon version` and `./scripts/objc2-build.sh test` (on non-Darwin hosts this defaults to `Objc2Encode` + `Objc2Tools`).
- Do **not** run `moon test` on Apple framework packages or `moon run examples/hello --target native` on Cloud: those compile `.m` stubs and link Apple frameworks (AppKit, UIKit, …) and require the Xcode SDK. (`moon check --target native` only type-checks `.mbt` and `scripts/prebuild.py` emits `link_configs: []` when no SDK is present, but Cloud has no `generated/` tree.)
- `LIBCLANG_PATH` is set for the clang translator. There is no Apple SDK and no GNUstep in this image.
- Do not install Rust or the objc2 crates.
- `generated/` is gitignored; Cloud does not need it. Package `*.generated.{m,mbt}` are git symlinks (`core.symlinks=true`).

## Package READMEs

`Objc2Tools` writes `<Pkg>/README.md` for every framework with a `translation-config.toml`. `--readmes` refreshes them without parsing headers, and a generate of that package writes it again. Do not hand-edit those files. The root `README.md` is the human introduction; commands stay here and in `BUILD.md`.
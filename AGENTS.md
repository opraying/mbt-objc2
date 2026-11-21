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

## Build

```bash
direnv allow          # flake.nix → moon + LIBCLANG_PATH
./scripts/check-tree.sh
moon test -p opraying/objc2/Objc2Encode --target native
moon test -p opraying/objc2/Objc2Tools --target native
moon test -p opraying/objc2/Foundation --target native   # macOS; one package, not all SDKs
./scripts/objc2-build.sh generate Foundation --with-deps   # incremental regenerate
moon run examples/hello --target native
moon run examples/showcase --target native  # window; not for CI
./scripts/new-app.sh my-app                 # scaffold examples/my-app/
./scripts/test-sdk-consumer.sh              # unpack tarball + run consumer app
./scripts/objc2-build.sh test --target ios-sim Foundation UIKit   # simulator
# Full union only when every package must refresh — see BUILD.md
# moon run Objc2Tools --target native
moon run Objc2Tools --target native -- --readmes   # refresh <Pkg>/README.md only
```

`.m` stubs compile with Xcode clang. Nix clang stays off `PATH` (see `flake.nix`).

**Multi-platform:** `generated/` and every `moon.pkg` are platform-neutral (union of SDK slices; `Objc2Tools/union.mbt`). `moon.pkg` carries **no link flags**: `scripts/prebuild.py` (module prebuild, needs `python3`) emits per-package `-framework` flags for `OBJC2_TARGET` (default `macos`) and moon propagates them to executables and tests. Other platforms: `OBJC2_TARGET=<t>` + `MOON_CC=scripts/apple-cc/cc` + `--target-dir _build/<t>` (`scripts/objc2-build.sh` sets all three). Never regenerate to switch platforms. Details: `BUILD.md`, `Objc2Tools/TRANSLATOR.md` § Multi-platform.

## Cursor Cloud specific instructions

Cloud agents are Ubuntu. They get MoonBit + clang + libclang from `.cursor/Dockerfile` and `.cursor/install.sh`.

- Verify with `moon version`, `moon test -p opraying/objc2/Objc2Encode --target native`, and `moon test -p opraying/objc2/Objc2Tools --target native`.
- Do **not** whole-module `moon check` / `moon test`, and do **not** `moon run examples/hello --target native`. Those compile or link every Apple package (AppKit, UIKit, …) and need the Xcode SDK. Encode and tools have no Apple frameworks.
- `scripts/prebuild.py` runs on every moon command; without an Apple SDK it emits no link flags (encode / tools need none).
- `LIBCLANG_PATH` is set for the later clang translator. There is no Apple SDK and no GNUstep in this image.
- Do not install Rust or the objc2 crates.
- `generated/` is gitignored; Cloud does not need it. Package `*.generated.{m,mbt}` are git symlinks (`core.symlinks=true`).

## Package READMEs

`Objc2Tools` writes `<Pkg>/README.md` for every framework with a `translation-config.toml`. `--readmes` refreshes them without parsing headers, and a generate of that package writes it again. Do not hand-edit those files. The root `README.md` is the human introduction; commands stay here and in `BUILD.md`.
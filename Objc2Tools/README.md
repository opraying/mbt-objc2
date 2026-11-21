# Objc2Tools

clang reads headers and emits MoonBit facades plus long-tail C into
`../generated/<Framework>/`. Ported packages symlink those files next
to `moon.pkg`. Common messages call shared `Objc2Runtime` trampolines
(`msg_send_*`). It does not emit MoonBit that calls `objc_msgSend`. The
runtime in `../Objc2Runtime` owns messaging.

**Port loop — what emit can / cannot / has not yet done:**
[`TRANSLATOR.md`](TRANSLATOR.md). Read that before covering a crate.
Skips in generated C are the backlog; new ABIs go into `trampoline.mbt`
+ `Objc2Runtime/send.m`, not into the Apple package.

Language is MoonBit + C — not a Rust dependency. Do not vendor objc2 or
run `header-translator`. toml is a skiplist copied from objc2.

## B1 — IR

`parse_header` walks a fixture with libclang (`dlopen` of `LIBCLANG_PATH`) and
returns classes / selectors / argument and return types (`spelling` + `@encode`
string) / nullability.

## B2 — emit C + `.mbt`

`emit` walks that IR and writes:

- MoonBit methods that call shared trampolines when `send_of` matches
  (`Tiny::foo` → `msg_send_i32`, `Tiny::new` → `msg_send_id` + A2 `New`)
- a per-method C function only for the long tail (structs, out-params,
  >6 args, unknown encode)
- a `moon.pkg` `native-stub` snippet (slim C prelude when every method
  is a trampoline)

Goldens: `testdata/tiny.generated.c`, `tiny.generated.mbt`,
`tiny.moon.pkg.snippet`. 0-arg methods (`v`/`B`/`i`/`q`/`d`/`@`); B4 adds
arg helpers.

## B3 — `translation-config.toml`

Each framework package keeps a `translation-config.toml`. Default is
emit-all; `*.skipped` is the skiplist. Entities whose header lives in
another `<Framework>.framework` are dropped so umbrellas do not steal
types. `required-crates` orders generate bottom-up. `parse_config` also
applies:

- `class.X.methods.SEL.skipped = true` — do not emit
- `class.X.methods.SEL.renamed = "name"` — MoonBit fn name; C symbol stays selector-based
- `class.X.methods.SEL.return.nullability = "nullable"` / `"nonnull"`
- `class.X.methods.SEL.arguments.N.nullability = ...`
- `class.X.skipped = true`
- `allowlist = ["Class.selector"]` — only listed selectors are emitted
- `unsafe = true` — ignored (everything is FFI; no Rust `unsafe`)

Done-when: Tiny.h + `testdata/tiny.skip-foo.toml` → golden has no `foo`.

## B4 — Foundation allowlist stubs

Hand-minimized headers in `sdk-stubs/` (not the Xcode SDK, not AppKit):

- `NSObject`: `hash`, `description`, `isEqual:`
- `NSString`: `UTF8String`, `length`, `stringWithUTF8String:`
- `NSData`: `dataWithBytes:length:`, `length`, `bytes`
- `NSArray`: `count`, `objectAtIndex:` (bounds-unchecked; emitted)

`Foundation/translation-config.toml` allowlist. Grow it there, not in emit.
`emit_with_config` writes C stubs + MoonBit `pub extern "C"` facades.

Arg methods call extra A1-style helpers (`objc2_msg_send_bool_id`,
`_id_cstr`, `_id_u64`, `_id_ptr_u64`, `_cstr`, `_ptr`). Runtime now
implements those helpers. `const` encodings `r*` / `r^v` map like
`*` / `^v`. `NSUInteger` (`Q`) is `Int64`. `UTF8String` is `Bytes`;
`NSData.bytes` is generated `Ptr` (interior pointer, not `Object`).
MoonBit still never calls `objc_msgSend`.

## C1 — `CoreFoundation`

C functions, not ObjC methods. Allowlist: `CFRetain` / `CFRelease` /
`CFStringGetLength` / `CFStringCreateWithCString`. Pass-through ABIs bind
those symbols from MoonBit (no `objc_msgSend`, no `objc2_*` wrapper).
`CFType` is `#external` (raw `CFTypeRef`); Create is +1, caller
`CFRelease`s.

Hand-minimized header: `sdk-stubs/CoreFoundation.h`. Package:
`CoreFoundation/` (`@CoreFoundation`, symlink to `generated/CoreFoundation/` +
`cf_string_from_utf8` / `cfstring_length`). Do not add AppKit. C2–C5 are
not this ticket.

macOS: `CFString` length via `cf_string_from_utf8` + `cfstring_length`.
Do not `moon run` native on Cloud.

## C2 — `Foundation`

ObjC methods from B4 allowlist v1 (`NSObject` / `NSString` / `NSData` /
`NSArray`). Stubs call A1 typed sends (no `objc_msgSend` from MoonBit).
`Object` is `pub using` from `opraying/objc2/Objc2Runtime`. Create-style class methods
use family Other (+0 then retain).

Package: `Foundation/` (`@Foundation`, symlink to `generated/Foundation/` +
handwritten `nsstring.mbt`). Do not add AppKit. C3–C5 and D are not this
ticket.

macOS: hello NSString via generated API —
`nsstring_from_utf8(b"hello, objc2")` then `nsstring_length` is 12.
Do not `moon run` native on Cloud.

## C3 — `quartz-core`

ObjC methods: `CAMetalLayer` `new` and `drawableSize`.
`+[CAMetalLayer new]` uses A2 family New. `drawableSize` is `CGSize`
(`{CGSize=dd}`); C splits width/height as `Double` (MoonBit has no
struct FFI). `setDrawableSize:` is the property setter (two doubles
packed in C). Stubs call A1 typed sends for `new`; CGSize uses a
fixed-signature `objc_msgSend` cast in C, not from MoonBit.

Hand-minimized header: `sdk-stubs/QuartzCore.h`. Package:
`quartz-core/` (symlink to `generated/QuartzCore/` + handwritten
`ca.mbt`). Do not add AppKit. Do not add Metal / CoreVideo. D is not
this ticket.

macOS: `cametallayer_layer()` is non-nil. Do not `moon run` native
on Cloud.

## C4 — `metal`

`MTLCreateSystemDefaultDevice` (C, `NS_RETURNS_RETAINED` / +1 wrap) plus
ObjC methods from allowlist v1 (`MTLDevice.name` /
`MTLDevice.newCommandQueue` / `MTLTexture.width` / `height` /
`pixelFormat`). Stubs call A1 typed sends (no `objc_msgSend` from
MoonBit). `Object` is `pub using` from `opraying/objc2/Objc2Runtime`. Pixel format
enum is hand constants in `metal/mtl.mbt`, not generated.

Package: `metal/` (symlink to `generated/Metal/` + handwritten
`mtl.mbt`). Do not add AppKit. C3 quartz-core, C5 core-video, and D are
not this ticket.

macOS: `mtl_system_default_device()` is non-nil. Link `-framework Metal -lobjc`.
Do not `moon run` native on Cloud.

## C5 — `core-video` + `io-surface`

C functions, not ObjC methods. Allowlist: `CVMetalTextureCacheCreate`
and import plane (`CVMetalTextureCacheCreateTextureFromImage`,
`IOSurfaceGetWidthOfPlane` / `IOSurfaceGetHeightOfPlane`). Wrappers
call those symbols directly (no `objc_msgSend`). `CFType` is
`#external`. Combined as one slice.

Hand-minimized headers: `sdk-stubs/CoreVideo.h`, `sdk-stubs/IOSurface.h`.
Packages: `core-video/` and `io-surface/` (symlinks to
`generated/CoreVideo/` and `generated/IOSurface/`). Do not add AppKit.
QuartzCore and Metal are other tickets. D holt is not this ticket.

macOS: skip if no device; compile is enough at first.
Do not `moon run` native on Cloud.

```bash
moon check --target native
moon test --target native -p opraying/objc2/Objc2Tools
```

## Regenerating goldens

**Prefer incremental** (see repo-root `BUILD.md`):

```bash
./scripts/objc2-build.sh generate Foundation --with-deps
# or: moon run Objc2Tools --target native -- --only Foundation --with-deps
```

Full union (every package, macos+ios-sim, ~10 min):

```bash
moon run Objc2Tools --target native
```

SDK emit goes to `generated/<Framework>/`. The CLI discovers
`*/translation-config.toml` next to a `moon.pkg`; each package keeps a
relative symlink so `native-stub` sits next to `moon.pkg`. Tiny.h fixtures
stay under `testdata/`.

**Cloud / no Apple SDK:** do not `moon run` the generator for real SDKs.
Wbtests parse `testdata/Tiny.h` and `sdk-stubs/*.h` only.

Inputs later: Xcode SDK. `LIBCLANG_PATH` comes from `flake.nix` or the Cloud
image (`/usr/lib/llvm-18/lib`).

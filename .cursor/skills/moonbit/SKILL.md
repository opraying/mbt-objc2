---
name: moonbit
description: >-
  Write and review MoonBit (MBT) in objc2 — moon.mod/moon.pkg, native FFI,
  C/ObjC stubs, #borrow/#owned, external objects, and libobjc wrapping.
  Use when editing .mbt, moon.pkg, moon.mod, native-stub, extern "C",
  Objective-C interop, NSString/SEL/Class, or when the user says MBT,
  MoonBit, moon, or objc.
---

# MoonBit in objc2

This repo is MoonBit + C/ObjC. **No Rust.** libobjc is the runtime; MoonBit never calls `objc_msgSend` itself.

Read this skill before adding FFI, stubs, packages, or generated bindings.

## Layout

| Path                                | Role                                                                             |
| ----------------------------------- | -------------------------------------------------------------------------------- |
| `Objc2Runtime/`                     | Hand-written C/ObjC + MoonBit types (`Object`, `NullableObject`, `Sel`, `Class`) |
| `Objc2Encode/`                      | Apple `@encode`                                                                  |
| `Objc2Tools/`                       | clang → C stub + `.mbt`; `moon run Objc2Tools` writes `generated/`               |
| `Foundation/` `AppKit/` …           | Apple frameworks. Dir and `@` alias are the Apple name (`@AppKit`)             |
| `examples/hello/`                   | Native smoke executable                                                          |
| `generated/`                        | SDK emit (objc2-generated analogue). Gitignored. Not a MoonBit package.          |
| `AGENTS.md`                         | Test layout: `*_test.mbt` / `*_wbtest.mbt`, `port-status`                         |
| `flake.nix`                         | `moon` + `LIBCLANG_PATH`; Nix clang stays off `PATH`                             |

Module file is `moon.mod` (not `moon.mod.json`). Package file is `moon.pkg`. `preferred_target = "native"`.

## Commands

macOS (flake):

```bash
direnv allow                          # flake shell
moon test -p objc2/Objc2Encode --target native
moon test -p objc2/Objc2Tools --target native
moon test --target native             # expected fail on unported Apple pkgs
moon run examples/hello --target native
```

Cursor Cloud (Ubuntu, `.cursor/Dockerfile`):

```bash
moon version
moon test -p objc2/Objc2Encode --target native
moon test -p objc2/Objc2Tools --target native
```

Do not whole-module `moon check` / `moon test` on Cloud (195 Apple packages, no SDK). See `AGENTS.md`.

`.m` stubs compile with **Xcode `/usr/bin/cc`**. Do not put Nix clang on `PATH` (it injects `-mmacos-version-min` and breaks later iOS simulator targets).

## Package shape

```
// Objc2Runtime/moon.pkg
supported_targets = "native"

options(
  "native-stub": [ "runtime.m", "send.m" ],
  link: {
    "native": {
      "cc-link-flags": "-framework Foundation -lobjc",
    },
  },
)
```

- Stubs listed in `native-stub` must sit **in the same directory** as `moon.pkg`. SDK stubs are **symlinks** into `generated/<Framework>/` (git needs `core.symlinks=true`). Do not copy emit into the package; do not put `moon.pkg` under `generated/`.
- Link flags **do not inherit**. An executable that imports `objc2/Objc2Runtime` must repeat `-framework Foundation -lobjc`.
- Gate files with `targets` if a package ever grows a non-native file. This repo is native-only.

Executables:

```
pkgtype(kind: "executable")
```

## FFI rules

Keep `extern "C"` private-ish; wrap with a small public MoonBit API.

| C                                 | MoonBit                                                                                                                                                                |
| --------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `int32_t`                         | `Int` / `Int32`                                                                                                                                                        |
| `double`                          | `Double`                                                                                                                                                               |
| `void`                            | `Unit`                                                                                                                                                                 |
| GC-managed `id` (+1)              | `type Object` + `moonbit_make_external_object`                                                                                                                         |
| nullable `id` from C              | `#external` `NullableObject` (NULL or wrapped `Object`); `adopt_object` → `Object?`. Do **not** return `Object?` from `extern "C"` — Option of a GC type has no C ABI. |
| immortal `Class` / interned `SEL` | `#external` `type Class` / `type Sel`                                                                                                                                  |
| UTF-8 buffer                      | `Bytes` + `#borrow` if C does not store it                                                                                                                             |
| function pointer, no capture      | `FuncRef[T]`                                                                                                                                                           |

Annotate **every** non-primitive parameter `#borrow(...)` or `#owned(...)`.

- `#borrow` — C reads for the call only.
- `#owned` — C must `moonbit_decref` exactly once on every path.
- Unsure if C stores the pointer → not `#borrow`.

`#external` is its own line above `type`.

Structs and payload enums have **no stable ABI**. Do not pass a MoonBit `struct` to C. Split fields, use `Bytes`, or keep the struct on the C side.

## ObjC wrapping

1. Every message is a **fixed-signature C function**. Common ABIs live in `Objc2Runtime` (`msg_send_*` in `runtime.m` / `send.m`). Generated methods call those. Per-selector C is only the long tail.
2. `objc_msgSend` is cast **only in that C**. Generated `.mbt` must not mention it.
3. Objects that MoonBit owns are `+1`. Wrap with `moonbit_make_external_object`; the finalizer `[obj release]`s. Do not `free` the container.
4. `alloc`/`new`/`copy`/`mutableCopy`/`init` → wrap as-is (+1). Other `id` returns → `[result retain]` then wrap (or `objc_retainAutoreleasedReturnValue` later).
5. `SEL` / `Class` are `#external`. Do not release them.
6. `CGRect` and friends stay in C. MoonBit sees `Double` fields or an opaque handle.
7. `FuncRef` cannot capture. Blocks and delegate IMPs are C trampolines; `moonbit_incref` any closure they hold.
8. Do not generate MoonBit that calls `objc_msgSend`. Generate `.mbt` that calls `@Objc2Runtime.msg_send_*`; emit per-method C only when `send_of` is `None`.

Existing helpers in `Objc2Runtime/runtime.m`: `objc2_wrap` (+1), `objc2_unwrap`, `objc2_nsstring_from_utf8`, `objc2_nsstring_length`.

## C stub checklist

```c
#include <moonbit.h>
#import <Foundation/Foundation.h>

MOONBIT_FFI_EXPORT
void *objc2_nsstring_from_utf8(moonbit_bytes_t utf8) { ... }
```

- Include `moonbit.h`.
- Export with `MOONBIT_FFI_EXPORT` when the symbol is a dedicated wrapper (optional if the `extern` name is the function itself and the compiler sees it).
- Finalizer releases **only** the inner `id`.
- Copy `Bytes` if you need a C string that outlives the call; with `#borrow`, the buffer is valid for the call only. `Bytes` is NUL-terminated by the runtime for the duration of the call.
- ObjC retain/release in `.m` via `[obj retain]` / `[obj release]` (MRC). Do not rely on undeclared `objc_retain` unless you include the right header.

## Translator

`Objc2Tools/` reads SDK headers via clang and emits trampoline `.mbt` + long-tail C into `generated/<Framework>/` for **every** crate with `translation-config.toml`. Every Apple package has `moon.pkg`. Default is **emit all**; toml is a **skiplist**. `unsafe = true` does not skip. Import Apple packages as `@AppKit` / `"objc2/AppKit"` (framework PascalCase, not `@app-kit` or `@appKit`).

**Can / cannot / not yet** — `Objc2Tools/TRANSLATOR.md` skip triage. Port-loop agents read that before covering a crate. New ABIs go in `send.m` + `trampoline.mbt` `send_name`, not in the Apple package. `/* skip */` is a triage list: Cannot stay skipped; Not yet extends the translator; do not rewrite tests to dodge a general hole.

Tests: `AGENTS.md`.

## Do not

- Add Rust, `objc2` crates, or `header-translator` as a runtime dep.
- Call `objc_msgSend` from `.mbt`.
- Use MoonBit `struct` as an FFI argument.
- Put Nix clang on `PATH`.
- Copy `_build/` or `pkg.generated.mbti` into git.
- Copy translator emit into a package directory; keep the symlink into `generated/`.
- Edit `generated/` by hand.

# ObjC details

Use with [SKILL.md](SKILL.md). Apple's trampoline is not a stable `extern "C"` symbol MoonBit can declare.

## Why a C layer exists

`objc_msgSend` must be cast to the method's prototype. On aarch64 that is almost always `objc_msgSend`; x86_64 still has `_stret` / `_fpret`. MoonBit FFI cannot transmute function pointers. Shared typed trampolines in `Objc2Runtime` cover the common ABIs. Per-method C is only for structs, out-params, and other long-tail signatures.

## Memory

Cocoa family (caller owns, +1): names starting `alloc`, `new`, `copy`, `mutableCopy`, `init`.

Everything else: treat as +0 / autoreleased; retain before wrap.

MoonBit GC finalizers are **not** timely. Fine for `NSString`. For `NSWindow`, `CAMetalLayer`, Metal textures, expose an explicit `release()` as well.

Delegate cycles: ObjC strong + GC wrap will leak. Use weak on the ObjC side or an explicit unregister.

## Types this repo already has

- `Object` — GC payload, finalizer releases
- `Sel` — `#external`
- `Class` — `#external`
- `msg_send_id(Class, Sel) -> Object` — class method, `id` result, retain+wrap

Instance `msg_send` should take unwrapped `id` on the C side (`objc2_unwrap`), not the payload pointer.

## Generation target

```
clang AST → send_of(encode) → Tiny::foo → @Objc2Runtime.msg_send_i32(...)
          → None            → objc2_NSError_errorWithDomain_... (long-tail C)
```

Default is emit-all; toml is a skiplist. Do not dump AppKit as a handwritten port.

Port loop: `Objc2Tools/TRANSLATOR.md` skip triage (Cannot / Not yet / already emitted). `/* skip */` in generated C is the per-crate backlog to classify, not to ignore.

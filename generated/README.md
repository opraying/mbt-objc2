# generated

Automatically generated MoonBit facades, plus long-tail C stubs. Common
messages call shared `Objc2Runtime` trampolines. Same role as
[objc2-generated](https://github.com/madsmtm/objc2-generated): keep the
handwritten tree free of clang emit, then associate each framework package
with a relative symlink.

Do not edit these files. Change the package's `translation-config.toml`
(next to `moon.pkg`, same place objc2 keeps crate config) and run:

```bash
moon run Objc2Tools --target native
```

Tiny.h fixtures stay under `Objc2Tools/testdata/` (translator tests, not
SDK output).

## Layout

Apple framework names, one directory each:

| Directory | MoonBit package / `@` alias | Symlink next to `moon.pkg` |
| --- | --- | --- |
| `Foundation/` | `Foundation/` `@Foundation` | `foundation.generated.{c,mbt}` |
| `CoreFoundation/` | `CoreFoundation/` `@CoreFoundation` | `cf.generated.{c,mbt}` |
| `QuartzCore/` | `QuartzCore/` `@QuartzCore` | `quartz-core.generated.{c,mbt}` |
| `Metal/` | `Metal/` `@Metal` | `metal.generated.{c,mbt}` |
| `CoreVideo/` | `CoreVideo/` `@CoreVideo` | `cv.generated.{c,mbt}` |
| `IOSurface/` | `IOSurface/` `@IOSurface` | `iosurface.generated.{c,mbt}` |
| `AppKit/` | `AppKit/` `@AppKit` | `app-kit.generated.{c,mbt}` |

MoonBit requires every `native-stub` source to sit in the same directory as
`moon.pkg`. The package keeps a symlink, not a copy:

```
Foundation/foundation.generated.c -> ../generated/Foundation/foundation.generated.c
```

Handwritten convenience (`nsstring.mbt`, `cf.mbt`, `cv_helpers.m`, …) stays
in the package. `generated/` is not a MoonBit package (no `moon.pkg`).
Named non-`CF*` opaque pointers are `#external` types in
`Objc2Runtime` (`object.mbt` spine + `opaques.generated.mbt`,
with `adopt_t` / `null_t`).

Git needs symlink support (`core.symlinks=true`), same constraint as objc2
on Windows.

## Git

This directory is **not** in the main repo (gitignored except this README).
Populate locally with:

```bash
moon run Objc2Tools --target native
```

Cloud does not need it (encode + translator tests use `Objc2Tools/testdata/`).

Later this can be a git submodule (`objc2-generated`), matching objc2's
`generated` → `objc2-generated.git`. Until that remote exists, keep it
local.

When splitting:

1. Push this tree to `objc2-generated`.
2. `git submodule add <url> generated`
3. Commit the pointer in the main repo; bump it after each translate.

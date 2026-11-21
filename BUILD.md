# Build & generate

How to regenerate bindings and run tests **without rebuilding the world**.
Translator internals: `Objc2Tools/TRANSLATOR.md`.

## Two different jobs

| Job | Command surface | What it does | Cost |
| --- | --- | --- | --- |
| **Generate** | `objc2-build.sh generate …` / `moon run Objc2Tools` | clang → `.hir` cache → emit `generated/<Fw>/*.{m,mbt}` | See table below |
| **Compile / test** | `moon test -p objc2/<Pkg>` / `objc2-build.sh test` | Build **one** package’s `moon.pkg` import closure | Seconds–tens of s |

`moon test -p objc2/Foundation` does **not** compile AppKit/UIKit.  
A bare `moon run Objc2Tools` **does** walk every framework (use `-j` or `--only`).

Link flags: `scripts/prebuild.py` + `OBJC2_TARGET` (default `macos`). Switching platforms does **not** require regenerating.


### Apple documentation links (optional)

```bash
python3 scripts/fetch-doc-links.py      # ~40 s, writes Objc2Tools/doc-links.tsv (gitignored)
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
tvos-sim visionos-sim maccatalyst` (watchos-sim: handwritten IOSurface /
CoreVideo C fails there, IOSurface does not exist on watchOS).

| Mode | When | Typical wall (this machine) |
| --- | --- | --- |
| `--only` / `generate Pkg` | Editing one framework | seconds–tens of s |
| `generate -j 8` (HIR warm, stamps cold) | Emitter change, need all packages | **~30s** |
| `generate` / `moon run Objc2Tools` serial (HIR warm) | Same, no parallel | ~45s |
| Unchanged tree (emit-stamp hit) | Accidental full run | **~3s** |
| Cold `_cache/` (clang) | New machine / SDK upgrade | **~10 min** once |

`--with-deps` is **forward** only (Pkg → its deps). It does **not** rebuild dependents.

### Caches (`_cache/`, gitignored)

| Cache | Role | Bust when |
| --- | --- | --- |
| `_cache/clang-ir/vhir1/*.hir` | Compact IR (no `@json.parse` on hit) | SDK upgrade; bump `IR_CACHE_SCHEMA` |
| `_cache/emit-stamps/*.stamp` | Skip emit/write if inputs unchanged | Emitter change; bump `EMIT_SCHEMA` |
| `_cache/known.tsv` | Class→pkg map for parallel workers (each worker only sees packages before it in serial order, never its own) | Rewritten by `-j` before every wave; safe with a non-empty `generated/` |

```bash
OBJC2_IR_CACHE=0 …          # disable IR cache
OBJC2_GEN_TIMING=1 …        # per-package emit timings
OBJC2_FSYNC=1 …             # fsync each written file (default off)
rm -rf _cache               # full cold rebuild next generate
```

## Test / check

```bash
# Floor (no Apple frameworks)
moon test -p objc2/Objc2Encode --target native
moon test -p objc2/Objc2Tools --target native

# One Apple package
moon test -p objc2/Foundation --target native
./scripts/objc2-build.sh test Foundation

# Simulator (same generated/; different link + cc)
./scripts/objc2-build.sh test --target ios-sim Foundation UIKit

./scripts/objc2-build.sh check Foundation   # 0-warning moon check
moon run examples/hello --target native     # macOS smoke (exits)
moon run examples/showcase --target native  # macOS window + Metal shader
```

Do **not** whole-module `moon check` / `moon test` until every crate is ported.

## Shipping (user-installable SDK)

### How an app uses it

One MoonBit module (`objc2`), many packages. Depend once; import the packages you need.

```bash
# in-repo demo
moon run examples/sdk-consumer --target native

# against a packed tarball
./scripts/demo-sdk-consumer.sh
```

See `examples/sdk-consumer/`. `moon.work` resolves the local module (new `moon.mod` path deps are deprecated).

Linking is **not** a per-framework download. `scripts/prebuild.py` adds `-framework` flags only for the import closure of the executable. Verified: a binary that imports Foundation + CoreFoundation links those two frameworks and `libobjc`, not AppKit/UIKit.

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

### Registry metadata (written vs TODO)

Written now:

- `supported_targets = "native"` on the module (`preferred_target` still selects the default).
- `.moonignore` replaces `.gitignore` for `moon package` / `moon publish`. It repeats the junk and Rust-port exclusions and **includes** `generated/**` and `*.generated.{c,m,mbt}`. Git continues to ignore those stubs.

TODO — do not do these until a real publish:

| TODO | Why it waits |
| --- | --- |
| `name = "author/objc2"` | Registry requires `author/module`. Renaming rewrites every `"objc2/..."` import. |
| `repository = "<public git URL>"` | `moon package` rejects an empty repository. No public URL is set yet. |
| `moon login` then `moon publish` | Needs the two fields above. Not run. |
| `moon package --list` | Fails on name + repository before `.moonignore` is applied. Re-check the file list then. |
| Release notes for the smoke tier | Most packages are still smoke, not accepted. |
| Docs site / hosted CI | Not started. |

Non-macOS still cannot link Apple frameworks. The pack is a macOS source SDK.

### Cut a release

Bump `version` in `moon.mod`. Generate (`generate -j 8`), `publish-check`, then `pack --check`. Tag:

```bash
git tag -a "v$(python3 -c 'import re;print(re.search(r"version\s*=\s*\"([^\"]+)\"",open("moon.mod").read()).group(1))')" -m "objc2 release"
```

Attach `_release/objc2-*.tar.gz` to the release. `moon publish` stays a TODO until the module name is `author/objc2` and `repository` is a public URL (see the table above). That rename changes every import.

Skip triage: `Objc2Tools/TRANSLATOR.md`. A package is `accepted` only when its test says so.
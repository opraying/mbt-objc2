# objc2 (`mbt-objc2`)

MoonBit bindings to Apple's Objective-C runtime (`opraying/objc2`, `native` target: macOS, iOS, tvOS, watchOS, visionOS, Mac Catalyst). **No Rust dependency.** Hand-written runtime + libclang translator; Apple frameworks are generated into the `generated/` submodule.

## Layout

| Path | Role |
| --- | --- |
| `Objc2Runtime/` | Hand-written C/ObjC runtime: wrap/unwrap, typed sends, Blocks, `define_class`, `CocoaError`, scoped GIL |
| `Objc2Encode/` | Apple `@encode` table |
| `Objc2Tools/` | libclang IR parser & generator (`Objc2Tools/TRANSLATOR.md`) |
| `Dispatch/`, `Sqlite3/` | Hand-written GCD and SQLite wrappers |
| `Foundation/`, `AppKit/`, `UIKit/`, ... | Apple frameworks (PascalCase `@Pkg`). Hand-written overlays live alongside `<Pkg>/*.generated.{m,mbt}` symlinks |
| `generated/` | `opraying/mbt-generated` submodule (branch `objc2`); `<Pkg>/*.generated.{m,mbt}` are tracked relative symlinks |
| `scripts/` | `objc2-build.sh`, `ci.sh`, `check-tree.sh`, `prebuild.mbtx`, `apple-cc/`, `min-os.env`, `pack-sdk.sh`, `test-sdk-consumer.sh`, `new-app.sh` |
| `examples/` | `hello/` (headless smoke), `showcase/`, `menubar/`, `counter/`, `habits/` |
| `BUILD.md`, `README.md` | Build/generate cookbook and human introduction (`Objc2Tools/TRANSLATOR.md` for translator contract) |

## Invariants

- **Generated bindings & package READMEs**: Stubs live in the `generated/` submodule (`opraying/mbt-generated`, branch `objc2`) and are linked as tracked `<Pkg>/*.generated.{m,mbt}` symlinks. Never edit `generated/` or `<Pkg>/README.md` by hand; after regenerating, commit inside `generated/` and bump the submodule pointer.
- **No direct `objc_msgSend` from MoonBit**: Common ABIs share typed trampolines in `Objc2Runtime` (`msg_send_*`); long-tail stubs emit `.generated.m` wrapped in `OBJC2_TRY`/`@catch` so ObjC exceptions never unwind across FFI.
- **Ownership & Scoped GIL**: Emitted classes/protocols implement `ObjCObject`, genuine CF types implement `IsCFType` (`CFRetained[T]`), `NSError **` raises `CocoaError`, `-init*` retains `self` (`objc2_unwrap_init`), and Block returns use `_Block_copy`. Single-threaded MoonBit RC is protected by `objc2_gil_*`: foreign/blocking C releases it, callbacks/heap-touching C take `OBJC2_GIL_HOLD_SCOPE`.
- **Perceus Interior-Pointer Safety**: Never call unretained interior-pointer getters (`.cg_color()`, `.cg_image()`, `.cg_path()`, `.cg_color_space()`, `.cg_image_for_proposed_rect_context_hints()`, `.__bytes()`, `.__mutableBytes()`, `.bitmap_data()`) on temporary expressions or last-use owners — Perceus RC drops the owning Objective-C object before the outer call consumes the raw `#external` pointer (UAF). Always use scoped/owned helpers (`with_cg_color`, `retained_cg_color`, `with_cg_image`, `retained_cg_image`, `to_rgba_bytes`, `with_cg_path`, `with_bytes_raw`, `with_bitmap_data_raw`, `CALayer::set_border_color_rgba`) or place `defer @Objc2Runtime.keep_alive(owner)` immediately after extraction (`scripts/check-mbt-idioms.mjs` enforces 0 dangling chains).
- **moonfmt is canonical**: `objc2-build.sh generate` ends with `scripts/check-fmt.sh write`, so `generated/**/*.generated.mbt` and every `moon.pkg` it rewrites are moonfmt output; `check-fmt.sh` (CI step 1d) checks them too.
- **Platform-neutral emit & link flags**: `generated/` and every `moon.pkg` are platform-neutral (union of SDK slices; no `-framework` flags in `moon.pkg`). `scripts/prebuild.mbtx` emits link flags per `OBJC2_TARGET`; deployment floors live solely in `scripts/min-os.env`.
- **Port loop & tests**: `/* skip */` in `generated/` is a triage list (`Objc2Tools/TRANSLATOR.md`). Do not add white-box `*_wbtest.mbt` next to an Apple `moon.pkg`.
- **Single-process checking & loop bans**: Always run `./scripts/objc2-build.sh check` (one `moon check` process). Never loop `for p in ...; moon check "$p"` or `generate "$p"`, never wrap in `direnv exec`, never `rm -rf _build` / `_cache` to switch slices (`--target-dir _build/<slice>` isolates), and never run `ci.sh` per file save.
- **No machine-local paths or credentials**: Resolve tools via `PATH` and env vars; `.m` stubs compile with Xcode clang (Nix clang stays off `PATH`).

## Forced Recipes

| # | Situation | Command (from repo root) | Forbidden substitutes |
| --- | --- | --- | --- |
| R1 | Inner loop: one package after translator / allowlist / `translation-config.toml` edit | `./scripts/objc2-build.sh generate <Pkg> --with-deps` then `./scripts/objc2-build.sh check` | `for p in ...; generate $p`; raw `moon run Objc2Tools` without `--only`; `ci.sh` |
| R2 | Emitter/IR schema bump or regenerate everything | `./scripts/objc2-build.sh generate -j 8` then `./scripts/objc2-build.sh check` | serial `generate`; per-package generate; `rm -rf _cache` unless schema changed |
| R3 | Whole-module 0-warning check after `.mbt` edit | `./scripts/objc2-build.sh check` | per-package `moon check` loop; `ci.sh` |
| R4 | Host unit tests (`Objc2Tools`, `Objc2Runtime`, `Foundation`) | `./scripts/objc2-build.sh test` | bare whole-module `moon test` |
| R5 | Tree / symlink / import invariants | `./scripts/check-tree.sh` | — |
| R6 | PR / release gate (**once** at end) | `./scripts/ci.sh` (add `--apple` / `--sanitize` / `--all` as needed) | `ci.sh` per save; booting simulators in inner loop |
| R7 | Consumer SDK tarball | `./scripts/objc2-build.sh pack --check` | packing without `--check` |
| R13 | Apple non-macOS slice | `./scripts/objc2-build.sh check --target ios-sim Foundation` | `rm -rf _build` to switch slices |
| R14 | Ignore generate caches | `./scripts/objc2-build.sh generate ... --force` | deleting `_cache/` first |
| R15 | README-only refresh | `moon run Objc2Tools --target native -- --readmes` | full generate |

## Guardrails

- **Write-if-changed**: `Objc2Tools` only writes `generated/<Pkg>/*`, `moon.pkg`, or `<Pkg>/README.md` when content differs, and checks `readlink` before touching `<Pkg>/*.generated.*` symlinks so warm `moon check` (~0.33s) stays incremental.
- **`--release` Tools & stamps**: `scripts/objc2-build.sh generate` runs `Objc2Tools` with `--release` (`-j 8` waves on full runs); keep `_cache/run.stamp` and `_cache/emit-stamps/` intact.
- **Regression check**: After editing `scripts/{objc2-build,ci,pack-sdk}.sh` or `Objc2Tools/`, run `../../mbt-platforms/verify-script-ux.sh` and `../../mbt-platforms/bench-platforms.py --only objc2 --compare ../../mbt-platforms/.bench/after-opt.json`.
## Workspace & Temporary Files

- **Shared workspace**: Build/test via `source "$HOME/.cache/mbt/workspaces/core/env.sh"` (one shared `_build/` + `ccache`). Never leave in-repo `_build/`, `.mooncakes/`, or `moon.work` (`mbt-workspace ws hygiene --clean`), and keep registry pins only in `moon.mod`.
- **Temp files (`scratchpad/`)**: Put all agent temp files, logs, screenshots, and probes in `scratchpad/` (gitignored & `.moonignore`d) — never `/tmp`, `$TMPDIR`, or `$HOME`. Never commit or import it.
- **Ephemeral workspaces (exception, must expire)**: A non-core workspace is allowed ONLY for an isolated branch override, a custom member subset absent from core, or parallel-session isolation. It MUST be named with task + date (`$HOME/.cache/mbt/workspaces/<task>-<MMDD>` or `scratchpad/<task>-ws-<MMDD>`) and MUST be deleted at task end. Backstop collector: `mbt-workspace ws gc --clean` (default expiry 48h; `core` and `proofs/` are never collected). Unnamed or undated workspaces are garbage by definition.
- **Task-end cleanup contract (proof-only retention)**: A task is NOT done until cleanup runs. Delete every build workspace/directory you created (cache workspaces, trial `*-ws` dirs, in-repo `_build/`, introduced `node_modules/`/`target/`), then run `mbt-workspace ws hygiene --clean`. Retain ONLY acceptance/handoff proof under `scratchpad/proofs/<MMDD>-<task>/`: screenshots of finished pages, trimmed logs for failures/blockers, and a short report — enough for a human to verify the result and continue the work. Limits per proof dir: at most 20 files and 100 MB total (one representative screenshot per page; tail logs and redact secrets). Everything else left in `scratchpad/` becomes garbage. The final reply MUST carry a cleanup line — `Cleanup: deleted <dirs>; proofs retained at <path> (<n> files, <size>)` — no cleanup line means the task is incomplete.
- **Recovery**: Missing/moved repo → re-run `mbt-workspace ws init ...`; isolated branch build → `mbt-workspace ws init --workspace-dir "$HOME/.cache/mbt/workspaces/<branch>" --override <mod>=<dir>`.

## Development & Release Workflow

- **Daily loop**: Load workspace env → edit across repos → run checks/tests → sync `pkg.generated.mbti` (`moon info`) → commit with Conventional Commits (`feat:`, `fix:`, `feat!:`/`BREAKING CHANGE:` for public API changes, `docs:`/`test:`/`chore:` for non-release changes).
- **No manual versioning**: Never bump `moon.mod` `version`, tag `v*`, or run `moon publish` manually; keep `.moonignore` / `.mbtx` prebuilds clean (`mbt-workspace ci package-audit`).
- **Milestones**: Versioning, `CHANGELOG.md`, `moon work sync` pins, `MOON_WORK=off` gating, consumer acceptance, and publishing are automated in `mbt-workspace` (`milestone plan` → `run` → `remote`; see `mbt-workspace/RELEASE_FLOW.md`).

## Platform Notes

- **Ubuntu Cloud (no-SDK hosts ONLY)**: Verify with `moon version` and `./scripts/objc2-build.sh test` (defaults to `Objc2Encode` + `Objc2Tools`). Do not run `moon test` on Apple framework packages or `examples/hello` without Xcode SDK; `LIBCLANG_PATH` is set for the translator. Never install Rust or objc2 crates.
- **Extras**: `./scripts/objc2-build.sh env --target ios-sim`, `./scripts/objc2-build.sh test --target ios-sim Foundation UIKit`, `./scripts/objc2-build.sh run examples/hello`, `./scripts/new-app.sh <name>`, `./scripts/test-sdk-consumer.sh`.
- **App packaging (`mx`)**: End-user Apple app bundling, signing, notarization, and Simulator/device deployment are handled by **`mx`** (`opraying/xtool`: `mx pack -t macos-arm64|macos-universal|ios-sim-arm64|ios-arm64`, `mx run`, `mx dev`, `mx sign --notarize`); `scripts/bundle-app.sh` is retained only for repo-internal examples.

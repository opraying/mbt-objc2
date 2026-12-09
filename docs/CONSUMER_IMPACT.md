# Consumer impact log

Each breaking generator change records three things: how much of `generated/` it regenerates, which packages' APIs change (`api-snapshot.sh diff`), and which downstream consumers must change with it.

To check consumers:

- `node ../../mbt-platforms/scripts/objc2-consumer-impact.mjs --version <v>` type-checks every consumer that pins `opraying/objc2` against the published version and reports only new errors.
- Before publishing, grep the consumers for the changed free-function names instead (see the CF typedef narrowing entry below).

## 0.8.0: typed C object handles

- Scope: Network, Security, XPC and ARKit. Their `opaques.generated.mbt` and package files were regenerated.
- API: `nw_*`, `sec_*`, `xpc_*` and `ar_*` free functions became methods on distinct handle types (`NWListener`, `SecTrustObject`, `XPCSession`, `ARSession`…). The Object-level free functions are no longer `pub`.
- Consumers that had to change: holt `platforms/apple-common/discovery.mbt` (NW listener, browser and advertise APIs). No other consumer needed changes.

## 0.8.1: C strings as `String`

- Scope: 28 generated files, 19 packages, 106 signatures.
- API: `const char *` results became `String`, and nullable C-string arguments became `String?`. Functions that take an explicit encoding keep `Bytes`.
- Consumers: a pin bump only, with no code changes, for ui-native, webaudio, webgpu examples and tests, macaudiofixer, mbt-film, mbt-motion and sendpoint-mbt.

## Unreleased: CF typedef narrowing (`CFType` → concrete CF type)

- Generator change: a CF pointer typedef that the C spelling does not name (for example `const CFCalendarIdentifier`, `CFErrorDomain` or `CFRunLoopMode`) is now typed through its `@encode` struct tag (`^{__CFString=}` → `@CoreFoundation.CFString`). This covers the core value types: String, Dictionary, Array, Number, Boolean, Data, Date, URL and Set.
- Scope: 5 generated files (CoreFoundation, Security, CoreMedia, VideoToolbox, CompositorServices). The other packages are byte-identical.
- API: about 300 signatures. All 230 `k_*()` constants that returned `@Objc2Runtime.CFType?` now return their concrete type, so there are 0 left. Also `cf_error_get_domain`, `cf_locale_get_identifier`, `cf_calendar_get_identifier`, `cf_run_loop_copy_current_mode` and the matching `CFError::domain`, `CFLocale::identifier` and so on.
- Migration: code that wrapped one of these results in `CFString::from_cftype(...)` drops the wrapper. Code that needs a `CFType` calls `.as_cftype()`.
- Consumers: none outside mbt-objc2 calls any of the 274 changed free functions, so only a pin bump is needed. Inside the repo, two tests were updated: `CoreFoundation/error_test.mbt` and `CompositorServices/compositor_services_test.mbt`.

## Unreleased: non-CF out-slots are `Ptr`; COM `Interface **` is an input

- Generator change, part 1: when the out-param's pointee has an elided struct body (`AuthorizationItemSet **` → `^{?}`, `CGRect **` → `^{CGRect}`) or is a Carbon `Handle` typedef (`AliasHandle *`), the single out-param is returned as `@Objc2Runtime.Ptr` instead of `CFType`. Before, these malloc'd or Handle pointers were typed as CF objects.
- Generator change, part 2: `IOCFPlugInInterface **` is the object itself, so it is no longer an out-param. `io_destroy_plug_in_interface` takes the interface and returns `Unit`. Before, it destroyed a fresh NULL slot.
- Scope: 8 generated files (CoreServices, Security, IOKit, CoreGraphics, Accelerate, ApplicationServices, Carbon).
- API: 11 packages changed. Including the CF typedef entry above, that is 45 changed names. This entry adds Security `authorization_copy_info`/`authorization_copy_rights`, CoreServices `fs_new_alias*`, `read_icon_from_fs_ref`, `tec_get_info`, CoreGraphics `cg_wait_for_screen_refresh_rects`, Accelerate `bnns_fused_filter_apply_backward_*` and `sparse_outer_product_dense_*`.
- Consumers: none outside mbt-objc2 calls them, so only a pin bump is needed.

## 0.9.0: Block thread affinity (MainOnly by default, explicit AnyThread)

- Runtime change (Step 2 + Step 3 of the P3d plan, NITRO_UI_STUDY.md §23-§26): a MoonBit-backed Block is **MainOnly** unless it was built inside `@Objc2Runtime.with_any_thread_block` or copied to the heap on a background thread (auto-registered as AnyThread). Invoked off the main thread, a MainOnly Block:
  - with a `void` result and only `id`/scalar arguments **hops to the main queue** (`dispatch_async`). It used to run synchronously on the caller's thread under the GIL, so a hop is asynchronous: anything that waits on its side effect while blocking the main thread (semaphore, `group.wait`, `waitUntilAllOperationsAreFinished`, `dispatch_apply`) deadlocks or sees stale state;
  - with any other signature (value result, out-pointer, `stop` flag) is an **affinity violation**: it returns nil/0/NO and bumps `affinity_violation_count()`. With `OBJC2_AFFINITY_ABORT=1` (or `set_affinity_abort(true)` / `with_affinity_abort`) it prints `objc2: fatal: MainOnly Block/IMP '<tag>' …` and aborts, even though the stubs build with `-DNDEBUG`.
- GIL sources (Step 3): only AnyThread Blocks acquire a GIL source in the copy helper. MainOnly Blocks and `MainLoopWaker` leave `gil_source_count()` at 0, so the main thread stays on the lock-free fast path.
- Generated code: all 75 generated files that emit per-package Block builders were regenerated (`objc2-build.sh generate --force`). Generated void trampolines auto-hop (`objc2_block_record_main_hop_tag`), the others check `objc2_blk_is_any_thread` before `objc2_gil_enter`. Mixing a 0.9.0 runtime with older generated files is unsafe (§24.3 constraint 1); consumers get both from the same release.
- Dispatch: every helper that takes a MoonBit closure now builds the Block for its target queue: MainOnly for `DispatchQueue::main()`, AnyThread otherwise. This covers `exec_async`, `exec_after_ms`, `exec_barrier_async`, `submit_async`, `sync`/`exec_sync*`, `apply`/`apply_auto`/`map_batch` (always AnyThread), `DispatchGroup::exec_async`/`notify`, `DispatchSource` handlers (`timer`, `vnode`, `set_event_handler`, `set_cancel_handler`), and the `DispatchIO` / `dispatch_read` / `dispatch_write` handlers. `async_global` is `#deprecated` in favor of `async_global_any_thread`. The rule is public as `DispatchQueue::with_block_affinity(create)` for other queue-plus-callback APIs; CoreServices `FSEventWatcher::new` uses it.
- New API (Objc2Runtime): `with_any_thread_block`, `set_affinity_abort`, `with_affinity_abort`, `affinity_violation_count`/`_reset`, `main_hop_count`/`_reset`, `main_hop_report` (per-tag `tag=count` histogram), `any_thread_registry_len`/`_cap`. Test support: `affinity_abort_probe` (forked child, asserts SIGABRT + tag), `stress_any_thread_registry`, `stress_block_rc_start`/`_done`/`_wait`, `stress_block_closure_rc`, `stress_env_int64`.
- Validation: `scripts/stress-affinity.sh` runs the `stress/affinity` executable (8 threads × 1,000,000 registry add/take with background copies, plus MainOnly Block copy/release off-main while the main thread runs MoonBit) under ThreadSanitizer. It is not part of the default unit tests. The 0.9.0 archive still contains the small `stress/affinity` executable package (the `.moonignore` entry landed after publishing); later releases exclude it.
- Generated closure overloads (for example `NSOperationQueue::add_operation_with_block(fn)`) build a default MainOnly Block, so when the framework calls them off-main they hop to the main queue. Their `_raw` doc comment still says "`block_*` runs on the invoking thread", which is now true only for AnyThread Blocks. Work that must run on the framework's queue goes through the `_raw` form with a Block built inside `with_any_thread_block`.
- Migration: a raw `block_void` / `block_i64` / … that you pass to a background queue or an API that calls back on its own thread (NSOperationQueue, AVFoundation, Network.framework, `async_block`) must be built inside `with_any_thread_block` if the caller relies on it running there or waits for it. Run debug builds and CI with `OBJC2_AFFINITY_ABORT=1` and read `main_hop_report()` to find remaining hops.
- In-repo test updates (they relied on MainOnly Blocks running on the worker): `Dispatch/semaphore_io_test.mbt` (Block waited on with `sem.wait()` deadlocked), `AppKit/app_kit_test.mbt` (2), `Foundation` `url_test`, `array_test`, `thread_test`, `notification_test`, `foundation_test`, `class_decl_test`, `block_gen_test`, `stress_e2e_test` (a MainOnly Block no longer acquires a GIL source).
- Consumers: a pin bump plus an audit of raw Block builders that run off-main; Holt and the mbt-* modules are being audited separately. Code that only uses the Dispatch closure helpers needs no change.

## 0.9.2: constant C IMPs, memoized `_mbt` ivar, display-only text view

Additive; no source change is required.

- `ClassDecl::with_const_bool(name, value)` (Objc2Runtime): an argument-less `BOOL` method answered by a pure C IMP (no GIL, no wrapper allocation, no MoonBit call). AppKit asks `-isFlipped` once per ancestor on every coordinate conversion, so `on_is_flipped(fn(_) { true })` cost a wrap + closure call + drop each time. Anonymous classes key on the constants, so two shapes never share a class. A closure registered for the same selector on the same declaration is replaced by the constant.
- `NSView::flipped_with_frame` / `NSClipView::flipped` (AppKit) use it and allocate plain `+new` instances of the class registered once: no per-instance host, no re-registration per allocation. Behaviour is unchanged (`is_flipped()` is `true`).
- The `_mbt` ivar lookup every MoonBit IMP performs is memoized per class (lock-free insert-only table) instead of a `class_getInstanceVariable` strcmp walk over the whole ivar list of the hierarchy.
- `NSView::static_text()`, `NSView::set_static_text(text, rect, truncates_last_line?)`, `NSView::is_static_text()`, `static_text_size(text, width?, truncates_last_line?)` (AppKit, `appkit_static_text.m`): a display-only view drawing one `NSAttributedString` with the string-drawing engine `NSTextFieldCell` uses for labels, plus the matching measurement. Use it for labels that are neither selectable nor editable: on macOS 26+ an `NSTextField` label re-resolves its cell's visual provider on every `-addSubview:` and `-cellSizeForBounds:`.

## 0.9.1: ClassDecl thread affinity (§22.2 R3)

- Runtime change: a MoonBit-defined class (`ClassDecl::new` / `anonymous` / `deriving`, the generated `C::subclass(...)`) is **MainOnly** by default. `register`, `register_default`, `with_factory`, `instance`, `instance_with` and `-dealloc` no longer acquire or release GIL sources for it, so ClassDecl hosts (offscreen NSWindow/NSView, delegates) leave `gil_source_count()` at 0.
- Off the main thread, a MainOnly class's IMP checks affinity before the MoonBit lock or any `moonbit_incref`:
  - void methods whose arguments are objects, Blocks, classes, selectors, scalars or pointer-free structs (the fixed `v*` shapes, `CGRect`/`CGSize` ones, and `add_invocation` methods via `-forwardInvocation:` after `-retainArguments`) **hop to the main queue**, retaining `self` and the object arguments; `main_hop_report()` tags them `imp:<selector>`;
  - value-returning methods, and invocation methods with pointer / out-slot arguments, are an **affinity violation**: nil / 0 / NO, `affinity_violation_count()` +1, abort under `OBJC2_AFFINITY_ABORT=1` (`objc2: fatal: MainOnly Block/IMP 'imp:<selector>' …`). Exception: KVO's `observeValueForKeyPath:ofObject:change:context:` may hop, because its `void *context` is an opaque token;
  - after `-dealloc` has begun, a background call does nothing.
- A last release off the main thread runs `-dealloc` there without the MoonBit lock and queues the host decref for the main thread's deferred drain, as before.
- Opt-in: `ClassDecl::any_thread(self) -> ClassDecl` keeps the 0.9.0 behavior for one class: IMPs run inline on the calling thread under the GIL, and the class-level host plus each live instance count as GIL sources. Subclasses inherit it. Affinity is fixed when the class is created; re-declaring an existing MainOnly class with `any_thread` aborts. Also new: `ClassDecl::is_any_thread` and `class_is_any_thread(cls)`.
- Test support (Objc2Runtime): `affinity_abort_probe_send` (forked child sends an id-returning selector off-main), `stress_send_void_id`, `stress_bg_release_start`/`_finish`, `stress_bg_pool_new`/`_add`/`_release`, `stress_ref_rc`, `deferred_release_pending`. New tests are in `Objc2Runtime/class_affinity_test.mbt`, including the WCSessionDelegate shape: a forwarded `-message:replyHandler:` sent from a background thread with a stack Block hops after `-retainArguments`; without that call the test crashes with SIGSEGV. A forwarded BOOL method sent off-main is a violation, not a hop. Test support: `stress_send_with_stack_reply`, `stress_reply_calls`, `stress_send_bool_id_bg` (these landed after the 0.9.1 archive). `scripts/stress-affinity.sh` adds ClassDecl IMP hops (8 × 10,000 MainOnly hops plus the same number of AnyThread inline calls) and 100,000 background deallocs; the TSan run reports 0 races.
- Migration: a ClassDecl delegate that the system calls on its own queue now hops (void) or violates (value result, out-pointer). Either create the owner with the main queue / nil (CLLocationManager, CBCentralManager, NSURLSession `delegate_queue=NSOperationQueue::main_queue()` and so on), or add `|> ClassDecl::any_thread` when the callback must answer synchronously on that queue. Run with `OBJC2_AFFINITY_ABORT=1` and read `main_hop_report()` for `imp:` tags.
- In-repo: `Foundation/class_decl_test.mbt` now expects the MainOnly hop and adds an `any_thread` case. The bound in the 0.9.0 registry churn test was loosened from cap ≤ 1024 to ≤ 8192: under ASan, all 1000 inner Blocks can be live at once.
- Consumers: Holt ClassDecl delegates are audited separately (queue and non-void callbacks). Delegates that are already driven on the main queue need only a pin bump.
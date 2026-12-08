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


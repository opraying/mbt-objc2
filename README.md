# opraying/objc2

MoonBit bindings to Apple's Objective-C runtime and system frameworks (`libobjc` + SDK-generated facades).

## Platform requirements

- macOS with Xcode (links Apple frameworks via `scripts/prebuild.py`)
- MoonBit toolchain (`moon`) and Python 3
- Cross-builds and tests for iOS, tvOS, watchOS, and visionOS Simulators as well as Mac Catalyst

## Quick Start

Add `opraying/objc2` in your `moon.mod` (or resolve a local checkout / unpacked SDK via `moon.work`):

```
// moon.mod
import {
  "opraying/objc2@0.1.0",
}
```

```
// moon.pkg
import {
  "opraying/objc2/Objc2Runtime",
  "opraying/objc2/Foundation",
}
pkgtype(kind: "executable")
supported_targets = "native"
```

Run the included smoke example or scaffold a new example app:

```bash
moon run examples/hello --target native
./scripts/new-app.sh my-app
```

## API conventions

- Generated methods are snake_case receiver methods (`win.set_title(…)`);
  nullable returns are `T?`, `NSError**` methods `raise`.
- `NSString` parameters take any `@Foundation.ToNSString` (`String`,
  `NSString`, `NSMutableString`), so string literals work directly:
  `win.set_title("Hello")`.
- CF-style functions on a framework's own opaque types also have method
  forms: `@CoreGraphics.cg_context_fill_rect(Some(ctx), r)` is
  `ctx.fill_rect(r)`, `cg_image_get_width(Some(img))` is `img.width()`.
- Network's C objects are distinct handles with methods:
  `NWConnection::new(ep, params)`, `conn.set_queue(@Network.main_queue())`,
  `conn.send(Some(data), NWContentContext::default_message(), true, fn(err) { … })`,
  `listener.set_new_connection_handler(fn(c : NWConnection) { … })`; the
  `Object`-typed `nw_*` functions stay.
- libdispatch objects are typed everywhere: `dispatch_queue_t` is
  `@Dispatch.DispatchQueue`, `dispatch_data_t` `@Dispatch.DispatchData`
  (`DispatchData::of_bytes(b)`, `d.to_bytes()`), `dispatch_group_t`
  `@Dispatch.DispatchGroup`: `op_queue.underlying_queue()`,
  `SCDynamicStore::set_dispatch_queue(Some(DispatchQueue::main()))`.
- CoreFoundation's own types are distinct (`@CoreFoundation.CFString`,
  `CFArray`, `CFDictionary`, …, with methods: `s.length()`); `CFTypeRef`
  parameters take any CF value, `CFArrayRef` ones also a `CFMutableArray`.
  Toll-free bridging: `ns.to_cf()` / `NSString::from_cf(cf)` (no copy), and
  a `CFString` passes where an `NSString` is expected.
- Trailing nullable and option-set arguments of Objective-C methods are
  optional and labelled: `win.make_key_and_order_front()`,
  `dev.new_buffer_with_length(64UL, options=opts)`,
  `view.foo(x, sender?=maybe)`. C functions stay positional.
- Multi-argument Objective-C methods take Swift-style argument labels: the
  name is the first selector piece, the other pieces label their arguments:
  `NSWindow::new_with_content_rect(r, style_mask=m, backing=b, defer_=false)`
  (`initWithContentRect:styleMask:backing:defer:screen:`; `screen` is
  optional). The old long names (`init_with_content_rect_style_mask_backing_defer`)
  stay for one release as `#deprecated` wrappers. When the short name is
  taken, a longer base is used (`progress_with_total_unit_count_parent(n, p,
  pending_unit_count=k)`) or the long name stays.
- Cocoa `error:` methods drop the suffix and return the object:
  `fm.remove_item_at_url(url)`, `NSJSONSerialization::json_object_with_data(d)
  -> NSObject raise CocoaError` (nil without an error raises
  `__objc2.missingError`). Closure forms drop `_completion_handler`:
  `ws.open_url_configuration(url, cfg, fn(app, err) { … })`, matching
  `open_url_configuration_async`.
- Completion-handler methods have `async fn` companions (`*_async`, run them
  under `@Objc2Runtime.run_async`). Cancelling the awaiting coroutine
  (`with_timeout`, `with_timeout_ms`, `any_async`) stops the wait; when the
  method returns its operation (`NSURLSession` tasks, `NSProgress`,
  `NSOperation`) the operation is also sent `-cancel`. Bound a wait whose
  completion may never fire with `@Objc2Runtime.with_timeout(5000, () =>
  session.data_task_with_url_async(url))`: it raises a `CocoaError` with
  `is_timeout()` (`ETIMEDOUT`) instead of returning `None`.
  `AsyncStream::new(capacity=64)` bounds a delegate-event stream (drops the
  oldest, or the newest with `drop_newest=true`; `pending()`/`dropped()`).
- Deployment floor: macOS 14 / iOS 17 / tvOS 17 / watchOS 10 / visionOS 1 /
  Mac Catalyst 17 (`scripts/min-os.env`). APIs introduced later carry a
  `/// Since …` line and raise `CocoaError` (`is_unavailable()`) on older
  systems instead of crashing; `@Objc2Runtime.os_version()` is the running
  version.
- GCD handles are typed: `@Dispatch.DispatchQueue`, `DispatchSource`,
  `DispatchSemaphore` (`wait_ms`, `signal`), `DispatchIO` (`with_path`,
  `read`, `write`), `DispatchData`, `DispatchGroup`; generated signatures
  taking `dispatch_source_t` / `dispatch_semaphore_t` / `dispatch_io_t` use
  them.
- Status-returning C functions (`OSStatus`, `CVReturn`, `IOReturn`,
  `kern_return_t`, `CGError`, `CGLError`) raise
  `@Objc2Runtime.StatusError` (code + platform message, e.g.
  `OSStatus -25300: The specified item could not be found in the
  keychain.`); `name_status(…)` returns the raw code. `CFErrorRef *`
  out-parameters raise `CocoaError::Failed(NSError)`.
- Classes defined from MoonBit (delegates, data sources, subclasses) use
  `@Objc2Runtime.ClassDecl` plus generated, typed `on_*` hooks whose
  selector and `@encode` come from the SDK:
  ```moonbit
  let delegate = @Objc2Runtime.ClassDecl::new("MyDelegate")
    |> @WebKit.WKNavigationDelegate::on_decide_policy_for_navigation_action(fn(_me, _web, _action, decide) {
      decide(@WebKit.WKNavigationActionPolicy::allow())
    })
    |> @AppKit.NSTableViewDataSource::on_number_of_rows_in_table_view(fn(_me, _table) { 3L })
  let obj = delegate.instance().unwrap()
  let view = @AppKit.NSView::subclass("MyView")
    |> @AppKit.NSView::on_draw_rect(fn(me, dirty) { … })
  ```
  Every protocol gets hooks; subclassable classes (`NSResponder`, `NSView`,
  `NSViewController`, `NSWindowController`, `UIResponder`, `UIView`,
  `UIViewController`; `class.X.subclassable` in the toml) also get
  `X::subclass(name)`. Blocks in callbacks (`decisionHandler`,
  `completionHandler`) arrive as MoonBit closures; enum arguments are typed.
  Names drop the sender piece when unambiguous (`tableView:numberOfRowsInSection:`
  → `on_number_of_rows_in_section`). `.action("refresh:", fn(me, sender) { … })`
  adds an app-defined target-action method. Callbacks run under the runtime
  GIL, on whatever thread calls them. Delegate properties are mostly weak:
  keep the MoonBit value alive.
- `CFRetained[T]` implements `Eq` / `Hash` / `Show` (CFEqual / CFHash /
  CFCopyDescription); typed Foundation collections have `iter()`, `arr[i]`
  and (dictionaries) `iter2()`.

## Key packages

Each framework package links to its reference in the [Apple Developer Documentation](https://developer.apple.com/documentation/):

- [Foundation](Foundation/README.md) — [Apple Documentation](https://developer.apple.com/documentation/foundation)
- [AppKit](AppKit/README.md) — [Apple Documentation](https://developer.apple.com/documentation/appkit)
- [UIKit](UIKit/README.md) — [Apple Documentation](https://developer.apple.com/documentation/uikit)
- [Metal](Metal/README.md) — [Apple Documentation](https://developer.apple.com/documentation/metal)

## Habits

See [API_CONSISTENCY.md](https://github.com/opraying/mbt-platforms/blob/main/API_CONSISTENCY.md) (§3) and [examples/habits](examples/habits) for the cross-platform habits:

- **App & window entry**: `@AppKit.run_app(on_launch=fn(mtm) { ... }, on_terminate?, activation_policy?)`, `@AppKit.NSWindow::buffered_rect_on_main(...)`, `@AppKit.NSTextField::label("...")`
- **Closure actions**: `button.as_nscontrol().on_action(fn(_sender) { ... })` / `menu_item.on_action(...)` / `control.on_event(...)` returning `@Objc2Runtime.Subscription` (`cancel()`)
- **Casting**: `T::cast(x) -> T?` on every class and protocol wrapper (alongside `as_<ancestor>()`)
- **Availability**: `<name>_available() -> Bool` paired with every `require_os` / `require_symbol` guard; `/// Since:` doc lines above the deployment floor
- **Errors & Async**: `CocoaError` (`is_unavailable()`, `is_timeout()`, `is_cancelled()`), `StatusError`, `with_async_scope`, `AsyncScope`, `AsyncTask`, `AsyncQueue`, `with_timeout_ms`, `with_timeout`, `dispatch_main`

### 0.1.0 Migration Notes

- **Result nullability**: Objective-C `nonnull` results (including `NS_ASSUME_NONNULL` regions and unannotated `init*`/`new`/`alloc`) now return `T` instead of `T?` (`nil` from a nonnull contract traps via `nonnull_result`/`nonnull_object`). Explicit `nullable` and unspecified results stay `T?`.
- **`String` returns**: Generated `NSString *` returns are bridged to `String` / `String?` (opt out per package or method via `[strings]` in `translation-config.toml`). `NSString::to_str()` and `from_str(Bytes)` are deprecated in favour of `to_string()` and `from_utf8(Bytes)`.
- **Naming & lifecycle**: `CFRetained::release_now()` is renamed to `release()`, `UIView::create()` to `UIView::new()` (deprecated aliases kept), and generated selectors expose a single canonical MoonBit name.

## Examples

- [hello](examples/hello) — headless macOS smoke test (Foundation, CoreFoundation, CoreGraphics, QuartzCore, Metal, CoreVideo, IOSurface).
- [counter](examples/counter) — AppKit counter window (`@AppKit.run_app` + `NSControl::on_action`; supports `--smoke` / `OBJC2_SMOKE=1`).
- [habits](examples/habits) — compile-checked reference snippets for §3 platform habits.
- [showcase](examples/showcase) — macOS window with AppKit controls and a Metal shader view.
- [menubar](examples/menubar) — macOS menu-bar utility using AppKit, IOKit, Dispatch, and UserNotifications.
- [sdk-consumer](examples/sdk-consumer) — minimal in-repo example importing Foundation, CoreFoundation, and Objc2Runtime.

## Documentation

- [BUILD.md](BUILD.md) — generate, test, simulator, and SDK packaging guide
- [Objc2Tools/TRANSLATOR.md](Objc2Tools/TRANSLATOR.md) — header translator internals and skip triage
- [AGENTS.md](AGENTS.md) — repository layout and contributor / agent notes

## License

[Apache-2.0](LICENSE)
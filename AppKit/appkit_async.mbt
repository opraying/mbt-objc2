///|
/// `MainThreadMarker`-witnessed AppKit UI entry points and `async` main-RunLoop
/// coordination helpers (analogous to `objc2-app-kit`'s `MainThreadMarker` API).

///|
/// Return `[NSApplication sharedApplication]` after witnessing `MainThreadMarker`.
pub fn NSApplication::shared_on_main(
  mtm : @Objc2Runtime.MainThreadMarker,
) -> NSApplication {
  ignore(mtm)
  match ns_app() {
    Some(app) => app
    None => abort("NSApplication::sharedApplication returned nil")
  }
}

///|
/// Construct a buffered `NSWindow` (`defer = true`, `releasedWhenClosed = false`)
/// on the main thread after witnessing `MainThreadMarker`.
pub fn NSWindow::buffered_rect_on_main(
  mtm : @Objc2Runtime.MainThreadMarker,
  content_rect : @CoreFoundation.CGRect,
  style_mask : @Objc2Runtime.Bitflags[NSWindowStyleMask],
) -> NSWindow? {
  ignore(mtm)
  NSWindow::buffered_rect(content_rect, style_mask)
}

///|
/// Allocate and initialize an `NSView` with `frame` on the main thread.
pub fn NSView::with_frame_on_main(
  mtm : @Objc2Runtime.MainThreadMarker,
  frame : @CoreFoundation.CGRect,
) -> NSView? {
  ignore(mtm)
  NSView::with_frame(frame)
}

///|
/// Allocate and initialize an `NSControl` with `frame` on the main thread.
pub fn NSControl::with_frame_on_main(
  mtm : @Objc2Runtime.MainThreadMarker,
  frame : @CoreFoundation.CGRect,
) -> NSControl? {
  ignore(mtm)
  match NSControl::alloc() {
    None => None
    Some(ctrl) => ctrl.init_with_frame(frame)
  }
}

///|
/// Construct a non-editable `[NSTextField labelWithString:]` on the main thread.
pub fn NSTextField::label_on_main(
  mtm : @Objc2Runtime.MainThreadMarker,
  text : String,
) -> NSTextField? {
  ignore(mtm)
  NSTextField::label(text)
}

///|
/// Construct an `NSButton` on the main thread.
pub fn NSButton::new_on_main(
  mtm : @Objc2Runtime.MainThreadMarker,
) -> NSButton? {
  ignore(mtm)
  NSButton::new()
}

///|
/// Construct an `NSAlert` on the main thread.
pub fn NSAlert::new_on_main(
  mtm : @Objc2Runtime.MainThreadMarker,
) -> NSAlert? {
  ignore(mtm)
  NSAlert::new()
}

///|
/// Execute synchronous UI work `f` with a verified `MainThreadMarker`.
pub fn[X] with_main_thread_ui(
  f : (@Objc2Runtime.MainThreadMarker) -> X raise?,
) -> X raise? {
  @Objc2Runtime.MainThreadMarker::run_on_main(f)
}

///|
/// Execute async UI work `f` with a verified `MainThreadMarker` (pumping the
/// main RunLoop once beforehand).
pub async fn[X] with_main_thread_ui_async(
  f : async (@Objc2Runtime.MainThreadMarker) -> X,
) -> X {
  @Objc2Runtime.MainThreadMarker::run_on_main_async(f)
}
///|
/// Black-box QuickLookUI. No objc2 `src/tests`; `QLPreviewView` created
/// on the main thread (no window): preview item (NSURL conforms to
/// `QLPreviewItem`), autostarts / shouldCloseWithWindow round-trip, close;
/// `QLPreviewPanel` class-side NSWindow frame math (CGRect flatten) and
/// `sharedPreviewPanelExists` without creating the panel.
/// No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "QLPreviewPanel class" {
  assert_true(
    @QuickLookUI.QLPreviewPanel::is_subclass_of_class(
      @Foundation.NSObject::class_cls(),
    ),
  )
  let _exists = @QuickLookUI.QLPreviewPanel::shared_preview_panel_exists()
  match @QuickLookUI.QLPreviewPanel::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
}

///|
test "QLPreviewPanel frame / content rect math" {
  // Borderless: frame == content.
  let content = @CoreFoundation.CGRect::new(10.0, 20.0, 300.0, 200.0)
  assert_eq(
    @QuickLookUI.QLPreviewPanel::frame_rect_for_content_rect_style_mask(
      content,
      style=@AppKit.NSWindowStyleMask::borderless(),
    ),
    content,
  )
  // Titled: the frame grows by the title bar, and the inverse undoes it.
  let titled = @AppKit.NSWindowStyleMask::titled()
  let frame = @QuickLookUI.QLPreviewPanel::frame_rect_for_content_rect_style_mask(
    content,
    style=titled,
  )
  assert_eq(frame.origin, @CoreFoundation.CGPoint::new(10.0, 20.0))
  assert_eq(frame.size.width, 300.0)
  assert_true(frame.size.height > 200.0)
  assert_eq(
    @QuickLookUI.QLPreviewPanel::content_rect_for_frame_rect_style_mask(
      frame,
      style=titled,
    ),
    content,
  )
}

///|
test "QLPreviewView preview item and flags" {
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let raw = need(
    need(@QuickLookUI.QLPreviewView::alloc_on_main(mtm), "alloc").init_with_frame_style(
      @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 240.0),
      @QuickLookUI.QLPreviewViewStyleCompact,
    ),
    "initWithFrame:style:",
  )
  let view = @QuickLookUI.QLPreviewView::from_object(raw.as_object())
  let url = need(
    @Foundation.NSURL::file_url_with_path("/etc/hosts"),
    "NSURL",
  )
  view.set_autostarts(false)
  assert_false(view.autostarts())
  view.set_should_close_with_window(false)
  assert_false(view.should_close_with_window())
  view.set_preview_item(@QuickLookUI.QLPreviewItem::from_object(url.as_object()))
  let item = need(view.preview_item(), "previewItem")
  assert_true(item.as_object() == url.as_nsobject().as_object())
  view.close()
  assert_eq(@QuickLookUI.QLPreviewViewStyleNormal, 0UL)
  assert_eq(@QuickLookUI.QLPreviewViewStyleCompact, 1UL)
}
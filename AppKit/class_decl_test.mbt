///|
/// ClassDecl + generated `on_*` hooks: MoonBit subclasses of AppKit classes
/// and protocol implementations, called back through the generated callers.

///|
fn[T] want(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "NSView::subclass overrides isFlipped / drawRect: / acceptsFirstResponder" {
  let frame = @CoreFoundation.CGRect::new(0.0, 0.0, 120.0, 80.0)
  let drawn : Array[Double] = []
  let decl = @AppKit.NSView::subclass("Obc2TestFlippedView")
    |> @AppKit.NSView::on_is_flipped(fn(_me) { true })
    |> @AppKit.NSView::on_draw_rect(fn(me, dirty) {
      drawn.push(dirty.size.width)
      drawn.push(me.frame().size.height)
    })
    |> @AppKit.NSResponder::on_accepts_first_responder(fn(_me) { true })
  let view = @AppKit.NSView::from_object(
    want(
      decl.instance_with(fn(o) {
        @AppKit.NSView::from_object(o)
        .init_with_frame(frame)
        .map(fn(v) { v.as_object() })
      }),
      "instance_with",
    ),
  )
  assert_true(view.is_flipped())
  assert_true(view.as_nsresponder().accepts_first_responder())
  assert_eq(view.frame().size.width, 120.0)
  view.draw_rect(@CoreFoundation.CGRect::new(1.0, 2.0, 30.0, 40.0))
  assert_eq(drawn, [30.0, 80.0])
  assert_true(
    view.as_nsobject().is_kind_of_class(@AppKit.NSView::class()),
  )
  // A plain NSView keeps the inherited behaviour.
  let plain = want(@AppKit.NSView::with_frame(frame), "NSView")
  assert_false(plain.is_flipped())
}

///|
test "NSWindowDelegate / NSTableViewDataSource protocol hooks via generated callers" {
  let closed : Array[String] = []
  let delegate = @Objc2Runtime.ClassDecl::new("Obc2TestDelegate")
    |> @AppKit.NSWindowDelegate::on_window_should_close(fn(_me, _sender) {
      false
    })
    |> @AppKit.NSWindowDelegate::on_window_will_close(fn(_me, note) {
      closed.push(note.name().map(fn(n) { n.to_str() }).unwrap_or("?"))
    })
    |> @AppKit.NSTableViewDataSource::on_number_of_rows_in_table_view(fn(
      _me,
      _table
    ) {
      7L
    })
  let obj = want(delegate.instance(), "instance")
  let cls = want(delegate.register(), "class")
  assert_true(
    @Objc2Runtime.class_conforms_to_protocol(
      cls,
      want(@Objc2Runtime.protocol_get_str("NSWindowDelegate"), "proto"),
    ),
  )
  let win_delegate = @AppKit.NSWindowDelegate::from_object(obj)
  let table = want(
    @AppKit.NSTableView::alloc(),
    "NSTableView alloc",
  ).init_with_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 10.0, 10.0))
  let table = want(table, "NSTableView")
  assert_eq(
    @AppKit.NSTableViewDataSource::from_object(obj).number_of_rows_in_table_view(
      table,
    ),
    7L,
  )
  // The data source drives a real NSTableView.
  table.set_data_source(Some(@AppKit.NSTableViewDataSource::from_object(obj)))
  table.reload_data()
  assert_eq(table.number_of_rows(), 7L)
  let note = @Foundation.NSNotification::notification_with_name("Obc2WillClose")
  win_delegate.window_will_close(want(note, "note"))
  assert_eq(closed, ["Obc2WillClose"])
}

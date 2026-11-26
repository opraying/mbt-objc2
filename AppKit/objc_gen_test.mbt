///|
/// @objc_delegate NSWindowDelegate, NSTableViewDataSource
struct GenTestDelegate {
  rows : Int64
  should_close : Bool
  mut closed_count : Int32
}

///|
fn GenTestDelegate::window_should_close(
  self : GenTestDelegate,
  _sender : @AppKit.NSWindow,
) -> Bool {
  self.should_close
}

///|
fn GenTestDelegate::window_will_close(
  self : GenTestDelegate,
  _note : @Foundation.NSNotification,
) -> Unit {
  self.closed_count = self.closed_count + 1
}

///|
fn GenTestDelegate::number_of_rows_in_table_view(
  self : GenTestDelegate,
  _table_view : @AppKit.NSTableView,
) -> Int64 {
  self.rows
}

///|
/// @objc_class GenCustomView : @AppKit.NSView
struct GenCustomView {
  flipped : Bool
  accepts : Bool
  mut draw_count : Int32
}

///|
fn GenCustomView::is_flipped(self : GenCustomView) -> Bool {
  self.flipped
}

///|
fn GenCustomView::accepts_first_responder(self : GenCustomView) -> Bool {
  self.accepts
}

///|
fn GenCustomView::draw_rect(
  self : GenCustomView,
  _dirty_rect : @CoreFoundation.CGRect,
) -> Unit {
  self.draw_count = self.draw_count + 1
}

///|
test "gen-objc: @objc_delegate dispatches protocols with isolated per-instance state" {
  let d1_state : GenTestDelegate = {
    rows: 12L,
    should_close: false,
    closed_count: 0,
  }
  let d2_state : GenTestDelegate = {
    rows: 99L,
    should_close: true,
    closed_count: 0,
  }
  let d1 = d1_state.into_objc()
  let d2 = d2_state.into_objc()
  let cls = @Objc2Runtime.msg_send_class(
    d1,
    @Objc2Runtime.sel_register(b"class"),
  )
  if @Objc2Runtime.protocol_get(b"NSWindowDelegate") is Some(p) {
    assert_true(@Objc2Runtime.class_conforms_to_protocol(cls, p))
  }
  if @Objc2Runtime.protocol_get(b"NSTableViewDataSource") is Some(p) {
    assert_true(@Objc2Runtime.class_conforms_to_protocol(cls, p))
  }
  assert_true(GenTestDelegate::from_objc(d1) is Some(_))
  let fake_tbl = @Objc2Runtime.msg_send_id(
    @Objc2Runtime.class_get(b"NSObject"),
    @Objc2Runtime.sel_register(b"new"),
    @Objc2Runtime.New,
  ).unwrap()
  let fake_win = @Objc2Runtime.msg_send_id(
    @Objc2Runtime.class_get(b"NSObject"),
    @Objc2Runtime.sel_register(b"new"),
    @Objc2Runtime.New,
  ).unwrap()
  let fake_note = @Objc2Runtime.msg_send_id(
    @Objc2Runtime.class_get(b"NSObject"),
    @Objc2Runtime.sel_register(b"new"),
    @Objc2Runtime.New,
  ).unwrap()
  let rows_sel = @Objc2Runtime.sel_register(b"numberOfRowsInTableView:")
  let close_sel = @Objc2Runtime.sel_register(b"windowShouldClose:")
  let will_close_sel = @Objc2Runtime.sel_register(b"windowWillClose:")
  assert_eq(@Objc2Runtime.msg_send_i64_id(d1, rows_sel, fake_tbl), 12L)
  assert_eq(@Objc2Runtime.msg_send_i64_id(d2, rows_sel, fake_tbl), 99L)
  assert_false(@Objc2Runtime.msg_send_bool_id(d1, close_sel, fake_win))
  assert_true(@Objc2Runtime.msg_send_bool_id(d2, close_sel, fake_win))
  @Objc2Runtime.msg_send_void_id(d1, will_close_sel, fake_note)
  @Objc2Runtime.msg_send_void_id(d1, will_close_sel, fake_note)
  @Objc2Runtime.msg_send_void_id(d2, will_close_sel, fake_note)
  assert_eq(d1_state.closed_count, 2)
  assert_eq(d2_state.closed_count, 1)
}

///|
test "gen-objc: @objc_class subclasses NSView with ancestor hooks and per-instance state" {
  let s1 : GenCustomView = { flipped: true, accepts: false, draw_count: 0, }
  let s2 : GenCustomView = { flipped: false, accepts: true, draw_count: 0, }
  let v1 = s1.instantiate()
  let v2 = s2.instantiate()
  assert_true(GenCustomView::from_objc(v1.as_object()) is Some(_))
  assert_true(v1.is_flipped())
  assert_false(v2.is_flipped())
  assert_false(v1.as_nsresponder().accepts_first_responder())
  assert_true(v2.as_nsresponder().accepts_first_responder())
  v1.draw_rect(@CoreFoundation.CGRect::new(0.0, 0.0, 10.0, 20.0))
  assert_eq(s1.draw_count, 1)
  assert_eq(s2.draw_count, 0)

  // v2 helpers: objc_class(), set_state(), with_state()
  assert_true(GenCustomView::objc_class() is Some(_))
  let missing_obj = @Objc2Runtime.msg_send_id(
    @Objc2Runtime.class_get(b"NSObject"),
    @Objc2Runtime.sel_register(b"new"),
    @Objc2Runtime.New,
  ).unwrap()
  assert_true(
    GenCustomView::with_state(missing_obj, fn(s) { s.draw_count }) is None,
  )
  assert_eq(
    GenCustomView::with_state(v1.as_object(), fn(s) { s.draw_count }),
    Some(1),
  )
  let replacement : GenCustomView = {
    flipped: false,
    accepts: true,
    draw_count: 50,
  }
  GenCustomView::set_state(v1.as_object(), replacement)
  assert_false(v1.is_flipped())
  v1.draw_rect(@CoreFoundation.CGRect::make(width=5.0, height=5.0))
  assert_eq(
    GenCustomView::with_state(v1.as_object(), fn(s) { s.draw_count }),
    Some(51),
  )
  GenTestDelegate::set_state(d1_state_check_unused(), {
    rows: 0L,
    should_close: false,
    closed_count: 0,
  })
}

///|
fn d1_state_check_unused() -> @Objc2Runtime.Object {
  @Objc2Runtime.msg_send_id(
    @Objc2Runtime.class_get(b"NSObject"),
    @Objc2Runtime.sel_register(b"new"),
    @Objc2Runtime.New,
  ).unwrap()
}

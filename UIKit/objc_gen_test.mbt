///|
/// @objc_class GenUIView : @UIKit.UIView
struct GenUIView {
  can_focus : Bool
  mut draw_calls : Int
}

///|
fn GenUIView::can_become_first_responder(self : GenUIView) -> Bool {
  self.can_focus
}

///|
fn GenUIView::draw_rect(
  self : GenUIView,
  _rect : @CoreFoundation.CGRect,
) -> Unit {
  self.draw_calls = self.draw_calls + 1
}

///|
/// @objc_class GenUIVC : @UIKit.UIViewController, UITableViewDataSource
struct GenUIVC {
  mut loaded : Bool
  rows : Int64
}

///|
fn GenUIVC::view_did_load(self : GenUIVC) -> Unit {
  self.loaded = true
}

///|
fn GenUIVC::number_of_rows_in_section(
  self : GenUIVC,
  _table : @UIKit.UITableView,
  section : Int64,
) -> Int64 {
  self.rows + section
}

///|
test "gen-objc v2: UIKit UIView/UIViewController/UIResponder owner chains and protocol conformance" {
  let view_cls = GenUIView::objc_class()
  let vc_cls = GenUIVC::objc_class()
  if !@UIKit.is_uikit_available() {
    assert_true(view_cls is None)
    assert_true(vc_cls is None)
    return
  }
  assert_true(view_cls is Some(_))
  assert_true(vc_cls is Some(_))
  let v_state : GenUIView = { can_focus: true, draw_calls: 0 }
  let v = v_state.instantiate()
  assert_true(v.as_uiresponder().can_become_first_responder())
  v.draw_rect(@CoreFoundation.CGRect::make(width=10.0, height=10.0))
  assert_eq(v_state.draw_calls, 1)
  let updated : GenUIView = { can_focus: false, draw_calls: 10 }
  GenUIView::set_state(v.as_object(), updated)
  assert_eq(
    GenUIView::with_state(v.as_object(), fn(s) { s.draw_calls }),
    Some(10),
  )

  let vc_state : GenUIVC = { loaded: false, rows: 7L }
  let vc = vc_state.instantiate()
  vc.load_view_if_needed()
  assert_true(vc_state.loaded)
  assert_eq(
    GenUIVC::with_state(vc.as_object(), fn(s) { s.rows }),
    Some(7L),
  )
}

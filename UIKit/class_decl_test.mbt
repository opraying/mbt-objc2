///|
/// ClassDecl + generated hooks on UIKit: a UIViewController subclass and a
/// UITableViewDataSource implemented in MoonBit. On plain macOS the UIKit
/// classes are absent and `subclass(...).instance()` is `None`.

///|
test "UIViewController::subclass viewDidLoad and UITableViewDataSource hooks" {
  let loaded : Array[Bool] = []
  let decl = @UIKit.UIViewController::subclass("Obc2TestViewController")
    |> @UIKit.UIViewController::on_view_did_load(fn(me) {
      loaded.push(me.view() is Some(_))
    })
  if !@UIKit.is_uikit_available() {
    assert_true(decl.instance() is None)
    return
  }
  let vc = @UIKit.UIViewController::from_object(decl.instance().unwrap())
  vc.load_view_if_needed()
  assert_eq(loaded, [true])
  let source = @Objc2Runtime.ClassDecl::new("Obc2TestTableSource")
    |> @UIKit.UITableViewDataSource::on_number_of_rows_in_section(fn(
      _me,
      _table,
      section,
    ) {
      section + 5L
    })
    |> @UIKit.UITableViewDataSource::on_number_of_sections_in_table_view(fn(
      _me,
      _table,
    ) {
      2L
    })
    |> @UIKit.UITableViewDataSource::on_title_for_header_in_section(fn(
      _me,
      _table,
      section,
    ) {
      Some(@Foundation.NSString::of("S\{section}"))
    })
  let ds = @UIKit.UITableViewDataSource::from_object(source.instance().unwrap())
  let table = @UIKit.UITableView::alloc().init_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 480.0),
  )

  table.set_data_source(Some(ds))
  table.reload_data()
  assert_eq(table.number_of_sections(), 2L)
  assert_eq(table.number_of_rows_in_section(1L), 6L)
  assert_eq(ds.table_view_title_for_header_in_section(table, 0L), Some("S0"))
}

///|
test "UIView::on_safe_area_insets_did_change and UIViewController::on_view_safe_area_insets_did_change subclass hooks" {
  let view_insets : Array[@UIKit.UIEdgeInsets] = []
  let vc_insets : Array[@UIKit.UIEdgeInsets] = []
  let vc_decl_ref : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }
  let view_decl = @UIKit.UIView::subclass("Obc2TestSafeAreaView")
    |> @UIKit.UIView::on_safe_area_insets_did_change(fn(me) {
      view_insets.push(me.safe_area_insets_or_zero())
    })
  let vc_decl = @UIKit.UIViewController::subclass("Obc2TestSafeAreaVC")
    |> @UIKit.UIViewController::on_view_safe_area_insets_did_change(fn(me) {
      match vc_decl_ref.val {
        Some(d) => d.call_super(me.as_object(), "viewSafeAreaInsetsDidChange")
        None => ()
      }
      match me.view() {
        Some(v) => vc_insets.push(v.safe_area_insets_or_zero())
        None => ()
      }
    })
  vc_decl_ref.val = Some(vc_decl)
  if !@UIKit.is_uikit_available() {
    assert_true(view_decl.instance() is None)
    assert_true(vc_decl.instance() is None)
    return
  }
  let frame = @CoreFoundation.CGRect::new(0.0, 0.0, 390.0, 844.0)
  let win = @UIKit.UIWindow::new_with_frame(frame)
  let vc = @UIKit.UIViewController::from_object(vc_decl.instance().unwrap())
  let custom_v = @UIKit.UIView::from_object(view_decl.instance().unwrap())
  custom_v.set_frame(frame)
  vc.set_view(Some(custom_v))
  win.set_root_view_controller(Some(vc))
  win.make_key_and_visible()
  win.as_uiview().layout_if_needed()

  vc.set_additional_safe_area_insets(
    @UIKit.UIEdgeInsets::new(44.0, 0.0, 34.0, 0.0),
  )
  win.as_uiview().layout_if_needed()

  assert_true(view_insets.length() >= 1)
  assert_true(vc_insets.length() >= 1)
  let last_v = view_insets[view_insets.length() - 1]
  let last_vc = vc_insets[vc_insets.length() - 1]
  assert_true(last_v.top >= 44.0)
  assert_true(last_v.bottom >= 34.0)
  assert_true(last_vc.top >= 44.0)
  assert_true(last_vc.bottom >= 34.0)
}

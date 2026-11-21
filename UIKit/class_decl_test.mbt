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
      section
    ) {
      section + 5L
    })
    |> @UIKit.UITableViewDataSource::on_number_of_sections_in_table_view(fn(
      _me,
      _table
    ) {
      2L
    })
    |> @UIKit.UITableViewDataSource::on_title_for_header_in_section(fn(
      _me,
      _table,
      section
    ) {
      Some(@Foundation.NSString::of("S\{section}"))
    })
  let ds = @UIKit.UITableViewDataSource::from_object(source.instance().unwrap())
  let table = @UIKit.UITableView::alloc()
    .unwrap()
    .init_with_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 480.0))
    .unwrap()
  table.set_data_source(Some(ds))
  table.reload_data()
  assert_eq(table.number_of_sections(), 2L)
  assert_eq(table.number_of_rows_in_section(1L), 6L)
  assert_eq(
    ds.table_view_title_for_header_in_section(table, 0L).map(fn(s) { s.to_str() }),
    Some("S0"),
  )
}

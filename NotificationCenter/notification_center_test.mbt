///|
/// Black-box NotificationCenter. No objc2 `src/tests` (thin `lib.rs`).
/// Today-widget API (deprecated, still shipped): `NCWidgetController`,
/// and on macOS the `NCWidgetSearchViewController` /
/// `NCWidgetListViewController` properties (view never loaded), plus
/// update-result / display-mode constants.
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
test "NCWidgetController" {
  guard @NotificationCenter.NCWidgetController::static_class() is Some(_) else {
    return
  }
  let ctl = need(
    @NotificationCenter.NCWidgetController::widget_controller(),
    "widgetController",
  )
  match @NotificationCenter.NCWidgetController::description() {
    None => abort("description")
    Some(s) => assert_eq(s.to_str(), "NCWidgetController")
  }
  assert_true(
    ctl
    .as_nsobject()
    .is_kind_of_class(@NotificationCenter.NCWidgetController::class()),
  )
}

///|
test "NCWidgetSearchViewController properties" {
  guard @NotificationCenter.NCWidgetSearchViewController::static_class()
    is Some(_) else {
    return
  }
  guard @Objc2Runtime.MainThreadMarker::obtain() is Some(mtm) else { return }
  let vc = need(
    @NotificationCenter.NCWidgetSearchViewController::new_on_main(mtm),
    "NCWidgetSearchViewController",
  )
  vc.set_search_description(Some(ns("Find a city")))
  vc.set_search_results_placeholder_string(Some(ns("No cities")))
  vc.set_search_result_key_path(Some(ns("name")))
  assert_eq(need(vc.search_description(), "searchDescription").to_str(), "Find a city")
  assert_eq(
    need(vc.search_results_placeholder_string(), "placeholder").to_str(),
    "No cities",
  )
  assert_eq(need(vc.search_result_key_path(), "keyPath").to_str(), "name")
  // searchResults is forwarded into the (unloaded) table view, so it is
  // not read back here.
}

///|
test "NCWidgetListViewController properties" {
  guard @NotificationCenter.NCWidgetListViewController::static_class()
    is Some(_) else {
    return
  }
  guard @Objc2Runtime.MainThreadMarker::obtain() is Some(mtm) else { return }
  let vc = need(
    @NotificationCenter.NCWidgetListViewController::new_on_main(mtm),
    "NCWidgetListViewController",
  )
  vc.set_minimum_visible_row_count(3UL)
  assert_eq(vc.minimum_visible_row_count(), 3UL)
  vc.set_has_divider_lines(false)
  assert_true(!vc.has_divider_lines())
  vc.set_shows_add_button_when_editing(true)
  assert_true(vc.shows_add_button_when_editing())
  vc.set_contents(@Foundation.NSArray::of([ns("a"), ns("b"), ns("c")]))
  assert_eq(need(vc.contents(), "contents").count(), 3UL)
}

///|
test "NotificationCenter constants" {
  assert_eq(@NotificationCenter.NCUpdateResultNewData, 0UL)
  assert_eq(@NotificationCenter.NCUpdateResultFailed, 2UL)
  assert_eq(@NotificationCenter.NCWidgetDisplayModeExpanded, 1L)
}
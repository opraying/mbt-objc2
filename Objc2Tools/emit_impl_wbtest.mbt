///|
fn impl_ty(spelling : String, encode : String) -> TypeIr {
  { spelling, encode, nullability: None }
}

///|
test "impl_short_name drops the sender piece and handler suffix" {
  let table = impl_ty("UITableView * _Nonnull", "@")
  let rows : MethodIr = {
    class_method: false,
    selector: "tableView:numberOfRowsInSection:",
    return_ty: impl_ty("NSInteger", "q"),
    args: [
      { name: "tableView", ty: table },
      { name: "section", ty: impl_ty("NSInteger", "q") },
    ],
  }
  inspect(
    impl_short_name(rows, "table_view_number_of_rows_in_section"),
    content="number_of_rows_in_section",
  )
  let web = impl_ty("WKWebView * _Nonnull", "@")
  let decide : MethodIr = {
    class_method: false,
    selector: "webView:decidePolicyForNavigationAction:decisionHandler:",
    return_ty: impl_ty("void", "v"),
    args: [
      { name: "webView", ty: web },
      { name: "navigationAction", ty: impl_ty("WKNavigationAction *", "@") },
      { name: "decisionHandler", ty: impl_ty("void (^)(WKNavigationActionPolicy)", "@?") },
    ],
  }
  inspect(
    impl_short_name(
      decide, "web_view_decide_policy_for_navigation_action_decision_handler",
    ),
    content="decide_policy_for_navigation_action",
  )
  // A verb-led first piece (`windowWillClose:`) keeps its name.
  let close : MethodIr = {
    class_method: false,
    selector: "windowWillClose:",
    return_ty: impl_ty("void", "v"),
    args: [{ name: "notification", ty: impl_ty("NSNotification *", "@") }],
  }
  inspect(impl_short_name(close, "window_will_close"), content="window_will_close")
}

///|
test "impl_add_fn maps fixed shapes and leaves the rest to invocations" {
  assert_eq(impl_add_fn('v', "@"), Some("add_void_id"))
  assert_eq(impl_add_fn('q', "@"), Some("add_i64_id"))
  assert_eq(impl_add_fn('v', "@@@@@"), None)
}

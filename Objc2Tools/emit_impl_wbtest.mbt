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

///|
test "hook names: fewest selector pieces no other hook of the owner shares" {
  let sess = impl_ty("MySession * _Nonnull", "@")
  let task = impl_ty("MyTask * _Nonnull", "@")
  let q = impl_ty("NSInteger", "q")
  let m = fn(sel : String, args : Array[ArgIr]) -> MethodIr {
    { class_method: false, selector: sel, return_ty: impl_ty("void", "v"), args }
  }
  let ir : HeaderIr = {
    classes: [
      {
        name: "MySessionDelegate",
        super_name: None,
        framework: "",
        methods: [
          m("session:task:didSendBodyData:totalBytesSent:", [
            { name: "session", ty: sess },
            { name: "task", ty: task },
            { name: "sent", ty: q },
            { name: "total", ty: q },
          ]),
          m("session:task:didCompleteWithError:", [
            { name: "session", ty: sess },
            { name: "task", ty: task },
            { name: "error", ty: impl_ty("NSError *", "@") },
          ]),
          m("drawPatches:start:", [
            { name: "n", ty: q },
            { name: "start", ty: q },
          ]),
          m("drawPatches:start:count:", [
            { name: "n", ty: q },
            { name: "start", ty: q },
            { name: "count", ty: q },
          ]),
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "sess.generated.m").unwrap().mbt
  // `task` is shared, the next piece is not.
  inspect(out.contains("MySessionDelegate::on_task_did_send_body_data("), content="true")
  inspect(out.contains("MySessionDelegate::on_task_did_complete_with_error("), content="true")
  // Every prefix of the shorter selector is shared: both keep full names.
  inspect(out.contains("MySessionDelegate::on_draw_patches_start("), content="true")
  inspect(out.contains("MySessionDelegate::on_draw_patches_start_count("), content="true")
  inspect(out.contains("MySessionDelegate::on_draw_patches("), content="false")
}

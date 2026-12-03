///|
fn impl_ty(spelling : String, encode : String) -> TypeIr {
  { spelling, encode, nullability: None, }
}

///|
test "impl_short_name drops the sender piece and handler suffix" {
  let table = impl_ty("UITableView * _Nonnull", "@")
  let rows : MethodIr = {
    class_method: false,
    selector: "tableView:numberOfRowsInSection:",
    return_ty: impl_ty("NSInteger", "q"),
    args: [
      { name: "tableView", ty: table, },
      { name: "section", ty: impl_ty("NSInteger", "q"), },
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
      { name: "webView", ty: web, },
      { name: "navigationAction", ty: impl_ty("WKNavigationAction *", "@"), },
      {
        name: "decisionHandler",
        ty: impl_ty("void (^)(WKNavigationActionPolicy)", "@?"),
      },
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
    args: [{ name: "notification", ty: impl_ty("NSNotification *", "@"), }],
  }
  inspect(
    impl_short_name(close, "window_will_close"),
    content="window_will_close",
  )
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
    {
      class_method: false,
      selector: sel,
      return_ty: impl_ty("void", "v"),
      args,
    }
  }
  let ir : HeaderIr = {
    classes: [
      {
        name: "MySessionDelegate",
        super_name: None,
        framework: "",
        methods: [
          m("session:task:didSendBodyData:totalBytesSent:", [
            { name: "session", ty: sess, },
            { name: "task", ty: task, },
            { name: "sent", ty: q, },
            { name: "total", ty: q, },
          ]),
          m("session:task:didCompleteWithError:", [
            { name: "session", ty: sess, },
            { name: "task", ty: task, },
            { name: "error", ty: impl_ty("NSError *", "@"), },
          ]),
          m("drawPatches:start:", [
            { name: "n", ty: q, },
            { name: "start", ty: q, },
          ]),
          m("drawPatches:start:count:", [
            { name: "n", ty: q, },
            { name: "start", ty: q, },
            { name: "count", ty: q, },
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
  inspect(
    out.contains("MySessionDelegate::on_task_did_send_body_data("),
    content="true",
  )
  inspect(
    out.contains("MySessionDelegate::on_task_did_complete_with_error("),
    content="true",
  )
  // Every prefix of the shorter selector is shared: both keep full names.
  inspect(
    out.contains("MySessionDelegate::on_draw_patches_start("),
    content="true",
  )
  inspect(
    out.contains("MySessionDelegate::on_draw_patches_start_count("),
    content="true",
  )
  inspect(out.contains("MySessionDelegate::on_draw_patches("), content="false")
}

///|
test "invocation hooks support CGContextRef / Ptr args and NSRange / CGRect / Ptr returns" {
  let ctx_ty = impl_ty("CGContextRef", "^{CGContext=}")
  let layer_ty = impl_ty("MyLayer *", "@")
  let rect_ty = impl_ty("CGRect", "{CGRect={CGPoint=dd}{CGSize=dd}}")
  let range_ty = impl_ty("NSRange", "{_NSRange=QQ}")
  let ptr_ty = impl_ty("void *", "^v")
  let ir : HeaderIr = {
    classes: [
      {
        name: "MyLayerDelegate",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "drawLayer:inContext:",
            return_ty: impl_ty("void", "v"),
            args: [
              { name: "layer", ty: layer_ty, },
              { name: "ctx", ty: ctx_ty, },
            ],
          },
          {
            class_method: false,
            selector: "documentVisibleRect",
            return_ty: rect_ty,
            args: [],
          },
          {
            class_method: false,
            selector: "markedRangeForInput:",
            return_ty: range_ty,
            args: [{ name: "r", ty: range_ty, }],
          },
          {
            class_method: false,
            selector: "handleContextPtr:",
            return_ty: ptr_ty,
            args: [{ name: "ctx", ty: ptr_ty, }],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "layer.generated.m").unwrap().mbt
  inspect(
    out.contains(
      "MyLayerDelegate::on_draw_layer(decl : @Objc2Runtime.ClassDecl, f : (MyLayerDelegate, Object, @Objc2Runtime.CGContext) -> Unit)",
    ),
    content="true",
  )
  inspect(out.contains("inv.arg_ptr(1)"), content="true")
  inspect(
    out.contains(
      "MyLayerDelegate::on_document_visible_rect(decl : @Objc2Runtime.ClassDecl, f : (MyLayerDelegate) -> @CoreFoundation.CGRect)",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "inv.set_return_doubles([r.origin.x, r.origin.y, r.size.width, r.size.height])",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "MyLayerDelegate::on_marked_range_for_input(decl : @Objc2Runtime.ClassDecl, f : (MyLayerDelegate, @Foundation.NSRange) -> @Foundation.NSRange)",
    ),
    content="true",
  )
  inspect(out.contains("inv.arg_u64s(0, 2)"), content="true")
  inspect(
    out.contains(
      "inv.set_return_u64s([r.location.reinterpret_as_int64(), r.length.reinterpret_as_int64()])",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "MyLayerDelegate::on_handle_context_ptr(decl : @Objc2Runtime.ClassDecl, f : (MyLayerDelegate, @Objc2Runtime.Ptr) -> @Objc2Runtime.Ptr)",
    ),
    content="true",
  )
  inspect(out.contains("inv.set_return_ptr(r)"), content="true")
  inspect(
    out.contains(
      "pub fn MyLayerDelegate::implement(\n  configure : (@Objc2Runtime.ClassDecl) -> @Objc2Runtime.ClassDecl,\n) -> MyLayerDelegate",
    ),
    content="true",
  )
}

///|
test "subclassable class emits subclass_anonymous alongside subclass" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "MyCustomView",
        super_name: Some("NSObject"),
        framework: "AppKit",
        methods: [
          {
            class_method: false,
            selector: "isFlipped",
            return_ty: { encode: "B", spelling: "BOOL", nullability: None, },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let config = parse_config(
    "framework = \"AppKit\"\nclass.MyCustomView.subclassable = true\n",
  ).unwrap()
  let out = emit_with_config(ir, "view.generated.m", config).unwrap().mbt
  inspect(
    out.contains(
      "pub fn MyCustomView::subclass(name : String) -> @Objc2Runtime.ClassDecl",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn MyCustomView::subclass_anonymous() -> @Objc2Runtime.ClassDecl",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "@Objc2Runtime.ClassDecl::deriving_anonymous(MyCustomView::static_class())",
    ),
    content="true",
  )
  // Concrete classes must NOT get `Proto::implement`.
  inspect(out.contains("MyCustomView::implement("), content="false")
}

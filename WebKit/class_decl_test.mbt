///|
/// WKNavigationDelegate implemented in MoonBit with the generated hooks: a
/// real navigation asks it for a policy (typed decision handler) and reports
/// the finished load.

///|
test "WKNavigationDelegate hooks drive a real navigation" {
  let events : Array[String] = []
  let decl = @Objc2Runtime.ClassDecl::new("Obc2TestNavDelegate")
    |> @WebKit.WKNavigationDelegate::on_decide_policy_for_navigation_action(fn(
      _me,
      _web_view,
      _action,
      decide,
    ) {
      events.push("policy")
      decide(@WebKit.WKNavigationActionPolicy::allow())
    })
    |> @WebKit.WKNavigationDelegate::on_did_finish_navigation(fn(
      _me,
      web_view,
      _navigation,
    ) {
      events.push("finish:\{web_view.is_loading()}")
    })
  let delegate = @WebKit.WKNavigationDelegate::from_object(
    need(decl.instance(), "instance"),
  )
  let view = need(
    @WebKit.WKWebView::with_frame(
      @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 240.0),
    ),
    "WKWebView",
  )
  view.set_navigation_delegate(Some(delegate))
  ignore(view.load_html_string("<title>objc2-nav</title><p>hi</p>"))
  let mut spins = 0
  while events.length() < 2 && spins < 6000 {
    @Objc2Runtime.pump_main_run_loop_ms(5)
    spins = spins + 1
  }
  assert_eq(events, ["policy", "finish:false"])
  // `navigationDelegate` is weak: the MoonBit value keeps the object alive.
  assert_true(view.navigation_delegate() == Some(delegate))
  view.set_navigation_delegate(None)
}

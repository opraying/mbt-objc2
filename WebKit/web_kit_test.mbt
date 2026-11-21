///|
/// Black-box WebKit: WKWebViewConfiguration, WKUserContentController, and async WKWebView JS evaluation.
/// Skips: NSZone, IMP `^?`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : Bytes) -> @Foundation.NSString {
  need(@Foundation.NSString::from_str(s), "NSString")
}

///|
test "WKWebViewConfiguration new" {
  let cfg = need(@WebKit.WKWebViewConfiguration::new(), "WKWebViewConfiguration")
  let prefs = need(cfg.preferences(), "WKPreferences")
  prefs.set_java_script_can_open_windows_automatically(true)
  assert_true(prefs.java_script_can_open_windows_automatically())
  let name = ns(b"objc2")
  cfg.set_application_name_for_user_agent(Some(name))
  let got = need(cfg.application_name_for_user_agent(), "applicationName")
  assert_true(got.is_equal(name))
}

///|
test "WKUserContentController and WKUserScript round-trip" {
  let cfg = need(
    @WebKit.WKWebViewConfiguration::new(),
    "WKWebViewConfiguration",
  )
  let controller = need(
    @WebKit.WKUserContentController::new(),
    "WKUserContentController",
  )
  let script = need(
    @WebKit.WKUserScript::at_document_start("window.__objc2 = 1;"),
    "WKUserScript::at_document_start",
  )
  assert_eq(script.injection_time(), @WebKit.WKUserScriptInjectionTimeAtDocumentStart)
  assert_true(script.is_for_main_frame_only())
  controller.add_user_script(script)
  cfg.set_user_content_controller(controller)

  let attached = need(cfg.user_content_controller(), "userContentController")
  let scripts_arr = need(attached.user_scripts(), "userScripts")
  assert_eq(scripts_arr.len(), 1)
  let first : @WebKit.WKUserScript = need(scripts_arr.get_as(0), "script[0]")
  let src = need(first.source(), "script source")
  assert_eq(src.to_str(), "window.__objc2 = 1;")
  assert_eq(first.source_str(), Some("window.__objc2 = 1;"))

  let end_script = need(
    @WebKit.WKUserScript::at_document_end(
      "window.__objc2_ready = true;",
      main_frame_only=false,
    ),
    "WKUserScript::at_document_end",
  )
  assert_eq(end_script.injection_time(), @WebKit.WKUserScriptInjectionTimeAtDocumentEnd)
  assert_true(!end_script.is_for_main_frame_only())
  attached.add_user_script(end_script)
  assert_eq(attached.scripts().length(), 2)

  attached.remove_all_user_scripts()
  assert_eq(attached.scripts().length(), 0)
}

///|
test "WKWebsiteDataStore non-persistent and WKWebpagePreferences" {
  let cfg = need(
    @WebKit.WKWebViewConfiguration::new(),
    "WKWebViewConfiguration",
  )
  let store = need(
    @WebKit.WKWebsiteDataStore::non_persistent_data_store(),
    "nonPersistentDataStore",
  )
  assert_true(!store.is_persistent())
  cfg.set_website_data_store(store)
  let got_store = need(cfg.website_data_store(), "websiteDataStore")
  assert_true(!got_store.is_persistent())

  let pool = need(@WebKit.WKProcessPool::new(), "WKProcessPool")
  cfg.set_process_pool(pool)
  let got_pool = need(cfg.process_pool(), "processPool")
  assert_true(got_pool == pool)

  let page_prefs = need(
    @WebKit.WKWebpagePreferences::new(),
    "WKWebpagePreferences",
  )
  assert_true(page_prefs.allows_content_java_script())
  page_prefs.set_allows_content_java_script(false)
  assert_true(!page_prefs.allows_content_java_script())
  page_prefs.set_allows_content_java_script(true)
  assert_true(page_prefs.allows_content_java_script())

  page_prefs.set_preferred_content_mode(@WebKit.WKContentModeDesktop)
  assert_eq(page_prefs.preferred_content_mode(), @WebKit.WKContentModeDesktop)
  cfg.set_default_webpage_preferences(page_prefs)
  let got_prefs = need(
    cfg.default_webpage_preferences(),
    "defaultWebpagePreferences",
  )
  assert_eq(got_prefs.preferred_content_mode(), @WebKit.WKContentModeDesktop)
}

///|
test "WKWebView with_frame and evaluate_javascript_async" {
  @Objc2Runtime.run_async(() => {
    let view = need(
      @WebKit.WKWebView::with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 240.0),
      ),
      "WKWebView::with_frame",
    )

    // 1. Arithmetic evaluation -> NSNumber(42)
    let obj = need(
      view.evaluate_javascript_async("20 + 22"),
      "expected Some(NSNumber) for 20 + 22",
    )
    let num = @Foundation.NSNumber::from_object(obj)
    assert_eq(num.int_value(), (42 : Int32))
    assert_eq(num.integer_value(), 42L)

    // 2. String evaluation -> NSString("objc2-async-webkit")
    let obj = need(
      view.evaluate_javascript_async("['objc2', 'async', 'webkit'].join('-')"),
      "expected Some(NSString)",
    )
    let s = @Foundation.NSString::from_object(obj)
    assert_eq(s.to_str(), "objc2-async-webkit")

    // 3. JS null -> Some(NSNull); JS undefined -> None
    let obj = need(
      view.evaluate_javascript_async("null"),
      "expected Some(NSNull) for JS null",
    )
    let null_val : @Foundation.NSNull = need(
      @Objc2Runtime.cast(@Foundation.NSObject::from_object(obj)),
      "expected NSNull for JS null",
    )
    assert_true(null_val == need(@Foundation.NSNull::null(), "NSNull::null"))
    assert_true(view.evaluate_javascript_async("undefined") is None)

    // 4. JavaScript exception handling -> Failed(NSError) in WKErrorDomain (code 4)
    try view.evaluate_javascript_async("throw new TypeError('objc2-js-boom')") catch {
      @Objc2Runtime.Failed(_) as e => {
        assert_eq(e.domain(), "WKErrorDomain")
        assert_eq(e.code(), @WebKit.WKErrorJavaScriptExceptionOccurred)
        assert_eq(e.code(), 4L)
      }
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected an NSError for thrown TypeError")
    }
  })
}

///|
test "WKWebView custom configuration and concurrent evaluate_javascript_async" {
  @Objc2Runtime.run_async(() => {
    let cfg = need(
      @WebKit.WKWebViewConfiguration::new(),
      "WKWebViewConfiguration",
    )
    let store = need(
      @WebKit.WKWebsiteDataStore::non_persistent_data_store(),
      "nonPersistentDataStore",
    )
    cfg.set_website_data_store(store)
    let view = need(
      @WebKit.WKWebView::with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 640.0, 480.0),
        configuration=cfg,
      ),
      "WKWebView::with_frame(configuration~)",
    )

    let tasks : Array[async () -> Int64] = [
      () => {
        @Foundation.NSNumber::from_object(
          need(view.evaluate_javascript_async("6 * 7"), "expected 42"),
        ).integer_value()
      },
      () => {
        @Foundation.NSNumber::from_object(
          need(view.evaluate_javascript_async("100 + 23"), "expected 123"),
        ).integer_value()
      },
      () => {
        @Foundation.NSNumber::from_object(
          need(view.evaluate_javascript_async("'moonbit'.length"), "expected 7"),
        ).integer_value()
      },
    ]
    let results = @Objc2Runtime.all_async(tasks[:])
    assert_eq(results, [42L, 123L, 7L])
  })
}
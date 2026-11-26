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
  need(@Foundation.NSString::from_utf8(s), "NSString")
}

///|
test "WKWebViewConfiguration new" {
  let cfg = @WebKit.WKWebViewConfiguration::new()
  let prefs = cfg.preferences()
  prefs.set_java_script_can_open_windows_automatically(true)
  assert_true(prefs.java_script_can_open_windows_automatically())
  let name = ns(b"objc2")
  cfg.set_application_name_for_user_agent(Some(name))
  assert_eq(cfg.application_name_for_user_agent(), Some("objc2"))
}

///|
test "WKUserContentController and WKUserScript round-trip" {
  let cfg = @WebKit.WKWebViewConfiguration::new()
  let controller = @WebKit.WKUserContentController::new()
  let script = need(
    @WebKit.WKUserScript::at_document_start("window.__objc2 = 1;"),
    "WKUserScript::at_document_start",
  )
  assert_eq(
    script.injection_time(),
    @WebKit.WKUserScriptInjectionTimeAtDocumentStart,
  )
  assert_true(script.is_for_main_frame_only())
  controller.add_user_script(script)
  cfg.set_user_content_controller(controller)

  let attached = cfg.user_content_controller()
  let scripts_arr = attached.user_scripts()
  assert_eq(scripts_arr.len(), 1)
  let first : @WebKit.WKUserScript = need(scripts_arr.get_as(0), "script[0]")
  let src = first.source()
  assert_eq(src, "window.__objc2 = 1;")
  assert_eq(first.source_str(), Some("window.__objc2 = 1;"))

  let end_script = need(
    @WebKit.WKUserScript::at_document_end(
      "window.__objc2_ready = true;",
      main_frame_only=false,
    ),
    "WKUserScript::at_document_end",
  )
  assert_eq(
    end_script.injection_time(),
    @WebKit.WKUserScriptInjectionTimeAtDocumentEnd,
  )
  assert_true(!end_script.is_for_main_frame_only())
  attached.add_user_script(end_script)
  assert_eq(attached.scripts().length(), 2)

  attached.remove_all_user_scripts()
  assert_eq(attached.scripts().length(), 0)
}

///|
test "WKWebsiteDataStore non-persistent and WKWebpagePreferences" {
  let cfg = @WebKit.WKWebViewConfiguration::new()
  let store = @WebKit.WKWebsiteDataStore::non_persistent_data_store()
  assert_true(!store.is_persistent())
  cfg.set_website_data_store(store)
  let got_store = cfg.website_data_store()
  assert_true(!got_store.is_persistent())

  let pool = @WebKit.WKProcessPool::new()
  cfg.set_process_pool(pool)
  let got_pool = cfg.process_pool()
  assert_true(got_pool == pool)

  let page_prefs = @WebKit.WKWebpagePreferences::new()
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
    assert_eq(s.to_string(), "objc2-async-webkit")

    // 3. JS null -> Some(NSNull); JS undefined -> None
    let obj = need(
      view.evaluate_javascript_async("null"),
      "expected Some(NSNull) for JS null",
    )
    let null_val : @Foundation.NSNull = need(
      @Objc2Runtime.cast(@Foundation.NSObject::from_object(obj)),
      "expected NSNull for JS null",
    )
    assert_true(null_val == @Foundation.NSNull::null())
    assert_true(view.evaluate_javascript_async("undefined") is None)

    // 4. JavaScript exception handling -> Failed(NSError) in WKErrorDomain (code 4)
    try
      view.evaluate_javascript_async("throw new TypeError('objc2-js-boom')")
    catch {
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
    let cfg = @WebKit.WKWebViewConfiguration::new()
    let store = @WebKit.WKWebsiteDataStore::non_persistent_data_store()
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

///|
test "WKWebViewConfiguration::non_persistent, WKPreferences::configure, and script builders" {
  let cfg = @WebKit.WKWebViewConfiguration::non_persistent(
    application_name="objc2-webkit",
    allows_content_javascript=false,
  )
  assert_true(!cfg.website_data_store().is_persistent())
  assert_eq(cfg.application_name_for_user_agent(), Some("objc2-webkit"))
  let page_prefs = need(
    cfg.default_webpage_preferences(),
    "defaultWebpagePreferences",
  )
  assert_true(!page_prefs.allows_content_java_script())
  cfg.set_content_js_enabled(true)
  assert_true(
    need(cfg.default_webpage_preferences(), "defaultWebpagePreferences").allows_content_java_script(),
  )

  let prefs = cfg.preferences()
  prefs.configure(
    js_can_open_windows=true,
    minimum_font_size=14.0,
    fraudulent_website_warning=false,
    element_fullscreen=true,
    tab_focuses_links=true,
  )
  assert_true(prefs.java_script_can_open_windows_automatically())
  assert_eq(prefs.minimum_font_size(), 14.0)
  assert_true(!prefs.is_fraudulent_website_warning_enabled())
  assert_true(prefs.is_element_fullscreen_enabled())
  assert_true(prefs.tab_focuses_links())

  let s1 = cfg.add_user_script("window.__a = 1;")
  let s2 = cfg.add_user_script(
    "window.__b = 2;",
    at_end=true,
    main_frame_only=false,
  )
  assert_eq(
    s1.injection_time(),
    @WebKit.WKUserScriptInjectionTimeAtDocumentStart,
  )
  assert_eq(s2.injection_time(), @WebKit.WKUserScriptInjectionTimeAtDocumentEnd)
  assert_true(!s2.is_for_main_frame_only())
  assert_eq(cfg.user_content_controller().scripts().length(), 2)
  cfg.user_content_controller().remove_all_user_scripts()
  assert_eq(cfg.user_content_controller().scripts().length(), 0)
}

///|
test "WKWebView load_html, user_agent, on_script_message, and typed JS eval" {
  @Objc2Runtime.run_async(() => {
    let cfg = @WebKit.WKWebViewConfiguration::non_persistent()
    let received : Array[(String, String)] = []
    let sub = cfg
      .user_content_controller()
      .on_script_message("ping", fn(msg) {
        let body = match @Foundation.NSString::cast(msg.body()) {
          Some(s) => s.to_string()
          None => "<non-string>"
        }
        received.push((msg.name(), body))
      })
    assert_true(sub.is_active())

    let view = need(
      @WebKit.WKWebView::with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 240.0),
        configuration=cfg,
      ),
      "WKWebView::with_frame",
    )
    view.set_user_agent(Some("Objc2TestAgent/1.0"))
    assert_eq(view.custom_user_agent(), Some("Objc2TestAgent/1.0"))

    // Invalid/empty URL returns None without crashing.
    assert_true(view.load_url_string("") is None)
    assert_true(view.load_url_string("http://[invalid") is None)
    assert_true(view.current_url_string() is None)

    ignore(
      view.load_html(
        "<html><body>ok</body></html>",
        base_url="https://example.invalid/",
      ),
    )

    let str_res = view.evaluate_js_string_async("navigator.userAgent")
    assert_eq(str_res, Some("Objc2TestAgent/1.0"))
    assert_eq(view.evaluate_js_string_async("undefined"), None)

    assert_eq(view.evaluate_js_double_async("3.5 + 1.5"), Some(5.0))
    assert_eq(view.evaluate_js_bool_async("10 > 3"), Some(true))
    assert_eq(view.evaluate_js_bool_async("null"), None)

    ignore(
      view.evaluate_js_string_async(
        "window.webkit.messageHandlers.ping.postMessage('hello-wk'); 'sent'",
      ),
    )
    let mut spins = 0
    while received.length() == 0 && spins < 1000 {
      @Objc2Runtime.pump_main_run_loop_ms(5)
      spins = spins + 1
    }
    assert_eq(received, [("ping", "hello-wk")])
    sub.cancel()
    assert_true(!sub.is_active())
  })
}

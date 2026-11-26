///|
/// - **Overlay**: raii-async
///
/// Idiomatic MoonBit helpers for `WKUserScript`, `WKUserContentController`,
/// `WKWebViewConfiguration`, `WKPreferences`, and `WKWebView`.

///|
/// Construct a `WKUserScript` injected at document start (`WKUserScriptInjectionTimeAtDocumentStart`).
pub fn WKUserScript::at_document_start(
  source : String,
  main_frame_only~ : Bool = true,
) -> WKUserScript? {
  Some(
    WKUserScript::alloc().init_with_source(
      @Foundation.NSString::of(source),
      injection_time=WKUserScriptInjectionTimeAtDocumentStart,
      for_main_frame_only=main_frame_only,
    ),
  )
}

///|
/// Construct a `WKUserScript` injected at document end (`WKUserScriptInjectionTimeAtDocumentEnd`).
pub fn WKUserScript::at_document_end(
  source : String,
  main_frame_only~ : Bool = true,
) -> WKUserScript? {
  Some(
    WKUserScript::alloc().init_with_source(
      @Foundation.NSString::of(source),
      injection_time=WKUserScriptInjectionTimeAtDocumentEnd,
      for_main_frame_only=main_frame_only,
    ),
  )
}

///|
/// Extract the JavaScript source string of `self` (`-[WKUserScript source]`).
pub fn WKUserScript::source_str(self : WKUserScript) -> String? {
  Some(self.source())
}

///|
/// Collect all registered `WKUserScript` instances (`-[WKUserContentController userScripts]`).
pub fn WKUserContentController::scripts(
  self : WKUserContentController,
) -> Array[WKUserScript] {
  self.user_scripts().to_array()
}

///|
/// Construct a `WKWebView` with the given frame rectangle and optional `WKWebViewConfiguration`
/// (`-[WKWebView initWithFrame:configuration:]`).
pub fn WKWebView::with_frame(
  frame : @CoreFoundation.CGRect,
  configuration? : WKWebViewConfiguration,
) -> WKWebView? {
  let cfg = match configuration {
    Some(c) => c
    None => WKWebViewConfiguration::new()
  }
  Some(WKWebView::alloc().init_with_frame_configuration(frame, cfg))
}

///|
async fn WKWebView::eval_js_raw(
  self : WKWebView,
  script : String,
) -> @Objc2Runtime.Object? raise @Objc2Runtime.CocoaError {
  let box = @Objc2Runtime.AsyncBox::new()
  self.evaluate_java_script_raw(
    @Foundation.NSString::of(script),
    box.block_id_error(),
  )
  box.wait_runloop_id_error()
}

///|
/// Evaluate `script` asynchronously in `self` (`-[WKWebView evaluateJavaScript:completionHandler:]`),
/// pumping the main `CFRunLoop` cooperatively until WebContent IPC delivers `(id, NSError *)`.
pub async fn WKWebView::evaluate_javascript_async(
  self : WKWebView,
  script : String,
) -> @Objc2Runtime.Object? {
  self.eval_js_raw(script)
}

///|
/// Construct a `WKWebViewConfiguration` backed by a non-persistent
/// `WKWebsiteDataStore`, optionally setting `application_name` for the
/// user agent and `allows_content_javascript` on `default_webpage_preferences`.
pub fn WKWebViewConfiguration::non_persistent(
  application_name? : String,
  allows_content_javascript? : Bool,
) -> WKWebViewConfiguration {
  let cfg = WKWebViewConfiguration::new()
  cfg.set_website_data_store(WKWebsiteDataStore::non_persistent_data_store())
  match application_name {
    Some(name) => cfg.set_user_agent_app_name(Some(name))
    None => ()
  }
  match allows_content_javascript {
    Some(enabled) => cfg.set_content_js_enabled(enabled)
    None => ()
  }
  cfg
}

///|
/// Set or clear `applicationNameForUserAgent` using a MoonBit `String?`.
pub fn WKWebViewConfiguration::set_user_agent_app_name(
  self : WKWebViewConfiguration,
  name : String?,
) -> Unit {
  let ns = match name {
    Some(s) => Some(@Foundation.NSString::of(s))
    None => None
  }
  self.set_application_name_for_user_agent(ns)
}

///|
/// Enable or disable JavaScript content execution on `self.default_webpage_preferences()`.
pub fn WKWebViewConfiguration::set_content_js_enabled(
  self : WKWebViewConfiguration,
  enabled : Bool,
) -> Unit {
  let prefs = match self.default_webpage_preferences() {
    Some(p) => p
    None => WKWebpagePreferences::new()
  }
  prefs.set_allows_content_java_script(enabled)
  self.set_default_webpage_preferences(prefs)
}

///|
/// Construct and attach an inline `WKUserScript` to `self.user_content_controller()`.
pub fn WKWebViewConfiguration::add_user_script(
  self : WKWebViewConfiguration,
  source : String,
  at_end~ : Bool = false,
  main_frame_only~ : Bool = true,
) -> WKUserScript {
  let controller = self.user_content_controller()
  if at_end {
    controller.add_document_end_script(source, main_frame_only~)
  } else {
    controller.add_document_start_script(source, main_frame_only~)
  }
}

///|
/// Configure common `WKPreferences` options in one call.
pub fn WKPreferences::configure(
  self : WKPreferences,
  js_can_open_windows? : Bool,
  minimum_font_size? : Double,
  fraudulent_website_warning? : Bool,
  element_fullscreen? : Bool,
  tab_focuses_links? : Bool,
) -> Unit {
  match js_can_open_windows {
    Some(v) => self.set_java_script_can_open_windows_automatically(v)
    None => ()
  }
  match minimum_font_size {
    Some(v) => self.set_minimum_font_size(v)
    None => ()
  }
  match fraudulent_website_warning {
    Some(v) => self.set_fraudulent_website_warning_enabled(v)
    None => ()
  }
  match element_fullscreen {
    Some(v) => self.set_element_fullscreen_enabled(v)
    None => ()
  }
  match tab_focuses_links {
    Some(v) => self.set_tab_focuses_links(v)
    None => ()
  }
}

///|
fn add_inline_user_script(
  controller : WKUserContentController,
  source : String,
  injection_time : WKUserScriptInjectionTime,
  main_frame_only : Bool,
) -> WKUserScript {
  let script = WKUserScript::alloc().init_with_source(
    @Foundation.NSString::of(source),
    injection_time~,
    for_main_frame_only=main_frame_only,
  )
  controller.add_user_script(script)
  script
}

///|
/// Construct and register a `WKUserScript` injected at document start.
pub fn WKUserContentController::add_document_start_script(
  self : WKUserContentController,
  source : String,
  main_frame_only~ : Bool = true,
) -> WKUserScript {
  add_inline_user_script(
    self,
    source,
    WKUserScriptInjectionTimeAtDocumentStart,
    main_frame_only,
  )
}

///|
/// Construct and register a `WKUserScript` injected at document end.
pub fn WKUserContentController::add_document_end_script(
  self : WKUserContentController,
  source : String,
  main_frame_only~ : Bool = true,
) -> WKUserScript {
  add_inline_user_script(
    self,
    source,
    WKUserScriptInjectionTimeAtDocumentEnd,
    main_frame_only,
  )
}

///|
/// Register a MoonBit closure as a `WKScriptMessageHandler` for
/// `window.webkit.messageHandlers.<name>.postMessage(...)`, returning an
/// idempotent `@Objc2Runtime.Subscription` whose `cancel()` removes the handler.
pub fn WKUserContentController::on_script_message(
  self : WKUserContentController,
  name : String,
  handler : (WKScriptMessage) -> Unit,
) -> @Objc2Runtime.Subscription {
  let decl = @Objc2Runtime.ClassDecl::new(
      "Obc2WKScriptMessageHandler_\{@Objc2Runtime.image_id()}",
    )
    |> WKScriptMessageHandler::on_did_receive_script_message(fn(
      _me,
      _controller,
      message,
    ) {
      handler(message)
    })
  match decl.instance() {
    None => @Objc2Runtime.Subscription::empty()
    Some(obj) => {
      let msg_handler = WKScriptMessageHandler::from_object(obj)
      self.add_script_message_handler(msg_handler, name~)
      let weak_ctrl = @Objc2Runtime.WeakRef::new(self)
      let active : Ref[Bool] = { val: true, }
      @Objc2Runtime.Subscription::with_active(
        fn() {
          if active.val {
            active.val = false
            match weak_ctrl.get() {
              Some(ctrl) => ctrl.remove_script_message_handler_for_name(name)
              None => ()
            }
          }
          ignore(msg_handler)
        },
        fn() { active.val && weak_ctrl.get() is Some(_) },
      )
    }
  }
}

///|
/// Parse `url` and load it in `self` (`-[WKWebView loadRequest:]`).
/// Returns `None` if `url` is not a valid URL string.
pub fn WKWebView::load_url_string(
  self : WKWebView,
  url : String,
) -> WKNavigation? {
  if url == "" {
    return None
  }
  match @Foundation.NSURL::parse(url) {
    Some(parsed) =>
      self.load_request(@Foundation.NSURLRequest::request_with_url(parsed))
    None => None
  }
}

///|
/// Load `html` into `self` with an optional `base_url` string
/// (`-[WKWebView loadHTMLString:baseURL:]`).
pub fn WKWebView::load_html(
  self : WKWebView,
  html : String,
  base_url? : String,
) -> WKNavigation? {
  let parsed_base = match base_url {
    Some(u) => @Foundation.NSURL::parse(u)
    None => None
  }
  self.load_html_string(html, base_url?=parsed_base)
}

///|
/// Set or clear `customUserAgent` using a MoonBit `String?`.
pub fn WKWebView::set_user_agent(
  self : WKWebView,
  user_agent : String?,
) -> Unit {
  let ns = match user_agent {
    Some(s) => Some(@Foundation.NSString::of(s))
    None => None
  }
  self.set_custom_user_agent(ns)
}

///|
/// Return the currently committed URL as a MoonBit `String?`, if any.
pub fn WKWebView::current_url_string(self : WKWebView) -> String? {
  match self.url() {
    Some(u) => u.absolute_string()
    None => None
  }
}

///|
/// Evaluate `script` asynchronously and return a `String?` when the result is
/// a JavaScript string (`None` for `undefined`, `null`, or non-string values).
pub async fn WKWebView::evaluate_js_string_async(
  self : WKWebView,
  script : String,
) -> String? raise @Objc2Runtime.CocoaError {
  match self.eval_js_raw(script) {
    Some(obj) =>
      match @Foundation.NSString::cast(obj) {
        Some(s) => Some(s.to_string())
        None => None
      }
    None => None
  }
}

///|
/// Evaluate `script` asynchronously and return a `Double?` when the result is
/// a JavaScript number (`None` for `undefined`, `null`, or non-number values).
pub async fn WKWebView::evaluate_js_double_async(
  self : WKWebView,
  script : String,
) -> Double? raise @Objc2Runtime.CocoaError {
  match self.eval_js_raw(script) {
    Some(obj) =>
      match @Foundation.NSNumber::cast(obj) {
        Some(n) => Some(n.double_value())
        None => None
      }
    None => None
  }
}

///|
/// Evaluate `script` asynchronously and return a `Bool?` when the result is
/// a JavaScript boolean/number (`None` for `undefined`, `null`, or non-number values).
pub async fn WKWebView::evaluate_js_bool_async(
  self : WKWebView,
  script : String,
) -> Bool? raise @Objc2Runtime.CocoaError {
  match self.eval_js_raw(script) {
    Some(obj) =>
      match @Foundation.NSNumber::cast(obj) {
        Some(n) => Some(n.bool_value())
        None => None
      }
    None => None
  }
}

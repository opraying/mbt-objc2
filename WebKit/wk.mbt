///|
/// Idiomatic MoonBit helpers for `WKUserScript`, `WKUserContentController`, and `WKWebView`.

///|
/// Construct a `WKUserScript` injected at document start (`WKUserScriptInjectionTimeAtDocumentStart`).
pub fn WKUserScript::at_document_start(
  source : String,
  main_frame_only? : Bool = true,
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
  main_frame_only? : Bool = true,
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
/// Evaluate `script` asynchronously in `self` (`-[WKWebView evaluateJavaScript:completionHandler:]`),
/// pumping the main `CFRunLoop` cooperatively until WebContent IPC delivers `(id, NSError *)`.
pub async fn WKWebView::evaluate_javascript_async(
  self : WKWebView,
  script : String,
) -> @Objc2Runtime.Object? {
  let box = @Objc2Runtime.AsyncBox::new()
  self.evaluate_java_script_raw(
    @Foundation.NSString::of(script),
    box.block_id_error(),
  )
  box.wait_runloop_id_error()
}
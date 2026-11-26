///|
test "rewrite_nsstring_params: ToNSString bounds for non-optional NSString" {
  let src =
    #|/// Doc.
    #|pub fn NSWindow::set_title(self : NSWindow, title : @Foundation.NSString) -> Unit {
    #|  objc2_ffi(self, title)
    #|}
  inspect(
    rewrite_nsstring_params(src),
    content=(
      #|/// Doc.
      #|pub fn[S : @Foundation.ToNSString] NSWindow::set_title(self : NSWindow, title : S) -> Unit {
      #|  let title = title.to_nsstring()
      #|  objc2_ffi(self, title)
      #|}
    ),
  )
}

///|
test "rewrite_nsstring_params: merges generics, async, skips self / optional / closures" {
  let src =
    #|pub fn[S : Bound] NSString::f(self : NSString, a : NSString, b : NSString?, c : NSString) -> S {
    #|pub async fn g(a : NSString) -> Unit {
    #|pub fn h(cb : (NSString) -> Unit) -> Unit {
  inspect(
    rewrite_nsstring_params(src),
    content=(
      #|pub fn[S : Bound, S2 : ToNSString, S3 : ToNSString] NSString::f(self : NSString, a : S2, b : NSString?, c : S3) -> S {
      #|  let a = a.to_nsstring()
      #|  let c = c.to_nsstring()
      #|pub async fn[S : ToNSString] g(a : S) -> Unit {
      #|  let a = a.to_nsstring()
      #|pub fn h(cb : (NSString) -> Unit) -> Unit {
    ),
  )
}

///|
test "add_cf_receiver_methods: method forms for owned CF opaques" {
  let saved_def = opaque_table.val
  let saved_decl = opaque_decl_table.val
  set_opaque_table(
    Map([
      ("CGContext", "CoreGraphics"),
      ("CGColor", "CoreGraphics"),
      ("CGColorSpace", "CoreGraphics"),
      ("CGImage", "CoreGraphics"),
    ]),
    Map([]),
  )
  let src =
    #|/// [Apple documentation](https://example.com/fill)
    #|pub fn cg_context_fill_rect(c : @CoreGraphics.CGContext?, rect : @CoreFoundation.CGRect) -> Unit {
    #|  ()
    #|}
    #|pub fn cg_image_get_width(image : @CoreGraphics.CGImage?) -> UInt64 {
    #|pub fn cg_image_get_height(image : @CoreGraphics.CGImage?) -> UInt64 {
    #|pub fn cg_color_space_get_name(space : @CoreGraphics.CGColorSpace?) -> UInt64 {
    #|pub fn cg_color_get_alpha(color : @CoreGraphics.CGColor) -> Double {
    #|pub fn cg_color_space_copy_icc(color : @CoreGraphics.CGColor) -> Double {
    #|pub fn cg_context_as_ptr(c : @CoreGraphics.CGContext?) -> Int {
    #|pub fn cg_context_draw(c : @CoreGraphics.CGContext?, at~ : Double) -> Unit {
    #|pub fn cg_image_release(image : @CoreGraphics.CGImage?) -> Unit {
  let hand =
    #|pub fn CGImage::height(self : CGImage) -> UInt64 {
  let out = add_cf_receiver_methods("CoreGraphics", src, hand)
  set_opaque_table(saved_def, saved_decl)
  inspect(
    out[src.length():],
    content=(
      #|
      #|///|
      #|/// Method form of `cg_context_fill_rect`.
      #|/// [Apple documentation](https://example.com/fill)
      #|pub fn @CoreGraphics.CGContext::fill_rect(self : @CoreGraphics.CGContext, rect : @CoreFoundation.CGRect) -> Unit {
      #|  cg_context_fill_rect(Some(self), rect)
      #|}
      #|
      #|///|
      #|/// Method form of `cg_image_get_width`.
      #|pub fn @CoreGraphics.CGImage::width(self : @CoreGraphics.CGImage) -> UInt64 {
      #|  cg_image_get_width(Some(self))
      #|}
      #|
      #|///|
      #|/// Method form of `cg_image_get_height`.
      #|pub fn @CoreGraphics.CGImage::get_height(self : @CoreGraphics.CGImage) -> UInt64 {
      #|  cg_image_get_height(Some(self))
      #|}
      #|
      #|///|
      #|/// Method form of `cg_color_space_get_name`.
      #|pub fn @CoreGraphics.CGColorSpace::name(self : @CoreGraphics.CGColorSpace) -> UInt64 {
      #|  cg_color_space_get_name(Some(self))
      #|}
      #|
      #|///|
      #|/// Method form of `cg_color_get_alpha`.
      #|pub fn @CoreGraphics.CGColor::alpha(self : @CoreGraphics.CGColor) -> Double {
      #|  cg_color_get_alpha(self)
      #|}
      #|
      #|///|
      #|/// Method form of `cg_context_draw`.
      #|pub fn @CoreGraphics.CGContext::draw(self : @CoreGraphics.CGContext, at~ : Double) -> Unit {
      #|  cg_context_draw(Some(self), at~)
      #|}
      #|
    ),
  )
}

///|
test "rewrite_cftype_params: CFType and CF base types take any matching CF value" {
  let text =
    #|pub fn cf_get_type_id(cf : CFType) -> UInt64 {
    #|  objc2_ffi_cf_get_type_id(cf)
    #|}
    #|///|
    #|/// Length.
    #|#borrow(the_string)
    #|pub extern "C" fn cf_string_get_length(the_string : @CoreFoundation.CFString) -> Int64 = "CFStringGetLength"
    #|pub fn f(x : CFType?, self : CFType) -> Unit {
    #|}
  let out = rewrite_cftype_params(text)
  inspect(
    out.contains(
      "pub fn[S : @Objc2Runtime.IsCFType] cf_get_type_id(cf : S) -> UInt64 {\n  let cf = cf.as_cftype()",
    ),
    content="true",
  )
  // Externs become a private extern plus a generic wrapper carrying the docs.
  inspect(
    out.contains(
      "#borrow(the_string)\nextern \"C\" fn objc2_cfp_cf_string_get_length(the_string : @CoreFoundation.CFString) -> Int64 = \"CFStringGetLength\"",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "/// Length.\npub fn[S : @CoreFoundation.AsCFString] cf_string_get_length(the_string : S) -> Int64 {\n  let the_string = the_string.as_cfstring()\n  objc2_cfp_cf_string_get_length(the_string)\n}",
    ),
    content="true",
  )
  // Optional and self parameters stay.
  inspect(
    out.contains("pub fn f(x : CFType?, self : CFType) -> Unit {"),
    content="true",
  )
}

///|
test "rewrite_nsstring_returns: bridges NSString returns to String unless skipped" {
  let src =
    #|pub fn NSString::alloc() -> NSString {
    #|  NSString::from_object(x)
    #|}
    #|pub fn NSString::lowercase_string(self : NSString) -> NSString {
    #|  objc2_ffi(self)
    #|}
    #|pub fn NSWindow::title(self : NSWindow) -> @Foundation.NSString {
    #|  objc2_ffi(self)
    #|}
    #|pub fn NSURL::path(self : NSURL) -> @Foundation.NSString? {
    #|  objc2_ffi(self)
    #|}
    #|pub fn NSData::fast_str(self : NSData) -> @Foundation.NSString {
    #|  objc2_ffi(self)
    #|}
  let cfg = parse_config("[strings]\nskip = [\"NSData::fast_str\"]\n").unwrap()
  let out = rewrite_nsstring_returns(src, cfg)
  inspect(
    out.contains("pub fn NSString::alloc() -> NSString {"),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn NSString::lowercase_string(self : NSString) -> String {",
    ),
    content="true",
  )
  inspect(
    out.contains("pub fn NSWindow::title(self : NSWindow) -> String {"),
    content="true",
  )
  inspect(
    out.contains("pub fn NSURL::path(self : NSURL) -> String? {"),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn NSData::fast_str(self : NSData) -> @Foundation.NSString {",
    ),
    content="true",
  )
}

///|
test "rewrite_nsstring_returns: 0-arg NSString getters use msg_send_str fast path" {
  let src =
    #|pub fn NSObject::description(self : NSObject) -> NSString? {
    #|  match @Objc2Runtime.msg_send_id_object(self.as_object(), @Objc2Runtime.sel_register(b"description"), @Objc2Runtime.Other) {
    #|    None => None
    #|    Some(o) => Some(NSString::from_object(o))
    #|  }
    #|}
    #|pub fn NSNumber::string_value(self : NSNumber) -> NSString {
    #|  NSString::from_object(@Objc2Runtime.nonnull_result(@Objc2Runtime.msg_send_id_object(self.as_object(), @Objc2Runtime.sel_register(b"stringValue"), @Objc2Runtime.Other), "NSNumber::stringValue"))
    #|}
    #|pub fn NSView::accessibility_label(self : NSView) -> @Foundation.NSString? raise @Objc2Runtime.CocoaError {
    #|  @Objc2Runtime.require_os("NSView::accessibilityLabel", 101500, 0, 0, 0, 0, 0)
    #|  match @Objc2Runtime.msg_send_id_object(self.as_object(), @Objc2Runtime.sel_register(b"accessibilityLabel"), @Objc2Runtime.Other) {
    #|    None => None
    #|    Some(o) => Some(@Foundation.NSString::from_object(o))
    #|  }
    #|}
    #|pub fn NSString::string_by_appending(self : NSString, s : NSString) -> NSString {
    #|  NSString::from_object(@Objc2Runtime.nonnull_result(@Objc2Runtime.msg_send_id_id(self.as_object(), @Objc2Runtime.sel_register(b"stringByAppendingString:"), s.as_object(), @Objc2Runtime.Other), "NSString::stringByAppendingString:"))
    #|}
  let cfg = parse_config("").unwrap()
  let out = rewrite_nsstring_returns(src, cfg)
  inspect(
    out.contains(
      "pub fn NSObject::description(self : NSObject) -> String? {\n  @Objc2Runtime.msg_send_str(self.as_object(), @Objc2Runtime.sel_register(b\"description\"), @Objc2Runtime.Other)\n}",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn NSNumber::string_value(self : NSNumber) -> String {\n  @Objc2Runtime.msg_send_str_nonnull(self.as_object(), @Objc2Runtime.sel_register(b\"stringValue\"), @Objc2Runtime.Other, \"NSNumber::stringValue\")\n}",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn NSView::accessibility_label(self : NSView) -> String? raise @Objc2Runtime.CocoaError {\n  @Objc2Runtime.require_os(\"NSView::accessibilityLabel\", 101500, 0, 0, 0, 0, 0)\n  @Objc2Runtime.msg_send_str(self.as_object(), @Objc2Runtime.sel_register(b\"accessibilityLabel\"), @Objc2Runtime.Other)\n}",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn NSString::string_by_appending(self : NSString, s : NSString) -> String {\n  @Objc2Runtime.nsstring_to_string(",
    ),
    content="true",
  )
}

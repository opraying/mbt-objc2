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

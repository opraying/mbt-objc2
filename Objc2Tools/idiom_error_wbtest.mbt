///|
test "rewrite_error_methods: null_result, _error suffix, callers follow" {
  let src =
    #|///|
    #|pub fn Doc::read_from_url_error(self : Doc, url : NSURL) -> NSData? raise @Objc2Runtime.CocoaError {
    #|  let value = NSData::adopt(doc_read(self.as_object(), url.as_object()))
    #|  @Objc2Runtime.check_nserror()
    #|  value
    #|}
    #|
    #|///|
    #|pub fn Doc::write_to_url_error(self : Doc, url : NSURL) -> Unit raise @Objc2Runtime.CocoaError {
    #|  ignore(doc_write(self.as_object(), url.as_object()))
    #|  @Objc2Runtime.check_nserror()
    #|}
    #|
    #|///|
    #|pub fn Doc::write_to_url(self : Doc, url : NSURL) -> Bool {
    #|  doc_write2(self.as_object(), url.as_object())
    #|}
    #|
    #|///|
    #|pub fn Doc::names_and_return_error(self : Doc) -> NSArray? raise @Objc2Runtime.CocoaError {
    #|  let value = NSArray::adopt(doc_names(self.as_object()))
    #|  @Objc2Runtime.check_nserror()
    #|  value
    #|}
    #|
    #|///|
    #|/// `Doc::alloc()` then `Doc::init_with_url_error`.
    #|pub fn Doc::new_with_url(url : NSURL) -> Doc? raise @Objc2Runtime.CocoaError {
    #|  match Doc::alloc() {
    #|    None => None
    #|    Some(objc2_allocated) => Doc::init_with_url_error(objc2_allocated, url)
    #|  }
    #|}
    #|
    #|///|
    #|pub fn Doc::init_with_url_error(self : Doc, url : NSURL) -> Doc? raise @Objc2Runtime.CocoaError {
    #|  let value = Doc::adopt(doc_init(self.as_object(), url.as_object()))
    #|  @Objc2Runtime.check_nserror()
    #|  value
    #|}
    #|
  let out = rewrite_error_methods(src, "")
  // Nullable object results raise on nil instead of returning an Option.
  assert_true(
    out.contains(
      "pub fn Doc::read_from_url(self : Doc, url : NSURL) -> NSData raise @Objc2Runtime.CocoaError {",
    ),
  )
  assert_true(out.contains("  @Objc2Runtime.nil_result(value)\n"))
  // The shorter name is taken by an error-free overload: keep the suffix.
  assert_true(out.contains("pub fn Doc::write_to_url_error(self : Doc"))
  assert_true(out.contains("pub fn Doc::names(self : Doc) -> NSArray raise"))
  // new_with follows the init it calls.
  assert_true(
    out.contains(
      "pub fn Doc::new_with_url(url : NSURL) -> Doc raise @Objc2Runtime.CocoaError {",
    ),
  )
  assert_true(out.contains("    None => @Objc2Runtime.nil_result(None)\n"))
  assert_true(out.contains("Doc::init_with_url(objc2_allocated, url)"))
  assert_true(out.contains("then `Doc::init_with_url`"))
  assert_true(!out.contains("init_with_url_error"))
  // A hand-written method of the same name blocks the rename.
  let kept = rewrite_error_methods(
    src, "pub fn Doc::names(self : Doc) -> Int {\n}\n",
  )
  assert_true(kept.contains("pub fn Doc::names_and_return_error(self : Doc)"))
}

///|
test "rewrite_trailing_optionals: nullable and option-set tails, callers labelled" {
  let src =
    #|pub fn Win::make_key_and_order_front(self : Win, sender : NSObject?) -> Unit {
    #|  win_mkof(self.as_object(), sender)
    #|}
    #|pub fn Win::set_delegate(self : Win, delegate : WinDelegate?) -> Unit {
    #|}
    #|pub fn Dev::new_buffer_with_length_options(self : Dev, length : UInt64, options : @Objc2Runtime.Bitflags[Opts]) -> Buf? {
    #|}
    #|pub fn Attrs::is_valid(self : Attrs, attribute : @Objc2Runtime.Bitflags[Attr]) -> Bool {
    #|}
    #|pub fn Box::run(self : Box, a : Int, handler : ((Int) -> Unit)?, done : (Int) -> Bool?) -> Unit {
    #|}
    #|pub fn Box::open(self : Box, url : NSURL, cfg : Cfg?, handler : ((Int) -> Unit)?) -> Unit {
    #|}
    #|pub fn Box::open_now(self : Box, url : NSURL) -> Unit {
    #|  Box::open(self, url, None, Some(fn(i) { ignore(i) }))
    #|}
    #|pub fn cg_draw(c : CGContext?, img : CGImage?) -> Unit {
    #|}
  let out = rewrite_trailing_optionals(src)
  assert_true(
    out.contains(
      "pub fn Win::make_key_and_order_front(self : Win, sender? : NSObject) -> Unit {",
    ),
  )
  // Setters, lone option sets and free (C) functions stay positional.
  assert_true(
    out.contains(
      "pub fn Win::set_delegate(self : Win, delegate : WinDelegate?)",
    ),
  )
  assert_true(
    out.contains(
      "pub fn Attrs::is_valid(self : Attrs, attribute : @Objc2Runtime.Bitflags[Attr])",
    ),
  )
  assert_true(out.contains("pub fn cg_draw(c : CGContext?, img : CGImage?)"))
  assert_true(
    out.contains(
      "length : UInt64, options? : @Objc2Runtime.Bitflags[Opts] = @Objc2Runtime.Bitflags::empty()) -> Buf? {",
    ),
  )
  // A closure returning an Option is not a nullable closure.
  assert_true(
    out.contains(
      "pub fn Box::run(self : Box, a : Int, handler : ((Int) -> Unit)?, done : (Int) -> Bool?)",
    ),
  )
  assert_true(
    out.contains(
      "pub fn Box::open(self : Box, url : NSURL, cfg? : Cfg, handler? : (Int) -> Unit) -> Unit {",
    ),
  )
  assert_true(
    out.contains(
      "  Box::open(self, url, cfg?=None, handler?=Some(fn(i) { ignore(i) }))",
    ),
  )
}

///|
test "rewrite_completion_names: closure forms drop the completion suffix" {
  let src =
    #|pub fn Ws::open_url_configuration_completion_handler(self : Ws, url : NSURL, handler : (App?, @Objc2Runtime.CocoaError?) -> Unit) -> Unit {
    #|  Ws::open_url_configuration_completion_handler_raw(self, url, blk(handler).unwrap())
    #|}
    #|pub fn Ws::open_url_configuration_completion_handler_raw(self : Ws, url : NSURL, handler : @Objc2Runtime.Block) -> Unit {
    #|}
    #|pub async fn Ws::open_url_configuration_async(self : Ws, url : NSURL) -> App raise @Objc2Runtime.CocoaError {
    #|}
    #|pub fn Player::seek_to_time(self : Player, t : CMTime) -> Unit {
    #|}
    #|pub fn Player::seek_to_time_completion_handler(self : Player, t : CMTime, handler : (Bool) -> Unit) -> Unit {
    #|}
  let out = rewrite_completion_names(src, "")
  assert_true(
    out.contains(
      "pub fn Ws::open_url_configuration(self : Ws, url : NSURL, handler : (App?",
    ),
  )
  assert_true(
    out.contains(
      "  Ws::open_url_configuration_raw(self, url, blk(handler).unwrap())",
    ),
  )
  assert_true(out.contains("pub fn Ws::open_url_configuration_raw(self : Ws"))
  // Taken by the closure-less overload.
  assert_true(
    out.contains("pub fn Player::seek_to_time_completion_handler(self : Player"),
  )
}

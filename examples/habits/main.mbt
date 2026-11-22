///|
/// §3.1 Create a window/view and show text.
fn habit_window() -> Unit {
  @AppKit.run_app(on_launch=fn(mtm) {
    let style = @AppKit.NSWindowStyleMask::titled() |
      @AppKit.NSWindowStyleMask::closable()
    let win = @AppKit.NSWindow::buffered_rect_on_main(
      mtm,
      @CoreGraphics.CGRect::new(0.0, 0.0, 400.0, 200.0),
      style,
    )
    win.set_title("Hello")
    win.set_content_view(
      Some(@AppKit.NSTextField::label("Hello from MoonBit").as_nsview()),
    )
    win.make_key_and_order_front()
  })
}

///|
/// §3.2 Fetch / HTTP GET (bytes).
async fn fetch(url : String) -> Bytes raise {
  let session = @Foundation.NSURLSession::shared_session()
  let (data, _) = session.data_from_url_async(
    @Foundation.NSURL::parse(url).unwrap(),
  )
  data.to_bytes()
}

///|
/// §3.3 Run async with a timeout.
fn habit_timeout(url : String) -> Unit {
  @Objc2Runtime.run_async(async fn() {
    match @Objc2Runtime.with_timeout_ms(5000, async fn() { fetch(url) }) {
      Some(bytes) => println("got \{bytes.length()} bytes")
      None => println("timed out")
    }
  })
}

///|
/// §3.4 Handle a button click.
fn habit_button(label : @AppKit.NSTextField, count : Ref[Int]) -> @Objc2Runtime.Subscription {
  let button = @AppKit.NSButton::button_with_title("Increment")
  button.as_nscontrol().on_action(fn(_sender) {
    count.val += 1
    label.as_nscontrol().set_string_value("Count: \{count.val}")
  })
}

///|
/// §3.5 Read a file.
fn read_file(path : String) -> Bytes raise @Objc2Runtime.CocoaError {
  let data = @Foundation.NSData::data_with_contents_of_url_options(
    @Foundation.NSURL::file_path(path),
  )
  data.to_bytes()
}

///|
/// §3.6 Implement / subclass a platform type.
fn habit_delegate(app : @AppKit.NSApplication) -> @Objc2Runtime.ClassDecl {
  @Objc2Runtime.ClassDecl::new("HabitsWindowDelegate")
  |> @AppKit.NSWindowDelegate::on_window_will_close(fn(_me, _note) {
    app.stop_and_wake()
  })
}

///|
fn main {
  ignore(habit_window)
  ignore(habit_timeout)
  ignore(habit_button)
  ignore(read_file)
  ignore(habit_delegate)
  let s = @Foundation.NSString::of("habits")
  let obj = s.as_nsobject()
  assert_eq(@Foundation.NSString::cast(obj).map(fn(x) { x.to_string() }), Some("habits"))
  println("habits: ok")
}

///|
fn[T : Eq] assert_eq(a : T, b : T) -> Unit {
  if a != b {
    abort("assertion failed")
  }
}

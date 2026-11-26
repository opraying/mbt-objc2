///|
/// Black-box Messages. No objc2 `src/tests` (thin `lib.rs`).
/// iMessage app framework: iOS / Mac Catalyst only. On macOS the classes
/// are absent and each test checks that and returns. On the iOS Simulator
/// the offline message model round-trips (`MSSession`, `MSMessage` URL /
/// summary / accessibility label, `MSMessageTemplateLayout` captions,
/// `MSMessageLiveLayout` alternate layout, `MSSticker` URL / description
/// through the `NSError **` init).
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn ms_present() -> Bool {
  @Messages.MSMessage::static_class() is Some(_)
}

///|
test "using Class" {
  let cls : @Messages.Class = @Foundation.NSObject::class_cls()
  assert_true(@Foundation.NSObject::is_subclass_of_class(cls))
}

///|
test "MSMessage with session, URL, summary" {
  guard ms_present() else { return }
  let session = @Messages.MSSession::new()
  let msg = @Messages.MSMessage::alloc().init_with_session(session)
  assert_true(
    need(msg.session(), "session").as_nsobject().is_equal(session.as_nsobject()),
  )
  let url = need(
    @Foundation.NSURL::parse("https://example.com/game?move=e4"),
    "url",
  )
  msg.set_url(Some(url))
  assert_eq(
    need(need(msg.url(), "url").absolute_str(), "abs"),
    "https://example.com/game?move=e4",
  )
  msg.set_summary_text(Some(ns("Your move")))
  assert_eq(need(msg.summary_text(), "summaryText"), "Your move")
  msg.set_accessibility_label(Some(ns("Chess move")))
  assert_eq(need(msg.accessibility_label(), "accessibilityLabel"), "Chess move")
  assert_true(msg.error() is None)
}

///|
test "MSMessageTemplateLayout and MSMessageLiveLayout" {
  guard ms_present() else { return }
  let layout = @Messages.MSMessageTemplateLayout::new()
  layout.set_caption(Some(ns("Caption")))
  layout.set_subcaption(Some(ns("Sub")))
  layout.set_trailing_caption(Some(ns("Trail")))
  layout.set_image_title(Some(ns("Title")))
  assert_eq(need(layout.caption(), "caption"), "Caption")
  assert_eq(need(layout.subcaption(), "subcaption"), "Sub")
  assert_eq(need(layout.trailing_caption(), "trailingCaption"), "Trail")
  assert_eq(need(layout.image_title(), "imageTitle"), "Title")
  assert_true(layout.image() is None)

  let msg = @Messages.MSMessage::new()
  msg.set_layout(Some(layout.as_msmessagelayout()))
  let back : @Messages.MSMessageTemplateLayout = need(
    @Objc2Runtime.cast(need(msg.layout(), "layout")),
    "cast layout",
  )
  assert_eq(need(back.caption(), "caption"), "Caption")

  let live = @Messages.MSMessageLiveLayout::alloc().init_with_alternate_layout(
    layout,
  )
  assert_true(
    live.alternate_layout().as_nsobject().is_equal(layout.as_nsobject()),
  )
}

///|
test "MSSticker file URL and description" {
  guard ms_present() else { return }
  // MSSticker validates the image lazily (on display), so a path that does
  // not exist yet still builds the value object.
  let url = @Foundation.NSURL::file_path("/tmp/objc2-sticker.png")
  let s = @Messages.MSSticker::alloc().init_with_contents_of_file_url(
    url,
    localized_description=ns("Smiley"),
  )
  assert_eq(s.localized_description(), "Smiley")
  assert_eq(
    need(s.image_file_url().path_str(), "path"),
    "/tmp/objc2-sticker.png",
  )
}

///|
test "Messages constants" {
  assert_eq(@Messages.MSStickerSizeLarge, 2L)
  assert_eq(@Messages.MSMessagesAppPresentationStyleTranscript, 2UL)
  assert_eq(
    @Messages.MSMessageErrorCodeAPIUnavailableInPresentationContext,
    11L,
  )
  guard ms_present() else { return }
  assert_eq(
    need(@Messages.ms_messages_error_domain(), "MSMessagesErrorDomain"),
    "com.apple.messages.messagesapp-error",
  )
}

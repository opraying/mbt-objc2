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
  let session = need(@Messages.MSSession::new(), "MSSession")
  let msg = need(
    need(@Messages.MSMessage::alloc(), "alloc").init_with_session(session),
    "initWithSession:",
  )
  assert_true(
    need(msg.session(), "session").as_nsobject().is_equal(session.as_nsobject()),
  )
  let url = need(@Foundation.NSURL::parse("https://example.com/game?move=e4"), "url")
  msg.set_url(Some(url))
  assert_eq(
    need(need(msg.url(), "url").absolute_str(), "abs"),
    "https://example.com/game?move=e4",
  )
  msg.set_summary_text(Some(ns("Your move")))
  assert_eq(need(msg.summary_text(), "summaryText").to_str(), "Your move")
  msg.set_accessibility_label(Some(ns("Chess move")))
  assert_eq(need(msg.accessibility_label(), "accessibilityLabel").to_str(), "Chess move")
  assert_true(msg.error() is None)
}

///|
test "MSMessageTemplateLayout and MSMessageLiveLayout" {
  guard ms_present() else { return }
  let layout = need(@Messages.MSMessageTemplateLayout::new(), "MSMessageTemplateLayout")
  layout.set_caption(Some(ns("Caption")))
  layout.set_subcaption(Some(ns("Sub")))
  layout.set_trailing_caption(Some(ns("Trail")))
  layout.set_image_title(Some(ns("Title")))
  assert_eq(need(layout.caption(), "caption").to_str(), "Caption")
  assert_eq(need(layout.subcaption(), "subcaption").to_str(), "Sub")
  assert_eq(need(layout.trailing_caption(), "trailingCaption").to_str(), "Trail")
  assert_eq(need(layout.image_title(), "imageTitle").to_str(), "Title")
  assert_true(layout.image() is None)

  let msg = need(@Messages.MSMessage::new(), "MSMessage")
  msg.set_layout(Some(layout.as_msmessagelayout()))
  let back : @Messages.MSMessageTemplateLayout = need(
    @Objc2Runtime.cast(need(msg.layout(), "layout")),
    "cast layout",
  )
  assert_eq(need(back.caption(), "caption").to_str(), "Caption")

  let live = need(
    need(@Messages.MSMessageLiveLayout::alloc(), "alloc").init_with_alternate_layout(
      layout,
    ),
    "initWithAlternateLayout:",
  )
  assert_true(
    need(live.alternate_layout(), "alternateLayout")
    .as_nsobject()
    .is_equal(layout.as_nsobject()),
  )
}

///|
test "MSSticker file URL and description" {
  guard ms_present() else { return }
  // MSSticker validates the image lazily (on display), so a path that does
  // not exist yet still builds the value object.
  let url = need(
    @Foundation.NSURL::file_path("/tmp/objc2-sticker.png"),
    "file url",
  )
  let s = need(
    need(@Messages.MSSticker::alloc(), "alloc").init_with_contents_of_file_url_localized_description_error(
      url,
      ns("Smiley"),
    ),
    "sticker nil without error",
  )
  assert_eq(need(s.localized_description(), "desc").to_str(), "Smiley")
  assert_eq(
    need(need(s.image_file_url(), "imageFileURL").path_str(), "path"),
    "/tmp/objc2-sticker.png",
  )
}

///|
test "Messages constants" {
  assert_eq(@Messages.MSStickerSizeLarge, 2L)
  assert_eq(@Messages.MSMessagesAppPresentationStyleTranscript, 2UL)
  assert_eq(@Messages.MSMessageErrorCodeAPIUnavailableInPresentationContext, 11L)
  guard ms_present() else { return }
  assert_eq(
    need(@Messages.ms_messages_error_domain(), "MSMessagesErrorDomain").to_str(),
    "com.apple.messages.messagesapp-error",
  )
}
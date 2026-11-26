///|
/// Black-box MessageUI. No objc2 `src/tests`. iOS / Mac Catalyst only:
/// on macOS the classes are not registered and the `@sym:` string
/// constants resolve to `None`, so the live part runs on the iOS
/// Simulator. Covers `MFMailDraft` round-trip, `MFMessageComposeViewController`
/// properties, capability class methods, constants. Nothing is presented.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn nsstr_at(arr : @Foundation.NSArray, i : UInt64) -> String {
  let s : @Foundation.NSString = need(
    @Objc2Runtime.cast(arr.object_at_index(i)),
    "cast NSString",
  )
  s.to_string()
}

///|
fn on_ios() -> Bool {
  @MessageUI.MFMessageComposeViewController::static_class() is Some(_)
}

///|
test "MessageUI enum values match the SDK headers" {
  assert_eq(@MessageUI.MFMailComposeResultCancelled, 0L)
  assert_eq(@MessageUI.MFMailComposeResultSaved, 1L)
  assert_eq(@MessageUI.MFMailComposeResultSent, 2L)
  assert_eq(@MessageUI.MFMailComposeResultFailed, 3L)
  assert_eq(@MessageUI.MFMailComposeErrorCodeSaveFailed, 0L)
  assert_eq(@MessageUI.MFMailComposeErrorCodeSendFailed, 1L)
  assert_eq(@MessageUI.MessageComposeResultCancelled, 0L)
  assert_eq(@MessageUI.MessageComposeResultSent, 1L)
  assert_eq(@MessageUI.MessageComposeResultFailed, 2L)
  assert_eq(
    @MessageUI.MFMailComposeControllerDeferredActionAddMissingRecipients,
    2L,
  )
}

///|
test "MessageUI string constants (iOS)" {
  if !on_ios() {
    assert_true(@MessageUI.MFMailComposeViewController::static_class() is None)
    return
  }
  assert_eq(
    need(@MessageUI.mf_mail_compose_error_domain(), "MFMailComposeErrorDomain"),
    "MFMailComposeErrorDomain",
  )
  assert_true(
    need(
      @MessageUI.mf_message_compose_view_controller_attachment_url(),
      "MFMessageComposeViewControllerAttachmentURL",
    ).length() >
    0,
  )
  assert_true(
    need(
      @MessageUI.mf_message_compose_view_controller_text_message_availability_key(),
      "TextMessageAvailabilityKey",
    ).length() >
    0,
  )
}

///|
test "MFMailDraft initWithSubject:body:from:to:cc: round-trip" {
  if @MessageUI.MFMailDraft::static_class() is None {
    return
  }
  let body = @Foundation.NSAttributedString::alloc().init_with_string(
    @Foundation.NSString::of("Hello from MoonBit"),
  )
  let draft = @MessageUI.MFMailDraft::alloc().init_with_subject(
    @Foundation.NSString::of("Status"),
    body~,
    from=@Foundation.NSString::of("ada@example.com"),
    to=@Foundation.NSArrayOf::from_array([
      @Foundation.NSString::of("grace@example.com"),
      @Foundation.NSString::of("alan@example.com"),
    ]),
    cc=@Foundation.NSArrayOf::from_array([
      @Foundation.NSString::of("cc@example.com"),
    ]),
  )
  assert_eq(draft.subject(), "Status")
  assert_eq(need(draft.from(), "from"), "ada@example.com")
  assert_eq(draft.body().string(), "Hello from MoonBit")
  let to = draft.to()
  assert_eq(to.count(), 2UL)
  assert_eq(nsstr_at(to.as_nsarray(), 0UL), "grace@example.com")
  assert_eq(nsstr_at(to.as_nsarray(), 1UL), "alan@example.com")
  let cc = draft.cc()
  assert_eq(cc.count(), 1UL)
  assert_eq(nsstr_at(cc.as_nsarray(), 0UL), "cc@example.com")
}

///|
test "MFMessageComposeViewController capability checks and properties (iOS)" {
  if !on_ios() {
    return
  }
  // Capability probes are pure queries (no UI, no TCC).
  ignore(@MessageUI.MFMessageComposeViewController::can_send_subject())
  ignore(@MessageUI.MFMessageComposeViewController::can_send_attachments())
  ignore(@MessageUI.MFMailComposeViewController::can_send_mail())
  ignore(
    @MessageUI.MFMessageComposeViewController::is_supported_attachment_uti(
      @Foundation.NSString::of("public.jpeg"),
    ),
  )
  // The compose controller is nil without an iMessage/SMS-capable device
  // (Simulator): only exercise it where it can exist.
  if !@MessageUI.MFMessageComposeViewController::can_send_text() {
    return
  }
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  let vc = @MessageUI.MFMessageComposeViewController::new_on_main(mtm)
  vc.set_body(Some(@Foundation.NSString::of("ping")))
  vc.set_subject(Some(@Foundation.NSString::of("hello")))
  vc.set_recipients(
    Some(
      @Foundation.NSArrayOf::from_array([
        @Foundation.NSString::of("+15555550100"),
      ]),
    ),
  )
  assert_eq(need(vc.body(), "body"), "ping")
  let recipients = need(vc.recipients(), "recipients")
  assert_eq(recipients.count(), 1UL)
  assert_eq(nsstr_at(recipients.as_nsarray(), 0UL), "+15555550100")
  vc.set_body(None)
  assert_true(vc.body() is None)
}

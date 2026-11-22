///|
/// Black-box MailKit. No objc2 `src/tests` (thin `lib.rs`).
/// Offline security / encoding value objects built the way a Mail
/// extension returns them (`MEEncodedOutgoingMessage`, `MEMessageSigner`,
/// `MEMessageSecurityInformation`, `MEDecodedMessageBanner`,
/// `MEDecodedMessage`, `MEMessageEncodingResult`,
/// `MEOutgoingMessageEncodingStatus`), `MEMessageAction` /
/// `MEMessageActionDecision` / `MEAddressAnnotation` factories, and SDK
/// constants. `MEEmailAddress initWithRawString:` crashed in this
/// environment and is not called.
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
fn data(b : Bytes) -> @Foundation.NSData {
  @Foundation.NSData::from_bytes(b)
}

///|
test "MEEmailAddress class" {
  assert_true(
    @MailKit.MEEmailAddress::is_subclass_of_class(
      @Foundation.NSObject::class_cls(),
    ),
  )
  match @MailKit.MEEmailAddress::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0)
  }
}

///|
test "MEEncodedOutgoingMessage fields and secure coding" {
  let raw = b"Subject: hi\r\n\r\nbody"
  let msg = @MailKit.MEEncodedOutgoingMessage::alloc().init_with_raw_data(
    data(raw),
    is_signed=true,
    is_encrypted=false,
  )
  assert_eq(msg.raw_data().to_bytes(), raw)
  assert_true(msg.is_signed())
  assert_true(!msg.is_encrypted())
  let archived = @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding(
      msg.as_nsobject(),
      true,
    )
  let obj = @Foundation.NSKeyedUnarchiver::unarchived_object_of_class(
      @MailKit.MEEncodedOutgoingMessage::class(),
      from_data=archived,
    )
  let back : @MailKit.MEEncodedOutgoingMessage = need(
    @Objc2Runtime.cast(obj),
    "cast",
  )
  assert_eq(back.raw_data().to_bytes(), raw)
  assert_true(back.is_signed())
  assert_true(!back.is_encrypted())

  let result = @MailKit.MEMessageEncodingResult::alloc().init_with_encoded_message(
    encoded_message=msg,
  )
  assert_true(
    need(result.encoded_message(), "encoded_message")
    .as_nsobject()
    .is_equal(msg.as_nsobject()),
  )
  assert_true(result.signing_error() is None)
}

///|
test "MEMessageSigner, MEMessageSecurityInformation, MEDecodedMessage" {
  let signer = @MailKit.MEMessageSigner::alloc().init_with_email_addresses(
    @Foundation.NSArrayOf::from_array([
      @MailKit.MEEmailAddress::alloc().init_with_raw_string("ada@example.com"),
    ]),
    signature_label=ns("Ada Lovelace"),
    context=data(b"ctx"),
  )
  assert_eq(signer.label(), "Ada Lovelace")
  assert_eq(signer.email_addresses().count(), 1UL)
  assert_eq(signer.context().to_bytes(), b"ctx")

  let info = @MailKit.MEMessageSecurityInformation::alloc().init_with_signers_is_encrypted(
    @Foundation.NSArrayOf::from_array([signer]),
    true,
    signing_error=None,
    encryption_error=None,
    should_block_remote_content=true,
    localized_remote_content_blocking_reason=ns("Untrusted sender"),
  )
  assert_true(info.is_encrypted())
  assert_true(info.should_block_remote_content())
  assert_eq(
    need(info.localized_remote_content_blocking_reason(), "reason"),
    "Untrusted sender",
  )
  assert_eq(info.signers().count(), 1UL)

  let banner = @MailKit.MEDecodedMessageBanner::alloc().init_with_title(
    ns("Encrypted"),
    primary_action_title=ns("Details"),
    dismissable=true,
  )
  assert_eq(banner.title(), "Encrypted")
  assert_eq(banner.primary_action_title(), "Details")
  assert_true(banner.is_dismissable())

  let decoded = @MailKit.MEDecodedMessage::alloc().init_with_data(
    Some(data(b"plain")),
    security_information=info,
    banner=banner,
  )
  assert_eq(need(decoded.raw_data(), "rawData").to_bytes(), b"plain")
  assert_true(decoded.security_information().is_encrypted())
  assert_eq(need(decoded.banner(), "banner").title(), "Encrypted")
  assert_true(decoded.context() is None)
}

///|
test "MEOutgoingMessageEncodingStatus" {
  let status = @MailKit.MEOutgoingMessageEncodingStatus::alloc().init_with_can_sign(
    true,
    can_encrypt=false,
    security_error=None,
    addresses_failing_encryption=@Foundation.NSArrayOf::from_array([
      @MailKit.MEEmailAddress::alloc().init_with_raw_string("bob@example.com"),
    ]),
  )
  assert_true(status.can_sign())
  assert_true(!status.can_encrypt())
  assert_true(status.security_error() is None)
  assert_eq(status.addresses_failing_encryption().count(), 1UL)
}

///|
test "MEMessageAction, MEMessageActionDecision, MEAddressAnnotation" {
  let trash = @MailKit.MEMessageAction::move_to_trash_action()
  let read = @MailKit.MEMessageAction::mark_as_read_action()
  assert_true(!trash.as_nsobject().is_equal(read.as_nsobject()))
  let flag = @MailKit.MEMessageAction::flag_action_with_flag(
    @MailKit.MEMessageActionFlagRed,
  )
  let color = @MailKit.MEMessageAction::set_background_color_action_with_color(
    @MailKit.MEMessageActionMessageColorBlue,
  )
  ignore(@MailKit.MEMessageActionDecision::decision_applying_action(flag))
  ignore(
    @MailKit.MEMessageActionDecision::decision_applying_actions(
      @Foundation.NSArrayOf::from_array([read, color]),
    ),
  )
  ignore(@MailKit.MEMessageActionDecision::invoke_again_with_body())
  ignore(
    @MailKit.MEAddressAnnotation::warning_with_localized_description(
      ns("External address"),
    ),
  )
}

///|
test "MailKit constants" {
  assert_eq(@MailKit.MEMessageActionFlagGray, 8L)
  assert_eq(@MailKit.MEMessageActionMessageColorGray, 7L)
  assert_eq(@MailKit.MEComposeUserActionForward, 4L)
  assert_eq(@MailKit.MEMessageEncryptionStateEncrypted, 2L)
  assert_eq(
    need(@MailKit.me_compose_session_error_domain(), "domain"),
    "MEComposeSessionErrorDomain",
  )
  assert_eq(
    need(@MailKit.me_message_security_error_domain(), "domain"),
    "MEMessageSecurityErrorDomain",
  )
}
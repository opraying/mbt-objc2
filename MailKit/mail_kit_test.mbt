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
  need(@Foundation.NSData::from_bytes(b), "NSData")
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
    Some(s) => assert_true(s.length() > 0UL)
  }
}

///|
test "MEEncodedOutgoingMessage fields and secure coding" {
  let raw = b"Subject: hi\r\n\r\nbody"
  let msg = need(
    need(@MailKit.MEEncodedOutgoingMessage::alloc(), "alloc").init_with_raw_data_is_signed_is_encrypted(
      data(raw),
      true,
      false,
    ),
    "MEEncodedOutgoingMessage",
  )
  assert_eq(need(msg.raw_data(), "rawData").to_bytes(), raw)
  assert_true(msg.is_signed())
  assert_true(!msg.is_encrypted())
  let archived = match
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      msg.as_nsobject(),
      true,
    ) {
    Some(d) => d
    None => abort("archive nil")
  }
  let obj = match
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
      @MailKit.MEEncodedOutgoingMessage::class(),
      archived,
    ) {
    Some(o) => o
    None => abort("unarchive nil")
  }
  let back : @MailKit.MEEncodedOutgoingMessage = need(
    @Objc2Runtime.cast(obj),
    "cast",
  )
  assert_eq(need(back.raw_data(), "rawData").to_bytes(), raw)
  assert_true(back.is_signed())
  assert_true(!back.is_encrypted())

  let result = need(
    need(@MailKit.MEMessageEncodingResult::alloc(), "alloc").init_with_encoded_message_signing_error_encryption_error(
      Some(msg),
      None,
      None,
    ),
    "MEMessageEncodingResult",
  )
  assert_true(
    need(result.encoded_message(), "encodedMessage")
    .as_nsobject()
    .is_equal(msg.as_nsobject()),
  )
  assert_true(result.signing_error() is None)
}

///|
test "MEMessageSigner, MEMessageSecurityInformation, MEDecodedMessage" {
  let signer = need(
    need(@MailKit.MEMessageSigner::alloc(), "alloc").init_with_email_addresses_signature_label_context(
      @Foundation.NSArrayOf::from_array([need(@MailKit.MEEmailAddress::new_with_raw_string(ns("ada@example.com")), "address")]),
      ns("Ada Lovelace"),
      Some(data(b"ctx")),
    ),
    "MEMessageSigner",
  )
  assert_eq(need(signer.label(), "label").to_str(), "Ada Lovelace")
  assert_eq(need(signer.email_addresses(), "emailAddresses").count(), 1UL)
  assert_eq(need(signer.context(), "context").to_bytes(), b"ctx")

  let info = need(
    need(@MailKit.MEMessageSecurityInformation::alloc(), "alloc").init_with_signers_is_encrypted_signing_error_encryption_error_should_block_remote_content_localized_remote_content_blocking_reason(
      @Foundation.NSArrayOf::from_array([signer]),
      true,
      None,
      None,
      true,
      Some(ns("Untrusted sender")),
    ),
    "MEMessageSecurityInformation",
  )
  assert_true(info.is_encrypted())
  assert_true(info.should_block_remote_content())
  assert_eq(
    need(info.localized_remote_content_blocking_reason(), "reason").to_str(),
    "Untrusted sender",
  )
  assert_eq(need(info.signers(), "signers").count(), 1UL)

  let banner = need(
    need(@MailKit.MEDecodedMessageBanner::alloc(), "alloc").init_with_title_primary_action_title_dismissable(
      ns("Encrypted"),
      ns("Details"),
      true,
    ),
    "MEDecodedMessageBanner",
  )
  assert_eq(need(banner.title(), "title").to_str(), "Encrypted")
  assert_eq(need(banner.primary_action_title(), "primary").to_str(), "Details")
  assert_true(banner.is_dismissable())

  let decoded = need(
    need(@MailKit.MEDecodedMessage::alloc(), "alloc").init_with_data_security_information_context_banner(
      Some(data(b"plain")),
      info,
      None,
      Some(banner),
    ),
    "MEDecodedMessage",
  )
  assert_eq(need(decoded.raw_data(), "rawData").to_bytes(), b"plain")
  assert_true(need(decoded.security_information(), "info").is_encrypted())
  assert_eq(need(need(decoded.banner(), "banner").title(), "title").to_str(), "Encrypted")
  assert_true(decoded.context() is None)
}

///|
test "MEOutgoingMessageEncodingStatus" {
  let status = need(
    need(@MailKit.MEOutgoingMessageEncodingStatus::alloc(), "alloc").init_with_can_sign_can_encrypt_security_error_addresses_failing_encryption(
      true,
      false,
      None,
      @Foundation.NSArrayOf::from_array([need(@MailKit.MEEmailAddress::new_with_raw_string(ns("bob@example.com")), "address")]),
    ),
    "MEOutgoingMessageEncodingStatus",
  )
  assert_true(status.can_sign())
  assert_true(!status.can_encrypt())
  assert_true(status.security_error() is None)
  assert_eq(need(status.addresses_failing_encryption(), "failing").count(), 1UL)
}

///|
test "MEMessageAction, MEMessageActionDecision, MEAddressAnnotation" {
  let trash = need(@MailKit.MEMessageAction::move_to_trash_action(), "trash")
  let read = need(@MailKit.MEMessageAction::mark_as_read_action(), "read")
  assert_true(!trash.as_nsobject().is_equal(read.as_nsobject()))
  let flag = need(
    @MailKit.MEMessageAction::flag_action_with_flag(
      @MailKit.MEMessageActionFlagRed,
    ),
    "flag",
  )
  let color = need(
    @MailKit.MEMessageAction::set_background_color_action_with_color(
      @MailKit.MEMessageActionMessageColorBlue,
    ),
    "color",
  )
  ignore(need(@MailKit.MEMessageActionDecision::decision_applying_action(flag), "decision"))
  ignore(
    need(
      @MailKit.MEMessageActionDecision::decision_applying_actions(
        @Foundation.NSArrayOf::from_array([read, color]),
      ),
      "decisions",
    ),
  )
  ignore(need(@MailKit.MEMessageActionDecision::invoke_again_with_body(), "again"))
  ignore(
    need(
      @MailKit.MEAddressAnnotation::warning_with_localized_description(
        ns("External address"),
      ),
      "warning",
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
    need(@MailKit.me_compose_session_error_domain(), "domain").to_str(),
    "MEComposeSessionErrorDomain",
  )
  assert_eq(
    need(@MailKit.me_message_security_error_domain(), "domain").to_str(),
    "MEMessageSecurityErrorDomain",
  )
}
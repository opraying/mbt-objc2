///|
/// Black-box CoreNFC. No objc2 `src/tests` (thin `lib.rs`).
/// iOS-only: on macOS the classes are absent and the tests check that and
/// return. On the iOS Simulator the offline NDEF / APDU value objects
/// round-trip (`NFCNDEFPayload` URI + text with `Out[NSLocale]`,
/// `NFCNDEFMessage` records / length, `NFCISO7816APDU` fields and
/// `initWithData:` parse, ISO15693 / VAS command configurations).
/// Reader sessions need NFC hardware + entitlement and are not started.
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
fn nfc_present() -> Bool {
  @CoreNFC.NFCNDEFPayload::static_class() is Some(_)
}

///|
test "NFCNDEFReaderSession presence matches payload classes" {
  let cls = @Objc2Runtime.class_get(b"NFCNDEFReaderSession")
  let session = @Objc2Runtime.adopt_class(cls) is Some(_)
  assert_eq(session, nfc_present())
  if session {
    assert_true(@CoreNFC.nfc_ndef_reader_session_is_nsobject_subclass())
  }
}

///|
test "NFCNDEFPayload URI payload round-trip" {
  guard nfc_present() else { return }
  let p = need(
    @CoreNFC.NFCNDEFPayload::well_known_type_uri_payload_with_string(
      @Foundation.NSString::of("https://example.com/tag"),
    ),
    "wellKnownTypeURIPayloadWithString:",
  )
  assert_eq(
    p.type_name_format(),
    @CoreNFC.NFCTypeNameFormatNFCWellKnown,
  )
  // NFC Forum RTD "U" record.
  assert_eq(need(p.type_(), "type").to_bytes(), b"U")
  let url = need(p.well_known_type_uri_payload(), "wellKnownTypeURIPayload")
  assert_eq(need(url.absolute_str(), "abs"), "https://example.com/tag")
}

///|
test "NFCNDEFPayload text payload with locale out-param" {
  guard nfc_present() else { return }
  let locale = need(
    @Foundation.NSLocale::locale_with_locale_identifier(
      @Foundation.NSString::of("en"),
    ),
    "NSLocale",
  )
  let p = need(
    @CoreNFC.NFCNDEFPayload::well_known_type_text_payload_with_string_locale(
      @Foundation.NSString::of("hello nfc"),
      locale,
    ),
    "wellKnownTypeTextPayloadWithString:locale:",
  )
  assert_eq(need(p.type_(), "type").to_bytes(), b"T")
  let out : @Objc2Runtime.Out[@Foundation.NSLocale] = @Objc2Runtime.Out::new()
  let text = need(p.well_known_type_text_payload_with_locale(out), "text")
  assert_eq(text.to_str(), "hello nfc")
  let back = need(out.val, "locale out")
  assert_eq(need(back.locale_identifier(), "localeIdentifier").to_str(), "en")
}

///|
test "NFCNDEFMessage records, length, and data parse" {
  guard nfc_present() else { return }
  let fmt = @CoreNFC.NFCTypeNameFormatMedia
  let raw = need(
    need(@CoreNFC.NFCNDEFPayload::alloc(), "alloc").init_with_format_type_identifier_payload(
      fmt,
      need(@Foundation.NSData::from_bytes(b"text/plain"), "type"),
      need(@Foundation.NSData::from_bytes(b""), "id"),
      need(@Foundation.NSData::from_bytes(b"abc"), "payload"),
    ),
    "NFCNDEFPayload init",
  )
  assert_eq(raw.type_name_format(), fmt)
  assert_eq(need(raw.payload(), "payload").to_bytes(), b"abc")
  let msg = need(
    need(@CoreNFC.NFCNDEFMessage::alloc(), "alloc").init_with_ndef_records(
      @Foundation.NSArrayOf::from_array([raw]),
    ),
    "NFCNDEFMessage",
  )
  assert_eq(need(msg.records(), "records").count(), 1UL)
  // Short record: header(1) + type len(1) + payload len(1) + type(10) + payload(3).
  assert_eq(msg.length(), 16UL)
  // A hand-encoded short MIME record parses back to the same payload.
  let wire = b"\xD2\x0A\x03text/plainabc"
  let parsed = need(
    @CoreNFC.NFCNDEFMessage::ndef_message_with_data(
      need(@Foundation.NSData::from_bytes(wire), "wire"),
    ),
    "ndefMessageWithData:",
  )
  let rec : @CoreNFC.NFCNDEFPayload = need(
    @Objc2Runtime.cast(
      need(need(parsed.records(), "records").object_at_index(0UL), "[0]"),
    ),
    "cast payload",
  )
  assert_eq(need(rec.payload(), "payload").to_bytes(), b"abc")
  assert_eq(need(rec.type_(), "type").to_bytes(), b"text/plain")
}

///|
test "NFCISO7816APDU fields and initWithData parse" {
  guard nfc_present() else { return }
  let apdu = need(
    need(@CoreNFC.NFCISO7816APDU::alloc(), "alloc").init_with_instruction_class_instruction_code_p1_parameter_p2_parameter_data_expected_response_length(
      0, 0xA4, 0x04, 0x00,
      need(@Foundation.NSData::from_bytes(b"\xA0\x00\x00\x00\x03"), "aid"),
      256L,
    ),
    "APDU",
  )
  assert_eq(apdu.instruction_class(), 0)
  assert_eq(apdu.instruction_code(), 0xA4)
  assert_eq(apdu.p1_parameter(), 0x04)
  assert_eq(apdu.p2_parameter(), 0x00)
  assert_eq(apdu.expected_response_length(), 256L)
  assert_eq(need(apdu.data(), "data").length(), 5UL)
  // SELECT by AID, case 4 short: CLA INS P1 P2 Lc data Le.
  let parsed = need(
    need(@CoreNFC.NFCISO7816APDU::alloc(), "alloc").init_with_data(
      need(
        @Foundation.NSData::from_bytes(b"\x00\xA4\x04\x00\x02\x3F\x00\x10"),
        "raw",
      ),
    ),
    "initWithData:",
  )
  assert_eq(parsed.instruction_code(), 0xA4)
  assert_eq(parsed.p1_parameter(), 0x04)
  assert_eq(need(parsed.data(), "data").to_bytes(), b"\x3F\x00")
  assert_eq(parsed.expected_response_length(), 16L)
}

///|
test "ISO15693 and VAS command configurations" {
  guard nfc_present() else { return }
  let rb = need(
    need(@CoreNFC.NFCISO15693ReadMultipleBlocksConfiguration::alloc(), "alloc").init_with_range_chunk_size_maximum_retries_retry_interval(
      @Foundation.NSRange::new(4UL, 8UL),
      2UL,
      3UL,
      0.5,
    ),
    "ReadMultipleBlocksConfiguration",
  )
  assert_eq(rb.range(), @Foundation.NSRange::new(4UL, 8UL))
  assert_eq(rb.chunk_size(), 2UL)
  assert_eq(rb.as_nfctagcommandconfiguration().maximum_retries(), 3UL)
  assert_eq(rb.as_nfctagcommandconfiguration().retry_interval(), 0.5)
  let cc = need(
    need(@CoreNFC.NFCISO15693CustomCommandConfiguration::alloc(), "alloc").init_with_manufacturer_code_custom_command_code_request_parameters(
      0x04UL, 0xA0UL, None,
    ),
    "CustomCommandConfiguration",
  )
  assert_eq(cc.manufacturer_code(), 0x04UL)
  let vas = need(
    need(@CoreNFC.NFCVASCommandConfiguration::alloc(), "alloc").init_with_vas_mode_pass_type_identifier_url(
      @CoreNFC.NFCVASModeNormal,
      @Foundation.NSString::of("pass.com.example"),
      None,
    ),
    "NFCVASCommandConfiguration",
  )
  assert_eq(vas.mode(), @CoreNFC.NFCVASModeNormal)
  assert_eq(need(vas.pass_type_identifier(), "passTypeIdentifier").to_str(), "pass.com.example")
  assert_true(vas.url() is None)
}

///|
test "CoreNFC constants" {
  assert_eq(@CoreNFC.NFCTagTypeMiFare, 4UL)
  assert_eq(@CoreNFC.NFCPollingOption::pace().bits(), 8L)
  assert_eq(@CoreNFC.NFCReaderSessionInvalidationErrorFirstNDEFTagRead, 204L)
  assert_eq(@CoreNFC.NFCVASErrorCodeSuccess, 0x9000L)
  assert_eq(@CoreNFC.NFCTypeNameFormatUnchanged, 6)
  guard nfc_present() else { return }
  assert_eq(
    need(@CoreNFC.nfc_error_domain(), "NFCErrorDomain").to_str(),
    "NFCError",
  )
}
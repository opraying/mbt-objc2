///|
/// Black-box CryptoTokenKit. Offline `TKBERTLVRecord` TLV encoding/decoding
/// round-trips, `TKSmartCardATR` ISO-7816 Answer-To-Reset parsing,
/// `TKSmartCardPINFormat`, `TKTokenSmartCardPINAuthOperation`, and
/// `TKTokenWatcher`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "TKBERTLVRecord encoding, nested records, and sequenceOfRecordsFromData round-trip" {
  let payload = need(@Foundation.NSData::from_bytes(b"MoonBitTLV"), "payload")
  let rec_alloc = need(
    @CryptoTokenKit.TKBERTLVRecord::alloc(),
    "TKBERTLVRecord::alloc",
  )
  let rec1 = need(
    rec_alloc.init_with_tag_value(0x5F20UL, payload),
    "init_with_tag_value",
  )
  let base1 = rec1.as_tktlvrecord()
  assert_eq(base1.tag(), 0x5F20UL)
  assert_eq(need(base1.value(), "base1.value").to_bytes(), b"MoonBitTLV")

  let encoded1 = need(base1.data(), "base1.data")
  // Tag 0x5F20 (2 bytes) + length 10 (1 byte) + 10 bytes payload = 13 bytes
  assert_eq(encoded1.length(), 13UL)

  let decoded1 = need(
    @CryptoTokenKit.TKBERTLVRecord::record_from_data(encoded1),
    "record_from_data",
  )
  assert_eq(decoded1.as_tktlvrecord().tag(), 0x5F20UL)
  assert_eq(
    need(decoded1.as_tktlvrecord().value(), "decoded1.value").to_bytes(),
    b"MoonBitTLV",
  )

  // Nested BER-TLV container (tag 0x70)
  let rec2_alloc = need(
    @CryptoTokenKit.TKBERTLVRecord::alloc(),
    "TKBERTLVRecord::alloc 2",
  )
  let rec2 = need(
    rec2_alloc.init_with_tag_value(
      0x84UL,
      need(@Foundation.NSData::from_bytes(b"\xA0\x00\x00\x03\x08"), "aid_data"),
    ),
    "init_with_tag_value 0x84",
  )
  let container_alloc = need(
    @CryptoTokenKit.TKBERTLVRecord::alloc(),
    "TKBERTLVRecord::alloc container",
  )
  let container = need(
    container_alloc.init_with_tag_records(
      0x70UL,
      @Foundation.NSArrayOf::from_array([rec1.as_tktlvrecord(), rec2.as_tktlvrecord()]),
    ),
    "init_with_tag_records",
  )
  assert_eq(container.as_tktlvrecord().tag(), 0x70UL)
  let inner_bytes = need(container.as_tktlvrecord().value(), "container.value")
  let seq = need(
    @CryptoTokenKit.TKBERTLVRecord::sequence_of_records_from_data(inner_bytes),
    "sequence_of_records_from_data",
  )
  assert_eq(seq.count(), 2UL)
}

///|
test "TKSmartCardATR ISO-7816 Answer-To-Reset parsing" {
  // Standard T=0 / T=1 ATR: 3B 8F 80 01 80 4F 0C A0 00 00 03 06 03 00 01 00 00 00 00 6A
  let atr_raw = b"\x3B\x8F\x80\x01\x80\x4F\x0C\xA0\x00\x00\x03\x06\x03\x00\x01\x00\x00\x00\x00\x6A"
  let atr_data = need(@Foundation.NSData::from_bytes(atr_raw), "atr_data")
  let atr_alloc = need(
    @CryptoTokenKit.TKSmartCardATR::alloc(),
    "TKSmartCardATR::alloc",
  )
  let atr = need(atr_alloc.init_with_bytes(atr_data), "init_with_bytes")
  assert_eq(need(atr.bytes(), "atr.bytes").length(), 20UL)
  let protos = need(atr.protocols(), "atr.protocols")
  assert_true(protos.count() >= 1UL)
  let hist = need(atr.historical_bytes(), "atr.historical_bytes")
  assert_eq(hist.length(), 15UL)
  assert_true(atr.interface_group_at_index(1L) is Some(_))
}

///|
test "TKSmartCardPINFormat, TKTokenSmartCardPINAuthOperation, and TKTokenWatcher" {
  let fmt = need(
    @CryptoTokenKit.TKSmartCardPINFormat::new(),
    "TKSmartCardPINFormat",
  )
  fmt.set_charset(0L) // TKSmartCardPINCharsetNumeric
  fmt.set_encoding(1L) // TKSmartCardPINEncodingASCII
  fmt.set_min_pin_length(4L)
  fmt.set_max_pin_length(8L)
  fmt.set_pin_block_byte_length(8L)
  fmt.set_pin_justification(0L) // Left
  fmt.set_pin_bit_offset(0L)

  assert_eq(fmt.charset(), 0L)
  assert_eq(fmt.encoding(), 1L)
  assert_eq(fmt.min_pin_length(), 4L)
  assert_eq(fmt.max_pin_length(), 8L)
  assert_eq(fmt.pin_block_byte_length(), 8L)
  assert_eq(fmt.pin_justification(), 0L)
  assert_eq(fmt.pin_bit_offset(), 0L)

  let auth = need(
    @CryptoTokenKit.TKTokenSmartCardPINAuthOperation::new(),
    "TKTokenSmartCardPINAuthOperation",
  )
  auth.set_pin_format(fmt)
  auth.set_pin_byte_offset(5L)
  auth.set_pin(Some(@Foundation.NSString::of("123456")))
  assert_eq(auth.pin_byte_offset(), 5L)
  assert_eq(need(auth.pin(), "auth.pin").to_str(), "123456")
  assert_eq(
    need(auth.pin_format(), "auth.pin_format").min_pin_length(),
    4L,
  )

  let watcher = need(@CryptoTokenKit.TKTokenWatcher::new(), "TKTokenWatcher")
  let ids = need(watcher.token_ids(), "watcher.token_ids")
  assert_true(ids.count() >= 0UL)
}
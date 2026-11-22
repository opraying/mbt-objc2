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
  let payload = @Foundation.NSData::from_bytes(b"MoonBitTLV")
  let rec_alloc = @CryptoTokenKit.TKBERTLVRecord::alloc()
  let rec1 = rec_alloc.init_with_tag_value(0x5F20UL, payload)
  let base1 = rec1.as_tktlvrecord()
  assert_eq(base1.tag(), 0x5F20UL)
  assert_eq(base1.value().to_bytes(), b"MoonBitTLV")

  let encoded1 = base1.data()
  // Tag 0x5F20 (2 bytes) + length 10 (1 byte) + 10 bytes payload = 13 bytes
  assert_eq(encoded1.length(), 13UL)

  let decoded1 = need(
    @CryptoTokenKit.TKBERTLVRecord::record_from_data(encoded1),
    "record_from_data",
  )
  assert_eq(decoded1.as_tktlvrecord().tag(), 0x5F20UL)
  assert_eq(
    decoded1.as_tktlvrecord().value().to_bytes(),
    b"MoonBitTLV",
  )

  // Nested BER-TLV container (tag 0x70)
  let rec2_alloc = @CryptoTokenKit.TKBERTLVRecord::alloc()
  let rec2 = rec2_alloc.init_with_tag_value(
      0x84UL,
      @Foundation.NSData::from_bytes(b"\xA0\x00\x00\x03\x08"),
    )
  let container_alloc = @CryptoTokenKit.TKBERTLVRecord::alloc()
  let container = container_alloc.init_with_tag_records(
      0x70UL,
      @Foundation.NSArrayOf::from_array([rec1.as_tktlvrecord(), rec2.as_tktlvrecord()]),
    )
  assert_eq(container.as_tktlvrecord().tag(), 0x70UL)
  let inner_bytes = container.as_tktlvrecord().value()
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
  let atr_data = @Foundation.NSData::from_bytes(atr_raw)
  let atr_alloc = @CryptoTokenKit.TKSmartCardATR::alloc()
  let atr = need(atr_alloc.init_with_bytes(atr_data), "init_with_bytes")
  assert_eq(atr.bytes().length(), 20UL)
  let protos = atr.protocols()
  assert_true(protos.count() >= 1UL)
  let hist = atr.historical_bytes()
  assert_eq(hist.length(), 15UL)
  assert_true(atr.interface_group_at_index(1L) is Some(_))
}

///|
test "TKSmartCardPINFormat, TKTokenSmartCardPINAuthOperation, and TKTokenWatcher" {
  let fmt = @CryptoTokenKit.TKSmartCardPINFormat::new()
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

  let auth = @CryptoTokenKit.TKTokenSmartCardPINAuthOperation::new()
  auth.set_pin_format(fmt)
  auth.set_pin_byte_offset(5L)
  auth.set_pin(Some(@Foundation.NSString::of("123456")))
  assert_eq(auth.pin_byte_offset(), 5L)
  assert_eq(need(auth.pin(), "auth.pin"), "123456")
  assert_eq(
    auth.pin_format().min_pin_length(),
    4L,
  )

  let watcher = @CryptoTokenKit.TKTokenWatcher::new()
  let ids = watcher.token_ids()
  assert_true(ids.count() >= 0UL)
}
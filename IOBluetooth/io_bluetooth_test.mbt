///|
/// Black-box IOBluetooth. No objc2 `src/tests`. Offline only: SDP UUIDs and
/// data elements, and OBEX header dictionaries serialised to bytes and parsed
/// back. Device / inquiry / pairing APIs need Bluetooth (TCC) and are not
/// called. Skips: two OBEX callback setters (IMP `^?`) = Cannot.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ascii(s : String) -> Bytes {
  Bytes::from_array(s.to_array().map(c => c.to_int().to_byte()))
}

///|
test "IOBluetoothSDPUUID uuid16 equality" {
  let serial = need(@IOBluetooth.IOBluetoothSDPUUID::uuid16(0x1101), "1101")
  let same = need(@IOBluetooth.IOBluetoothSDPUUID::uuid16(0x1101), "1101b")
  let dialup = need(@IOBluetooth.IOBluetoothSDPUUID::uuid16(0x1103), "1103")
  assert_true(serial.is_equal_to_uuid(same))
  assert_false(serial.is_equal_to_uuid(dialup))
  assert_eq(@IOBluetooth.kBluetoothSDPUUID16ServiceClassSerialPort, 0x1101U)
}

///|
test "IOBluetoothSDPUUID widening to 128 bits keeps equality" {
  let short = need(@IOBluetooth.IOBluetoothSDPUUID::uuid16(0x1101), "uuid16")
  assert_eq(short.as_nsdata().len(), 2L)
  assert_eq(short.as_nsdata().to_bytes(), b"\x11\x01")
  let u32 = need(@IOBluetooth.IOBluetoothSDPUUID::uuid32(0x1101), "uuid32")
  assert_eq(u32.as_nsdata().len(), 4L)
  let long = need(short.get_uuid_with_length(16), "getUUIDWithLength:16")
  let bytes = long.as_nsdata().to_bytes()
  assert_eq(bytes.length(), 16)
  // Bluetooth base UUID 0000xxxx-0000-1000-8000-00805F9B34FB.
  assert_eq(bytes[2], b'\x11')
  assert_eq(bytes[3], b'\x01')
  assert_eq(bytes[15], b'\xFB')
  assert_true(short.is_equal_to_uuid(long))
  assert_true(long.is_equal_to_uuid(u32))
  let from_bytes = need(
    @IOBluetooth.IOBluetoothSDPUUID::uuid_with_bytes(bytes, length=16),
    "uuidWithBytes:length:",
  )
  assert_true(from_bytes.is_equal_to_uuid(short))
}

///|
test "IOBluetoothSDPDataElement typed values" {
  let num = need(
    @IOBluetooth.IOBluetoothSDPDataElement::with_element_value(
      @Foundation.NSNumber::new_i64(42L).as_nsobject(),
    ),
    "number element",
  )
  assert_eq(
    num.get_type_descriptor().reinterpret_as_uint(),
    @IOBluetooth.kBluetoothSDPDataElementTypeUnsignedInt,
  )
  assert_eq(need(num.get_number_value(), "numberValue").as_i64(), 42L)
  assert_true(num.get_string_value() is None)

  let str = need(
    @IOBluetooth.IOBluetoothSDPDataElement::with_element_value(
      @Foundation.NSString::of("Serial Port").as_nsobject(),
    ),
    "string element",
  )
  assert_eq(
    str.get_type_descriptor().reinterpret_as_uint(),
    @IOBluetooth.kBluetoothSDPDataElementTypeString,
  )
  assert_eq(need(str.get_string_value(), "stringValue"), "Serial Port")

  let uuid = need(@IOBluetooth.IOBluetoothSDPUUID::uuid16(0x1101), "uuid")
  let uel = need(
    @IOBluetooth.IOBluetoothSDPDataElement::with_element_value(
      uuid.as_nsdata().as_nsobject(),
    ),
    "uuid element",
  )
  assert_eq(
    uel.get_type_descriptor().reinterpret_as_uint(),
    @IOBluetooth.kBluetoothSDPDataElementTypeUUID,
  )
  assert_true(need(uel.get_uuid_value(), "uuidValue").is_equal_to_uuid(uuid))

  let seq = need(
    @IOBluetooth.IOBluetoothSDPDataElement::with_element_value(
      @Foundation.NSArray::of([num, str]).as_nsobject(),
    ),
    "sequence element",
  )
  assert_eq(
    seq.get_type_descriptor().reinterpret_as_uint(),
    @IOBluetooth.kBluetoothSDPDataElementTypeDataElementSequence,
  )
  assert_eq(need(seq.get_array_value(), "arrayValue").len(), 2L)
  assert_true(seq.contains_data_element(str))
  assert_true(
    seq.contains_value(@Foundation.NSString::of("Serial Port").as_nsobject()),
  )
  assert_false(
    seq.contains_value(@Foundation.NSString::of("Other").as_nsobject()),
  )
}

///|
test "OBEX headers serialise to bytes and parse back" {
  let dict = need(@CoreFoundation.cf_mutable_dictionary(), "dict")
  let name = need(
    @CoreFoundation.cf_string_from_utf8(ascii("photo.jpg")),
    "name",
  )
  assert_eq(@IOBluetooth.obex_add_name_header(name.raw(), dict.raw()), 0)
  assert_eq(@IOBluetooth.obex_add_count_header(3, dict.raw()), 0)
  assert_eq(@IOBluetooth.obex_add_length_header(1024, dict.raw()), 0)
  assert_eq(@CoreFoundation.cf_dictionary_count(dict.raw()), 3L)

  let raw = @IOBluetooth.obex_headers_to_bytes(dict.raw())
  assert_false(@Objc2Runtime.cftype_is_null(raw))
  let bytes = @CoreFoundation.cf_data_to_bytes(raw)
  // Count (0xC0) and Length (0xC3) are 4-byte headers: 5 bytes each; Name
  // (0x01) is length-prefixed null-terminated UTF-16BE: 3 + 2 * 10.
  assert_eq(bytes.length(), 5 + 5 + 3 + 20)

  let parsed_owned = need(
    @IOBluetooth.obex_get_headers(bytes, bytes.length().to_uint64()),
    "OBEXGetHeaders",
  )
  let parsed = parsed_owned.raw()
  let key_name = need(
    @IOBluetooth.k_obex_header_id_key_name(),
    "kOBEXHeaderIDKeyName",
  )
  let key_count = need(
    @IOBluetooth.k_obex_header_id_key_count(),
    "kOBEXHeaderIDKeyCount",
  )
  let key_len = need(
    @IOBluetooth.k_obex_header_id_key_length(),
    "kOBEXHeaderIDKeyLength",
  )
  assert_eq(
    @Objc2Runtime.cfstring_to_string(
      need(@CoreFoundation.cf_dictionary_get(parsed, key_name), "name"),
    ),
    "photo.jpg",
  )
  // 4-byte headers come back as host-order (little-endian) CFData.
  assert_eq(
    @CoreFoundation.cf_data_to_bytes(
      @CoreFoundation.CFData::from_cftype(
        need(@CoreFoundation.cf_dictionary_get(parsed, key_count), "count"),
      ),
    ),
    b"\x03\x00\x00\x00",
  )
  assert_eq(
    @CoreFoundation.cf_data_to_bytes(
      @CoreFoundation.CFData::from_cftype(
        need(@CoreFoundation.cf_dictionary_get(parsed, key_len), "length"),
      ),
    ),
    b"\x00\x04\x00\x00",
  )
  parsed_owned.release()
  @CoreFoundation.cf_release_now(raw)
}

// UUIDs.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "uuid: nil" {
  let nil1 = need(@Foundation.NSUUID::nil(), "nil")
  let nil2 = need(@Foundation.NSUUID::from_bytes(Bytes::make(16, b'\x00')), "zeros")
  assert_true(nil1 == nil2)
}

///|
test "uuid: test_bytes and display_debug" {
  let tens = Bytes::make(16, b'\x0a')
  let uuid = need(@Foundation.NSUUID::from_bytes(tens), "uuid")
  assert_eq(uuid.to_bytes(), tens)
  assert_eq(uuid.to_str(), "0A0A0A0A-0A0A-0A0A-0A0A-0A0A0A0A0A0A")
}

///|
test "NSUUID UUID is random" {
  let u1 = need(@Foundation.NSUUID::uuid(), "u1")
  let u2 = need(@Foundation.NSUUID::uuid(), "u2")
  assert_false(u1.as_nsobject().is_equal(u2.as_nsobject()))
  let s = need(u1.uuid_string(), "uuidString")
  assert_eq(s.len_utf16(), 36L)
}

///|
test "NSUUID random to_str and from_string round-trip" {
  let u1 = need(@Foundation.NSUUID::random(), "random u1")
  let u2 = need(@Foundation.NSUUID::random(), "random u2")
  assert_true(u1 != u2)
  let s = u1.to_str()
  assert_eq(s.length(), 36)
  let parsed = need(@Foundation.NSUUID::from_string(s), "from_string")
  assert_true(parsed == u1)
  assert_eq(parsed.to_str(), s)
  assert_true(@Foundation.NSUUID::from_string("not-a-valid-uuid") is None)

  let nil_uuid = need(@Foundation.NSUUID::nil(), "nil uuid")
  assert_eq(nil_uuid.to_str(), "00000000-0000-0000-0000-000000000000")
  assert_eq(u1.to_bytes().length(), 16)
  let from_b = need(@Foundation.NSUUID::from_bytes(u1.to_bytes()), "from_bytes")
  assert_true(from_b == u1)
}

// UUIDs.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "uuid: eq" {
  let uuid0 = port_uuid_filled(0)
  let uuid1 = port_uuid_filled(1)
  assert_true(uuid0 == uuid0)
  assert_true(uuid0 != uuid1)
  assert_eq(@CoreFoundation.cfuuid_get_uuid_bytes(uuid1.raw()).15, b'\x01')
}

///|
test "uuid: roundtrip" {
  let uuid = need(
    @CoreFoundation.cfuuid_create(@CoreFoundation.cf_null()),
    "uuid",
  )
  assert_true(uuid == uuid)
  let bytes = @CoreFoundation.cfuuid_get_uuid_bytes(uuid.raw())
  let same = need(
    @CoreFoundation.cfuuid_create_from_uuid_bytes(
      @CoreFoundation.cf_null(),
      bytes,
    ),
    "same",
  )
  assert_true(uuid == same)
  assert_true(uuid != port_uuid_filled(0))
}

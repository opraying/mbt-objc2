///|
test "GSS: list mechanisms and release the OID set" {
  let minor : Ref[UInt32] = Ref(0)
  let mechs = @GSS.gss_indicate_mechs(minor)
  // GSS_S_COMPLETE: the set is released and the slot cleared.
  assert_eq(@GSS.gss_release_oid_set(minor, mechs), 0)
}

///|
test "GSS: empty OID set create / release round trip" {
  let minor : Ref[UInt32] = Ref(0)
  let set = @GSS.gss_create_empty_oid_set(minor)
  assert_eq(@GSS.gss_release_oid_set(minor, set), 0)
}

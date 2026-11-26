///|
/// Black-box Collaboration. No objc2 `src/tests`; local identity authority
/// lookups (uid 0 / gid 0 / name "root"), persistent reference round-trip,
/// group membership, and `CBIdentityPicker` properties (never runs modal).
/// No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn local_authority() -> @Collaboration.CBIdentityAuthority {
  @Collaboration.CBIdentityAuthority::local_identity_authority()
}

///|
test "CBIdentityPicker title and multiple selection" {
  let picker = @Collaboration.CBIdentityPicker::new()
  picker.set_title(Some(@Foundation.NSString::of("Pick someone")))
  assert_eq(need(picker.title(), "title"), "Pick someone")
  picker.set_allows_multiple_selection(true)
  assert_true(picker.allows_multiple_selection())
  picker.set_allows_multiple_selection(false)
  assert_false(picker.allows_multiple_selection())
}

///|
test "CBIdentityAuthority local has a localized name" {
  let auth = local_authority()
  assert_true(auth.localized_name().length() > 0)
  ignore(@Collaboration.CBIdentityAuthority::default_identity_authority())
}

///|
test "CBUserIdentity uid 0 is root" {
  let root = need(
    @Collaboration.CBUserIdentity::user_identity_with_posix_uid(
      0,
      authority=local_authority(),
    ),
    "uid 0",
  )
  assert_eq(root.posix_uid(), 0)
  let as_id = root.as_cbidentity()
  assert_eq(as_id.posix_name(), "root")
  assert_true(as_id.uuid_string().length() == 36)

  // name lookup gives the same identity
  let by_name = need(
    @Collaboration.CBIdentity::identity_with_name(
      @Foundation.NSString::of("root"),
      authority=local_authority(),
    ),
    "identityWithName root",
  )
  assert_eq(by_name.uuid_string(), as_id.uuid_string())

  // UUID string lookup round-trip
  let by_uuid = need(
    @Collaboration.CBIdentity::identity_with_uuid_string(
      as_id.uuid_string(),
      authority=local_authority(),
    ),
    "identityWithUUIDString",
  )
  assert_eq(by_uuid.posix_name(), "root")

  // persistent reference round-trip
  let pref = need(as_id.persistent_reference(), "persistentReference")
  assert_true(pref.len() > 0L)
  let back = need(
    @Collaboration.CBIdentity::identity_with_persistent_reference(pref),
    "identityWithPersistentReference",
  )
  assert_eq(back.posix_name(), "root")
}

///|
test "CBGroupIdentity gid 0 is wheel and contains root" {
  let wheel = need(
    @Collaboration.CBGroupIdentity::group_identity_with_posix_gid(
      0,
      authority=local_authority(),
    ),
    "gid 0",
  )
  assert_eq(wheel.posix_gid(), 0)
  assert_eq(wheel.as_cbidentity().posix_name(), "wheel")
  let root = need(
    @Collaboration.CBUserIdentity::user_identity_with_posix_uid(
      0,
      authority=local_authority(),
    ),
    "uid 0",
  )
  assert_true(root.as_cbidentity().is_member_of_group(wheel))
  let nobody = @Collaboration.CBIdentity::identity_with_name(
    @Foundation.NSString::of("no-such-user-moonbit-objc2"),
    authority=local_authority(),
  )
  assert_true(nobody is None)
}

///|
/// Black-box SecurityFoundation. No objc2 `src/tests`; `SFAuthorization`
/// create, `AuthorizationRef` accessor, `-permitWithRight:flags:` of the
/// `system.burn` right (authorizationdb class `allow`, so no UI; flags never
/// include `kAuthorizationFlagInteractionAllowed`), invalidate.
/// Skip triage: `obtainWithRights:flags:environment:authorizedRights:error:`
/// (`^^{?}` = `AuthorizationRights **`, anonymous struct pointer out param)
/// is a Not-yet struct-pointer hole; `AuthorizationRights *` args elsewhere
/// emit as `Ptr`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// kAuthorizationFlagExtendRights; no kAuthorizationFlagInteractionAllowed.
let extend_rights : @Objc2Runtime.Bitflags[@Security.AuthorizationFlags] = @Security.AuthorizationFlags::extend_rights()

///|
test "SFAuthorization new" {
  let auth = need(
    @SecurityFoundation.SFAuthorization::new(),
    "SFAuthorization",
  )
  let desc = need(auth.as_nsobject().description(), "description")
  assert_true(desc.len() > 0L)
}

///|
test "SFAuthorization class factory and AuthorizationRef" {
  let obj = need(@SecurityFoundation.SFAuthorization::authorization(), "+authorization")
  let auth = @SecurityFoundation.SFAuthorization::from_object(obj.as_object())
  assert_true(
    obj.is_kind_of_class(
      need(@SecurityFoundation.SFAuthorization::static_class(), "class"),
    ),
  )
  let r = auth.authorization_ref()
  assert_false(@Objc2Runtime.ptr_is_null(r.as_ptr()))
}

///|
test "permit an allow-class right without UI" {
  let auth = need(@SecurityFoundation.SFAuthorization::new(), "SFAuthorization")
  // errAuthorizationSuccess
  assert_eq(auth.permit_with_right_flags(b"system.burn\x00", flags=extend_rights), 0)
  auth.invalidate_credentials()
}
///|
test "obtainWithRight:flags:error: succeeds for an allow-class right" {
  // Returns YES and also writes an NSOSStatusErrorDomain code 0 NSError; the
  // BOOL decides success, so this is Ok.
  let auth = need(@SecurityFoundation.SFAuthorization::new(), "SFAuthorization")
  auth.obtain_with_right_flags(b"system.burn\x00", flags=extend_rights)
  auth.invalidate_credentials()
}
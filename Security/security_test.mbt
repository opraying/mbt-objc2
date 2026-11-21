///|
/// Black-box Security tests (`SecRandomCopyBytes`, `SecPolicy` lifecycle &
/// properties, `SecCopyErrorMessageString`, CF type IDs).
/// Spec: skip SecureTransport handshake.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "SecCopyErrorMessageString param" {
  // errSecParam
  let err_sec_param = -50
  assert_true(@Security.sec_certificate_get_type_id() > 0UL)
  assert_true(@Security.sec_identity_get_type_id() > 0UL)
  assert_true(
    @Security.sec_identity_get_type_id() != @Security.sec_certificate_get_type_id(),
  )
  let msg = need(
    @Security.sec_copy_error_message_string(
        err_sec_param,
        @CoreFoundation.cf_null(),
      ),
    "SecCopyErrorMessageString",
  )
  assert_true(@CoreFoundation.cfstring_length(msg.raw()) > 0L)
}

///|
test "sec_random_bytes CSPRNG draws" {
  let b1 = match @Security.sec_random_bytes(32) {
    Ok(b) => b
    Err(code) => abort("sec_random_bytes(32) failed: \{code}")
  }
  let b2 = match @Security.sec_random_bytes(32) {
    Ok(b) => b
    Err(code) => abort("sec_random_bytes(32) second draw failed: \{code}")
  }
  assert_eq(b1.length(), 32)
  assert_eq(b2.length(), 32)
  assert_true(b1 != b2)

  assert_eq(@Security.sec_random_bytes(0), Ok(b""))
  assert_eq(@Security.sec_random_bytes(-1), Err(@Security.ERR_SEC_PARAM))
}

///|
test "SecPolicyCreateBasicX509 and SecPolicyCreateSSL lifecycle and properties" {
  let x509 = need(@Security.sec_policy_basic_x509(), "SecPolicyCreateBasicX509")
  assert_false(x509.is_released())
  assert_eq(
    @CoreFoundation.cf_get_type_id(x509.as_cftype()),
    @Security.sec_policy_get_type_id(),
  )

  let x509_props = need(
    @Security.sec_policy_properties(x509.raw()),
    "SecPolicyCopyProperties BasicX509",
  )
  assert_true(@CoreFoundation.cf_dictionary_count(x509_props.raw()) > 0L)
  let oid_key = need(@Security.k_sec_policy_oid(), "kSecPolicyOid")
  let basic_oid = need(
    @Security.k_sec_policy_apple_x509_basic(),
    "kSecPolicyAppleX509Basic",
  )
  let got_basic_oid = need(
    @CoreFoundation.cf_dictionary_get(x509_props.raw(), oid_key),
    "BasicX509 OID",
  )
  assert_true(@CoreFoundation.cf_equal(got_basic_oid, basic_oid))
  x509_props.release_now()
  x509.release_now()
  assert_true(x509.is_released())

  let ssl = need(
    @Security.sec_policy_ssl(true, hostname="example.com"),
    "SecPolicyCreateSSL",
  )
  let ssl_props = need(
    @Security.sec_policy_properties(ssl.raw()),
    "SecPolicyCopyProperties SSL",
  )
  let ssl_oid = need(@Security.k_sec_policy_apple_ssl(), "kSecPolicyAppleSSL")
  let got_ssl_oid = need(
    @CoreFoundation.cf_dictionary_get(ssl_props.raw(), oid_key),
    "SSL OID",
  )
  assert_true(@CoreFoundation.cf_equal(got_ssl_oid, ssl_oid))

  let name_key = need(@Security.k_sec_policy_name(), "kSecPolicyName")
  let got_name = need(
    @CoreFoundation.cf_dictionary_get(ssl_props.raw(), name_key),
    "SSL hostname",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(got_name), "example.com")

  ssl_props.release_now()
  ssl.release_now()
  assert_true(ssl.is_released())
}

///|
test "SecCopyErrorMessageString errSecItemNotFound" {
  assert_eq(@Security.ERR_SEC_ITEM_NOT_FOUND, -25300)
  assert_eq(@Security.errSecItemNotFound, -25300)
  assert_eq(@Security.ERR_SEC_SUCCESS, 0)
  assert_eq(@Security.errSecSuccess, 0)

  let msg = need(
    @Security.sec_error_message(@Security.ERR_SEC_ITEM_NOT_FOUND),
    "sec_error_message(errSecItemNotFound)",
  )
  assert_true(msg.length() > 0)

  let param_msg = need(
    @Security.sec_error_message(@Security.ERR_SEC_PARAM),
    "sec_error_message(errSecParam)",
  )
  assert_true(param_msg.length() > 0)
  assert_true(msg != param_msg)
}
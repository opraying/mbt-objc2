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
        @Objc2Runtime.Ptr::null(),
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
  x509_props.release()
  x509.release()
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
  assert_eq(@Objc2Runtime.cfstring_to_string(got_name), "example.com")

  ssl_props.release()
  ssl.release()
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

///|
fn bytes_to_hex(b : Bytes) -> String {
  let hex = "0123456789abcdef"
  let sb = StringBuilder()
  for i in 0..<b.length() {
    let v = b[i].to_int()
    sb.write_char(hex[v >> 4].to_int().unsafe_to_char())
    sb.write_char(hex[v & 0xf].to_int().unsafe_to_char())
  }
  sb.to_string()
}

///|
test "CommonCrypto sha256, sha512, and hmac_sha256 NIST / RFC 4231 vectors" {
  assert_eq(
    bytes_to_hex(@Security.sha256(b"")),
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  assert_eq(
    bytes_to_hex(@Security.sha256(b"abc")),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  assert_eq(
    bytes_to_hex(@Security.sha512(b"")),
    "cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e",
  )
  assert_eq(
    bytes_to_hex(@Security.sha512(b"abc")),
    "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f",
  )
  let rfc_key1 = Bytes::make(20, b'\x0b')
  assert_eq(
    bytes_to_hex(@Security.hmac_sha256(rfc_key1, b"Hi There")),
    "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7",
  )
  assert_eq(
    bytes_to_hex(@Security.hmac_sha256(b"Jefe", b"what do ya want for nothing?")),
    "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843",
  )
  assert_eq(
    bytes_to_hex(@Security.sha1(b"abc")),
    "a9993e364706816aba3e25717850c26c9cd0d89d",
  )
  assert_eq(
    bytes_to_hex(@Security.sha384(b"abc")),
    "cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed8086072ba1e7cc2358baeca134c825a7",
  )
  assert_eq(
    bytes_to_hex(@Security.hmac_sha1(rfc_key1, b"Hi There")),
    "b617318655057264e28bc0b6fb378c8ef146be00",
  )
  assert_eq(
    bytes_to_hex(@Security.hmac_sha384(rfc_key1, b"Hi There")),
    "afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59cfaea9ea9076ede7f4af152e8b2fa9cb6",
  )
  assert_eq(
    bytes_to_hex(@Security.hmac_sha512(rfc_key1, b"Hi There")),
    "87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cdedaa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854",
  )
  // RFC 6070 / PBKDF2-HMAC-SHA256 test vectors
  assert_eq(
    bytes_to_hex(@Security.pbkdf2_hmac_sha256(b"password", b"salt", 1, 32)),
    "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b",
  )
  assert_eq(
    bytes_to_hex(@Security.pbkdf2_hmac_sha256(b"password", b"salt", 2, 32)),
    "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43",
  )
  assert_eq(
    bytes_to_hex(@Security.pbkdf2_hmac_sha256(b"password", b"salt", 4096, 32)),
    "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a",
  )
  let bad = try {
    Ok(@Security.pbkdf2_hmac_sha256(b"password", b"salt", 0, 32))
  } catch {
    e => Err(e)
  }
  assert_true(bad is Err(_))
}

///|
test "keychain_set, keychain_get, keychain_delete validation and roundtrip" {
  let empty_svc = try {
    @Security.keychain_set("", "acct", b"secret")
    None
  } catch {
    e => Some(e)
  }
  match empty_svc {
    Some(e) => {
      assert_eq(e.domain(), "NSOSStatusErrorDomain")
      assert_eq(e.code(), @Security.ERR_SEC_PARAM.to_int64())
    }
    None => fail("expected CocoaError for empty service")
  }

  let empty_acct = try {
    ignore(@Security.keychain_get("svc", ""))
    None
  } catch {
    e => Some(e)
  }
  match empty_acct {
    Some(e) => assert_eq(e.code(), @Security.ERR_SEC_PARAM.to_int64())
    None => fail("expected CocoaError for empty account")
  }

  let empty_del = try {
    ignore(@Security.keychain_delete("", "acct"))
    None
  } catch {
    e => Some(e)
  }
  match empty_del {
    Some(e) => assert_eq(e.code(), @Security.ERR_SEC_PARAM.to_int64())
    None => fail("expected CocoaError for empty delete service")
  }

  // Unique test item; if headless CI denies keychain access, verify a clean
  // CocoaError instead of failing the suite.
  let tag = bytes_to_hex(
    match @Security.sec_random_bytes(8) {
      Ok(b) => b
      Err(_) => b"fallback"
    },
  )
  let svc = "com.objc2.test.keychain.\{tag}"
  let acct = "user-\{tag}"
  defer {
    try ignore(@Security.keychain_delete(svc, acct)) catch { _ => () }
  }

  let initial = try {
    Ok(@Security.keychain_get(svc, acct))
  } catch {
    e => Err(e)
  }
  match initial {
    Err(e) => assert_eq(e.domain(), "NSOSStatusErrorDomain")
    Ok(found) => {
      assert_eq(found, None)
      let stored = try {
        @Security.keychain_set(svc, acct, b"tok\x00v1")
        Ok(true)
      } catch {
        e => Err(e)
      }
      match stored {
        Err(e) => assert_eq(e.domain(), "NSOSStatusErrorDomain")
        Ok(_) => {
          assert_eq(@Security.keychain_get(svc, acct), Some(b"tok\x00v1"))
          @Security.keychain_set(svc, acct, b"tok-v2")
          assert_eq(@Security.keychain_get(svc, acct), Some(b"tok-v2"))
          assert_true(@Security.keychain_delete(svc, acct))
          assert_eq(@Security.keychain_get(svc, acct), None)
          assert_false(@Security.keychain_delete(svc, acct))
        }
      }
    }
  }
}
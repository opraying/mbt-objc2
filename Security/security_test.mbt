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
    @Security.sec_identity_get_type_id() !=
    @Security.sec_certificate_get_type_id(),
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
    bytes_to_hex(
      @Security.hmac_sha256(b"Jefe", b"what do ya want for nothing?"),
    ),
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
  let bad = Ok(@Security.pbkdf2_hmac_sha256(b"password", b"salt", 0, 32)) catch {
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
  defer (ignore(@Security.keychain_delete(svc, acct)) catch { _ => () })

  let initial = Ok(@Security.keychain_get(svc, acct)) catch { e => Err(e) }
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

///|
fn hex_nibble(c : Int32) -> Int32 {
  let ch = c.unsafe_to_char()
  if ch is ('0'..<='9') {
    c - '0'.to_int()
  } else if ch is ('a'..<='f') {
    c - 'a'.to_int() + 10
  } else if ch is ('A'..<='F') {
    c - 'A'.to_int() + 10
  } else {
    abort("invalid hex char")
  }
}

///|
fn hex_to_bytes(s : String) -> Bytes {
  let n = s.length() / 2
  let out = FixedArray::make(n, b'\x00')
  for i in 0..<n {
    let hi = hex_nibble(s[i * 2].to_int())
    let lo = hex_nibble(s[i * 2 + 1].to_int())
    out[i] = ((hi << 4) | lo).to_byte()
  }
  Bytes::from_array(out)
}

///|
fn flip_byte(b : Bytes, idx : Int32, mask : Int32) -> Bytes {
  let arr = FixedArray::make(b.length(), b'\x00')
  for i in 0..<b.length() {
    arr[i] = b[i]
  }
  arr[idx] = (arr[idx].to_int() ^ mask).to_byte()
  Bytes::from_array(arr)
}

///|
test "ed25519_verify RFC 8032 vectors, tamper rejection, and canonical bounds" {
  // RFC 8032 §7.1 TEST 1 (empty message)
  let pk1 = hex_to_bytes(
    "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a",
  )
  let sig1 = hex_to_bytes(
    "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b",
  )
  assert_true(@Security.ed25519_verify(pk1, b"", sig1))
  assert_false(@Security.ed25519_verify(pk1, b"\x00", sig1))
  assert_false(@Security.ed25519_verify(flip_byte(pk1, 0, 1), b"", sig1))
  assert_false(@Security.ed25519_verify(pk1, b"", flip_byte(sig1, 0, 1)))
  assert_false(@Security.ed25519_verify(pk1, b"", flip_byte(sig1, 63, 1)))

  // RFC 8032 §7.1 TEST 2 (1-byte message 0x72)
  let pk2 = hex_to_bytes(
    "3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c",
  )
  let msg2 = b"\x72"
  let sig2 = hex_to_bytes(
    "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00",
  )
  assert_true(@Security.ed25519_verify(pk2, msg2, sig2))
  assert_false(@Security.ed25519_verify(pk2, b"\x73", sig2))
  assert_false(@Security.ed25519_verify(pk2, b"", sig2))

  // RFC 8032 §7.1 TEST 3 (2-byte message 0xaf82)
  let pk3 = hex_to_bytes(
    "fc51cd8e6218a1a38da47ed00230f0580816ed13ba3303ac5deb911548908025",
  )
  let msg3 = b"\xaf\x82"
  let sig3 = hex_to_bytes(
    "6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3ac18ff9b538d16f290ae67f760984dc6594a7c15e9716ed28dc027beceea1ec40a",
  )
  assert_true(@Security.ed25519_verify(pk3, msg3, sig3))
  assert_false(@Security.ed25519_verify(pk3, msg3, flip_byte(sig3, 31, 0x80)))

  // Invalid lengths
  assert_false(@Security.ed25519_verify(b"", b"", sig1))
  assert_false(@Security.ed25519_verify(pk1, b"", b""))
  assert_false(@Security.ed25519_verify(pk1, b"", sig1[:63].to_owned()))

  // Non-canonical S == L rejected
  let l_bytes = hex_to_bytes(
    "edd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010",
  )
  let sig_non_canon_s = FixedArray::make(64, b'\x00')
  for i in 0..<32 {
    sig_non_canon_s[i] = sig1[i]
    sig_non_canon_s[32 + i] = l_bytes[i]
  }
  assert_false(
    @Security.ed25519_verify(pk1, b"", Bytes::from_array(sig_non_canon_s)),
  )

  // Non-canonical y == p (0xedffff...7f) rejected
  let non_canon_y = hex_to_bytes(
    "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  assert_false(@Security.ed25519_verify(non_canon_y, b"", sig1))

  // SEC-2: Small-order public keys (order 1, 2, 4, 8) must be rejected even when
  // R and S=0 would otherwise satisfy [S]B == R + [k]A.
  let ord1 = hex_to_bytes(
    "0100000000000000000000000000000000000000000000000000000000000000",
  )
  let ord2 = hex_to_bytes(
    "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  let ord4_a = hex_to_bytes(
    "0000000000000000000000000000000000000000000000000000000000000000",
  )
  let ord4_b = hex_to_bytes(
    "0000000000000000000000000000000000000000000000000000000000000080",
  )
  let ord8 = hex_to_bytes(
    "c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac037a",
  )
  let zero32 = Bytes::make(32, b'\x00')
  let sig_ord1_zero = ord1 + zero32
  let sig_ord2_zero = ord2 + zero32
  assert_false(@Security.ed25519_verify(ord1, b"small-order", sig_ord1_zero))
  assert_false(@Security.ed25519_verify(ord2, b"small-order", sig_ord1_zero))
  assert_false(@Security.ed25519_verify(ord2, b"small-order", sig_ord2_zero))
  assert_false(@Security.ed25519_verify(ord4_a, b"small-order", sig_ord1_zero))
  assert_false(@Security.ed25519_verify(ord4_b, b"small-order", sig_ord1_zero))
  // Sweep 32 single-byte messages so k % 8 == 0 is hit for the order-8 point.
  for i in 0..<32 {
    let m = Bytes::make(1, i.to_byte())
    assert_false(@Security.ed25519_verify(ord8, m, sig_ord1_zero))
  }
}

///|
test "aes_gcm_encrypt and aes_gcm_decrypt NIST SP 800-38D vectors and tamper rejection" {
  // NIST SP 800-38D Test Case 1: AES-128, zero key, zero 12B IV, empty PT & AAD
  let k128 = Bytes::make(16, b'\x00')
  let iv12 = Bytes::make(12, b'\x00')
  let tc1 = @Security.aes_gcm_encrypt(k128, iv12, b"")
  assert_eq(bytes_to_hex(tc1), "58e2fccefa7e3061367f1d57a4e7455a")
  assert_eq(@Security.aes_gcm_decrypt(k128, iv12, tc1), b"")

  // NIST SP 800-38D Test Case 2: AES-128, zero key, zero 12B IV, 16B zero PT
  let pt2 = Bytes::make(16, b'\x00')
  let tc2 = @Security.aes_gcm_encrypt(k128, iv12, pt2)
  assert_eq(
    bytes_to_hex(tc2),
    "0388dace60b6a392f328c2b971b2fe78ab6e47d42cec13bdf53a67b21257bddf",
  )
  assert_eq(@Security.aes_gcm_decrypt(k128, iv12, tc2), pt2)

  // NIST SP 800-38D Test Case 4: AES-128, 60B PT, 20B AAD
  let k4 = hex_to_bytes("feffe9928665731c6d6a8f9467308308")
  let iv4 = hex_to_bytes("cafebabefacedbaddecaf888")
  let pt4 = hex_to_bytes(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39",
  )
  let aad4 = hex_to_bytes("feedfacedeadbeeffeedfacedeadbeefabaddad2")
  let tc4 = @Security.aes_gcm_encrypt(k4, iv4, pt4, aad=aad4)
  assert_eq(
    bytes_to_hex(tc4),
    "42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e0915bc94fbc3221a5db94fae95ae7121a47",
  )
  assert_eq(@Security.aes_gcm_decrypt(k4, iv4, tc4, aad=aad4), pt4)

  // AES-256-GCM: zero key, zero 12B IV, "abc"
  let k256 = Bytes::make(32, b'\x00')
  let tc256 = @Security.aes_gcm_encrypt(k256, iv12, b"abc")
  assert_eq(bytes_to_hex(tc256), "afc52354109ef65a2f5ccbb3f052097814df3c")
  assert_eq(@Security.aes_gcm_decrypt(k256, iv12, tc256), b"abc")

  // AES-192 + non-12B IV roundtrip
  let k192 = Bytes::make(24, b'\x42')
  let iv16 = Bytes::make(16, b'\x11')
  let msg = b"hello aes-192-gcm with 16-byte iv!"
  let enc192 = @Security.aes_gcm_encrypt(k192, iv16, msg, aad=b"hdr")
  assert_eq(@Security.aes_gcm_decrypt(k192, iv16, enc192, aad=b"hdr"), msg)

  // Tamper checks (ciphertext bit flip, tag bit flip, wrong AAD, short input)
  let bad_ct = Ok(
    @Security.aes_gcm_decrypt(k4, iv4, flip_byte(tc4, 0, 1), aad=aad4),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_ct is Err(_))
  let bad_tag = Ok(
    @Security.aes_gcm_decrypt(
      k4,
      iv4,
      flip_byte(tc4, tc4.length() - 1, 1),
      aad=aad4,
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_tag is Err(_))
  let bad_aad = Ok(@Security.aes_gcm_decrypt(k4, iv4, tc4, aad=b"wrong")) catch {
    e => Err(e)
  }
  assert_true(bad_aad is Err(_))
  let short_ct = Ok(@Security.aes_gcm_decrypt(k4, iv4, b"short")) catch {
    e => Err(e)
  }
  assert_true(short_ct is Err(_))
  let bad_key = Ok(@Security.aes_gcm_encrypt(b"short", iv12, b"hi")) catch {
    e => Err(e)
  }
  assert_true(bad_key is Err(_))
  let empty_iv = Ok(@Security.aes_gcm_encrypt(k128, b"", b"hi")) catch {
    e => Err(e)
  }
  assert_true(empty_iv is Err(_))
}

///|
test "IOS-P1-2: Keychain accessibility enum, error constants, and entitlement diagnostics" {
  assert_eq(@Security.ERR_SEC_INTERACTION_NOT_ALLOWED, -25308)
  assert_eq(@Security.ERR_SEC_MISSING_ENTITLEMENT, -34018)
  assert_eq(
    @Security.KeychainAccessibility::AfterFirstUnlockThisDeviceOnly.to_string(),
    "AfterFirstUnlockThisDeviceOnly",
  )
  assert_true(
    @Security.KeychainAccessibility::WhenUnlocked !=
    @Security.KeychainAccessibility::AfterFirstUnlock,
  )
  // Empty service/account raises ERR_SEC_PARAM (-50) regardless of options
  let bad_set : Result[Unit, @Objc2Runtime.CocoaError] = Ok(
    @Security.keychain_set(
      "",
      "acct",
      b"secret",
      accessibility=@Security.KeychainAccessibility::AfterFirstUnlockThisDeviceOnly,
      access_group="",
      use_data_protection=true,
    ),
  ) catch {
    e => Err(e)
  }
  match bad_set {
    Err(e) => assert_eq(e.code(), -50L)
    Ok(_) => abort("expected ERR_SEC_PARAM for empty service")
  }
  // Data-protection keychain without entitlement on unsigned test runner either
  // returns ERR_SEC_MISSING_ENTITLEMENT (-34018) with diagnostic hint or succeeds
  // (in which case we clean it up immediately).
  let svc = "opraying.objc2.test.dpk"
  let acct = "probe"
  let dp_res : Result[Unit, @Objc2Runtime.CocoaError] = Ok(
    @Security.keychain_set(
      svc,
      acct,
      b"probe-val",
      accessibility=@Security.KeychainAccessibility::AfterFirstUnlockThisDeviceOnly,
      use_data_protection=true,
    ),
  ) catch {
    e => Err(e)
  }
  match dp_res {
    Ok(_) =>
      ignore(
        @Security.keychain_delete(svc, acct, use_data_protection=true) catch {
          _ => false
        },
      )
    Err(e) =>
      if e.code() == -34018L {
        let msg = e.to_string()
        assert_true(msg.contains("34018") || msg.contains("entitlement"))
      }
  }
}

///|
fn hex(b : Bytes) -> String {
  let digits = "0123456789abcdef"
  let sb = StringBuilder()
  for x in b {
    sb.write_char(digits[x.to_int() >> 4].unsafe_to_char())
    sb.write_char(digits[x.to_int() & 15].unsafe_to_char())
  }
  sb.to_string()
}

///|
test "SHA-2 known answers" {
  inspect(
    hex(@CryptoKit.sha256(b"abc")),
    content="ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  inspect(
    hex(@CryptoKit.sha256(b"")),
    content="e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  inspect(@CryptoKit.sha384(b"abc").length(), content="48")
  inspect(
    hex(@CryptoKit.sha512(b"abc"))[:16].to_owned(),
    content="ddaf35a193617aba",
  )
}

///|
test "HMAC-SHA256 RFC 4231 case 2" {
  inspect(
    hex(@CryptoKit.hmac_sha256(key=b"Jefe", b"what do ya want for nothing?")),
    content="5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843",
  )
}

///|
test "HKDF-SHA256 RFC 5869 case 1" {
  let ikm = Bytes::make(22, b'\x0b')
  let salt = b"\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c"
  let info = b"\xf0\xf1\xf2\xf3\xf4\xf5\xf6\xf7\xf8\xf9"
  inspect(
    hex(@CryptoKit.hkdf_sha256(ikm, salt~, info~, length=42)),
    content="3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865",
  )
}

///|
test "AES-GCM and ChaChaPoly round trip, tamper detection" {
  let key = Bytes::make(32, b'\x42')
  let boxed = @CryptoKit.aes_gcm_seal(key~, b"hello swift bridge", aad=b"hdr")
  inspect(boxed.length(), content="46")
  let plain = @CryptoKit.aes_gcm_open(key~, boxed, aad=b"hdr")
  inspect(plain == b"hello swift bridge", content="true")
  let bad = try @CryptoKit.aes_gcm_open(key~, boxed, aad=b"other") catch {
    @CryptoKit.CryptoFailure(_) => true
    _ => false
  } noraise {
    _ => false
  }
  inspect(bad, content="true")
  let short_key = try @CryptoKit.aes_gcm_seal(key=b"short", b"x") catch {
    @CryptoKit.InvalidInput(_) => true
    _ => false
  } noraise {
    _ => false
  }
  inspect(short_key, content="true")
  let c = @CryptoKit.chacha_poly_seal(key~, b"chacha")
  inspect(@CryptoKit.chacha_poly_open(key~, c) == b"chacha", content="true")
}

///|
test "X25519 agreement and Ed25519 signatures" {
  let a = @CryptoKit.X25519KeyPair::generate()
  let b = @CryptoKit.X25519KeyPair::generate()
  let s1 = a.shared_secret(b.public_key)
  let s2 = b.shared_secret(a.public_key)
  inspect(s1 == s2 && s1.length() == 32, content="true")
  let a2 = @CryptoKit.X25519KeyPair::from_private_key(a.private_key)
  inspect(a2.public_key == a.public_key, content="true")
  let k = @CryptoKit.Ed25519KeyPair::generate()
  let sig = k.sign(b"message")
  inspect(sig.length(), content="64")
  inspect(
    @CryptoKit.ed25519_verify(public_key=k.public_key, b"message", sig),
    content="true",
  )
  inspect(
    @CryptoKit.ed25519_verify(public_key=k.public_key, b"tampered", sig),
    content="false",
  )
}

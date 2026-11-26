///|
/// - **Overlay**: c-procedural
///
/// NIST SP 800-38D AES-GCM authenticated encryption backed by public
/// `<CommonCrypto/CommonCryptor.h>` (`kCCAlgorithmAES` + `kCCOptionECBMode`)
/// and GF(2^128) GHASH (zero private `CCCryptorGCM*` SPI).

///|
#borrow(key, iv, pt, aad, out)
extern "C" fn objc2_sec_aes_gcm_encrypt(
  key : Bytes,
  iv : Bytes,
  pt : Bytes,
  aad : Bytes,
  out : FixedArray[Byte],
) -> Int32 = "objc2_sec_aes_gcm_encrypt"

///|
#borrow(key, iv, ct_and_tag, aad, out)
extern "C" fn objc2_sec_aes_gcm_decrypt(
  key : Bytes,
  iv : Bytes,
  ct_and_tag : Bytes,
  aad : Bytes,
  out : FixedArray[Byte],
) -> Int32 = "objc2_sec_aes_gcm_decrypt"

///|
/// Encrypt `plaintext` with AES-GCM under `key` (16, 24, or 32 bytes),
/// non-empty `iv` (12 bytes recommended), and optional `aad`, returning
/// `ciphertext || 16-byte tag`.
/// Raises `@Objc2Runtime.CocoaError` (`CommonCryptoError`) on invalid key/IV
/// or CommonCrypto failure.
pub fn aes_gcm_encrypt(
  key : Bytes,
  iv : Bytes,
  plaintext : Bytes,
  aad~ : Bytes = b"",
) -> Bytes raise @Objc2Runtime.CocoaError {
  let klen = key.length()
  if (klen != 16 && klen != 24 && klen != 32) || iv.length() <= 0 {
    raise common_crypto_error(-4300)
  }
  let out = FixedArray::make(plaintext.length() + 16, b'\x00')
  let rc = objc2_sec_aes_gcm_encrypt(key, iv, plaintext, aad, out)
  if rc != 0 {
    raise common_crypto_error(rc)
  }
  Bytes::from_array(out)
}

///|
/// Decrypt and authenticate `ciphertext_and_tag` (`ciphertext || 16-byte tag`)
/// under AES-GCM with `key` (16, 24, or 32 bytes), non-empty `iv`, and
/// optional `aad`.
/// Raises `@Objc2Runtime.CocoaError` (`CommonCryptoError`) on invalid key/IV
/// or authentication tag failure.
pub fn aes_gcm_decrypt(
  key : Bytes,
  iv : Bytes,
  ciphertext_and_tag : Bytes,
  aad~ : Bytes = b"",
) -> Bytes raise @Objc2Runtime.CocoaError {
  let klen = key.length()
  if (klen != 16 && klen != 24 && klen != 32) || iv.length() <= 0 {
    raise common_crypto_error(-4300)
  }
  if ciphertext_and_tag.length() < 16 {
    raise common_crypto_error(-4305)
  }
  let pt_len = ciphertext_and_tag.length() - 16
  let out = FixedArray::make(pt_len, b'\x00')
  let rc = objc2_sec_aes_gcm_decrypt(key, iv, ciphertext_and_tag, aad, out)
  if rc != 0 {
    raise common_crypto_error(rc)
  }
  Bytes::from_array(out)
}

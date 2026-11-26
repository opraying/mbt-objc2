///|
/// - **Overlay**: c-procedural
///
/// Pure RFC 8032 Ed25519 signature verification backed by public CommonCrypto
/// SHA-512 (`CC_SHA512_*`, zero private Apple SPI).

///|
#borrow(public_key, message, signature)
extern "C" fn objc2_sec_ed25519_verify(
  public_key : Bytes,
  message : Bytes,
  signature : Bytes,
) -> Int32 = "objc2_sec_ed25519_verify"

///|
/// Verify an RFC 8032 Ed25519 `signature` (64 bytes) over `message` against
/// `public_key` (32 bytes).
///
/// Enforces canonical `S < L` and canonical point decoding (`y < p`, valid
/// curve point, non-negative zero). Returns `false` on malformed inputs or
/// signature mismatch.
pub fn ed25519_verify(
  public_key : Bytes,
  message : Bytes,
  signature : Bytes,
) -> Bool {
  if public_key.length() != 32 || signature.length() != 64 {
    return false
  }
  objc2_sec_ed25519_verify(public_key, message, signature) != 0
}

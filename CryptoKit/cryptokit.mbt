///|
/// - **Overlay**: swift-bridge
///
/// CryptoKit for MoonBit. CryptoKit has no Objective-C or C API, so
/// `cryptokit_bridge.swift` exposes it through `@_cdecl` functions
/// (byte buffers in, byte buffers out) and this file wraps them. Keys are
/// raw bytes: 16/24/32-byte AES keys, 32-byte ChaChaPoly keys, 32-byte
/// Curve25519 private / public keys. Sealed boxes use CryptoKit's combined
/// layout (nonce || ciphertext || tag).

///|
/// Errors from the bridge's negative return codes.
pub(all) suberror CryptoKitError {
  InvalidInput(String)
  CryptoFailure(String)
}

///|
pub impl Show for CryptoKitError with fn output(self, logger) {
  match self {
    InvalidInput(m) => logger.write_string("CryptoKit invalid input: \{m}")
    CryptoFailure(m) => logger.write_string("CryptoKit failure: \{m}")
  }
}

///|
#borrow(data, out)
extern "C" fn ck_sha256(
  data : Bytes,
  len : Int32,
  out : FixedArray[Byte],
) -> Int32 = "objc2_ck_sha256"

///|
#borrow(data, out)
extern "C" fn ck_sha384(
  data : Bytes,
  len : Int32,
  out : FixedArray[Byte],
) -> Int32 = "objc2_ck_sha384"

///|
#borrow(data, out)
extern "C" fn ck_sha512(
  data : Bytes,
  len : Int32,
  out : FixedArray[Byte],
) -> Int32 = "objc2_ck_sha512"

///|
#borrow(key, data, out)
extern "C" fn ck_hmac_sha256(
  key : Bytes,
  klen : Int32,
  data : Bytes,
  len : Int32,
  out : FixedArray[Byte],
) -> Int32 = "objc2_ck_hmac_sha256"

///|
#borrow(ikm, salt, info, out)
extern "C" fn ck_hkdf_sha256(
  ikm : Bytes,
  ikm_len : Int32,
  salt : Bytes,
  salt_len : Int32,
  info : Bytes,
  info_len : Int32,
  out : FixedArray[Byte],
  out_len : Int32,
) -> Int32 = "objc2_ck_hkdf_sha256"

///|
#borrow(key, input, aad, out)
extern "C" fn ck_aes_gcm_seal(
  key : Bytes,
  klen : Int32,
  input : Bytes,
  len : Int32,
  aad : Bytes,
  aad_len : Int32,
  out : FixedArray[Byte],
  cap : Int32,
) -> Int32 = "objc2_ck_aes_gcm_seal"

///|
#borrow(key, input, aad, out)
extern "C" fn ck_aes_gcm_open(
  key : Bytes,
  klen : Int32,
  input : Bytes,
  len : Int32,
  aad : Bytes,
  aad_len : Int32,
  out : FixedArray[Byte],
  cap : Int32,
) -> Int32 = "objc2_ck_aes_gcm_open"

///|
#borrow(key, input, aad, out)
extern "C" fn ck_chacha_seal(
  key : Bytes,
  klen : Int32,
  input : Bytes,
  len : Int32,
  aad : Bytes,
  aad_len : Int32,
  out : FixedArray[Byte],
  cap : Int32,
) -> Int32 = "objc2_ck_chacha_seal"

///|
#borrow(key, input, aad, out)
extern "C" fn ck_chacha_open(
  key : Bytes,
  klen : Int32,
  input : Bytes,
  len : Int32,
  aad : Bytes,
  aad_len : Int32,
  out : FixedArray[Byte],
  cap : Int32,
) -> Int32 = "objc2_ck_chacha_open"

///|
#borrow(sk, pk)
extern "C" fn ck_x25519_generate(
  sk : FixedArray[Byte],
  pk : FixedArray[Byte],
) -> Int32 = "objc2_ck_x25519_generate"

///|
#borrow(sk, pk)
extern "C" fn ck_x25519_public(sk : Bytes, pk : FixedArray[Byte]) -> Int32 = "objc2_ck_x25519_public"

///|
#borrow(sk, peer, out)
extern "C" fn ck_x25519_shared(
  sk : Bytes,
  peer : Bytes,
  out : FixedArray[Byte],
) -> Int32 = "objc2_ck_x25519_shared"

///|
#borrow(sk, pk)
extern "C" fn ck_ed25519_generate(
  sk : FixedArray[Byte],
  pk : FixedArray[Byte],
) -> Int32 = "objc2_ck_ed25519_generate"

///|
#borrow(sk, pk)
extern "C" fn ck_ed25519_public(sk : Bytes, pk : FixedArray[Byte]) -> Int32 = "objc2_ck_ed25519_public"

///|
#borrow(sk, msg, out)
extern "C" fn ck_ed25519_sign(
  sk : Bytes,
  msg : Bytes,
  len : Int32,
  out : FixedArray[Byte],
) -> Int32 = "objc2_ck_ed25519_sign"

///|
#borrow(pk, msg, sig)
extern "C" fn ck_ed25519_verify(
  pk : Bytes,
  msg : Bytes,
  len : Int32,
  sig : Bytes,
  sig_len : Int32,
) -> Bool = "objc2_ck_ed25519_verify"

///|
fn take(
  buf : FixedArray[Byte],
  n : Int32,
  what : String,
) -> Bytes raise CryptoKitError {
  if n == -1 {
    raise InvalidInput(what)
  } else if n < 0 {
    raise CryptoFailure(what)
  }
  Bytes::makei(n, fn(i) { buf[i] })
}

///|
fn check_len(b : Bytes, n : Int32, what : String) -> Unit raise CryptoKitError {
  if b.length() != n {
    raise InvalidInput("\{what}: expected \{n} bytes, got \{b.length()}")
  }
}

///|
/// SHA-256 digest (32 bytes).
pub fn sha256(data : Bytes) -> Bytes {
  let out = FixedArray::make(32, b'\x00')
  ignore(ck_sha256(data, data.length(), out))
  Bytes::from_array(out)
}

///|
/// SHA-384 digest (48 bytes).
pub fn sha384(data : Bytes) -> Bytes {
  let out = FixedArray::make(48, b'\x00')
  ignore(ck_sha384(data, data.length(), out))
  Bytes::from_array(out)
}

///|
/// SHA-512 digest (64 bytes).
pub fn sha512(data : Bytes) -> Bytes {
  let out = FixedArray::make(64, b'\x00')
  ignore(ck_sha512(data, data.length(), out))
  Bytes::from_array(out)
}

///|
/// HMAC-SHA256 authentication code (32 bytes).
pub fn hmac_sha256(key~ : Bytes, data : Bytes) -> Bytes {
  let out = FixedArray::make(32, b'\x00')
  ignore(ck_hmac_sha256(key, key.length(), data, data.length(), out))
  Bytes::from_array(out)
}

///|
/// HKDF-SHA256: derive `length` bytes (1 … 8160) from input key material.
pub fn hkdf_sha256(
  ikm : Bytes,
  salt~ : Bytes = b"",
  info~ : Bytes = b"",
  length~ : Int32,
) -> Bytes raise CryptoKitError {
  let out = FixedArray::make(length.max(1), b'\x00')
  let n = ck_hkdf_sha256(
    ikm,
    ikm.length(),
    salt,
    salt.length(),
    info,
    info.length(),
    out,
    length,
  )
  take(out, n, "hkdf_sha256: length must be 1 ... 8160")
}

///|
/// AES-GCM seal with a random nonce: nonce (12) || ciphertext || tag (16).
pub fn aes_gcm_seal(
  key~ : Bytes,
  plaintext : Bytes,
  aad~ : Bytes = b"",
) -> Bytes raise CryptoKitError {
  let cap = plaintext.length() + 28
  let out = FixedArray::make(cap, b'\x00')
  let n = ck_aes_gcm_seal(
    key,
    key.length(),
    plaintext,
    plaintext.length(),
    aad,
    aad.length(),
    out,
    cap,
  )
  take(out, n, "aes_gcm_seal: key must be 16, 24 or 32 bytes")
}

///|
/// AES-GCM open of a combined box; raises `CryptoFailure` when the tag (or
/// `aad`) does not verify.
pub fn aes_gcm_open(
  key~ : Bytes,
  boxed : Bytes,
  aad~ : Bytes = b"",
) -> Bytes raise CryptoKitError {
  let cap = boxed.length().max(1)
  let out = FixedArray::make(cap, b'\x00')
  let n = ck_aes_gcm_open(
    key,
    key.length(),
    boxed,
    boxed.length(),
    aad,
    aad.length(),
    out,
    cap,
  )
  take(out, n, "aes_gcm_open: authentication failed")
}

///|
/// ChaCha20-Poly1305 seal (32-byte key): nonce (12) || ciphertext || tag (16).
pub fn chacha_poly_seal(
  key~ : Bytes,
  plaintext : Bytes,
  aad~ : Bytes = b"",
) -> Bytes raise CryptoKitError {
  let cap = plaintext.length() + 28
  let out = FixedArray::make(cap, b'\x00')
  let n = ck_chacha_seal(
    key,
    key.length(),
    plaintext,
    plaintext.length(),
    aad,
    aad.length(),
    out,
    cap,
  )
  take(out, n, "chacha_poly_seal: key must be 32 bytes")
}

///|
/// ChaCha20-Poly1305 open of a combined box.
pub fn chacha_poly_open(
  key~ : Bytes,
  boxed : Bytes,
  aad~ : Bytes = b"",
) -> Bytes raise CryptoKitError {
  let cap = boxed.length().max(1)
  let out = FixedArray::make(cap, b'\x00')
  let n = ck_chacha_open(
    key,
    key.length(),
    boxed,
    boxed.length(),
    aad,
    aad.length(),
    out,
    cap,
  )
  take(out, n, "chacha_poly_open: authentication failed")
}

///|
/// A Curve25519 key pair (raw 32-byte keys) for X25519 key agreement.
pub struct X25519KeyPair {
  private_key : Bytes
  public_key : Bytes
}

///|
/// A fresh random X25519 key pair.
pub fn X25519KeyPair::generate() -> X25519KeyPair {
  let sk = FixedArray::make(32, b'\x00')
  let pk = FixedArray::make(32, b'\x00')
  ignore(ck_x25519_generate(sk, pk))
  { private_key: Bytes::from_array(sk), public_key: Bytes::from_array(pk), }
}

///|
/// Rebuild a key pair from a raw 32-byte private key.
pub fn X25519KeyPair::from_private_key(
  private_key : Bytes,
) -> X25519KeyPair raise CryptoKitError {
  check_len(private_key, 32, "X25519 private key")
  let pk = FixedArray::make(32, b'\x00')
  let public_key = take(
    pk,
    ck_x25519_public(private_key, pk),
    "X25519 private key",
  )
  { private_key, public_key, }
}

///|
/// X25519 shared secret with a peer's 32-byte public key (feed it to
/// `hkdf_sha256` before using it as a key).
pub fn X25519KeyPair::shared_secret(
  self : X25519KeyPair,
  peer_public_key : Bytes,
) -> Bytes raise CryptoKitError {
  check_len(peer_public_key, 32, "X25519 public key")
  let out = FixedArray::make(32, b'\x00')
  take(
    out,
    ck_x25519_shared(self.private_key, peer_public_key, out),
    "X25519 key agreement",
  )
}

///|
/// An Ed25519 signing key pair (raw 32-byte keys).
pub struct Ed25519KeyPair {
  private_key : Bytes
  public_key : Bytes
}

///|
/// A fresh random Ed25519 key pair.
pub fn Ed25519KeyPair::generate() -> Ed25519KeyPair {
  let sk = FixedArray::make(32, b'\x00')
  let pk = FixedArray::make(32, b'\x00')
  ignore(ck_ed25519_generate(sk, pk))
  { private_key: Bytes::from_array(sk), public_key: Bytes::from_array(pk), }
}

///|
/// Rebuild a key pair from a raw 32-byte private key (seed).
pub fn Ed25519KeyPair::from_private_key(
  private_key : Bytes,
) -> Ed25519KeyPair raise CryptoKitError {
  check_len(private_key, 32, "Ed25519 private key")
  let pk = FixedArray::make(32, b'\x00')
  let public_key = take(
    pk,
    ck_ed25519_public(private_key, pk),
    "Ed25519 private key",
  )
  { private_key, public_key, }
}

///|
/// Sign `message` (64-byte signature).
pub fn Ed25519KeyPair::sign(
  self : Ed25519KeyPair,
  message : Bytes,
) -> Bytes raise CryptoKitError {
  let out = FixedArray::make(64, b'\x00')
  take(
    out,
    ck_ed25519_sign(self.private_key, message, message.length(), out),
    "Ed25519 sign",
  )
}

///|
/// Verify an Ed25519 `signature` of `message` against a 32-byte public key.
pub fn ed25519_verify(
  public_key~ : Bytes,
  message : Bytes,
  signature : Bytes,
) -> Bool {
  public_key.length() == 32 &&
  ck_ed25519_verify(
    public_key,
    message,
    message.length(),
    signature,
    signature.length(),
  )
}

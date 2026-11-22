///|
/// Idiomatic MoonBit covers for `Security`: CSPRNG (`SecRandomCopyBytes`),
/// common `OSStatus` constants, human-readable error strings, and
/// `CFRetained` `SecPolicy` constructors.

///|
pub using @Objc2Runtime { type CFRetained }

///|
/// `errSecSuccess` (`0`).
pub const ERR_SEC_SUCCESS : Int = 0

///|
/// `errSecUnimplemented` (`-4`).
pub const ERR_SEC_UNIMPLEMENTED : Int = -4

///|
/// `errSecParam` (`-50`).
pub const ERR_SEC_PARAM : Int = -50

///|
/// `errSecUserCanceled` (`-128`).
pub const ERR_SEC_USER_CANCELED : Int = -128

///|
/// `errSecAuthFailed` (`-25293`).
pub const ERR_SEC_AUTH_FAILED : Int = -25293

///|
/// `errSecDuplicateItem` (`-25299`).
pub const ERR_SEC_DUPLICATE_ITEM : Int = -25299

///|
/// `errSecItemNotFound` (`-25300`).
pub const ERR_SEC_ITEM_NOT_FOUND : Int = -25300

///|
/// `errSecDecode` (`-26275`).
pub const ERR_SEC_DECODE : Int = -26275

///|
#borrow(rnd, bytes)
extern "C" fn sec_random_copy_bytes_into(
  rnd : SecRandom,
  count : Int64,
  bytes : Bytes,
) -> Int = "SecRandomCopyBytes"

///|
/// Generate `count` cryptographically secure random bytes via
/// `SecRandomCopyBytes(kSecRandomDefault, count, buf)`.
/// Returns `Ok(Bytes)` on `errSecSuccess` (`0`), or `Err(status)` on failure.
pub fn sec_random_bytes(count : Int) -> Result[Bytes, Int] {
  if count < 0 {
    return Err(ERR_SEC_PARAM)
  }
  if count == 0 {
    return Ok(b"")
  }
  let buf = Bytes::make(count, b'\x00')
  let rnd = match k_sec_random_default() {
    Some(r) => r
    None => null_secrandom()
  }
  let status = sec_random_copy_bytes_into(rnd, count.to_int64(), buf)
  if status == ERR_SEC_SUCCESS {
    Ok(buf)
  } else {
    Err(status)
  }
}

///|
/// Human-readable message for a Security `OSStatus` code
/// (`SecCopyErrorMessageString`).
pub fn sec_error_message(status : Int) -> String? {
  match
    sec_copy_error_message_string(status, @Objc2Runtime.Ptr::null()) {
    Some(cf_msg) => {
      let s = @CoreFoundation.cfstring_to_string(cf_msg.raw())
      cf_msg.release()
      Some(s)
    }
    None => None
  }
}

///|
/// Create a GC-managed basic X.509 `SecPolicy` (`SecPolicyCreateBasicX509`).
pub fn sec_policy_basic_x509() -> CFRetained[SecPolicy]? {
  sec_policy_create_basic_x509()
}

///|
/// Create a GC-managed SSL/TLS `SecPolicy` (`SecPolicyCreateSSL`).
/// Pass a non-empty `hostname` to pin peer hostname verification, or omit it
/// (`""`) to pass `NULL`.
pub fn sec_policy_ssl(
  server : Bool,
  hostname? : String = "",
) -> CFRetained[SecPolicy]? {
  if hostname == "" {
    sec_policy_create_ssl(server, None)
  } else {
    match @CoreFoundation.cfstring_from_string(hostname) {
      None => None
      Some(cf_host) => {
        let pol = sec_policy_create_ssl(server, Some(cf_host.raw()))
        cf_host.release()
        pol
      }
    }
  }
}

///|
/// Copy the property dictionary (`CFDictionaryRef`) of a `SecPolicy` into a
/// GC-managed `CFRetained[CFDictionary]` (`SecPolicyCopyProperties`).
pub fn sec_policy_properties(
  policy : SecPolicy,
) -> CFRetained[@CoreFoundation.CFDictionary]? {
  sec_policy_copy_properties(policy)
}

///|
#borrow(data, out)
extern "C" fn objc2_sec_sha1(
  data : Bytes,
  out : FixedArray[Byte],
) -> Unit = "objc2_sec_sha1"

///|
#borrow(data, out)
extern "C" fn objc2_sec_sha256(
  data : Bytes,
  out : FixedArray[Byte],
) -> Unit = "objc2_sec_sha256"

///|
#borrow(data, out)
extern "C" fn objc2_sec_sha384(
  data : Bytes,
  out : FixedArray[Byte],
) -> Unit = "objc2_sec_sha384"

///|
#borrow(data, out)
extern "C" fn objc2_sec_sha512(
  data : Bytes,
  out : FixedArray[Byte],
) -> Unit = "objc2_sec_sha512"

///|
#borrow(key, data, out)
extern "C" fn objc2_sec_hmac_sha1(
  key : Bytes,
  data : Bytes,
  out : FixedArray[Byte],
) -> Unit = "objc2_sec_hmac_sha1"

///|
#borrow(key, data, out)
extern "C" fn objc2_sec_hmac_sha256(
  key : Bytes,
  data : Bytes,
  out : FixedArray[Byte],
) -> Unit = "objc2_sec_hmac_sha256"

///|
#borrow(key, data, out)
extern "C" fn objc2_sec_hmac_sha384(
  key : Bytes,
  data : Bytes,
  out : FixedArray[Byte],
) -> Unit = "objc2_sec_hmac_sha384"

///|
#borrow(key, data, out)
extern "C" fn objc2_sec_hmac_sha512(
  key : Bytes,
  data : Bytes,
  out : FixedArray[Byte],
) -> Unit = "objc2_sec_hmac_sha512"

///|
#borrow(password, salt, out)
extern "C" fn objc2_sec_pbkdf2_hmac_sha256(
  password : Bytes,
  salt : Bytes,
  iterations : Int,
  out : FixedArray[Byte],
) -> Int = "objc2_sec_pbkdf2_hmac_sha256"

///|
/// Compute the 20-byte SHA-1 digest of `data` via CommonCrypto (`CC_SHA1`).
pub fn sha1(data : Bytes) -> Bytes {
  let out = FixedArray::make(20, b'\x00')
  objc2_sec_sha1(data, out)
  Bytes::from_array(out)
}

///|
/// Compute the 32-byte SHA-256 digest of `data` via CommonCrypto (`CC_SHA256`).
pub fn sha256(data : Bytes) -> Bytes {
  let out = FixedArray::make(32, b'\x00')
  objc2_sec_sha256(data, out)
  Bytes::from_array(out)
}

///|
/// Compute the 48-byte SHA-384 digest of `data` via CommonCrypto (`CC_SHA384`).
pub fn sha384(data : Bytes) -> Bytes {
  let out = FixedArray::make(48, b'\x00')
  objc2_sec_sha384(data, out)
  Bytes::from_array(out)
}

///|
/// Compute the 64-byte SHA-512 digest of `data` via CommonCrypto (`CC_SHA512`).
pub fn sha512(data : Bytes) -> Bytes {
  let out = FixedArray::make(64, b'\x00')
  objc2_sec_sha512(data, out)
  Bytes::from_array(out)
}

///|
/// Compute the 20-byte HMAC-SHA-1 MAC of `data` under `key` via CommonCrypto.
pub fn hmac_sha1(key : Bytes, data : Bytes) -> Bytes {
  let out = FixedArray::make(20, b'\x00')
  objc2_sec_hmac_sha1(key, data, out)
  Bytes::from_array(out)
}

///|
/// Compute the 32-byte HMAC-SHA-256 MAC of `data` under `key` via CommonCrypto
/// (`CCHmac(kCCHmacAlgSHA256, ...)`).
pub fn hmac_sha256(key : Bytes, data : Bytes) -> Bytes {
  let out = FixedArray::make(32, b'\x00')
  objc2_sec_hmac_sha256(key, data, out)
  Bytes::from_array(out)
}

///|
/// Compute the 48-byte HMAC-SHA-384 MAC of `data` under `key` via CommonCrypto.
pub fn hmac_sha384(key : Bytes, data : Bytes) -> Bytes {
  let out = FixedArray::make(48, b'\x00')
  objc2_sec_hmac_sha384(key, data, out)
  Bytes::from_array(out)
}

///|
/// Compute the 64-byte HMAC-SHA-512 MAC of `data` under `key` via CommonCrypto.
pub fn hmac_sha512(key : Bytes, data : Bytes) -> Bytes {
  let out = FixedArray::make(64, b'\x00')
  objc2_sec_hmac_sha512(key, data, out)
  Bytes::from_array(out)
}

///|
/// Derive a `key_len`-byte key using PBKDF2-HMAC-SHA-256
/// (`CCKeyDerivationPBKDF` + `kCCPRFHmacAlgSHA256`).
/// Raises `@Objc2Runtime.CocoaError` if `iterations <= 0`, `key_len < 0`,
/// or `CCKeyDerivationPBKDF` returns a non-zero status.
pub fn pbkdf2_hmac_sha256(
  password : Bytes,
  salt : Bytes,
  iterations : Int,
  key_len : Int,
) -> Bytes raise @Objc2Runtime.CocoaError {
  if iterations <= 0 || key_len < 0 {
    let err_obj = @Objc2Runtime.msg_send_id_id_i64_id_class(
      @Objc2Runtime.class_get(b"NSError"),
      @Objc2Runtime.sel_register(b"errorWithDomain:code:userInfo:"),
      @Objc2Runtime.nsstring_from_string("CommonCryptoError"),
      -4300L,
      @Objc2Runtime.object_or_none(None),
      @Objc2Runtime.Other,
    )
    raise @Objc2Runtime.CocoaError::from_object(err_obj).unwrap()
  }
  if key_len == 0 {
    return b""
  }
  let out = FixedArray::make(key_len, b'\x00')
  let status = objc2_sec_pbkdf2_hmac_sha256(password, salt, iterations, out)
  if status != 0 {
    let err_obj = @Objc2Runtime.msg_send_id_id_i64_id_class(
      @Objc2Runtime.class_get(b"NSError"),
      @Objc2Runtime.sel_register(b"errorWithDomain:code:userInfo:"),
      @Objc2Runtime.nsstring_from_string("CommonCryptoError"),
      status.to_int64(),
      @Objc2Runtime.object_or_none(None),
      @Objc2Runtime.Other,
    )
    raise @Objc2Runtime.CocoaError::from_object(err_obj).unwrap()
  }
  Bytes::from_array(out)
}
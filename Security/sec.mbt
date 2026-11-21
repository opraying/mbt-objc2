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
    sec_copy_error_message_string(status, @CoreFoundation.cf_null()) {
    Some(cf_msg) => {
      let s = @CoreFoundation.cfstring_to_string(cf_msg.raw())
      cf_msg.release_now()
      Some(s)
    }
    None => None
  }
}

///|
/// Create a GC-managed basic X.509 `SecPolicy` (`SecPolicyCreateBasicX509`).
pub fn sec_policy_basic_x509() -> CFRetained[SecPolicy]? {
  CFRetained::adopt(sec_policy_create_basic_x509())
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
    CFRetained::adopt(sec_policy_create_ssl(server, None))
  } else {
    match @CoreFoundation.cfstring_from_string(hostname) {
      None => None
      Some(cf_host) => {
        let pol = CFRetained::adopt(sec_policy_create_ssl(server, Some(cf_host.raw())))
        cf_host.release_now()
        pol
      }
    }
  }
}

///|
/// Copy the property dictionary (`CFDictionaryRef`) of a `SecPolicy` into a
/// GC-managed `CFRetained[CFType]` (`SecPolicyCopyProperties`).
pub fn sec_policy_properties(policy : SecPolicy) -> CFRetained[CFType]? {
  sec_policy_copy_properties(policy)
}
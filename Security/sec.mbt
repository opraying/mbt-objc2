///|
/// - **Overlay**: c-procedural
///
/// Idiomatic MoonBit covers for `Security`: CSPRNG (`SecRandomCopyBytes`),
/// common `OSStatus` constants, human-readable error strings, and
/// `CFRetained` `SecPolicy` constructors.

///|
pub using @Objc2Runtime {type CFRetained}

///|
/// `errSecSuccess` (`0`).
pub const ERR_SEC_SUCCESS : Int32 = 0

///|
/// `errSecUnimplemented` (`-4`).
pub const ERR_SEC_UNIMPLEMENTED : Int32 = -4

///|
/// `errSecParam` (`-50`).
pub const ERR_SEC_PARAM : Int32 = -50

///|
/// `errSecUserCanceled` (`-128`).
pub const ERR_SEC_USER_CANCELED : Int32 = -128

///|
/// `errSecAuthFailed` (`-25293`).
pub const ERR_SEC_AUTH_FAILED : Int32 = -25293

///|
/// `errSecDuplicateItem` (`-25299`).
pub const ERR_SEC_DUPLICATE_ITEM : Int32 = -25299

///|
/// `errSecItemNotFound` (`-25300`).
pub const ERR_SEC_ITEM_NOT_FOUND : Int32 = -25300

///|
/// `errSecInteractionNotAllowed` (`-25308`): Keychain item cannot be read while
/// the device is locked or user interaction is disallowed. On iOS/tvOS/visionOS
/// background tasks, store items with
/// `KeychainAccessibility::AfterFirstUnlockThisDeviceOnly` (or
/// `AfterFirstUnlock`).
pub const ERR_SEC_INTERACTION_NOT_ALLOWED : Int32 = -25308

///|
/// `errSecDecode` (`-26275`).
pub const ERR_SEC_DECODE : Int32 = -26275

///|
/// `errSecMissingEntitlement` (`-34018`): required Keychain sharing / code-signing
/// entitlement is missing (commonly seen on unsigned iOS/tvOS/visionOS Simulator
/// builds, mismatched `access_group`, or `use_data_protection = true` without a
/// signed app identifier / keychain-access-groups entitlement).
pub const ERR_SEC_MISSING_ENTITLEMENT : Int32 = -34018

///|
/// Keychain item accessibility policy (`kSecAttrAccessible*`).
#derive(Eq, Debug)
pub(all) enum KeychainAccessibility {
  /// Accessible only while the device is unlocked (`kSecAttrAccessibleWhenUnlocked`).
  WhenUnlocked
  /// Accessible after first unlock until restart (`kSecAttrAccessibleAfterFirstUnlock`).
  AfterFirstUnlock
  /// Accessible only when a passcode is set and unlocked, non-migrating
  /// (`kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`).
  WhenPasscodeSetThisDeviceOnly
  /// Accessible while unlocked, non-migrating
  /// (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
  WhenUnlockedThisDeviceOnly
  /// Accessible after first unlock for background tasks/extensions, non-migrating
  /// (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).
  AfterFirstUnlockThisDeviceOnly
}

///|
pub extend KeychainAccessibility with Eq::{equal, not_equal}

///|
pub extend KeychainAccessibility with @debug.Debug::{to_repr}

///|
pub impl Show for KeychainAccessibility with fn output(self, logger) {
  let name = match self {
    WhenUnlocked => "WhenUnlocked"
    AfterFirstUnlock => "AfterFirstUnlock"
    WhenPasscodeSetThisDeviceOnly => "WhenPasscodeSetThisDeviceOnly"
    WhenUnlockedThisDeviceOnly => "WhenUnlockedThisDeviceOnly"
    AfterFirstUnlockThisDeviceOnly => "AfterFirstUnlockThisDeviceOnly"
  }
  logger.write_string(name)
}

///|
pub extend KeychainAccessibility with Show::{output, to_string}

///|
#borrow(rnd, bytes)
extern "C" fn sec_random_copy_bytes_into(
  rnd : SecRandom,
  count : Int64,
  bytes : Bytes,
) -> Int32 = "SecRandomCopyBytes"

///|
/// Generate `count` cryptographically secure random bytes via
/// `SecRandomCopyBytes(kSecRandomDefault, count, buf)`.
/// Returns `Ok(Bytes)` on `errSecSuccess` (`0`), or `Err(status)` on failure.
pub fn sec_random_bytes(count : Int32) -> Result[Bytes, Int32] {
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
pub fn sec_error_message(status : Int32) -> String? {
  match sec_copy_error_message_string(status, @Objc2Runtime.Ptr::null()) {
    Some(cf_msg) => {
      let s = cf_msg.with_raw(fn(raw) {
        @CoreFoundation.cfstring_to_string(raw)
      })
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
  hostname~ : String = "",
) -> CFRetained[SecPolicy]? {
  if hostname == "" {
    sec_policy_create_ssl(server, None)
  } else {
    match @CoreFoundation.cfstring_from_string(hostname) {
      None => None
      Some(cf_host) => {
        let pol = cf_host.with_raw(fn(raw) {
          sec_policy_create_ssl(server, Some(raw))
        })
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
extern "C" fn objc2_sec_sha1(data : Bytes, out : FixedArray[Byte]) -> Unit = "objc2_sec_sha1"

///|
#borrow(data, out)
extern "C" fn objc2_sec_sha256(data : Bytes, out : FixedArray[Byte]) -> Unit = "objc2_sec_sha256"

///|
#borrow(data, out)
extern "C" fn objc2_sec_sha384(data : Bytes, out : FixedArray[Byte]) -> Unit = "objc2_sec_sha384"

///|
#borrow(data, out)
extern "C" fn objc2_sec_sha512(data : Bytes, out : FixedArray[Byte]) -> Unit = "objc2_sec_sha512"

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
  iterations : Int32,
  out : FixedArray[Byte],
) -> Int32 = "objc2_sec_pbkdf2_hmac_sha256"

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
fn common_crypto_error(code : Int32) -> @Objc2Runtime.CocoaError {
  let err_obj = @Objc2Runtime.msg_send_id_id_i64_id_class(
    @Objc2Runtime.class_get(b"NSError"),
    @Objc2Runtime.sel_register(b"errorWithDomain:code:userInfo:"),
    @Objc2Runtime.nsstring_from_string("CommonCryptoError"),
    code.to_int64(),
    @Objc2Runtime.object_or_none(None),
    @Objc2Runtime.Other,
  )
  @Objc2Runtime.CocoaError::from_object(err_obj).unwrap()
}

///|
/// Derive a `key_len`-byte key using PBKDF2-HMAC-SHA-256
/// (`CCKeyDerivationPBKDF` + `kCCPRFHmacAlgSHA256`).
/// Raises `@Objc2Runtime.CocoaError` if `iterations <= 0`, `key_len < 0`,
/// or `CCKeyDerivationPBKDF` returns a non-zero status.
pub fn pbkdf2_hmac_sha256(
  password : Bytes,
  salt : Bytes,
  iterations : Int32,
  key_len : Int32,
) -> Bytes raise @Objc2Runtime.CocoaError {
  if iterations <= 0 || key_len < 0 {
    raise common_crypto_error(-4300)
  }
  if key_len == 0 {
    return b""
  }
  let out = FixedArray::make(key_len, b'\x00')
  let status = objc2_sec_pbkdf2_hmac_sha256(password, salt, iterations, out)
  if status != 0 {
    raise common_crypto_error(status)
  }
  Bytes::from_array(out)
}

///|
fn sec_status_hint(status : Int32) -> String? {
  if status == ERR_SEC_INTERACTION_NOT_ALLOWED {
    Some(
      "errSecInteractionNotAllowed (-25308): Keychain item is inaccessible while locked/backgrounded; set accessibility=AfterFirstUnlockThisDeviceOnly when storing.",
    )
  } else if status == ERR_SEC_MISSING_ENTITLEMENT {
    Some(
      "errSecMissingEntitlement (-34018): missing Keychain entitlement (unsigned Simulator build, mismatched access_group, or data-protection keychain without code-signing entitlement).",
    )
  } else if status == ERR_SEC_ITEM_NOT_FOUND {
    Some("errSecItemNotFound (-25300): item not found in Keychain.")
  } else if status == ERR_SEC_DUPLICATE_ITEM {
    Some("errSecDuplicateItem (-25299): duplicate Keychain item.")
  } else if status == ERR_SEC_AUTH_FAILED {
    Some("errSecAuthFailed (-25293): Keychain authorization failed.")
  } else if status == ERR_SEC_PARAM {
    Some("errSecParam (-50): invalid parameter.")
  } else if status == ERR_SEC_USER_CANCELED {
    Some("errSecUserCanceled (-128): user canceled Keychain prompt.")
  } else {
    None
  }
}

///|
fn sec_cocoa_error(status : Int32) -> @Objc2Runtime.CocoaError {
  let desc : String? = match
    (sec_error_message(status), sec_status_hint(status)) {
    (Some(sys_msg), Some(hint)) =>
      if status == ERR_SEC_INTERACTION_NOT_ALLOWED ||
        status == ERR_SEC_MISSING_ENTITLEMENT {
        Some("\{sys_msg} (\{hint})")
      } else {
        Some(sys_msg)
      }
    (Some(sys_msg), None) => Some(sys_msg)
    (None, Some(hint)) => Some(hint)
    (None, None) => None
  }
  let user_info = match desc {
    Some(msg) =>
      @Objc2Runtime.object_or_none(
        @Objc2Runtime.msg_send_id_id_id_class(
          @Objc2Runtime.class_get(b"NSDictionary"),
          @Objc2Runtime.sel_register(b"dictionaryWithObject:forKey:"),
          @Objc2Runtime.nsstring_from_string(msg),
          @Objc2Runtime.nsstring_from_string("NSLocalizedDescription"),
          @Objc2Runtime.Other,
        ),
      )
    None => @Objc2Runtime.object_or_none(None)
  }
  let err_obj = @Objc2Runtime.msg_send_id_id_i64_id_class(
    @Objc2Runtime.class_get(b"NSError"),
    @Objc2Runtime.sel_register(b"errorWithDomain:code:userInfo:"),
    @Objc2Runtime.nsstring_from_string("NSOSStatusErrorDomain"),
    status.to_int64(),
    user_info,
    @Objc2Runtime.Other,
  )
  @Objc2Runtime.CocoaError::from_object(err_obj).unwrap()
}

///|
#borrow(service, account, data, access_group)
extern "C" fn objc2_sec_keychain_set_ex(
  service : Bytes,
  account : Bytes,
  data : Bytes,
  accessibility : Int32,
  access_group : Bytes,
  use_data_protection : Int32,
) -> Int32 = "objc2_sec_keychain_set_ex"

///|
#borrow(service, account, access_group, status)
extern "C" fn objc2_sec_keychain_get_ex(
  service : Bytes,
  account : Bytes,
  access_group : Bytes,
  use_data_protection : Int32,
  status : FixedArray[Int32],
) -> Bytes = "objc2_sec_keychain_get_ex"

///|
#borrow(service, account, access_group)
extern "C" fn objc2_sec_keychain_delete_ex(
  service : Bytes,
  account : Bytes,
  access_group : Bytes,
  use_data_protection : Int32,
) -> Int32 = "objc2_sec_keychain_delete_ex"

///|
fn accessibility_code(accessibility : KeychainAccessibility?) -> Int32 {
  match accessibility {
    None => 0
    Some(WhenUnlocked) => 1
    Some(AfterFirstUnlock) => 2
    Some(WhenPasscodeSetThisDeviceOnly) => 3
    Some(WhenUnlockedThisDeviceOnly) => 4
    Some(AfterFirstUnlockThisDeviceOnly) => 5
  }
}

///|
fn optional_access_group_cstr(access_group : String) -> Bytes {
  if access_group == "" {
    b""
  } else {
    @Objc2Runtime.cstring(access_group)
  }
}

///|
/// Store or update a generic-password item (`kSecClassGenericPassword`) in
/// the Keychain for `(service, account)`.
///
/// - `accessibility`: optional `kSecAttrAccessible` policy (e.g.
///   `AfterFirstUnlockThisDeviceOnly` for iOS background refresh/extensions,
///   avoiding `ERR_SEC_INTERACTION_NOT_ALLOWED` / `-25308`).
/// - `access_group`: optional Keychain sharing `kSecAttrAccessGroup` (App Group
///   / team-prefixed sharing group).
/// - `use_data_protection`: set `kSecUseDataProtectionKeychain = true` (macOS /
///   Mac Catalyst data-protection keychain; requires signing entitlement or
///   raises `ERR_SEC_MISSING_ENTITLEMENT` / `-34018`).
///
/// Raises `@Objc2Runtime.CocoaError` (`NSOSStatusErrorDomain`) on invalid
/// parameters or Keychain refusal (including `-25308` when locked and `-34018`
/// on unsigned Simulator builds or missing entitlements).
pub fn keychain_set(
  service : String,
  account : String,
  data : Bytes,
  accessibility? : KeychainAccessibility,
  access_group~ : String = "",
  use_data_protection~ : Bool = false,
) -> Unit raise @Objc2Runtime.CocoaError {
  if service == "" || account == "" {
    raise sec_cocoa_error(ERR_SEC_PARAM)
  }
  let status = objc2_sec_keychain_set_ex(
    @Objc2Runtime.cstring(service),
    @Objc2Runtime.cstring(account),
    data,
    accessibility_code(accessibility),
    optional_access_group_cstr(access_group),
    if use_data_protection {
      1
    } else {
      0
    },
  )
  if status != ERR_SEC_SUCCESS {
    raise sec_cocoa_error(status)
  }
}

///|
/// Look up a generic-password item (`kSecClassGenericPassword`) in the
/// Keychain for `(service, account)`.
///
/// Pass the same `access_group` and `use_data_protection` used with
/// `keychain_set`. Returns `None` on `errSecItemNotFound`, or raises
/// `@Objc2Runtime.CocoaError` on other errors (such as `-25308` when locked or
/// `-34018` on missing entitlements).
pub fn keychain_get(
  service : String,
  account : String,
  access_group~ : String = "",
  use_data_protection~ : Bool = false,
) -> Bytes? raise @Objc2Runtime.CocoaError {
  if service == "" || account == "" {
    raise sec_cocoa_error(ERR_SEC_PARAM)
  }
  let status = FixedArray::make(1, 0)
  let bytes = objc2_sec_keychain_get_ex(
    @Objc2Runtime.cstring(service),
    @Objc2Runtime.cstring(account),
    optional_access_group_cstr(access_group),
    if use_data_protection {
      1
    } else {
      0
    },
    status,
  )
  if status[0] == ERR_SEC_SUCCESS {
    Some(bytes)
  } else if status[0] == ERR_SEC_ITEM_NOT_FOUND {
    None
  } else {
    raise sec_cocoa_error(status[0])
  }
}

///|
/// Delete a generic-password item (`kSecClassGenericPassword`) from the
/// Keychain for `(service, account)`.
///
/// Pass the same `access_group` and `use_data_protection` used with
/// `keychain_set`. Returns `true` if deleted, `false` if not found
/// (`errSecItemNotFound`), or raises `@Objc2Runtime.CocoaError` on other errors.
pub fn keychain_delete(
  service : String,
  account : String,
  access_group~ : String = "",
  use_data_protection~ : Bool = false,
) -> Bool raise @Objc2Runtime.CocoaError {
  if service == "" || account == "" {
    raise sec_cocoa_error(ERR_SEC_PARAM)
  }
  let status = objc2_sec_keychain_delete_ex(
    @Objc2Runtime.cstring(service),
    @Objc2Runtime.cstring(account),
    optional_access_group_cstr(access_group),
    if use_data_protection {
      1
    } else {
      0
    },
  )
  if status == ERR_SEC_SUCCESS {
    true
  } else if status == ERR_SEC_ITEM_NOT_FOUND {
    false
  } else {
    raise sec_cocoa_error(status)
  }
}

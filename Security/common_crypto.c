#include <CommonCrypto/CommonDigest.h>
#include <CommonCrypto/CommonHMAC.h>
#include <CommonCrypto/CommonKeyDerivation.h>
#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <moonbit.h>
#include <stdint.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

MOONBIT_FFI_EXPORT
void objc2_sec_sha1(moonbit_bytes_t data, moonbit_bytes_t out) {
  if (out == NULL || Moonbit_array_length(out) < CC_SHA1_DIGEST_LENGTH) {
    return;
  }
  int32_t len = data != NULL ? (int32_t)Moonbit_array_length(data) : 0;
  const void *src = len > 0 ? (const void *)data : (const void *)"";
  CC_SHA1(src, (CC_LONG)len, (unsigned char *)out);
}

MOONBIT_FFI_EXPORT
void objc2_sec_sha256(moonbit_bytes_t data, moonbit_bytes_t out) {
  if (out == NULL || Moonbit_array_length(out) < CC_SHA256_DIGEST_LENGTH) {
    return;
  }
  int32_t len = data != NULL ? (int32_t)Moonbit_array_length(data) : 0;
  const void *src = len > 0 ? (const void *)data : (const void *)"";
  CC_SHA256(src, (CC_LONG)len, (unsigned char *)out);
}

MOONBIT_FFI_EXPORT
void objc2_sec_sha384(moonbit_bytes_t data, moonbit_bytes_t out) {
  if (out == NULL || Moonbit_array_length(out) < CC_SHA384_DIGEST_LENGTH) {
    return;
  }
  int32_t len = data != NULL ? (int32_t)Moonbit_array_length(data) : 0;
  const void *src = len > 0 ? (const void *)data : (const void *)"";
  CC_SHA384(src, (CC_LONG)len, (unsigned char *)out);
}

MOONBIT_FFI_EXPORT
void objc2_sec_sha512(moonbit_bytes_t data, moonbit_bytes_t out) {
  if (out == NULL || Moonbit_array_length(out) < CC_SHA512_DIGEST_LENGTH) {
    return;
  }
  int32_t len = data != NULL ? (int32_t)Moonbit_array_length(data) : 0;
  const void *src = len > 0 ? (const void *)data : (const void *)"";
  CC_SHA512(src, (CC_LONG)len, (unsigned char *)out);
}

static void objc2_sec_hmac(CCHmacAlgorithm alg, moonbit_bytes_t key,
                           moonbit_bytes_t data, moonbit_bytes_t out,
                           int32_t digest_len) {
  if (out == NULL || Moonbit_array_length(out) < digest_len) {
    return;
  }
  int32_t key_len = key != NULL ? (int32_t)Moonbit_array_length(key) : 0;
  int32_t data_len = data != NULL ? (int32_t)Moonbit_array_length(data) : 0;
  const void *key_ptr = key_len > 0 ? (const void *)key : (const void *)"";
  const void *data_ptr = data_len > 0 ? (const void *)data : (const void *)"";
  CCHmac(alg, key_ptr, (size_t)key_len, data_ptr, (size_t)data_len,
         (void *)out);
}

MOONBIT_FFI_EXPORT
void objc2_sec_hmac_sha1(moonbit_bytes_t key, moonbit_bytes_t data,
                         moonbit_bytes_t out) {
  objc2_sec_hmac(kCCHmacAlgSHA1, key, data, out, CC_SHA1_DIGEST_LENGTH);
}

MOONBIT_FFI_EXPORT
void objc2_sec_hmac_sha256(moonbit_bytes_t key, moonbit_bytes_t data,
                           moonbit_bytes_t out) {
  objc2_sec_hmac(kCCHmacAlgSHA256, key, data, out, CC_SHA256_DIGEST_LENGTH);
}

MOONBIT_FFI_EXPORT
void objc2_sec_hmac_sha384(moonbit_bytes_t key, moonbit_bytes_t data,
                           moonbit_bytes_t out) {
  objc2_sec_hmac(kCCHmacAlgSHA384, key, data, out, CC_SHA384_DIGEST_LENGTH);
}

MOONBIT_FFI_EXPORT
void objc2_sec_hmac_sha512(moonbit_bytes_t key, moonbit_bytes_t data,
                           moonbit_bytes_t out) {
  objc2_sec_hmac(kCCHmacAlgSHA512, key, data, out, CC_SHA512_DIGEST_LENGTH);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sec_pbkdf2_hmac_sha256(moonbit_bytes_t password,
                                     moonbit_bytes_t salt, int32_t iterations,
                                     moonbit_bytes_t out) {
  if (iterations <= 0 || out == NULL) {
    return -4300; /* kCCParamError */
  }
  int32_t out_len = (int32_t)Moonbit_array_length(out);
  if (out_len <= 0) {
    return -4300; /* kCCParamError */
  }
  int32_t pw_len = password != NULL ? (int32_t)Moonbit_array_length(password) : 0;
  int32_t salt_len = salt != NULL ? (int32_t)Moonbit_array_length(salt) : 0;
  const char *pw_ptr = pw_len > 0 ? (const char *)password : "";
  const uint8_t *salt_ptr =
      salt_len > 0 ? (const uint8_t *)salt : (const uint8_t *)"";
  return (int32_t)CCKeyDerivationPBKDF(
      kCCPBKDF2, pw_ptr, (size_t)pw_len, salt_ptr, (size_t)salt_len,
      kCCPRFHmacAlgSHA256, (unsigned int)iterations, (uint8_t *)out,
      (size_t)out_len);
}

static CFMutableDictionaryRef objc2_sec_keychain_query(
    moonbit_bytes_t service_cstr, moonbit_bytes_t account_cstr) {
  if (service_cstr == NULL || account_cstr == NULL) {
    return NULL;
  }
  const char *svc_ptr = (const char *)service_cstr;
  const char *acct_ptr = (const char *)account_cstr;
  if (svc_ptr[0] == '\0' || acct_ptr[0] == '\0') {
    return NULL;
  }
  CFStringRef svc = CFStringCreateWithCString(kCFAllocatorDefault, svc_ptr,
                                              kCFStringEncodingUTF8);
  CFStringRef acct = CFStringCreateWithCString(kCFAllocatorDefault, acct_ptr,
                                               kCFStringEncodingUTF8);
  if (svc == NULL || acct == NULL) {
    if (svc != NULL) CFRelease(svc);
    if (acct != NULL) CFRelease(acct);
    return NULL;
  }
  CFMutableDictionaryRef query = CFDictionaryCreateMutable(
      kCFAllocatorDefault, 0, &kCFTypeDictionaryKeyCallBacks,
      &kCFTypeDictionaryValueCallBacks);
  if (query != NULL) {
    CFDictionarySetValue(query, kSecClass, kSecClassGenericPassword);
    CFDictionarySetValue(query, kSecAttrService, svc);
    CFDictionarySetValue(query, kSecAttrAccount, acct);
    CFDictionarySetValue(query, kSecAttrSynchronizable, kCFBooleanFalse);
  }
  CFRelease(svc);
  CFRelease(acct);
  return query;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sec_keychain_set(moonbit_bytes_t service_cstr,
                               moonbit_bytes_t account_cstr,
                               moonbit_bytes_t data) {
  CFMutableDictionaryRef query =
      objc2_sec_keychain_query(service_cstr, account_cstr);
  if (query == NULL) {
    return errSecParam;
  }
  int32_t data_len = data != NULL ? (int32_t)Moonbit_array_length(data) : 0;
  const UInt8 *data_ptr =
      data_len > 0 ? (const UInt8 *)data : (const UInt8 *)"";
  CFDataRef value_data =
      CFDataCreate(kCFAllocatorDefault, data_ptr, (CFIndex)data_len);
  if (value_data == NULL) {
    CFRelease(query);
    return errSecAllocate;
  }
  CFDictionarySetValue(query, kSecValueData, value_data);
  OSStatus status = SecItemAdd(query, NULL);
  if (status == errSecDuplicateItem) {
    CFDictionaryRemoveValue(query, kSecValueData);
    CFMutableDictionaryRef update_attrs = CFDictionaryCreateMutable(
        kCFAllocatorDefault, 1, &kCFTypeDictionaryKeyCallBacks,
        &kCFTypeDictionaryValueCallBacks);
    if (update_attrs == NULL) {
      CFRelease(value_data);
      CFRelease(query);
      return errSecAllocate;
    }
    CFDictionarySetValue(update_attrs, kSecValueData, value_data);
    status = SecItemUpdate(query, update_attrs);
    CFRelease(update_attrs);
  }
  CFRelease(value_data);
  CFRelease(query);
  return (int32_t)status;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sec_keychain_get(moonbit_bytes_t service_cstr,
                                       moonbit_bytes_t account_cstr,
                                       int32_t *out_status) {
  if (out_status != NULL) {
    *out_status = errSecParam;
  }
  CFMutableDictionaryRef query =
      objc2_sec_keychain_query(service_cstr, account_cstr);
  if (query == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  CFDictionarySetValue(query, kSecReturnData, kCFBooleanTrue);
  CFDictionarySetValue(query, kSecMatchLimit, kSecMatchLimitOne);
  CFTypeRef found = NULL;
  OSStatus status = SecItemCopyMatching(query, &found);
  CFRelease(query);
  if (out_status != NULL) {
    *out_status = (int32_t)status;
  }
  if (status != errSecSuccess || found == NULL) {
    if (found != NULL) CFRelease(found);
    return moonbit_make_bytes(0, 0);
  }
  if (CFGetTypeID(found) != CFDataGetTypeID()) {
    CFRelease(found);
    if (out_status != NULL) {
      *out_status = errSecDecode;
    }
    return moonbit_make_bytes(0, 0);
  }
  CFDataRef d = (CFDataRef)found;
  CFIndex len = CFDataGetLength(d);
  moonbit_bytes_t out = moonbit_make_bytes((int32_t)len, 0);
  if (len > 0) {
    memcpy(out, CFDataGetBytePtr(d), (size_t)len);
  }
  CFRelease(found);
  return out;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sec_keychain_delete(moonbit_bytes_t service_cstr,
                                  moonbit_bytes_t account_cstr) {
  CFMutableDictionaryRef query =
      objc2_sec_keychain_query(service_cstr, account_cstr);
  if (query == NULL) {
    return errSecParam;
  }
  OSStatus status = SecItemDelete(query);
  CFRelease(query);
  return (int32_t)status;
}

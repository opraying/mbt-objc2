#include <CommonCrypto/CommonCryptor.h>
#include <CommonCrypto/CommonDigest.h>
#include <CommonCrypto/CommonHMAC.h>
#include <CommonCrypto/CommonKeyDerivation.h>
#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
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
  OSStatus status;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    status = SecItemAdd(query, NULL);
  }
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
    {
      OBJC2_GIL_RELEASE_SCOPE;
      status = SecItemUpdate(query, update_attrs);
    }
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
  OSStatus status;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    status = SecItemCopyMatching(query, &found);
  }
  CFRelease(query);
  if (out_status != NULL) {
    *out_status = (int32_t)status;
  }
  if (status != errSecSuccess || found == NULL) {
    if (found != NULL) CFRelease(found);
    return moonbit_make_bytes_raw(0);
  }
  if (CFGetTypeID(found) != CFDataGetTypeID()) {
    CFRelease(found);
    if (out_status != NULL) {
      *out_status = errSecDecode;
    }
    return moonbit_make_bytes_raw(0);
  }
  CFDataRef d = (CFDataRef)found;
  CFIndex len = CFDataGetLength(d);
  if (len <= 0) {
    CFRelease(found);
    return moonbit_make_bytes_raw(0);
  }
  if (len > (CFIndex)INT32_MAX) {
    len = (CFIndex)INT32_MAX;
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)len);
  if (out != NULL) {
    const UInt8 *ptr = CFDataGetBytePtr(d);
    if (ptr != NULL) {
      memcpy(out, ptr, (size_t)len);
    } else {
      CFDataGetBytes(d, CFRangeMake(0, len), (UInt8 *)out);
    }
  }
  CFRelease(found);
  return out != NULL ? out : moonbit_make_bytes_raw(0);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sec_keychain_delete(moonbit_bytes_t service_cstr,
                                  moonbit_bytes_t account_cstr) {
  CFMutableDictionaryRef query =
      objc2_sec_keychain_query(service_cstr, account_cstr);
  if (query == NULL) {
    return errSecParam;
  }
  OSStatus status;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    status = SecItemDelete(query);
  }
  CFRelease(query);
  return (int32_t)status;
}

/* --- Public CommonCrypto AES-ECB + GF(2^128) GHASH (NIST SP 800-38D) --- */

static void objc2_gcm_write_be64(uint8_t *dst, uint64_t v) {
  dst[0] = (uint8_t)(v >> 56);
  dst[1] = (uint8_t)(v >> 48);
  dst[2] = (uint8_t)(v >> 40);
  dst[3] = (uint8_t)(v >> 32);
  dst[4] = (uint8_t)(v >> 24);
  dst[5] = (uint8_t)(v >> 16);
  dst[6] = (uint8_t)(v >> 8);
  dst[7] = (uint8_t)v;
}

static void objc2_gcm_gf_mul(uint8_t x[16], const uint8_t y[16]) {
  uint8_t z[16] = {0};
  uint8_t v[16];
  memcpy(v, y, 16);
  for (int i = 0; i < 16; i++) {
    uint8_t xi = x[i];
    for (int bit = 7; bit >= 0; bit--) {
      if ((xi >> bit) & 1) {
        for (int j = 0; j < 16; j++) {
          z[j] ^= v[j];
        }
      }
      uint8_t lsb = v[15] & 1;
      for (int j = 15; j > 0; j--) {
        v[j] = (uint8_t)((v[j] >> 1) | ((v[j - 1] & 1) << 7));
      }
      v[0] >>= 1;
      if (lsb) {
        v[0] ^= 0xe1;
      }
    }
  }
  memcpy(x, z, 16);
}

static void objc2_gcm_ghash_blocks(uint8_t acc[16], const uint8_t h[16],
                                   const uint8_t *data, size_t len) {
  size_t pos = 0;
  while (pos < len) {
    size_t rem = len - pos;
    size_t take = rem < 16 ? rem : 16;
    for (size_t i = 0; i < take; i++) {
      acc[i] ^= data[pos + i];
    }
    objc2_gcm_gf_mul(acc, h);
    pos += 16;
  }
}

static void objc2_gcm_ghash(const uint8_t h[16], const uint8_t *aad,
                            size_t aad_len, const uint8_t *ct, size_t ct_len,
                            uint8_t out_s[16]) {
  memset(out_s, 0, 16);
  if (aad_len > 0 && aad != NULL) {
    objc2_gcm_ghash_blocks(out_s, h, aad, aad_len);
  }
  if (ct_len > 0 && ct != NULL) {
    objc2_gcm_ghash_blocks(out_s, h, ct, ct_len);
  }
  uint8_t len_blk[16];
  objc2_gcm_write_be64(len_blk, (uint64_t)aad_len * 8ULL);
  objc2_gcm_write_be64(len_blk + 8, (uint64_t)ct_len * 8ULL);
  for (int i = 0; i < 16; i++) {
    out_s[i] ^= len_blk[i];
  }
  objc2_gcm_gf_mul(out_s, h);
}

static void objc2_gcm_inc32(uint8_t ctr[16]) {
  for (int i = 15; i >= 12; i--) {
    ctr[i]++;
    if (ctr[i] != 0) {
      break;
    }
  }
}

static int32_t objc2_aes_ecb_block(CCCryptorRef cryptor, const uint8_t in[16],
                                   uint8_t out[16]) {
  size_t moved = 0;
  CCCryptorStatus st = CCCryptorUpdate(cryptor, in, 16, out, 16, &moved);
  if (st != kCCSuccess || moved != 16) {
    return st != kCCSuccess ? (int32_t)st : -4300;
  }
  return 0;
}

static int32_t objc2_gcm_compute_j0(CCCryptorRef cryptor, const uint8_t h[16],
                                    const uint8_t *iv, size_t iv_len,
                                    uint8_t j0[16]) {
  (void)cryptor;
  if (iv_len == 12) {
    memcpy(j0, iv, 12);
    j0[12] = 0;
    j0[13] = 0;
    j0[14] = 0;
    j0[15] = 1;
    return 0;
  }
  memset(j0, 0, 16);
  objc2_gcm_ghash_blocks(j0, h, iv, iv_len);
  uint8_t len_blk[16] = {0};
  objc2_gcm_write_be64(len_blk + 8, (uint64_t)iv_len * 8ULL);
  for (int i = 0; i < 16; i++) {
    j0[i] ^= len_blk[i];
  }
  objc2_gcm_gf_mul(j0, h);
  return 0;
}

static int32_t objc2_gcm_gctr(CCCryptorRef cryptor, const uint8_t icb[16],
                              const uint8_t *in, size_t len, uint8_t *out) {
  uint8_t cb[16];
  memcpy(cb, icb, 16);
  uint8_t ctr_batch[64 * 16];
  uint8_t ks_batch[64 * 16];
  size_t pos = 0;
  while (pos < len) {
    size_t rem = len - pos;
    size_t blocks = (rem + 15) / 16;
    if (blocks > 64) {
      blocks = 64;
    }
    for (size_t b = 0; b < blocks; b++) {
      memcpy(ctr_batch + b * 16, cb, 16);
      objc2_gcm_inc32(cb);
    }
    size_t batch_bytes = blocks * 16;
    size_t moved = 0;
    CCCryptorStatus st = CCCryptorUpdate(cryptor, ctr_batch, batch_bytes,
                                         ks_batch, batch_bytes, &moved);
    if (st != kCCSuccess || moved != batch_bytes) {
      return st != kCCSuccess ? (int32_t)st : -4300;
    }
    size_t take = rem < batch_bytes ? rem : batch_bytes;
    for (size_t i = 0; i < take; i++) {
      out[pos + i] = in[pos + i] ^ ks_batch[i];
    }
    pos += take;
  }
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sec_aes_gcm_encrypt(moonbit_bytes_t key, moonbit_bytes_t iv,
                                  moonbit_bytes_t pt, moonbit_bytes_t aad,
                                  moonbit_bytes_t out) {
  if (key == NULL || iv == NULL || out == NULL) {
    return -4300; /* kCCParamError */
  }
  int32_t key_len = (int32_t)Moonbit_array_length(key);
  int32_t iv_len = (int32_t)Moonbit_array_length(iv);
  int32_t pt_len = pt != NULL ? (int32_t)Moonbit_array_length(pt) : 0;
  int32_t aad_len = aad != NULL ? (int32_t)Moonbit_array_length(aad) : 0;
  if ((key_len != 16 && key_len != 24 && key_len != 32) || iv_len <= 0) {
    return -4300;
  }
  if ((int32_t)Moonbit_array_length(out) < pt_len + 16) {
    return -4301; /* kCCBufferTooSmall */
  }
  CCCryptorRef cryptor = NULL;
  CCCryptorStatus st = CCCryptorCreate(kCCEncrypt, kCCAlgorithmAES,
                                       kCCOptionECBMode, key, (size_t)key_len,
                                       NULL, &cryptor);
  if (st != kCCSuccess || cryptor == NULL) {
    return st != kCCSuccess ? (int32_t)st : -4300;
  }
  uint8_t zero[16] = {0};
  uint8_t h[16];
  int32_t rc = objc2_aes_ecb_block(cryptor, zero, h);
  if (rc != 0) {
    CCCryptorRelease(cryptor);
    return rc;
  }
  uint8_t j0[16];
  objc2_gcm_compute_j0(cryptor, h, (const uint8_t *)iv, (size_t)iv_len, j0);
  uint8_t icb[16];
  memcpy(icb, j0, 16);
  objc2_gcm_inc32(icb);
  const uint8_t *pt_ptr = pt_len > 0 ? (const uint8_t *)pt : zero;
  rc = objc2_gcm_gctr(cryptor, icb, pt_ptr, (size_t)pt_len, (uint8_t *)out);
  if (rc != 0) {
    CCCryptorRelease(cryptor);
    return rc;
  }
  uint8_t tag_mask[16];
  rc = objc2_aes_ecb_block(cryptor, j0, tag_mask);
  CCCryptorRelease(cryptor);
  if (rc != 0) {
    return rc;
  }
  uint8_t s[16];
  const uint8_t *aad_ptr = aad_len > 0 ? (const uint8_t *)aad : NULL;
  objc2_gcm_ghash(h, aad_ptr, (size_t)aad_len, (const uint8_t *)out,
                  (size_t)pt_len, s);
  for (int i = 0; i < 16; i++) {
    ((uint8_t *)out)[pt_len + i] = s[i] ^ tag_mask[i];
  }
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sec_aes_gcm_decrypt(moonbit_bytes_t key, moonbit_bytes_t iv,
                                  moonbit_bytes_t ct_and_tag,
                                  moonbit_bytes_t aad, moonbit_bytes_t out) {
  if (key == NULL || iv == NULL || ct_and_tag == NULL || out == NULL) {
    return -4300;
  }
  int32_t key_len = (int32_t)Moonbit_array_length(key);
  int32_t iv_len = (int32_t)Moonbit_array_length(iv);
  int32_t total_len = (int32_t)Moonbit_array_length(ct_and_tag);
  int32_t aad_len = aad != NULL ? (int32_t)Moonbit_array_length(aad) : 0;
  if ((key_len != 16 && key_len != 24 && key_len != 32) || iv_len <= 0) {
    return -4300;
  }
  if (total_len < 16) {
    return -4305; /* kCCDecodeError */
  }
  int32_t ct_len = total_len - 16;
  if ((int32_t)Moonbit_array_length(out) < ct_len) {
    return -4301;
  }
  CCCryptorRef cryptor = NULL;
  CCCryptorStatus st = CCCryptorCreate(kCCEncrypt, kCCAlgorithmAES,
                                       kCCOptionECBMode, key, (size_t)key_len,
                                       NULL, &cryptor);
  if (st != kCCSuccess || cryptor == NULL) {
    return st != kCCSuccess ? (int32_t)st : -4300;
  }
  uint8_t zero[16] = {0};
  uint8_t h[16];
  int32_t rc = objc2_aes_ecb_block(cryptor, zero, h);
  if (rc != 0) {
    CCCryptorRelease(cryptor);
    return rc;
  }
  uint8_t j0[16];
  objc2_gcm_compute_j0(cryptor, h, (const uint8_t *)iv, (size_t)iv_len, j0);
  uint8_t tag_mask[16];
  rc = objc2_aes_ecb_block(cryptor, j0, tag_mask);
  if (rc != 0) {
    CCCryptorRelease(cryptor);
    return rc;
  }
  const uint8_t *ct_ptr = ct_len > 0 ? (const uint8_t *)ct_and_tag : NULL;
  const uint8_t *aad_ptr = aad_len > 0 ? (const uint8_t *)aad : NULL;
  uint8_t s[16];
  objc2_gcm_ghash(h, aad_ptr, (size_t)aad_len, ct_ptr, (size_t)ct_len, s);
  const uint8_t *in_tag = (const uint8_t *)ct_and_tag + ct_len;
  uint8_t diff = 0;
  for (int i = 0; i < 16; i++) {
    diff |= (uint8_t)((s[i] ^ tag_mask[i]) ^ in_tag[i]);
  }
  if (diff != 0) {
    CCCryptorRelease(cryptor);
    if (ct_len > 0) {
      memset(out, 0, (size_t)ct_len);
    }
    return -4305; /* authentication failure */
  }
  uint8_t icb[16];
  memcpy(icb, j0, 16);
  objc2_gcm_inc32(icb);
  rc = objc2_gcm_gctr(cryptor, icb, ct_ptr != NULL ? ct_ptr : zero,
                      (size_t)ct_len, (uint8_t *)out);
  CCCryptorRelease(cryptor);
  return rc;
}

/* --- RFC 8032 Ed25519 Signature Verification (CommonCrypto CC_SHA512) --- */

typedef int64_t objc2_fe[16];

static const objc2_fe OBJC2_FE_ZERO = {0};
static const objc2_fe OBJC2_FE_ONE = {1};
static const objc2_fe OBJC2_ED_D = {
    0x78a3, 0x1359, 0x4dca, 0x75eb, 0xd8ab, 0x4141, 0x0a4d, 0x0070,
    0xe898, 0x7779, 0x4079, 0x8cc7, 0xfe73, 0x2b6f, 0x6cee, 0x5203};
static const objc2_fe OBJC2_ED_D2 = {
    0xf159, 0x26b2, 0x9b94, 0xebd6, 0xb156, 0x8283, 0x149a, 0x00e0,
    0xd130, 0xeef3, 0x80f2, 0x198e, 0xfce7, 0x56df, 0xd9dc, 0x2406};
static const objc2_fe OBJC2_ED_BX = {
    0xd51a, 0x8f25, 0x2d60, 0xc956, 0xa7b2, 0x9525, 0xc760, 0x692c,
    0xdc5c, 0xfdd6, 0xe231, 0xc0a4, 0x53fe, 0xcd6e, 0x36d3, 0x2169};
static const objc2_fe OBJC2_ED_BY = {
    0x6658, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666,
    0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666, 0x6666};
static const objc2_fe OBJC2_ED_I = {
    0xa0b0, 0x4a0e, 0x1b27, 0xc4ee, 0xe478, 0xad2f, 0x1806, 0x2f43,
    0xd7a7, 0x3dfb, 0x0099, 0x2b4d, 0xdf0b, 0x4fc1, 0x2480, 0x2b83};

static const uint8_t OBJC2_ED_L[32] = {
    0xed, 0xd3, 0xf5, 0x5c, 0x1a, 0x63, 0x12, 0x58, 0xd6, 0x9c, 0xf7,
    0xa2, 0xde, 0xf9, 0xde, 0x14, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x10};

static inline int64_t objc2_floor_div_16(int64_t x) {
  return x >= 0 ? (x >> 16) : -(((-x) + 65535) >> 16);
}

static void objc2_fe_copy(objc2_fe o, const objc2_fe a) {
  for (int i = 0; i < 16; i++) o[i] = a[i];
}

static void objc2_fe_cswap(objc2_fe p, objc2_fe q, int b) {
  int64_t c = ~(b - 1);
  for (int i = 0; i < 16; i++) {
    int64_t t = c & (p[i] ^ q[i]);
    p[i] ^= t;
    q[i] ^= t;
  }
}

static void objc2_fe_carry(objc2_fe o) {
  for (int i = 0; i < 16; i++) {
    o[i] += 1LL << 16;
    int64_t c = objc2_floor_div_16(o[i]);
    o[(i + 1) * (i < 15)] += c - 1 + 37 * (c - 1) * (i == 15);
    o[i] -= c << 16;
  }
}

static void objc2_fe_add(objc2_fe o, const objc2_fe a, const objc2_fe b) {
  for (int i = 0; i < 16; i++) o[i] = a[i] + b[i];
}

static void objc2_fe_sub(objc2_fe o, const objc2_fe a, const objc2_fe b) {
  for (int i = 0; i < 16; i++) o[i] = a[i] - b[i];
}

static void objc2_fe_mul(objc2_fe o, const objc2_fe a, const objc2_fe b) {
  int64_t t[31] = {0};
  for (int i = 0; i < 16; i++) {
    for (int j = 0; j < 16; j++) {
      t[i + j] += a[i] * b[j];
    }
  }
  for (int i = 0; i < 15; i++) {
    t[i] += 38 * t[i + 16];
  }
  for (int i = 0; i < 16; i++) o[i] = t[i];
  objc2_fe_carry(o);
  objc2_fe_carry(o);
}

static void objc2_fe_sq(objc2_fe o, const objc2_fe a) {
  objc2_fe_mul(o, a, a);
}

static void objc2_fe_inv(objc2_fe o, const objc2_fe i) {
  objc2_fe c;
  objc2_fe_copy(c, i);
  for (int a = 253; a >= 0; a--) {
    objc2_fe_sq(c, c);
    if (a != 2 && a != 4) {
      objc2_fe_mul(c, c, i);
    }
  }
  objc2_fe_copy(o, c);
}

static void objc2_fe_pow2523(objc2_fe o, const objc2_fe i) {
  objc2_fe c;
  objc2_fe_copy(c, i);
  for (int a = 250; a >= 0; a--) {
    objc2_fe_sq(c, c);
    if (a != 1) {
      objc2_fe_mul(c, c, i);
    }
  }
  objc2_fe_copy(o, c);
}

static void objc2_fe_pack(uint8_t o[32], const objc2_fe n) {
  objc2_fe t, m;
  objc2_fe_copy(t, n);
  objc2_fe_carry(t);
  objc2_fe_carry(t);
  objc2_fe_carry(t);
  for (int j = 0; j < 2; j++) {
    m[0] = t[0] - 0xffed;
    for (int i = 1; i < 15; i++) {
      m[i] = t[i] - 0xffff - ((m[i - 1] >> 16) & 1);
      m[i - 1] &= 0xffff;
    }
    m[15] = t[15] - 0x7fff - ((m[14] >> 16) & 1);
    int b = (int)((m[15] >> 16) & 1);
    m[14] &= 0xffff;
    objc2_fe_cswap(t, m, 1 - b);
  }
  for (int i = 0; i < 16; i++) {
    o[2 * i] = (uint8_t)(t[i] & 0xff);
    o[2 * i + 1] = (uint8_t)(t[i] >> 8);
  }
}

static int objc2_fe_neq(const objc2_fe a, const objc2_fe b) {
  uint8_t c[32], d[32];
  objc2_fe_pack(c, a);
  objc2_fe_pack(d, b);
  uint8_t diff = 0;
  for (int i = 0; i < 32; i++) diff |= c[i] ^ d[i];
  return diff != 0;
}

static void objc2_fe_from_bytes(objc2_fe o, const uint8_t n[32]) {
  for (int i = 0; i < 16; i++) {
    o[i] = (int64_t)n[2 * i] + ((int64_t)n[2 * i + 1] << 8);
  }
  o[15] &= 0x7fff;
}

static int objc2_fe_is_canonical_y(const objc2_fe y) {
  if (y[15] < 0x7fff) return 1;
  for (int i = 14; i >= 1; i--) {
    if (y[i] < 0xffff) return 1;
  }
  return y[0] < 0xffed;
}

static void objc2_ed_add(objc2_fe p[4], objc2_fe q[4]) {
  objc2_fe a, b, c, d, t, e, f, g, h;
  objc2_fe_sub(a, p[1], p[0]);
  objc2_fe_sub(t, q[1], q[0]);
  objc2_fe_mul(a, a, t);
  objc2_fe_add(b, p[0], p[1]);
  objc2_fe_add(t, q[0], q[1]);
  objc2_fe_mul(b, b, t);
  objc2_fe_mul(c, p[3], q[3]);
  objc2_fe_mul(c, c, OBJC2_ED_D2);
  objc2_fe_mul(d, p[2], q[2]);
  objc2_fe_add(d, d, d);
  objc2_fe_sub(e, b, a);
  objc2_fe_sub(f, d, c);
  objc2_fe_add(g, d, c);
  objc2_fe_add(h, b, a);
  objc2_fe_mul(p[0], e, f);
  objc2_fe_mul(p[1], h, g);
  objc2_fe_mul(p[2], g, f);
  objc2_fe_mul(p[3], e, h);
}

static void objc2_ed_cswap(objc2_fe p[4], objc2_fe q[4], int b) {
  for (int i = 0; i < 4; i++) objc2_fe_cswap(p[i], q[i], b);
}

static void objc2_ed_scalarmult(objc2_fe p[4], const objc2_fe q[4],
                                const uint8_t s[32]) {
  objc2_fe b[4];
  objc2_fe_copy(p[0], OBJC2_FE_ZERO);
  objc2_fe_copy(p[1], OBJC2_FE_ONE);
  objc2_fe_copy(p[2], OBJC2_FE_ONE);
  objc2_fe_copy(p[3], OBJC2_FE_ZERO);
  for (int i = 0; i < 4; i++) objc2_fe_copy(b[i], q[i]);
  for (int i = 255; i >= 0; i--) {
    int bit = (s[i / 8] >> (i & 7)) & 1;
    objc2_ed_cswap(p, b, bit);
    objc2_ed_add(b, p);
    objc2_ed_add(p, p);
    objc2_ed_cswap(p, b, bit);
  }
}

static void objc2_ed_scalarbase(objc2_fe p[4], const uint8_t s[32]) {
  objc2_fe q[4];
  objc2_fe_copy(q[0], OBJC2_ED_BX);
  objc2_fe_copy(q[1], OBJC2_ED_BY);
  objc2_fe_copy(q[2], OBJC2_FE_ONE);
  objc2_fe_mul(q[3], OBJC2_ED_BX, OBJC2_ED_BY);
  objc2_ed_scalarmult(p, q, s);
}

static void objc2_ed_pack(uint8_t r[32], const objc2_fe p[4]) {
  objc2_fe tx, ty, zi;
  objc2_fe_inv(zi, p[2]);
  objc2_fe_mul(tx, p[0], zi);
  objc2_fe_mul(ty, p[1], zi);
  objc2_fe_pack(r, ty);
  uint8_t xb[32];
  objc2_fe_pack(xb, tx);
  r[31] ^= (uint8_t)((xb[0] & 1) << 7);
}

static int objc2_ed_unpack_strict(objc2_fe r[4], const uint8_t p[32]) {
  objc2_fe t, chk, num, den, den2, den4, den6;
  objc2_fe_copy(r[2], OBJC2_FE_ONE);
  objc2_fe_from_bytes(r[1], p);
  if (!objc2_fe_is_canonical_y(r[1])) {
    return -1;
  }
  objc2_fe_sq(den, r[1]);
  objc2_fe_mul(num, den, OBJC2_ED_D);
  objc2_fe_sub(den, den, r[2]);
  objc2_fe_add(num, num, r[2]);

  objc2_fe_sq(den2, num);
  objc2_fe_sq(den4, den2);
  objc2_fe_mul(den6, den4, den2);
  objc2_fe_mul(t, den6, num);
  objc2_fe_mul(t, t, den);

  objc2_fe_pow2523(t, t);
  objc2_fe_mul(t, t, den);
  objc2_fe_mul(t, t, num);
  objc2_fe_mul(t, t, num);
  objc2_fe_mul(t, t, num);
  objc2_fe_copy(r[0], t);

  objc2_fe_sq(chk, r[0]);
  objc2_fe_mul(chk, chk, num);
  if (objc2_fe_neq(chk, den)) {
    objc2_fe_mul(r[0], r[0], OBJC2_ED_I);
  }
  objc2_fe_sq(chk, r[0]);
  objc2_fe_mul(chk, chk, num);
  if (objc2_fe_neq(chk, den)) {
    return -1;
  }

  uint8_t xb[32];
  objc2_fe_pack(xb, r[0]);
  int is_zero = 1;
  for (int i = 0; i < 32; i++) {
    if (xb[i] != 0) {
      is_zero = 0;
      break;
    }
  }
  int sign = (p[31] >> 7) & 1;
  if (is_zero && sign) {
    return -1;
  }
  if ((xb[0] & 1) != sign) {
    objc2_fe_sub(r[0], OBJC2_FE_ZERO, r[0]);
  }
  objc2_fe_mul(r[3], r[0], r[1]);
  return 0;
}

static int objc2_ed_is_canonical_s(const uint8_t s[32]) {
  for (int i = 31; i >= 0; i--) {
    if (s[i] < OBJC2_ED_L[i]) return 1;
    if (s[i] > OBJC2_ED_L[i]) return 0;
  }
  return 0; /* s == L is non-canonical */
}

static void objc2_ed_mod_l(uint8_t r[32], int64_t x[64]) {
  for (int i = 63; i >= 32; i--) {
    int64_t carry = 0;
    int j;
    for (j = i - 32; j < i - 12; j++) {
      x[j] += carry - 16 * x[i] * (int64_t)OBJC2_ED_L[j - (i - 32)];
      carry = (x[j] + 128) >> 8;
      x[j] -= carry * 256;
    }
    x[j] += carry;
    x[i] = 0;
  }
  int64_t carry = 0;
  for (int j = 0; j < 32; j++) {
    x[j] += carry - (x[31] >> 4) * (int64_t)OBJC2_ED_L[j];
    carry = x[j] >> 8;
    x[j] &= 255;
  }
  for (int j = 0; j < 32; j++) {
    x[j] -= carry * (int64_t)OBJC2_ED_L[j];
  }
  for (int i = 0; i < 32; i++) {
    x[i + 1] += x[i] >> 8;
    r[i] = (uint8_t)(x[i] & 255);
  }
}

MOONBIT_FFI_EXPORT
int32_t objc2_sec_ed25519_verify(moonbit_bytes_t pubkey, moonbit_bytes_t msg,
                                 moonbit_bytes_t sig) {
  if (pubkey == NULL || sig == NULL) {
    return 0;
  }
  if (Moonbit_array_length(pubkey) != 32 || Moonbit_array_length(sig) != 64) {
    return 0;
  }
  const uint8_t *pk = (const uint8_t *)pubkey;
  const uint8_t *sg = (const uint8_t *)sig;
  if (!objc2_ed_is_canonical_s(sg + 32)) {
    return 0;
  }
  objc2_fe a_pt[4], r_pt[4];
  if (objc2_ed_unpack_strict(a_pt, pk) != 0) {
    return 0;
  }
  if (objc2_ed_unpack_strict(r_pt, sg) != 0) {
    return 0;
  }
  /* Negate A: (-X, Y, Z, -T) so we check [S]B + [k](-A) == R */
  objc2_fe_sub(a_pt[0], OBJC2_FE_ZERO, a_pt[0]);
  objc2_fe_sub(a_pt[3], OBJC2_FE_ZERO, a_pt[3]);

  CC_SHA512_CTX ctx;
  uint8_t digest[CC_SHA512_DIGEST_LENGTH];
  CC_SHA512_Init(&ctx);
  CC_SHA512_Update(&ctx, sg, 32);
  CC_SHA512_Update(&ctx, pk, 32);
  int32_t msg_len = msg != NULL ? (int32_t)Moonbit_array_length(msg) : 0;
  if (msg_len > 0) {
    CC_SHA512_Update(&ctx, msg, (CC_LONG)msg_len);
  }
  CC_SHA512_Final(digest, &ctx);

  int64_t x[64];
  for (int i = 0; i < 64; i++) {
    x[i] = (int64_t)digest[i];
  }
  uint8_t k[32];
  objc2_ed_mod_l(k, x);

  objc2_fe p_pt[4], q_pt[4];
  objc2_ed_scalarmult(p_pt, a_pt, k);
  objc2_ed_scalarbase(q_pt, sg + 32);
  objc2_ed_add(p_pt, q_pt);

  uint8_t check[32];
  objc2_ed_pack(check, p_pt);
  uint8_t diff = 0;
  for (int i = 0; i < 32; i++) {
    diff |= check[i] ^ sg[i];
  }
  return diff == 0 ? 1 : 0;
}

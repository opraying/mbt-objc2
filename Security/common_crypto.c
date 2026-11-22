#include <CommonCrypto/CommonDigest.h>
#include <CommonCrypto/CommonHMAC.h>
#include <CommonCrypto/CommonKeyDerivation.h>
#include <moonbit.h>
#include <stdint.h>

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

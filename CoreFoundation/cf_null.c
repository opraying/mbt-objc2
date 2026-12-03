#include <CoreFoundation/CoreFoundation.h>
#include <moonbit.h>
#include <stdint.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

MOONBIT_FFI_EXPORT
int32_t objc2_cf_is_null(void *p) { return p == 0 ? 1 : 0; }

MOONBIT_FFI_EXPORT
void *objc2_cf_null(void) { return 0; }

MOONBIT_FFI_EXPORT
void *objc2_cf_number_from_i64(int64_t v) {
  return (void *)CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &v);
}

MOONBIT_FFI_EXPORT
int64_t objc2_cf_number_as_i64(void *n) {
  int64_t v = 0;
  if (n != 0) {
    CFNumberGetValue((CFNumberRef)n, kCFNumberSInt64Type, &v);
  }
  return v;
}

MOONBIT_FFI_EXPORT
void *objc2_cf_number_from_i32(int32_t v) {
  return (void *)CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt32Type, &v);
}

MOONBIT_FFI_EXPORT
void *objc2_cf_number_from_f64(double v) {
  return (void *)CFNumberCreate(kCFAllocatorDefault, kCFNumberFloat64Type, &v);
}

MOONBIT_FFI_EXPORT
double objc2_cf_number_as_f64(void *n) {
  double v = 0.0;
  if (n != 0) {
    CFNumberGetValue((CFNumberRef)n, kCFNumberFloat64Type, &v);
  }
  return v;
}

MOONBIT_FFI_EXPORT
void *objc2_cf_type_array_callbacks(void) {
  return (void *)&kCFTypeArrayCallBacks;
}

MOONBIT_FFI_EXPORT
void *objc2_cf_type_dictionary_key_callbacks(void) {
  return (void *)&kCFTypeDictionaryKeyCallBacks;
}

MOONBIT_FFI_EXPORT
void *objc2_cf_type_dictionary_value_callbacks(void) {
  return (void *)&kCFTypeDictionaryValueCallBacks;
}

MOONBIT_FFI_EXPORT
void *objc2_cf_boolean(int32_t v) {
  return (void *)(v ? kCFBooleanTrue : kCFBooleanFalse);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_cf_data_to_bytes(void *data) {
  if (data == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  CFDataRef d = (CFDataRef)data;
  CFIndex len = CFDataGetLength(d);
  if (len <= 0) {
    return moonbit_make_bytes_raw(0);
  }
  if (len > (CFIndex)INT32_MAX) {
    len = (CFIndex)INT32_MAX;
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)len);
  if (out == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  CFDataGetBytes(d, CFRangeMake(0, len), (UInt8 *)out);
  return out;
}

#include <CoreFoundation/CoreFoundation.h>
#include <stdint.h>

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

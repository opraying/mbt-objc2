#include <TargetConditionals.h>
#include <CoreFoundation/CoreFoundation.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdint.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX
#include <IOKit/IOKitLib.h>
#include <stdlib.h>
#include <string.h>

MOONBIT_FFI_EXPORT
uint32_t objc2_iokit_main_port_default(void) {
  return (uint32_t)kIOMainPortDefault;
}

MOONBIT_FFI_EXPORT
void *objc2_iokit_service_matching(void *name_cstr) {
  if (name_cstr == NULL) {
    return NULL;
  }
  int32_t len = Moonbit_array_length((moonbit_bytes_t)name_cstr);
  if (len <= 0) {
    return NULL;
  }
  size_t n = (size_t)len;
  const char *raw = (const char *)name_cstr;
  if (raw[n - 1] == '\0') {
    n--;
  }
  if (n == 0 || raw[0] == '\0') {
    return NULL;
  }
  char stack_buf[256];
  char *heap_buf = NULL;
  const char *cname = NULL;
  if (n + 1 <= sizeof(stack_buf)) {
    memcpy(stack_buf, raw, n);
    stack_buf[n] = '\0';
    cname = stack_buf;
  } else {
    heap_buf = (char *)malloc(n + 1);
    if (heap_buf == NULL) {
      return NULL;
    }
    memcpy(heap_buf, raw, n);
    heap_buf[n] = '\0';
    cname = heap_buf;
  }
  void *res = (void *)IOServiceMatching(cname);
  free(heap_buf);
  return res;
}

MOONBIT_FFI_EXPORT
uint32_t objc2_iokit_service_get_matching_service(uint32_t master_port,
                                                  void *matching) {
  if (matching == NULL) {
    return 0;
  }
  /* IOServiceGetMatchingService consumes one reference to `matching`. */
  CFRetain((CFTypeRef)matching);
  return (uint32_t)IOServiceGetMatchingService(
      (mach_port_t)master_port, (CFMutableDictionaryRef)matching);
}

MOONBIT_FFI_EXPORT
void *objc2_iokit_registry_entry_cf_property(uint32_t entry, void *key_cf) {
  if (entry == 0 || key_cf == NULL) {
    return NULL;
  }
  return (void *)IORegistryEntryCreateCFProperty(
      (io_registry_entry_t)entry, (CFStringRef)key_cf, kCFAllocatorDefault, 0);
}

MOONBIT_FFI_EXPORT
int32_t objc2_iokit_object_release(uint32_t obj) {
  return (int32_t)IOObjectRelease((io_object_t)obj);
}
#else
MOONBIT_FFI_EXPORT
uint32_t objc2_iokit_main_port_default(void) { return 0U; }

MOONBIT_FFI_EXPORT
void *objc2_iokit_service_matching(void *name_cstr) {
  (void)name_cstr;
  return NULL;
}

MOONBIT_FFI_EXPORT
uint32_t objc2_iokit_service_get_matching_service(uint32_t master_port,
                                                  void *matching) {
  (void)master_port;
  (void)matching;
  return 0U;
}

MOONBIT_FFI_EXPORT
void *objc2_iokit_registry_entry_cf_property(uint32_t entry, void *key_cf) {
  (void)entry;
  (void)key_cf;
  return NULL;
}

MOONBIT_FFI_EXPORT
int32_t objc2_iokit_object_release(uint32_t obj) {
  (void)obj;
  return -536870201; /* kIOReturnUnsupported */
}
#endif

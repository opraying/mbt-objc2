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

MOONBIT_FFI_EXPORT
uint32_t objc2_iokit_main_port_default(void) {
  return (uint32_t)kIOMainPortDefault;
}

MOONBIT_FFI_EXPORT
void *objc2_iokit_service_matching(void *name_cstr) {
  if (name_cstr == NULL) {
    return NULL;
  }
  return (void *)IOServiceMatching((const char *)name_cstr);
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

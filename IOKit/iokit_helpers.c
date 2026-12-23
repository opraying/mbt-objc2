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
#include <IOKit/ps/IOPSKeys.h>
#include <IOKit/ps/IOPowerSources.h>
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

/* The battery inside the machine: hundredths of a percent, plus 1 << 16 while
 * it charges, 1 << 17 when it is full, 1 << 18 while the machine is plugged
 * in. -1 without one. */
MOONBIT_FFI_EXPORT
int32_t objc2_iokit_internal_battery(void) {
  int32_t out = -1;
  CFTypeRef info = IOPSCopyPowerSourcesInfo();
  if (info == NULL) {
    return out;
  }
  CFArrayRef list = IOPSCopyPowerSourcesList(info);
  CFIndex n = list != NULL ? CFArrayGetCount(list) : 0;
  for (CFIndex i = 0; i < n && out < 0; i++) {
    CFDictionaryRef d =
        IOPSGetPowerSourceDescription(info, CFArrayGetValueAtIndex(list, i));
    if (d == NULL) {
      continue;
    }
    CFTypeRef type = CFDictionaryGetValue(d, CFSTR(kIOPSTypeKey));
    if (type == NULL || !CFEqual(type, CFSTR(kIOPSInternalBatteryType))) {
      continue;
    }
    CFNumberRef now = CFDictionaryGetValue(d, CFSTR(kIOPSCurrentCapacityKey));
    CFNumberRef max = CFDictionaryGetValue(d, CFSTR(kIOPSMaxCapacityKey));
    double a = 0.0, b = 0.0;
    if (now == NULL || max == NULL ||
        !CFNumberGetValue(now, kCFNumberDoubleType, &a) ||
        !CFNumberGetValue(max, kCFNumberDoubleType, &b) || b <= 0.0) {
      continue;
    }
    double level = a / b;
    level = level < 0.0 ? 0.0 : level > 1.0 ? 1.0 : level;
    out = (int32_t)(level * 10000.0 + 0.5);
    if (CFDictionaryGetValue(d, CFSTR(kIOPSIsChargingKey)) == kCFBooleanTrue) {
      out |= 1 << 16;
    }
    if (CFDictionaryGetValue(d, CFSTR(kIOPSIsChargedKey)) == kCFBooleanTrue) {
      out |= 1 << 17;
    }
    CFTypeRef from = CFDictionaryGetValue(d, CFSTR(kIOPSPowerSourceStateKey));
    if (from != NULL && CFEqual(from, CFSTR(kIOPSACPowerValue))) {
      out |= 1 << 18;
    }
  }
  if (list != NULL) {
    CFRelease(list);
  }
  CFRelease(info);
  return out;
}
#else
MOONBIT_FFI_EXPORT
int32_t objc2_iokit_internal_battery(void) { return -1; }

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
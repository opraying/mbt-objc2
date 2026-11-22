#include <TargetConditionals.h>
#include <errno.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <moonbit.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/sysctl.h>
#include <time.h>

#if TARGET_OS_OSX
#include <unistd.h>
#include <uuid/uuid.h>
#endif

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

static moonbit_bytes_t objc2_foundation_copy_bytes(const void *data, size_t n) {
  moonbit_bytes_t out = moonbit_make_bytes((int32_t)n, 0);
  if (out == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  if (n > 0 && data != NULL) {
    memcpy(out, data, n);
  }
  return out;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_foundation_sysctl_string(moonbit_bytes_t name_cstr,
                                               int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
  if (name_cstr == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  const char *name = (const char *)name_cstr;
  if (name[0] == '\0') {
    return moonbit_make_bytes(0, 0);
  }
  size_t len = 0;
  if (sysctlbyname(name, NULL, &len, NULL, 0) != 0 || len == 0) {
    return moonbit_make_bytes(0, 0);
  }
  char *buf = (char *)malloc(len + 1);
  if (buf == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  if (sysctlbyname(name, buf, &len, NULL, 0) != 0) {
    free(buf);
    return moonbit_make_bytes(0, 0);
  }
  buf[len] = '\0';
  size_t str_len = strnlen(buf, len);
  moonbit_bytes_t out = objc2_foundation_copy_bytes(buf, str_len);
  free(buf);
  if (out_ok != NULL) {
    *out_ok = 1;
  }
  return out;
}

MOONBIT_FFI_EXPORT
int32_t objc2_foundation_sysctl_int64(moonbit_bytes_t name_cstr,
                                      int64_t *out_val) {
  if (out_val != NULL) {
    *out_val = 0;
  }
  if (name_cstr == NULL || out_val == NULL) {
    return 0;
  }
  const char *name = (const char *)name_cstr;
  if (name[0] == '\0') {
    return 0;
  }
  size_t len = 0;
  if (sysctlbyname(name, NULL, &len, NULL, 0) != 0) {
    return 0;
  }
  if (len == sizeof(int64_t)) {
    int64_t v = 0;
    if (sysctlbyname(name, &v, &len, NULL, 0) != 0) {
      return 0;
    }
    *out_val = v;
    return 1;
  }
  if (len == sizeof(int32_t)) {
    int32_t v = 0;
    if (sysctlbyname(name, &v, &len, NULL, 0) != 0) {
      return 0;
    }
    *out_val = (int64_t)v;
    return 1;
  }
  return 0;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_foundation_host_uuid(int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
#if TARGET_OS_OSX
  uuid_t id;
  struct timespec wait = {1, 0};
  if (gethostuuid(id, &wait) != 0) {
    return moonbit_make_bytes(0, 0);
  }
  if (out_ok != NULL) {
    *out_ok = 1;
  }
  return objc2_foundation_copy_bytes(id, sizeof(uuid_t));
#else
  return moonbit_make_bytes(0, 0);
#endif
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_foundation_executable_path(int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
  uint32_t size = 0;
  _NSGetExecutablePath(NULL, &size);
  if (size == 0) {
    return moonbit_make_bytes(0, 0);
  }
  char *raw = (char *)malloc((size_t)size + 1);
  if (raw == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  if (_NSGetExecutablePath(raw, &size) != 0) {
    free(raw);
    return moonbit_make_bytes(0, 0);
  }
  raw[size] = '\0';
  char *resolved = realpath(raw, NULL);
  const char *src = resolved != NULL ? resolved : raw;
  moonbit_bytes_t out = objc2_foundation_copy_bytes(src, strlen(src));
  free(resolved);
  free(raw);
  if (out_ok != NULL) {
    *out_ok = 1;
  }
  return out;
}

MOONBIT_FFI_EXPORT
int32_t objc2_foundation_process_memory_rss_bytes(uint64_t *out_bytes) {
  if (out_bytes != NULL) {
    *out_bytes = 0;
  }
  if (out_bytes == NULL) {
    return 0;
  }
  struct mach_task_basic_info info;
  mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
  kern_return_t kr = task_info(mach_task_self(), MACH_TASK_BASIC_INFO,
                               (task_info_t)&info, &count);
  if (kr != KERN_SUCCESS) {
    return 0;
  }
  *out_bytes = (uint64_t)info.resident_size;
  return 1;
}

MOONBIT_FFI_EXPORT
uint64_t objc2_foundation_monotonic_nanos(void) {
  return (uint64_t)clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
}

MOONBIT_FFI_EXPORT
int32_t objc2_foundation_atomic_swap_files(moonbit_bytes_t path_a_cstr,
                                           moonbit_bytes_t path_b_cstr) {
  if (path_a_cstr == NULL || path_b_cstr == NULL) {
    return EINVAL;
  }
  const char *a = (const char *)path_a_cstr;
  const char *b = (const char *)path_b_cstr;
  if (a[0] == '\0' || b[0] == '\0') {
    return EINVAL;
  }
  if (renameatx_np(AT_FDCWD, a, AT_FDCWD, b, RENAME_SWAP) != 0) {
    return errno != 0 ? errno : EIO;
  }
  return 0;
}

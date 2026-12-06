#include <TargetConditionals.h>
#include <errno.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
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
  if (data == NULL || n == 0) {
    return moonbit_make_bytes_raw(0);
  }
  if (n > (size_t)INT32_MAX) {
    n = (size_t)INT32_MAX;
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)n);
  if (out == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  memcpy(out, data, n);
  return out;
}

static const char *objc2_foundation_cstr_copy(moonbit_bytes_t b,
                                              char *stack_buf, size_t stack_cap,
                                              char **heap_out) {
  *heap_out = NULL;
  if (b == NULL) {
    return NULL;
  }
  int32_t len = Moonbit_array_length(b);
  if (len <= 0) {
    return NULL;
  }
  size_t n = (size_t)len;
  const char *raw = (const char *)b;
  if (raw[n - 1] == '\0') {
    n--;
  }
  if (n == 0 || raw[0] == '\0') {
    return NULL;
  }
  if (n + 1 <= stack_cap) {
    memcpy(stack_buf, raw, n);
    stack_buf[n] = '\0';
    return stack_buf;
  }
  char *copy = (char *)malloc(n + 1);
  if (copy == NULL) {
    return NULL;
  }
  memcpy(copy, raw, n);
  copy[n] = '\0';
  *heap_out = copy;
  return copy;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_foundation_sysctl_string(moonbit_bytes_t name_cstr,
                                               int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
  char name_stack[256];
  char *name_heap = NULL;
  const char *name = objc2_foundation_cstr_copy(name_cstr, name_stack,
                                                sizeof(name_stack), &name_heap);
  if (name == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  size_t len = 0;
  if (sysctlbyname(name, NULL, &len, NULL, 0) != 0 || len == 0) {
    free(name_heap);
    return moonbit_make_bytes(0, 0);
  }
  char *buf = (char *)malloc(len + 1);
  if (buf == NULL) {
    free(name_heap);
    return moonbit_make_bytes(0, 0);
  }
  if (sysctlbyname(name, buf, &len, NULL, 0) != 0) {
    free(buf);
    free(name_heap);
    return moonbit_make_bytes(0, 0);
  }
  free(name_heap);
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
  if (out_val == NULL) {
    return 0;
  }
  char name_stack[256];
  char *name_heap = NULL;
  const char *name = objc2_foundation_cstr_copy(name_cstr, name_stack,
                                                sizeof(name_stack), &name_heap);
  if (name == NULL) {
    return 0;
  }
  size_t len = 0;
  if (sysctlbyname(name, NULL, &len, NULL, 0) != 0) {
    free(name_heap);
    return 0;
  }
  if (len == sizeof(int64_t)) {
    int64_t v = 0;
    int rc = sysctlbyname(name, &v, &len, NULL, 0);
    free(name_heap);
    if (rc != 0) {
      return 0;
    }
    *out_val = v;
    return 1;
  }
  if (len == sizeof(int32_t)) {
    int32_t v = 0;
    int rc = sysctlbyname(name, &v, &len, NULL, 0);
    free(name_heap);
    if (rc != 0) {
      return 0;
    }
    *out_val = (int64_t)v;
    return 1;
  }
  free(name_heap);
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
  int rc;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    rc = gethostuuid(id, &wait);
  }
  if (rc != 0) {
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
  char a_stack[512];
  char b_stack[512];
  char *a_heap = NULL;
  char *b_heap = NULL;
  const char *a = objc2_foundation_cstr_copy(path_a_cstr, a_stack,
                                             sizeof(a_stack), &a_heap);
  const char *b = objc2_foundation_cstr_copy(path_b_cstr, b_stack,
                                             sizeof(b_stack), &b_heap);
  if (a == NULL || b == NULL) {
    free(a_heap);
    free(b_heap);
    return EINVAL;
  }
  int err = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    errno = 0;
    if (renameatx_np(AT_FDCWD, a, AT_FDCWD, b, RENAME_SWAP) != 0) {
      err = errno != 0 ? errno : EIO;
    }
  }
  free(a_heap);
  free(b_heap);
  return (int32_t)err;
}

MOONBIT_FFI_EXPORT
int32_t objc2_foundation_host_cpu_ticks(uint64_t *out_user,
                                        uint64_t *out_system,
                                        uint64_t *out_idle,
                                        uint64_t *out_nice) {
  if (out_user != NULL) *out_user = 0;
  if (out_system != NULL) *out_system = 0;
  if (out_idle != NULL) *out_idle = 0;
  if (out_nice != NULL) *out_nice = 0;
  if (out_user == NULL || out_system == NULL || out_idle == NULL ||
      out_nice == NULL) {
    return 0;
  }
  mach_port_t host = mach_host_self();
  if (host == MACH_PORT_NULL) {
    return 0;
  }
  host_cpu_load_info_data_t cpu;
  mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
  kern_return_t kr = host_statistics(host, HOST_CPU_LOAD_INFO,
                                     (host_info_t)&cpu, &count);
  mach_port_deallocate(mach_task_self(), host);
  if (kr != KERN_SUCCESS) {
    return 0;
  }
  *out_user = (uint64_t)cpu.cpu_ticks[CPU_STATE_USER];
  *out_system = (uint64_t)cpu.cpu_ticks[CPU_STATE_SYSTEM];
  *out_idle = (uint64_t)cpu.cpu_ticks[CPU_STATE_IDLE];
  *out_nice = (uint64_t)cpu.cpu_ticks[CPU_STATE_NICE];
  return 1;
}

static uint64_t objc2_time_value_nanos(time_value_t tv) {
  uint64_t sec = tv.seconds > 0 ? (uint64_t)tv.seconds : 0ULL;
  uint64_t usec = tv.microseconds > 0 ? (uint64_t)tv.microseconds : 0ULL;
  return sec * 1000000000ULL + usec * 1000ULL;
}

MOONBIT_FFI_EXPORT
int32_t objc2_foundation_process_cpu_time_nanos(uint64_t *out_nanos) {
  if (out_nanos != NULL) {
    *out_nanos = 0;
  }
  if (out_nanos == NULL) {
    return 0;
  }
  struct mach_task_basic_info tb;
  mach_msg_type_number_t tb_count = MACH_TASK_BASIC_INFO_COUNT;
  kern_return_t kr1 = task_info(mach_task_self(), MACH_TASK_BASIC_INFO,
                                (task_info_t)&tb, &tb_count);
  struct task_thread_times_info tt;
  mach_msg_type_number_t tt_count = TASK_THREAD_TIMES_INFO_COUNT;
  kern_return_t kr2 = task_info(mach_task_self(), TASK_THREAD_TIMES_INFO,
                                (task_info_t)&tt, &tt_count);
  if (kr1 != KERN_SUCCESS || kr2 != KERN_SUCCESS) {
    return 0;
  }
  *out_nanos = objc2_time_value_nanos(tb.user_time) +
               objc2_time_value_nanos(tb.system_time) +
               objc2_time_value_nanos(tt.user_time) +
               objc2_time_value_nanos(tt.system_time);
  return 1;
}

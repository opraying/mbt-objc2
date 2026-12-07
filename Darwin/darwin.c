#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <mach/mach_host.h>
#include <mach/task_info.h>
#include <pthread.h>
#include <stdio.h>
#include <sys/sysctl.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
#endif

static moonbit_bytes_t objc2_darwin_copy_bytes(const void *data, size_t len) {
  if (data == NULL || len == 0) {
    return moonbit_make_bytes_raw(0);
  }
  if (len > (size_t)INT32_MAX) {
    len = (size_t)INT32_MAX;
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)len);
  if (out == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  memcpy(out, data, len);
  return out;
}

static const char *objc2_darwin_cstr_buf(moonbit_bytes_t b, char *stack_buf,
                                         size_t stack_cap, char **heap_out) {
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
    return raw;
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

static const char *objc2_darwin_cstr_copy(moonbit_bytes_t b, char *stack_buf,
                                          size_t stack_cap, char **heap_out) {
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

#if defined(__APPLE__)

static int objc2_darwin_sysctl_fetch(const char *cname, uint8_t **out_buf,
                                     size_t *out_len) {
  *out_buf = NULL;
  *out_len = 0;
  if (cname == NULL || cname[0] == '\0') {
    return 0;
  }
  for (int attempt = 0; attempt < 4; attempt++) {
    size_t size = 0;
    if (sysctlbyname(cname, NULL, &size, NULL, 0) != 0) {
      return 0;
    }
    size_t alloc_size = size > 0 ? size : 1;
    uint8_t *buf = (uint8_t *)malloc(alloc_size);
    if (buf == NULL) {
      return 0;
    }
    if (sysctlbyname(cname, buf, &size, NULL, 0) == 0) {
      *out_buf = buf;
      *out_len = size;
      return 1;
    }
    int err = errno;
    free(buf);
    if (err != ENOMEM) {
      return 0;
    }
  }
  return 0;
}

#endif

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_darwin_sysctl_string(moonbit_bytes_t name,
                                           int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
#if defined(__APPLE__)
  char stack_name[256];
  char *heap_name = NULL;
  const char *cname =
      objc2_darwin_cstr_buf(name, stack_name, sizeof(stack_name), &heap_name);
  if (cname == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  uint8_t *buf = NULL;
  size_t len = 0;
  int ok = objc2_darwin_sysctl_fetch(cname, &buf, &len);
  free(heap_name);
  if (!ok) {
    return moonbit_make_bytes(0, 0);
  }
  while (len > 0 && buf[len - 1] == '\0') {
    len--;
  }
  moonbit_bytes_t out = objc2_darwin_copy_bytes(buf, len);
  free(buf);
  if (out_ok != NULL) {
    *out_ok = 1;
  }
  return out;
#else
  (void)name;
  return moonbit_make_bytes(0, 0);
#endif
}

MOONBIT_FFI_EXPORT
int64_t objc2_darwin_sysctl_i64(moonbit_bytes_t name, int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
#if defined(__APPLE__)
  char stack_name[256];
  char *heap_name = NULL;
  const char *cname =
      objc2_darwin_cstr_buf(name, stack_name, sizeof(stack_name), &heap_name);
  if (cname == NULL || cname[0] == '\0') {
    free(heap_name);
    return 0;
  }
  uint8_t buf[8];
  size_t size = sizeof(buf);
  int rc = sysctlbyname(cname, buf, &size, NULL, 0);
  free(heap_name);
  if (rc != 0) {
    return 0;
  }
  if (size == sizeof(int64_t)) {
    int64_t v64 = 0;
    memcpy(&v64, buf, sizeof(int64_t));
    if (out_ok != NULL) {
      *out_ok = 1;
    }
    return v64;
  }
  if (size == sizeof(int32_t)) {
    int32_t v32 = 0;
    memcpy(&v32, buf, sizeof(int32_t));
    if (out_ok != NULL) {
      *out_ok = 1;
    }
    return (int64_t)v32;
  }
  return 0;
#else
  (void)name;
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_darwin_sysctl_bytes(moonbit_bytes_t name,
                                          int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
#if defined(__APPLE__)
  char stack_name[256];
  char *heap_name = NULL;
  const char *cname =
      objc2_darwin_cstr_buf(name, stack_name, sizeof(stack_name), &heap_name);
  if (cname == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  uint8_t *buf = NULL;
  size_t len = 0;
  int ok = objc2_darwin_sysctl_fetch(cname, &buf, &len);
  free(heap_name);
  if (!ok) {
    return moonbit_make_bytes(0, 0);
  }
  moonbit_bytes_t out = objc2_darwin_copy_bytes(buf, len);
  free(buf);
  if (out_ok != NULL) {
    *out_ok = 1;
  }
  return out;
#else
  (void)name;
  return moonbit_make_bytes(0, 0);
#endif
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_darwin_host_uuid(int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
#if defined(__APPLE__) && !TARGET_OS_IPHONE
  uuid_t uuid;
  struct timespec wait = {0, 0};
  if (gethostuuid(uuid, &wait) == 0) {
    moonbit_bytes_t out = objc2_darwin_copy_bytes(uuid, 16);
    if (out_ok != NULL) {
      *out_ok = 1;
    }
    return out;
  }
#endif
  return moonbit_make_bytes(0, 0);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_darwin_host_name(int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
#if defined(__APPLE__)
  char buf[1024];
  if (gethostname(buf, sizeof(buf)) == 0) {
    buf[sizeof(buf) - 1] = '\0';
    moonbit_bytes_t out = objc2_darwin_copy_bytes(buf, strlen(buf));
    if (out_ok != NULL) {
      *out_ok = 1;
    }
    return out;
  }
#endif
  return moonbit_make_bytes(0, 0);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_darwin_executable_path(int32_t *out_ok) {
  if (out_ok != NULL) {
    *out_ok = 0;
  }
#if defined(__APPLE__)
  char stack_buf[1024];
  uint32_t size = (uint32_t)sizeof(stack_buf);
  if (_NSGetExecutablePath(stack_buf, &size) == 0) {
    stack_buf[sizeof(stack_buf) - 1] = '\0';
    moonbit_bytes_t out = objc2_darwin_copy_bytes(stack_buf, strlen(stack_buf));
    if (out_ok != NULL) {
      *out_ok = 1;
    }
    return out;
  }
  for (int attempt = 0; attempt < 4 && size > 0; attempt++) {
    uint32_t req = size;
    char *heap_buf = (char *)malloc((size_t)req + 1);
    if (heap_buf == NULL) {
      return moonbit_make_bytes(0, 0);
    }
    if (_NSGetExecutablePath(heap_buf, &size) == 0) {
      heap_buf[req] = '\0';
      moonbit_bytes_t out = objc2_darwin_copy_bytes(heap_buf, strlen(heap_buf));
      free(heap_buf);
      if (out_ok != NULL) {
        *out_ok = 1;
      }
      return out;
    }
    free(heap_buf);
  }
#endif
  return moonbit_make_bytes(0, 0);
}

MOONBIT_FFI_EXPORT
uint64_t objc2_darwin_uptime_ns(void) {
#if defined(__APPLE__)
  return clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
#else
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
int32_t objc2_darwin_cpu_load_ticks(uint64_t *out4) {
  if (out4 == NULL || Moonbit_array_length(out4) < 4) {
    return 0;
  }
#if defined(__APPLE__)
  host_cpu_load_info_data_t info;
  mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
  mach_port_t host = mach_host_self();
  kern_return_t kr = host_statistics(host, HOST_CPU_LOAD_INFO,
                                     (host_info_t)&info, &count);
  mach_port_deallocate(mach_task_self(), host);
  if (kr == KERN_SUCCESS) {
    out4[0] = (uint64_t)info.cpu_ticks[CPU_STATE_USER];
    out4[1] = (uint64_t)info.cpu_ticks[CPU_STATE_SYSTEM];
    out4[2] = (uint64_t)info.cpu_ticks[CPU_STATE_IDLE];
    out4[3] = (uint64_t)info.cpu_ticks[CPU_STATE_NICE];
    return 1;
  }
#endif
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_darwin_task_memory_bytes(uint64_t *out2) {
  if (out2 == NULL || Moonbit_array_length(out2) < 2) {
    return 0;
  }
#if defined(__APPLE__)
  task_vm_info_data_t vm_info;
  mach_msg_type_number_t vm_count = TASK_VM_INFO_COUNT;
  if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vm_info,
                &vm_count) == KERN_SUCCESS) {
    uint64_t phys = (uint64_t)vm_info.phys_footprint;
    if (phys == 0) {
      phys = (uint64_t)vm_info.resident_size;
    }
    out2[0] = phys;
    out2[1] = (uint64_t)vm_info.virtual_size;
    return 1;
  }
  mach_task_basic_info_data_t basic_info;
  mach_msg_type_number_t basic_count = MACH_TASK_BASIC_INFO_COUNT;
  if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO,
                (task_info_t)&basic_info, &basic_count) == KERN_SUCCESS) {
    out2[0] = (uint64_t)basic_info.resident_size;
    out2[1] = (uint64_t)basic_info.virtual_size;
    return 1;
  }
#endif
  return 0;
}

#if defined(__APPLE__)
typedef int (*objc2_thread_selfcounts_fn)(int type, void *buf, size_t nbytes);
static pthread_once_t g_thread_selfcounts_once = PTHREAD_ONCE_INIT;
static objc2_thread_selfcounts_fn g_thread_selfcounts_fn = NULL;

static void objc2_darwin_init_thread_selfcounts(void) {
  void *sym = dlsym(RTLD_DEFAULT, "thread_selfcounts");
  if (sym != NULL) {
    memcpy(&g_thread_selfcounts_fn, &sym, sizeof(g_thread_selfcounts_fn));
  }
}
#endif

MOONBIT_FFI_EXPORT
int32_t objc2_darwin_thread_self_instructions(uint64_t *out2) {
  if (out2 == NULL || Moonbit_array_length(out2) < 2) {
    return 0;
  }
  out2[0] = 0;
  out2[1] = 0;
#if defined(__APPLE__)
  pthread_once(&g_thread_selfcounts_once, objc2_darwin_init_thread_selfcounts);
  if (g_thread_selfcounts_fn == NULL) {
    return 0;
  }
  uint64_t counts[2] = {0, 0};
  /* THSC_CPI == 1: {instructions, cycles} for the calling thread. */
  if (g_thread_selfcounts_fn(1, counts, sizeof(counts)) == 0) {
    out2[0] = counts[0];
    out2[1] = counts[1];
    return 1;
  }
#endif
  return 0;
}

MOONBIT_FFI_EXPORT
uint64_t objc2_darwin_task_phys_footprint_bytes(void) {
#if defined(__APPLE__)
  task_vm_info_data_t vm_info;
  mach_msg_type_number_t vm_count = TASK_VM_INFO_COUNT;
  if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vm_info,
                &vm_count) == KERN_SUCCESS) {
    return (uint64_t)vm_info.phys_footprint;
  }
#endif
  return 0;
}

#if defined(__APPLE__)
static int32_t objc2_darwin_renameatx_impl(moonbit_bytes_t from_b,
                                           moonbit_bytes_t to_b,
                                           unsigned int flags) {
  char from_stack[512];
  char to_stack[512];
  char *from_heap = NULL;
  char *to_heap = NULL;
  const char *c_from =
      objc2_darwin_cstr_copy(from_b, from_stack, sizeof(from_stack), &from_heap);
  const char *c_to =
      objc2_darwin_cstr_copy(to_b, to_stack, sizeof(to_stack), &to_heap);
  if (c_from == NULL || c_to == NULL) {
    free(from_heap);
    free(to_heap);
    return EINVAL;
  }
  int err = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    errno = 0;
    int rc = renameatx_np(AT_FDCWD, c_from, AT_FDCWD, c_to, flags);
    err = rc == 0 ? 0 : (errno != 0 ? errno : EIO);
  }
  free(from_heap);
  free(to_heap);
  return (int32_t)err;
}
#endif

MOONBIT_FFI_EXPORT
int32_t objc2_darwin_rename_swap(moonbit_bytes_t from, moonbit_bytes_t to) {
#if defined(__APPLE__)
  return objc2_darwin_renameatx_impl(from, to, RENAME_SWAP);
#else
  (void)from;
  (void)to;
  return 78; /* ENOSYS */
#endif
}

MOONBIT_FFI_EXPORT
int32_t objc2_darwin_rename_excl(moonbit_bytes_t from, moonbit_bytes_t to) {
#if defined(__APPLE__)
  return objc2_darwin_renameatx_impl(from, to, RENAME_EXCL);
#else
  (void)from;
  (void)to;
  return 78; /* ENOSYS */
#endif
}

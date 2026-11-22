#import <Foundation/Foundation.h>
#include <dispatch/dispatch.h>
#include <moonbit.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

static qos_class_t objc2_dispatch_qos_class(int64_t qos) {
  switch (qos) {
  case 0:
    return QOS_CLASS_USER_INTERACTIVE;
  case 1:
    return QOS_CLASS_USER_INITIATED;
  case 2:
    return QOS_CLASS_DEFAULT;
  case 3:
    return QOS_CLASS_UTILITY;
  case 4:
    return QOS_CLASS_BACKGROUND;
  default:
    return QOS_CLASS_DEFAULT;
  }
}

static char *objc2_dispatch_bytes_to_cstr(moonbit_bytes_t bytes) {
  int32_t n = bytes != NULL ? (int32_t)Moonbit_array_length(bytes) : 0;
  char *out = (char *)malloc((size_t)n + 1);
  if (out == NULL) {
    return NULL;
  }
  if (n > 0) {
    memcpy(out, bytes, (size_t)n);
  }
  out[n] = '\0';
  return out;
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_main_queue(void) {
  dispatch_queue_t q = dispatch_get_main_queue();
  return objc2_wrap_returned((id)q, OBJC2_FAMILY_OTHER);
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_global_queue(int64_t qos) {
  dispatch_queue_t q =
      dispatch_get_global_queue((intptr_t)objc2_dispatch_qos_class(qos), 0);
  return objc2_wrap_returned((id)q, OBJC2_FAMILY_OTHER);
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_queue_create(moonbit_bytes_t label, int32_t concurrent,
                                 int64_t qos) {
  char *cstr = objc2_dispatch_bytes_to_cstr(label);
  if (cstr == NULL) {
    return NULL;
  }
  dispatch_queue_attr_t base =
      concurrent != 0 ? DISPATCH_QUEUE_CONCURRENT : DISPATCH_QUEUE_SERIAL;
  dispatch_queue_attr_t attr = dispatch_queue_attr_make_with_qos_class(
      base, objc2_dispatch_qos_class(qos), 0);
  dispatch_queue_t q = dispatch_queue_create(cstr, attr);
  free(cstr);
  return objc2_wrap_returned((id)q, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_queue_label(void *queue) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  if (q == nil) {
    return objc2_cstr_to_bytes("");
  }
  const char *lbl = dispatch_queue_get_label(q);
  return objc2_cstr_to_bytes(lbl != NULL ? lbl : "");
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_async_block(void *queue, void *block) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  dispatch_block_t b = (dispatch_block_t)objc2_unwrap(block);
  if (q == nil || b == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_async(q, b);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_sync_block(void *queue, void *block) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  dispatch_block_t b = (dispatch_block_t)objc2_unwrap(block);
  if (q == nil || b == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_sync(q, b);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_barrier_async_block(void *queue, void *block) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  dispatch_block_t b = (dispatch_block_t)objc2_unwrap(block);
  if (q == nil || b == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_barrier_async(q, b);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_after_ns_block(void *queue, int64_t delay_ns, void *block) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  dispatch_block_t b = (dispatch_block_t)objc2_unwrap(block);
  if (q == nil || b == nil) {
    return;
  }
  int64_t clamped = delay_ns < 0 ? 0 : delay_ns;
  dispatch_time_t when = dispatch_time(DISPATCH_TIME_NOW, clamped);
  OBJC2_TRY
  dispatch_after(when, q, b);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_group_create(void) {
  dispatch_group_t g = dispatch_group_create();
  return objc2_wrap_returned((id)g, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_group_enter(void *group) {
  dispatch_group_t g = (dispatch_group_t)objc2_unwrap(group);
  if (g == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_group_enter(g);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_group_leave(void *group) {
  dispatch_group_t g = (dispatch_group_t)objc2_unwrap(group);
  if (g == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_group_leave(g);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_group_async_block(void *group, void *queue, void *block) {
  dispatch_group_t g = (dispatch_group_t)objc2_unwrap(group);
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  dispatch_block_t b = (dispatch_block_t)objc2_unwrap(block);
  if (g == nil || q == nil || b == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_group_async(g, q, b);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_group_notify_block(void *group, void *queue, void *block) {
  dispatch_group_t g = (dispatch_group_t)objc2_unwrap(group);
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  dispatch_block_t b = (dispatch_block_t)objc2_unwrap(block);
  if (g == nil || q == nil || b == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_group_notify(g, q, b);
  OBJC2_END_CATCH_VOID
}
/* ---------------------------------------------------------------- sources */
/* Dispatch sources (`DispatchSource` in source.mbt). Handlers are MoonBit
 * Blocks (`block_void`), whose invoke takes the MoonBit lock itself, so the
 * pure-C blocks here never touch the MoonBit heap. */

#include <fcntl.h>
#include <unistd.h>

MOONBIT_FFI_EXPORT
void *objc2_dispatch_source_timer_create(void *queue, int64_t interval_ns,
                                         int64_t leeway_ns) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  if (q == nil) {
    return NULL;
  }
  int64_t interval = interval_ns <= 0 ? 1 : interval_ns;
  uint64_t leeway = leeway_ns < 0 ? 0 : (uint64_t)leeway_ns;
  dispatch_source_t s =
      dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, q);
  if (s == NULL) {
    return NULL;
  }
  dispatch_source_set_timer(s, dispatch_time(DISPATCH_TIME_NOW, interval),
                            (uint64_t)interval, leeway);
  return objc2_wrap_returned((id)s, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_source_vnode_create(int32_t fd, uint64_t mask,
                                         void *queue) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  if (q == nil || fd < 0) {
    return NULL;
  }
  dispatch_source_t s = dispatch_source_create(
      DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, (uintptr_t)mask, q);
  if (s == NULL) {
    return NULL;
  }
  /* Default cancel handler: the source owns `fd`. */
  int fd_copy = (int)fd;
  dispatch_source_set_cancel_handler(s, ^{
    close(fd_copy);
  });
  return objc2_wrap_returned((id)s, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
int32_t objc2_dispatch_open_evtonly(moonbit_bytes_t path) {
  char *cstr = objc2_dispatch_bytes_to_cstr(path);
  if (cstr == NULL) {
    return -1;
  }
  int fd = open(cstr, O_EVTONLY);
  free(cstr);
  return (int32_t)fd;
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_close_fd(int32_t fd) {
  if (fd >= 0) {
    close((int)fd);
  }
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_source_set_event_handler(void *source, void *block) {
  dispatch_source_t s = (dispatch_source_t)objc2_unwrap(source);
  dispatch_block_t b = (dispatch_block_t)objc2_unwrap(block);
  if (s == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_source_set_event_handler(s, b);
  OBJC2_END_CATCH_VOID
}

/* `block` may be nil. `fd >= 0` is closed after it runs. */
MOONBIT_FFI_EXPORT
void objc2_dispatch_source_set_cancel_handler(void *source, void *block,
                                              int32_t fd) {
  dispatch_source_t s = (dispatch_source_t)objc2_unwrap(source);
  dispatch_block_t user = (dispatch_block_t)objc2_unwrap(block);
  if (s == nil) {
    return;
  }
  int fd_copy = (int)fd;
  OBJC2_TRY
  /* The literal captures `user`; the copy dispatch makes retains it. */
  dispatch_source_set_cancel_handler(s, ^{
    if (user != nil) {
      user();
    }
    if (fd_copy >= 0) {
      close(fd_copy);
    }
  });
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_source_resume(void *source) {
  dispatch_object_t s = (dispatch_object_t)objc2_unwrap(source);
  if (s == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_resume(s);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_source_suspend(void *source) {
  dispatch_object_t s = (dispatch_object_t)objc2_unwrap(source);
  if (s == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_suspend(s);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_source_cancel(void *source) {
  dispatch_source_t s = (dispatch_source_t)objc2_unwrap(source);
  if (s == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_source_cancel(s);
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int32_t objc2_dispatch_source_testcancel(void *source) {
  dispatch_source_t s = (dispatch_source_t)objc2_unwrap(source);
  if (s == nil) {
    return 1;
  }
  return dispatch_source_testcancel(s) != 0 ? 1 : 0;
}

MOONBIT_FFI_EXPORT
uint64_t objc2_dispatch_source_get_data(void *source) {
  dispatch_source_t s = (dispatch_source_t)objc2_unwrap(source);
  if (s == nil) {
    return 0;
  }
  return (uint64_t)dispatch_source_get_data(s);
}

/* dispatch_data_t <-> MoonBit bytes (DispatchData). */
MOONBIT_FFI_EXPORT
void *objc2_dispatch_data_create(moonbit_bytes_t bytes) {
  int32_t n = bytes != NULL ? (int32_t)Moonbit_array_length(bytes) : 0;
  /* DISPATCH_DATA_DESTRUCTOR_DEFAULT copies the buffer. */
  dispatch_data_t d = dispatch_data_create(n > 0 ? bytes : NULL, (size_t)n,
                                           NULL,
                                           DISPATCH_DATA_DESTRUCTOR_DEFAULT);
  return objc2_wrap_returned((id)d, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_data_empty(void) {
  return objc2_wrap_returned((id)dispatch_data_empty, OBJC2_FAMILY_OTHER);
}

MOONBIT_FFI_EXPORT
int64_t objc2_dispatch_data_size(void *wrapper) {
  dispatch_data_t d = (dispatch_data_t)objc2_unwrap(wrapper);
  return d != NULL ? (int64_t)dispatch_data_get_size(d) : 0;
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_data_copy(void *wrapper, moonbit_bytes_t out) {
  dispatch_data_t d = (dispatch_data_t)objc2_unwrap(wrapper);
  size_t cap = out != NULL ? (size_t)Moonbit_array_length(out) : 0;
  if (d == NULL || cap == 0) {
    return;
  }
  dispatch_data_apply(d, ^bool(dispatch_data_t region, size_t offset,
                               const void *buf, size_t size) {
    (void)region;
    if (offset >= cap) {
      return false;
    }
    size_t n = offset + size > cap ? cap - offset : size;
    memcpy(out + offset, buf, n);
    return true;
  });
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_data_concat(void *a, void *b) {
  dispatch_data_t x = (dispatch_data_t)objc2_unwrap(a);
  dispatch_data_t y = (dispatch_data_t)objc2_unwrap(b);
  dispatch_data_t d = dispatch_data_create_concat(x, y);
  return objc2_wrap_returned((id)d, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_data_subrange(void *a, int64_t offset, int64_t length) {
  dispatch_data_t x = (dispatch_data_t)objc2_unwrap(a);
  size_t n = dispatch_data_get_size(x);
  size_t off = offset < 0 ? 0 : (size_t)offset;
  if (off > n) {
    off = n;
  }
  size_t len = length < 0 ? 0 : (size_t)length;
  if (len > n - off) {
    len = n - off;
  }
  dispatch_data_t d = dispatch_data_create_subrange(x, off, len);
  return objc2_wrap_returned((id)d, OBJC2_FAMILY_ALLOC);
}

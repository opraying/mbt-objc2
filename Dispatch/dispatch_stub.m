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
void objc2_dispatch_barrier_sync_block(void *queue, void *block) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  dispatch_block_t b = (dispatch_block_t)objc2_unwrap(block);
  if (q == nil || b == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_barrier_sync(q, b);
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
void *objc2_dispatch_data_create_slice(moonbit_bytes_t bytes, int32_t offset,
                                       int32_t len) {
  int32_t total = bytes != NULL ? (int32_t)Moonbit_array_length(bytes) : 0;
  size_t n = (bytes != NULL && offset >= 0 && len > 0 &&
              offset <= total && len <= total - offset)
                 ? (size_t)len
                 : 0;
  const void *ptr = n > 0 ? (const uint8_t *)bytes + offset : NULL;
  dispatch_data_t d = dispatch_data_create(ptr, n, NULL,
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
moonbit_bytes_t objc2_dispatch_data_to_bytes(void *wrapper) {
  dispatch_data_t d = (dispatch_data_t)objc2_unwrap(wrapper);
  if (d == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  size_t total = dispatch_data_get_size(d);
  if (total == 0) {
    return moonbit_make_bytes_raw(0);
  }
  if (total > (size_t)INT32_MAX) {
    total = (size_t)INT32_MAX;
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)total);
  if (out == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  dispatch_data_apply(d, ^bool(dispatch_data_t region, size_t offset,
                               const void *buf, size_t size) {
    (void)region;
    if (offset >= total) {
      return false;
    }
    size_t n = offset + size > total ? total - offset : size;
    memcpy(out + offset, buf, n);
    return true;
  });
  return out;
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
  if (x == NULL || y == NULL) {
    return objc2_wrap_returned((id)dispatch_data_empty, OBJC2_FAMILY_OTHER);
  }
  dispatch_data_t d = dispatch_data_create_concat(x, y);
  return objc2_wrap_returned((id)d, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_data_subrange(void *a, int64_t offset, int64_t length) {
  dispatch_data_t x = (dispatch_data_t)objc2_unwrap(a);
  if (x == NULL) {
    return objc2_wrap_returned((id)dispatch_data_empty, OBJC2_FAMILY_OTHER);
  }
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
/* ------------------------------------------------------------- semaphores */

MOONBIT_FFI_EXPORT
void *objc2_dispatch_semaphore_create(int64_t value) {
  if (value < 0) {
    return NULL;
  }
  dispatch_semaphore_t s = dispatch_semaphore_create((intptr_t)value);
  return objc2_wrap_returned((id)s, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
int64_t objc2_dispatch_semaphore_signal(void *sem) {
  dispatch_semaphore_t s = (dispatch_semaphore_t)objc2_unwrap(sem);
  if (s == nil) {
    return 0;
  }
  return (int64_t)dispatch_semaphore_signal(s);
}

/* Blocks: the MoonBit lock is released while waiting so the thread that
 * will signal (often running a MoonBit handler) can make progress.
 * `timeout_ns < 0`: forever. 0 = acquired, non-zero = timed out. */
MOONBIT_FFI_EXPORT
int64_t objc2_dispatch_semaphore_wait(void *sem, int64_t timeout_ns) {
  dispatch_semaphore_t s = (dispatch_semaphore_t)objc2_unwrap(sem);
  if (s == nil) {
    return -1;
  }
  dispatch_time_t when = timeout_ns < 0
                             ? DISPATCH_TIME_FOREVER
                             : dispatch_time(DISPATCH_TIME_NOW, timeout_ns);
  [(id)s retain];
  long r;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    r = dispatch_semaphore_wait(s, when);
  }
  [(id)s release];
  return (int64_t)r;
}

/* -------------------------------------------------------------------- I/O */
/* MoonBit handlers are `block_i64_id` / `block_i64` Blocks (their invoke
 * takes the MoonBit lock); the C blocks here only adapt the signature:
 * (done, data, error) -> (error << 1 | done, data). */

static dispatch_io_handler_t objc2_dispatch_io_adapt(void *handler) {
  void (^user)(int64_t, id) = (void (^)(int64_t, id))objc2_unwrap(handler);
  if (user == nil) {
    return nil;
  }
  return [[^(bool done, dispatch_data_t data, int error) {
    user(((int64_t)error << 1) | (done ? 1 : 0), (id)data);
  } copy] autorelease];
}

static void (^objc2_dispatch_io_cleanup(void *cleanup))(int) {
  void (^user)(int64_t) = (void (^)(int64_t))objc2_unwrap(cleanup);
  return [[^(int error) {
    if (user != nil) {
      user((int64_t)error);
    }
  } copy] autorelease];
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_io_create(int32_t kind, int32_t fd, void *queue,
                               void *cleanup) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  if (q == nil || fd < 0) {
    return NULL;
  }
  dispatch_io_t ch = NULL;
  @autoreleasepool {
    void (^cleanup_blk)(int) = objc2_dispatch_io_cleanup(cleanup);
    {
      OBJC2_GIL_RELEASE_SCOPE;
      ch = dispatch_io_create(
          kind == 1 ? DISPATCH_IO_RANDOM : DISPATCH_IO_STREAM,
          (dispatch_fd_t)fd, q, cleanup_blk);
    }
  }
  return ch == NULL ? NULL : objc2_wrap_returned((id)ch, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void *objc2_dispatch_io_create_with_path(int32_t kind, moonbit_bytes_t path,
                                         int32_t oflag, int32_t mode,
                                         void *queue, void *cleanup) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  char *cpath = objc2_dispatch_bytes_to_cstr(path);
  if (q == nil || cpath == NULL) {
    free(cpath);
    return NULL;
  }
  dispatch_io_t ch = NULL;
  @autoreleasepool {
    void (^cleanup_blk)(int) = objc2_dispatch_io_cleanup(cleanup);
    {
      OBJC2_GIL_RELEASE_SCOPE;
      ch = dispatch_io_create_with_path(
          kind == 1 ? DISPATCH_IO_RANDOM : DISPATCH_IO_STREAM, cpath,
          (int)oflag, (mode_t)mode, q, cleanup_blk);
    }
  }
  free(cpath);
  return ch == NULL ? NULL : objc2_wrap_returned((id)ch, OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_io_read(void *channel, int64_t offset, int64_t length,
                            void *queue, void *handler) {
  dispatch_io_t ch = (dispatch_io_t)objc2_unwrap(channel);
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  if (ch == nil || q == nil) {
    return;
  }
  @autoreleasepool {
    dispatch_io_handler_t h = objc2_dispatch_io_adapt(handler);
    if (h != nil) {
      dispatch_io_read(ch, (off_t)offset,
                       length < 0 ? SIZE_MAX : (size_t)length, q, h);
    }
  }
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_io_write(void *channel, int64_t offset, void *data,
                             void *queue, void *handler) {
  dispatch_io_t ch = (dispatch_io_t)objc2_unwrap(channel);
  dispatch_data_t d = (dispatch_data_t)objc2_unwrap(data);
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  if (ch == nil || d == nil || q == nil) {
    return;
  }
  @autoreleasepool {
    dispatch_io_handler_t h = objc2_dispatch_io_adapt(handler);
    if (h != nil) {
      dispatch_io_write(ch, (off_t)offset, d, q, h);
    }
  }
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_io_close(void *channel, int32_t stop) {
  dispatch_io_t ch = (dispatch_io_t)objc2_unwrap(channel);
  if (ch != nil) {
    dispatch_io_close(ch, stop != 0 ? DISPATCH_IO_STOP : 0);
  }
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_io_set_water(void *channel, int32_t high, int64_t bytes) {
  dispatch_io_t ch = (dispatch_io_t)objc2_unwrap(channel);
  if (ch == nil) {
    return;
  }
  size_t n = bytes < 0 ? SIZE_MAX : (size_t)bytes;
  if (high != 0) {
    dispatch_io_set_high_water(ch, n);
  } else {
    dispatch_io_set_low_water(ch, n);
  }
}

MOONBIT_FFI_EXPORT
int32_t objc2_dispatch_io_get_descriptor(void *channel) {
  dispatch_io_t ch = (dispatch_io_t)objc2_unwrap(channel);
  return ch == nil ? -1 : (int32_t)dispatch_io_get_descriptor(ch);
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_read(int32_t fd, int64_t length, void *queue,
                         void *handler) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  void (^user)(int64_t, id) = (void (^)(int64_t, id))objc2_unwrap(handler);
  if (fd < 0 || q == nil || user == nil) {
    return;
  }
  dispatch_read((dispatch_fd_t)fd, length < 0 ? SIZE_MAX : (size_t)length, q,
                ^(dispatch_data_t data, int error) {
                  user(((int64_t)error << 1) | 1, (id)data);
                });
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_apply(int64_t iterations, void *queue, void *block) {
  if (iterations <= 0) {
    return;
  }
  dispatch_queue_t q = queue != NULL ? (dispatch_queue_t)objc2_unwrap(queue)
                                     : DISPATCH_APPLY_AUTO;
  void (^b)(int64_t) = (void (^)(int64_t))objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_TRY
  dispatch_apply((size_t)iterations, q, ^(size_t idx) {
    b((int64_t)idx);
  });
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_apply_auto(int64_t iterations, void *block) {
  objc2_dispatch_apply(iterations, NULL, block);
}

MOONBIT_FFI_EXPORT
void objc2_dispatch_write(int32_t fd, void *data, void *queue, void *handler) {
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  dispatch_data_t d = (dispatch_data_t)objc2_unwrap(data);
  void (^user)(int64_t, id) = (void (^)(int64_t, id))objc2_unwrap(handler);
  if (fd < 0 || q == nil || d == nil || user == nil) {
    return;
  }
  dispatch_write((dispatch_fd_t)fd, d, q, ^(dispatch_data_t rest, int error) {
    user(((int64_t)error << 1) | 1, (id)rest);
  });
}

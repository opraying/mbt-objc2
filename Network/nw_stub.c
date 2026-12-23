#define OS_OBJECT_USE_OBJC 0
#include <Block.h>
#include <CoreFoundation/CoreFoundation.h>
#include <Network/Network.h>
#include <dispatch/dispatch.h>
#include <errno.h>
#include <moonbit.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

enum {
  NW_STUB_FAMILY_NEW = 1,
  NW_STUB_FAMILY_OTHER = 5,
};

#define NW_STUB_BLOCK_HAS_COPY_DISPOSE (1 << 25)

void *objc2_unwrap(void *wrapper);
void *objc2_wrap_returned(void *result, int32_t family);
void *objc2_async_box_retain_handle(void *box);
void objc2_async_box_release_handle(void *raw_handle);
void objc2_async_box_complete_handle(void *raw_handle, int64_t i0, int64_t i1,
                                     void *obj0, void *obj1, void *err);
void *objc2_async_stream_retain_handle(void *stream);
void objc2_async_stream_release_handle(void *raw_handle);
void objc2_async_stream_push_handle(void *raw_handle, int64_t i0, int64_t i1,
                                    void *obj0, void *obj1, void *err);
void objc2_async_stream_close_handle(void *raw_handle);

/* Copy length-prefixed MoonBit Bytes into a NUL-terminated C string. */
static char *nw_bytes_to_cstr(moonbit_bytes_t bytes) {
  int32_t n = bytes ? (int32_t)Moonbit_array_length(bytes) : 0;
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

/* Header block macros NW_PARAMETERS_DEFAULT_CONFIGURATION / DISABLE_PROTOCOL. */
MOONBIT_FFI_EXPORT
void *objc2_nw_cover_parameters_tcp_tls(void) {
  nw_parameters_t p = nw_parameters_create_secure_tcp(
      NW_PARAMETERS_DEFAULT_CONFIGURATION, NW_PARAMETERS_DEFAULT_CONFIGURATION);
  return objc2_wrap_returned((void *)p, NW_STUB_FAMILY_NEW);
}

MOONBIT_FFI_EXPORT
void *objc2_nw_cover_parameters_tcp_plain(void) {
  nw_parameters_t p = nw_parameters_create_secure_tcp(
      NW_PARAMETERS_DISABLE_PROTOCOL, NW_PARAMETERS_DEFAULT_CONFIGURATION);
  return objc2_wrap_returned((void *)p, NW_STUB_FAMILY_NEW);
}

MOONBIT_FFI_EXPORT
void *objc2_nw_cover_parameters_udp_dtls(void) {
  nw_parameters_t p = nw_parameters_create_secure_udp(
      NW_PARAMETERS_DEFAULT_CONFIGURATION, NW_PARAMETERS_DEFAULT_CONFIGURATION);
  return objc2_wrap_returned((void *)p, NW_STUB_FAMILY_NEW);
}

MOONBIT_FFI_EXPORT
void *objc2_nw_cover_parameters_udp_plain(void) {
  nw_parameters_t p = nw_parameters_create_secure_udp(
      NW_PARAMETERS_DISABLE_PROTOCOL, NW_PARAMETERS_DEFAULT_CONFIGURATION);
  return objc2_wrap_returned((void *)p, NW_STUB_FAMILY_NEW);
}

/* --- Zero-worker-RC async helpers for NWListener and NWConnection --- */

typedef struct {
  _Atomic int32_t refs;
  void *box_raw;
  void *stream_raw;
  int32_t fail_on_waiting;
} nw_async_ctx_t;

struct nw_stub_block_descriptor {
  unsigned long reserved;
  unsigned long size;
  void (*copy)(void *dst, void *src);
  void (*dispose)(void *src);
};

struct nw_ctx_guard_block {
  void *isa;
  int flags;
  int reserved;
  void (*invoke)(void *);
  struct nw_stub_block_descriptor *descriptor;
  nw_async_ctx_t *ctx;
};

static nw_async_ctx_t *nw_async_ctx_new(void *box, void *stream) {
  nw_async_ctx_t *ctx = (nw_async_ctx_t *)calloc(1, sizeof(*ctx));
  if (ctx == NULL) {
    abort();
  }
  atomic_init(&ctx->refs, 1);
  ctx->box_raw = box != NULL ? objc2_async_box_retain_handle(box) : NULL;
  ctx->stream_raw =
      stream != NULL ? objc2_async_stream_retain_handle(stream) : NULL;
  return ctx;
}

static void nw_async_ctx_retain(nw_async_ctx_t *ctx) {
  if (ctx != NULL) {
    atomic_fetch_add_explicit(&ctx->refs, 1, memory_order_relaxed);
  }
}

static void nw_async_ctx_release(nw_async_ctx_t *ctx) {
  if (ctx == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&ctx->refs, 1, memory_order_acq_rel) == 1) {
    if (ctx->box_raw != NULL) {
      objc2_async_box_release_handle(ctx->box_raw);
      ctx->box_raw = NULL;
    }
    if (ctx->stream_raw != NULL) {
      objc2_async_stream_release_handle(ctx->stream_raw);
      ctx->stream_raw = NULL;
    }
    free(ctx);
  }
}

static void nw_ctx_guard_noop(void *blk) { (void)blk; }

static void nw_ctx_guard_copy(void *dst, void *src) {
  struct nw_ctx_guard_block *d = (struct nw_ctx_guard_block *)dst;
  (void)src;
  nw_async_ctx_retain(d->ctx);
}

static void nw_ctx_guard_dispose(void *src) {
  struct nw_ctx_guard_block *s = (struct nw_ctx_guard_block *)src;
  if (s->ctx != NULL) {
    nw_async_ctx_t *c = s->ctx;
    s->ctx = NULL;
    nw_async_ctx_release(c);
  }
}

static struct nw_stub_block_descriptor nw_ctx_guard_desc = {
    0,
    sizeof(struct nw_ctx_guard_block),
    nw_ctx_guard_copy,
    nw_ctx_guard_dispose,
};

/* Consumes +1 `ctx` and returns a +1 heap `dispatch_block_t` owning `ctx`. */
static dispatch_block_t nw_ctx_guard_create(nw_async_ctx_t *ctx) {
  struct nw_ctx_guard_block stack;
  stack.isa = _NSConcreteStackBlock;
  stack.flags = NW_STUB_BLOCK_HAS_COPY_DISPOSE;
  stack.reserved = 0;
  stack.invoke = nw_ctx_guard_noop;
  stack.descriptor = &nw_ctx_guard_desc;
  stack.ctx = ctx;
  dispatch_block_t heap = (dispatch_block_t)Block_copy(&stack);
  nw_async_ctx_release(ctx);
  return heap;
}

static int32_t nw_stub_error_code(nw_error_t error, int32_t fallback) {
  if (error != NULL) {
    int code = nw_error_get_error_code(error);
    return code != 0 ? (int32_t)code : fallback;
  }
  return fallback;
}

static void nw_complete_receive_box(void *box_raw, dispatch_data_t content,
                                    bool is_complete, nw_error_t error) {
  int64_t complete_flag = is_complete ? 1 : 0;
  CFDataRef cf_data = NULL;
  size_t size = 0;
  if (content != NULL) {
    const void *buffer = NULL;
    dispatch_data_t contig = dispatch_data_create_map(content, &buffer, &size);
    if (size > 0 && buffer != NULL) {
      cf_data = CFDataCreate(kCFAllocatorDefault, (const UInt8 *)buffer,
                             (CFIndex)size);
    }
    if (contig != NULL) {
      dispatch_release(contig);
    }
  }
  int64_t err_code = (error != NULL && cf_data == NULL)
                         ? (int64_t)nw_stub_error_code(error, -1)
                         : 0;
  objc2_async_box_complete_handle(box_raw, err_code, complete_flag,
                                  (void *)cf_data, NULL, NULL);
  if (cf_data != NULL) {
    CFRelease(cf_data);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_nw_listener_create_loopback(int32_t port, int32_t is_udp) {
  if (port < 0 || port > 65535) {
    return NULL;
  }
  char port_str[16];
  snprintf(port_str, sizeof(port_str), "%d", (int)port);

  nw_parameters_t params =
      is_udp ? nw_parameters_create_secure_udp(
                   NW_PARAMETERS_DISABLE_PROTOCOL,
                   NW_PARAMETERS_DEFAULT_CONFIGURATION)
             : nw_parameters_create_secure_tcp(
                   NW_PARAMETERS_DISABLE_PROTOCOL,
                   NW_PARAMETERS_DEFAULT_CONFIGURATION);
  if (params == NULL) {
    return NULL;
  }
  if (port > 0) {
    nw_parameters_set_reuse_local_address(params, true);
  }
  /* Bind strictly to 127.0.0.1 (lo0) so macOS Application Firewall never prompts. */
  nw_endpoint_t local_ep = nw_endpoint_create_host("127.0.0.1", port_str);
  if (local_ep == NULL) {
    nw_release(params);
    return NULL;
  }
  nw_parameters_set_local_endpoint(params, local_ep);
  nw_release(local_ep);

  nw_listener_t listener = nw_listener_create(params);
  nw_release(params);
  return objc2_wrap_returned((void *)listener, NW_STUB_FAMILY_NEW);
}

MOONBIT_FFI_EXPORT
void objc2_nw_listener_start_async(void *listener_wrapper, void *ready_box,
                                   void *accept_stream) {
  nw_listener_t listener = (nw_listener_t)objc2_unwrap(listener_wrapper);
  if (listener == NULL) {
    void *box_raw =
        ready_box != NULL ? objc2_async_box_retain_handle(ready_box) : NULL;
    if (box_raw != NULL) {
      objc2_async_box_complete_handle(box_raw, -1, 0, NULL, NULL, NULL);
      objc2_async_box_release_handle(box_raw);
    }
    void *stream_raw = accept_stream != NULL
                           ? objc2_async_stream_retain_handle(accept_stream)
                           : NULL;
    if (stream_raw != NULL) {
      objc2_async_stream_close_handle(stream_raw);
      objc2_async_stream_release_handle(stream_raw);
    }
    return;
  }

  dispatch_queue_t q =
      dispatch_queue_create("objc2.nw.listener", DISPATCH_QUEUE_SERIAL);
  nw_listener_set_queue(listener, q);
  dispatch_release(q);

  nw_async_ctx_t *accept_ctx = nw_async_ctx_new(NULL, accept_stream);
  dispatch_block_t accept_guard = nw_ctx_guard_create(accept_ctx);
  nw_listener_set_new_connection_handler(listener, ^(nw_connection_t conn) {
    (void)accept_guard;
    if (conn != NULL) {
      objc2_async_stream_push_handle(accept_ctx->stream_raw, 0, 0, (void *)conn,
                                     NULL, NULL);
    }
  });
  Block_release(accept_guard);

  nw_async_ctx_t *state_ctx = nw_async_ctx_new(ready_box, accept_stream);
  dispatch_block_t state_guard = nw_ctx_guard_create(state_ctx);
  nw_listener_set_state_changed_handler(
      listener, ^(nw_listener_state_t state, nw_error_t error) {
        (void)state_guard;
        if (state == nw_listener_state_ready) {
          objc2_async_box_complete_handle(state_ctx->box_raw, 0, 0, NULL, NULL,
                                          NULL);
        } else if (state == nw_listener_state_failed) {
          int32_t code = nw_stub_error_code(error, -1);
          objc2_async_box_complete_handle(state_ctx->box_raw, (int64_t)code, 0,
                                          NULL, NULL, NULL);
          objc2_async_stream_close_handle(state_ctx->stream_raw);
        } else if (state == nw_listener_state_cancelled) {
          int32_t code = nw_stub_error_code(error, ECANCELED);
          objc2_async_box_complete_handle(state_ctx->box_raw, (int64_t)code, 0,
                                          NULL, NULL, NULL);
          objc2_async_stream_close_handle(state_ctx->stream_raw);
        }
      });
  Block_release(state_guard);

  nw_listener_start(listener);
}

MOONBIT_FFI_EXPORT
int32_t objc2_nw_listener_get_port_u16(void *listener_wrapper) {
  nw_listener_t listener = (nw_listener_t)objc2_unwrap(listener_wrapper);
  if (listener == NULL) {
    return 0;
  }
  return (int32_t)(uint32_t)nw_listener_get_port(listener);
}

MOONBIT_FFI_EXPORT
void objc2_nw_listener_cancel_sync(void *listener_wrapper) {
  nw_listener_t listener = (nw_listener_t)objc2_unwrap(listener_wrapper);
  if (listener != NULL) {
    nw_listener_cancel(listener);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_nw_connection_create_endpoint(moonbit_bytes_t host, int32_t port,
                                          int32_t is_udp) {
  if (port <= 0 || port > 65535) {
    return NULL;
  }
  char *h = nw_bytes_to_cstr(host);
  if (h == NULL || h[0] == '\0') {
    free(h);
    return NULL;
  }
  char port_str[16];
  snprintf(port_str, sizeof(port_str), "%d", (int)port);

  nw_endpoint_t ep = nw_endpoint_create_host(h, port_str);
  free(h);
  if (ep == NULL) {
    return NULL;
  }

  nw_parameters_t params =
      is_udp ? nw_parameters_create_secure_udp(
                   NW_PARAMETERS_DISABLE_PROTOCOL,
                   NW_PARAMETERS_DEFAULT_CONFIGURATION)
             : nw_parameters_create_secure_tcp(
                   NW_PARAMETERS_DISABLE_PROTOCOL,
                   NW_PARAMETERS_DEFAULT_CONFIGURATION);
  if (params == NULL) {
    nw_release(ep);
    return NULL;
  }

  nw_connection_t conn = nw_connection_create(ep, params);
  nw_release(ep);
  nw_release(params);
  return objc2_wrap_returned((void *)conn, NW_STUB_FAMILY_NEW);
}

MOONBIT_FFI_EXPORT
void objc2_nw_connection_start_async_ex(void *conn_wrapper, void *ready_box,
                                        int32_t fail_on_waiting,
                                        void *waiting_stream) {
  nw_connection_t conn = (nw_connection_t)objc2_unwrap(conn_wrapper);
  if (conn == NULL) {
    void *box_raw =
        ready_box != NULL ? objc2_async_box_retain_handle(ready_box) : NULL;
    if (box_raw != NULL) {
      objc2_async_box_complete_handle(box_raw, -1, 0, NULL, NULL, NULL);
      objc2_async_box_release_handle(box_raw);
    }
    void *stream_raw = waiting_stream != NULL
                           ? objc2_async_stream_retain_handle(waiting_stream)
                           : NULL;
    if (stream_raw != NULL) {
      objc2_async_stream_close_handle(stream_raw);
      objc2_async_stream_release_handle(stream_raw);
    }
    return;
  }

  dispatch_queue_t q =
      dispatch_queue_create("objc2.nw.connection", DISPATCH_QUEUE_SERIAL);
  nw_connection_set_queue(conn, q);
  dispatch_release(q);

  nw_async_ctx_t *state_ctx = nw_async_ctx_new(ready_box, waiting_stream);
  state_ctx->fail_on_waiting = fail_on_waiting != 0 ? 1 : 0;
  dispatch_block_t state_guard = nw_ctx_guard_create(state_ctx);
  nw_connection_set_state_changed_handler(
      conn, ^(nw_connection_state_t state, nw_error_t error) {
        (void)state_guard;
        if (state == nw_connection_state_ready) {
          objc2_async_box_complete_handle(state_ctx->box_raw, 0, 0, NULL, NULL,
                                          NULL);
        } else if (state == nw_connection_state_waiting) {
          int32_t code = nw_stub_error_code(error, ENETUNREACH);
          if (state_ctx->stream_raw != NULL) {
            objc2_async_stream_push_handle(state_ctx->stream_raw, (int64_t)code,
                                           0, NULL, NULL, NULL);
          }
          if (state_ctx->fail_on_waiting != 0) {
            objc2_async_box_complete_handle(state_ctx->box_raw, (int64_t)code,
                                            0, NULL, NULL, NULL);
            if (state_ctx->stream_raw != NULL) {
              objc2_async_stream_close_handle(state_ctx->stream_raw);
            }
            nw_connection_cancel(conn);
          }
        } else if (state == nw_connection_state_failed) {
          int32_t code = nw_stub_error_code(error, -1);
          objc2_async_box_complete_handle(state_ctx->box_raw, (int64_t)code, 0,
                                          NULL, NULL, NULL);
          if (state_ctx->stream_raw != NULL) {
            objc2_async_stream_close_handle(state_ctx->stream_raw);
          }
        } else if (state == nw_connection_state_cancelled) {
          int32_t code = nw_stub_error_code(error, ECANCELED);
          objc2_async_box_complete_handle(state_ctx->box_raw, (int64_t)code, 0,
                                          NULL, NULL, NULL);
          if (state_ctx->stream_raw != NULL) {
            objc2_async_stream_close_handle(state_ctx->stream_raw);
          }
        }
      });
  Block_release(state_guard);

  nw_connection_start(conn);
}

MOONBIT_FFI_EXPORT
void objc2_nw_connection_start_async(void *conn_wrapper, void *ready_box) {
  objc2_nw_connection_start_async_ex(conn_wrapper, ready_box, 0, NULL);
}

MOONBIT_FFI_EXPORT
void objc2_nw_connection_send_async(void *conn_wrapper, moonbit_bytes_t data,
                                    int32_t is_complete, int32_t is_datagram,
                                    void *done_box) {
  nw_connection_t conn = (nw_connection_t)objc2_unwrap(conn_wrapper);
  if (conn == NULL) {
    void *box_raw =
        done_box != NULL ? objc2_async_box_retain_handle(done_box) : NULL;
    if (box_raw != NULL) {
      objc2_async_box_complete_handle(box_raw, -1, 0, NULL, NULL, NULL);
      objc2_async_box_release_handle(box_raw);
    }
    return;
  }

  int32_t n = data ? (int32_t)Moonbit_array_length(data) : 0;
  if (n <= 0 && !is_complete && !is_datagram) {
    void *box_raw =
        done_box != NULL ? objc2_async_box_retain_handle(done_box) : NULL;
    if (box_raw != NULL) {
      objc2_async_box_complete_handle(box_raw, 0, 0, NULL, NULL, NULL);
      objc2_async_box_release_handle(box_raw);
    }
    return;
  }

  dispatch_data_t payload = NULL;
  int release_payload = 0;
  if (n > 0) {
    payload = dispatch_data_create(data, (size_t)n, NULL,
                                   DISPATCH_DATA_DESTRUCTOR_DEFAULT);
    release_payload = 1;
  } else if (is_datagram) {
    payload = dispatch_data_empty;
  }

  nw_content_context_t ctx_mode = is_datagram
                                      ? NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT
                                      : NW_CONNECTION_DEFAULT_STREAM_CONTEXT;
  bool complete_flag = is_datagram ? true : (is_complete != 0);

  nw_async_ctx_t *send_ctx = nw_async_ctx_new(done_box, NULL);
  dispatch_block_t send_guard = nw_ctx_guard_create(send_ctx);
  nw_connection_send(
      conn, payload, ctx_mode, complete_flag, ^(nw_error_t error) {
        (void)send_guard;
        int64_t code =
            (error != NULL) ? (int64_t)nw_stub_error_code(error, -1) : 0;
        objc2_async_box_complete_handle(send_ctx->box_raw, code, 0, NULL, NULL,
                                        NULL);
      });
  Block_release(send_guard);

  if (release_payload && payload != NULL) {
    dispatch_release(payload);
  }
}

MOONBIT_FFI_EXPORT
void objc2_nw_connection_receive_async(void *conn_wrapper, int32_t min_len,
                                       int32_t max_len, int32_t message_mode,
                                       void *recv_box) {
  nw_connection_t conn = (nw_connection_t)objc2_unwrap(conn_wrapper);
  if (conn == NULL) {
    void *box_raw =
        recv_box != NULL ? objc2_async_box_retain_handle(recv_box) : NULL;
    if (box_raw != NULL) {
      objc2_async_box_complete_handle(box_raw, -1, 0, NULL, NULL, NULL);
      objc2_async_box_release_handle(box_raw);
    }
    return;
  }

  uint32_t u_max = max_len > 0 ? (uint32_t)max_len : 65536u;
  uint32_t u_min = min_len > 0 ? (uint32_t)min_len : 0u;
  if (u_min > u_max) {
    u_min = u_max;
  }

  nw_async_ctx_t *recv_ctx = nw_async_ctx_new(recv_box, NULL);
  dispatch_block_t recv_guard = nw_ctx_guard_create(recv_ctx);
  if (message_mode != 0) {
    nw_connection_receive_message(
        conn, ^(dispatch_data_t content, nw_content_context_t context,
                bool is_complete, nw_error_t error) {
          (void)recv_guard;
          (void)context;
          nw_complete_receive_box(recv_ctx->box_raw, content, is_complete,
                                  error);
        });
  } else {
    nw_connection_receive(
        conn, u_min, u_max,
        ^(dispatch_data_t content, nw_content_context_t context,
          bool is_complete, nw_error_t error) {
          (void)recv_guard;
          (void)context;
          nw_complete_receive_box(recv_ctx->box_raw, content, is_complete,
                                  error);
        });
  }
  Block_release(recv_guard);
}

MOONBIT_FFI_EXPORT
void objc2_nw_connection_cancel_sync(void *conn_wrapper) {
  nw_connection_t conn = (nw_connection_t)objc2_unwrap(conn_wrapper);
  if (conn != NULL) {
    nw_connection_cancel(conn);
  }
}
/* Typed-handle covers: the standard content contexts. (`main_queue` and
 * dispatch data are `@Dispatch.DispatchQueue` / `DispatchData`.) */
MOONBIT_FFI_EXPORT
void *objc2_nw_cover_context(int32_t which) {
  nw_content_context_t c = which == 0   ? NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT
                           : which == 1 ? NW_CONNECTION_FINAL_MESSAGE_CONTEXT
                                        : NW_CONNECTION_DEFAULT_STREAM_CONTEXT;
  return objc2_wrap_returned((void *)c, NW_STUB_FAMILY_OTHER);
}

/* --- The path the network takes now -------------------------------------- */

enum {
  NW_PATH_ONLINE = 1,
  NW_PATH_EXPENSIVE = 2,
  NW_PATH_CONSTRAINED = 4,
  NW_PATH_WIFI = 8,
  NW_PATH_CELLULAR = 16,
  NW_PATH_WIRED = 32,
};

static _Atomic int32_t nw_path_now = -1;
static dispatch_semaphore_t nw_path_known;

static void nw_path_watch(void *unused) {
  (void)unused;
  nw_path_known = dispatch_semaphore_create(0);
  /* One monitor for the life of the process, on a queue of its own: no
   * MoonBit code runs there. */
  nw_path_monitor_t monitor = nw_path_monitor_create();
  nw_path_monitor_set_queue(
      monitor, dispatch_queue_create("objc2.network.path", NULL));
  nw_path_monitor_set_update_handler(monitor, ^(nw_path_t path) {
    int32_t flags = 0;
    if (nw_path_get_status(path) == nw_path_status_satisfied) {
      flags |= NW_PATH_ONLINE;
    }
    if (nw_path_is_expensive(path)) {
      flags |= NW_PATH_EXPENSIVE;
    }
    if (nw_path_is_constrained(path)) {
      flags |= NW_PATH_CONSTRAINED;
    }
    if (nw_path_uses_interface_type(path, nw_interface_type_wifi)) {
      flags |= NW_PATH_WIFI;
    }
    if (nw_path_uses_interface_type(path, nw_interface_type_cellular)) {
      flags |= NW_PATH_CELLULAR;
    }
    if (nw_path_uses_interface_type(path, nw_interface_type_wired)) {
      flags |= NW_PATH_WIRED;
    }
    int32_t before = atomic_exchange(&nw_path_now, flags);
    if (before == -1) {
      dispatch_semaphore_signal(nw_path_known);
    } else if (before != flags) {
      dispatch_async(dispatch_get_main_queue(), ^{
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetLocalCenter(),
            CFSTR("Objc2NetworkPathDidChange"), NULL, NULL, true);
      });
    }
  });
  nw_path_monitor_start(monitor);
}

/* The first call starts the monitor and waits a moment for its first word. */
MOONBIT_FFI_EXPORT
int32_t objc2_nw_path_flags(void) {
  static dispatch_once_t once;
  dispatch_once_f(&once, NULL, nw_path_watch);
  if (atomic_load(&nw_path_now) == -1 &&
      dispatch_semaphore_wait(nw_path_known,
                              dispatch_time(DISPATCH_TIME_NOW,
                                            200 * NSEC_PER_MSEC)) == 0) {
    dispatch_semaphore_signal(nw_path_known);
  }
  return atomic_load(&nw_path_now);
}

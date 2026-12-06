/* Lock-safe MPSC event queue with coalesced dispatch_get_main_queue() wakeup.
 *
 * Producer threads (pthreads, GCD workers, Rust FFI, real-time-safe non-GIL
 * callers) call `objc2_mtq_push(q, kind, arg1, arg2, utf8_or_null)` without
 * touching the MoonBit runtime or GIL. Draining happens on the main queue
 * under OBJC2_GIL_HOLD_SCOPE. */

#include <dispatch/dispatch.h>
#include <moonbit.h>
#include "runtime.h"
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

extern void *objc2_cstr_to_bytes(const char *s);

#define OBJC2_MTQ_INIT_CAP 64
#define OBJC2_MTQ_MAX_CAP 65536u

typedef struct {
  int32_t kind;
  int32_t arg1;
  int32_t arg2;
  char *text;
} objc2_mtq_evt_t;

typedef struct {
  _Atomic int32_t refs;
  _Atomic int32_t active;
  _Atomic int32_t wake_pending;
  pthread_mutex_t mu;
  objc2_mtq_evt_t *buf;
  size_t cap;
  size_t head;
  size_t len;
  void *box;
  void (*invoke)(void *box, int32_t kind, int32_t arg1, int32_t arg2,
                 void *text_bytes);
} objc2_mtq_inner_t;

typedef struct {
  objc2_mtq_inner_t *inner;
} objc2_mtq_handle_t;

static void objc2_mtq_inner_release(objc2_mtq_inner_t *q) {
  if (q == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&q->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
  pthread_mutex_lock(&q->mu);
  if (q->buf != NULL) {
    for (size_t i = 0; i < q->len; i++) {
      free(q->buf[(q->head + i) % q->cap].text);
    }
    free(q->buf);
    q->buf = NULL;
  }
  q->cap = 0;
  q->head = 0;
  q->len = 0;
  pthread_mutex_unlock(&q->mu);
  pthread_mutex_destroy(&q->mu);
  free(q);
}

static bool objc2_mtq_grow_locked(objc2_mtq_inner_t *q) {
  if (q->cap >= OBJC2_MTQ_MAX_CAP) {
    return false;
  }
  size_t new_cap;
  if (q->cap == 0) {
    new_cap = OBJC2_MTQ_INIT_CAP;
  } else {
    if (q->cap > SIZE_MAX / 2) {
      return false;
    }
    new_cap = q->cap * 2;
    if (new_cap > OBJC2_MTQ_MAX_CAP) {
      new_cap = OBJC2_MTQ_MAX_CAP;
    }
  }
  if (new_cap > SIZE_MAX / sizeof(objc2_mtq_evt_t)) {
    return false;
  }
  objc2_mtq_evt_t *new_buf =
      (objc2_mtq_evt_t *)calloc(new_cap, sizeof(objc2_mtq_evt_t));
  if (new_buf == NULL) {
    return false;
  }
  for (size_t i = 0; i < q->len; i++) {
    new_buf[i] = q->buf[(q->head + i) % q->cap];
  }
  free(q->buf);
  q->buf = new_buf;
  q->cap = new_cap;
  q->head = 0;
  return true;
}

static int32_t objc2_mtq_drain_with_gil(objc2_mtq_inner_t *q) {
  if (q == NULL ||
      atomic_load_explicit(&q->active, memory_order_acquire) == 0) {
    return 0;
  }
  void *box = __atomic_load_n(&q->box, __ATOMIC_ACQUIRE);
  void (*invoke)(void *, int32_t, int32_t, int32_t, void *) = q->invoke;
  if (box == NULL || invoke == NULL) {
    return 0;
  }
  int32_t drained = 0;
  moonbit_incref(box);
  for (;;) {
    if (atomic_load_explicit(&q->active, memory_order_acquire) == 0) {
      break;
    }
    objc2_mtq_evt_t ev = {0, 0, 0, NULL};
    pthread_mutex_lock(&q->mu);
    if (q->len == 0) {
      pthread_mutex_unlock(&q->mu);
      break;
    }
    ev = q->buf[q->head];
    q->buf[q->head].text = NULL;
    q->head = (q->head + 1) % q->cap;
    q->len--;
    pthread_mutex_unlock(&q->mu);

    void *bytes = objc2_cstr_to_bytes(ev.text != NULL ? ev.text : "");
    free(ev.text);
    invoke(box, ev.kind, ev.arg1, ev.arg2, bytes);
    drained++;
  }
  moonbit_decref(box);
  return drained;
}

static void objc2_mtq_main_trampoline(void *raw_q) {
  objc2_mtq_inner_t *q = (objc2_mtq_inner_t *)raw_q;
  if (q == NULL) {
    return;
  }
  atomic_store_explicit(&q->wake_pending, 0, memory_order_release);
  {
    OBJC2_GIL_HOLD_SCOPE;
    (void)objc2_mtq_drain_with_gil(q);
  }
  objc2_mtq_inner_release(q);
}

/* Public C ABI: retain/release for external worker threads holding a raw queue
 * pointer across calls. `objc2_mtq_retain` refuses to resurrect a queue whose
 * refcount has already reached 0. */
MOONBIT_FFI_EXPORT
void *objc2_mtq_retain(void *raw_q) {
  objc2_mtq_inner_t *q = (objc2_mtq_inner_t *)raw_q;
  if (q == NULL) {
    return NULL;
  }
  int32_t cur = atomic_load_explicit(&q->refs, memory_order_relaxed);
  while (cur > 0) {
    if (atomic_compare_exchange_weak_explicit(&q->refs, &cur, cur + 1,
                                              memory_order_acq_rel,
                                              memory_order_relaxed)) {
      return raw_q;
    }
  }
  return NULL;
}

MOONBIT_FFI_EXPORT
void objc2_mtq_release(void *raw_q) {
  objc2_mtq_inner_release((objc2_mtq_inner_t *)raw_q);
}

/* Public C ABI: callable from ANY thread (C / Rust / GCD / pthread) without
 * holding the MoonBit GIL. Callers must either keep the MoonBit
 * `MainThreadEventQueue` alive or hold a reference via `objc2_mtq_retain` /
 * `objc2_mtq_release`. Returns 1 on success, 0 if closed or OOM. */
MOONBIT_FFI_EXPORT
int32_t objc2_mtq_push(void *raw_q, int32_t kind, int32_t arg1, int32_t arg2,
                       const char *utf8_or_null) {
  objc2_mtq_inner_t *q = (objc2_mtq_inner_t *)raw_q;
  if (q == NULL ||
      atomic_load_explicit(&q->active, memory_order_acquire) == 0) {
    return 0;
  }
  char *copy = NULL;
  if (utf8_or_null != NULL && utf8_or_null[0] != '\0') {
    copy = strdup(utf8_or_null);
    if (copy == NULL) {
      return 0;
    }
  }
  pthread_mutex_lock(&q->mu);
  if (atomic_load_explicit(&q->active, memory_order_acquire) == 0) {
    pthread_mutex_unlock(&q->mu);
    free(copy);
    return 0;
  }
  if (q->len == q->cap && !objc2_mtq_grow_locked(q)) {
    pthread_mutex_unlock(&q->mu);
    free(copy);
    return 0;
  }
  size_t tail = (q->head + q->len) % q->cap;
  q->buf[tail].kind = kind;
  q->buf[tail].arg1 = arg1;
  q->buf[tail].arg2 = arg2;
  q->buf[tail].text = copy;
  q->len++;
  pthread_mutex_unlock(&q->mu);

  int32_t expected = 0;
  if (atomic_compare_exchange_strong_explicit(
          &q->wake_pending, &expected, 1, memory_order_acq_rel,
          memory_order_acquire)) {
    if (objc2_mtq_retain(q) != NULL) {
      dispatch_async_f(dispatch_get_main_queue(), q, objc2_mtq_main_trampoline);
    } else {
      atomic_store_explicit(&q->wake_pending, 0, memory_order_release);
    }
  }
  return 1;
}

static void objc2_mtq_close_inner(objc2_mtq_inner_t *q) {
  if (q == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&q->active, 0, memory_order_acq_rel) == 0) {
    return;
  }
  void *box = __atomic_exchange_n(&q->box, NULL, __ATOMIC_ACQ_REL);
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
}

static void objc2_mtq_finalize(void *p) {
  objc2_mtq_handle_t *h = (objc2_mtq_handle_t *)p;
  if (h != NULL && h->inner != NULL) {
    objc2_mtq_inner_t *q = h->inner;
    h->inner = NULL;
    objc2_mtq_close_inner(q);
    objc2_mtq_inner_release(q);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_mtq_create(void *box,
                       void (*invoke)(void *, int32_t, int32_t, int32_t,
                                      void *)) {
  if (box == NULL || invoke == NULL) {
    return NULL;
  }
  objc2_mtq_handle_t *h = (objc2_mtq_handle_t *)moonbit_make_external_object(
      objc2_mtq_finalize, sizeof(objc2_mtq_handle_t));
  if (h == NULL) {
    return NULL;
  }
  objc2_mtq_inner_t *q =
      (objc2_mtq_inner_t *)calloc(1, sizeof(objc2_mtq_inner_t));
  if (q == NULL) {
    h->inner = NULL;
    moonbit_decref(h);
    return NULL;
  }
  atomic_init(&q->refs, 1);
  atomic_init(&q->active, 1);
  atomic_init(&q->wake_pending, 0);
  pthread_mutex_init(&q->mu, NULL);
  q->box = box;
  q->invoke = invoke;
  objc2_callback_box_acquire(box);
  h->inner = q;
  return (void *)h;
}

MOONBIT_FFI_EXPORT
void *objc2_mtq_raw_handle(void *handle) {
  objc2_mtq_handle_t *h = (objc2_mtq_handle_t *)handle;
  return (h != NULL) ? (void *)h->inner : NULL;
}

MOONBIT_FFI_EXPORT
int32_t objc2_mtq_push_mbt(void *handle, int32_t kind, int32_t arg1,
                           int32_t arg2, moonbit_bytes_t utf8_nul) {
  objc2_mtq_handle_t *h = (objc2_mtq_handle_t *)handle;
  if (h == NULL || h->inner == NULL) {
    return 0;
  }
  const char *cstr = (utf8_nul != NULL && Moonbit_array_length(utf8_nul) > 0)
                         ? (const char *)utf8_nul
                         : NULL;
  return objc2_mtq_push(h->inner, kind, arg1, arg2, cstr);
}

MOONBIT_FFI_EXPORT
int32_t objc2_mtq_drain(void *handle) {
  objc2_mtq_handle_t *h = (objc2_mtq_handle_t *)handle;
  if (h == NULL || h->inner == NULL) {
    return 0;
  }
  return objc2_mtq_drain_with_gil(h->inner);
}

MOONBIT_FFI_EXPORT
int32_t objc2_mtq_is_active(void *handle) {
  objc2_mtq_handle_t *h = (objc2_mtq_handle_t *)handle;
  if (h == NULL || h->inner == NULL) {
    return 0;
  }
  return atomic_load_explicit(&h->inner->active, memory_order_acquire) != 0 ? 1
                                                                            : 0;
}

MOONBIT_FFI_EXPORT
void objc2_mtq_close(void *handle) {
  objc2_mtq_handle_t *h = (objc2_mtq_handle_t *)handle;
  if (h != NULL && h->inner != NULL) {
    objc2_mtq_close_inner(h->inner);
  }
}

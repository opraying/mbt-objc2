/*
 * MoonBit ↔ libobjc.
 *
 * Object values on the MoonBit side are moonbit_make_external_object
 * payloads. The finalizer sends objc_release. Callers of objc2_wrap
 * must pass a +1 pointer (alloc/new/copy, or a retain they already took).
 * Returned `id` values go through objc2_wrap_returned: nil is NULL
 * (MoonBit None); never wrap nil.
 *
 * ObjC exceptions are caught in objc2_try (@try/@catch) and surfaced as
 * an Exception (code + message Bytes), not a MoonBit panic across FFI.
 * NSError ** out-params use a C stack slot; see objc2_nserror_take.
 *
 * Blocks: stack literal (isa _NSConcreteStackBlock) + _Block_copy to the
 * heap. Invoke is a C trampoline into a MoonBit FuncRef; the captured
 * closure is moonbit_incref'd for the Block lifetime.
 *
 * define_class: objc_allocateClassPair, class_addMethod,
 * objc_registerClassPair. One ivar `_mbt` is a void * to a MoonBit
 * object (incref for the instance lifetime). IMPs are C; they jump to
 * C-callable MoonBit `objc2_mbt_imp_*` (`link.native.exports`).
 *
 * Extra typed sends for generated Foundation stubs: bool+id, cstr, ptr,
 * id+cstr, id+u64, id+ptr+u64. MoonBit still never calls objc_msgSend.
 */

#include "runtime.h"

#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <mach/mach.h>
#include <mach/mach_error.h>
#include <mach/mach_time.h>
#include <mach/thread_policy.h>
#include <errno.h>
#include <fcntl.h>
#include <moonbit.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#ifndef _WIN32
#include <TargetConditionals.h>
#if TARGET_OS_OSX
#include <sys/ioctl.h>
#endif
#endif

#import <Block.h>
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>

extern id objc_initWeak(id *location, id val);
extern id objc_loadWeakRetained(id *location);
extern void objc_destroyWeak(id *location);
extern id objc_autoreleaseReturnValue(id val);
extern Class objc_opt_class(id obj);
extern BOOL objc_opt_isKindOfClass(id obj, Class cls);
extern BOOL objc_opt_respondsToSelector(id obj, SEL sel);

/*
 * MoonBit's native RC and cycle collector (`possible_roots`) are
 * single-threaded. When GCD / NSOperationQueue disposes a Block or deallocs a
 * custom ObjC instance on a worker pthread, defer `moonbit_decref` back to the
 * main thread so worker threads never race with main-thread RC/mimalloc.
 */

/* --- Scoped MoonBit GIL (see runtime.h) ---
 *
 * Per-thread state; invariant: the thread holds `objc2_gil` (exactly once)
 * iff OBJC2_GIL_HELD(), i.e. objc2_gil_depth > 0 || objc2_gil_base != 0.
 *
 * When no foreign-callback source is live (`objc2_gil_sources == 0`), the
 * main thread runs completely lock-free (`objc2_gil_release` / `restore` /
 * `enter` / `exit` skip pthread_mutex ops). As soon as a MoonBit-closure
 * Block, custom `define_class` instance, or `CFRunLoopDriver` is live, the
 * home thread adopts the GIL (`objc2_gil_base = 1`) and releases it around
 * every ObjC send. On restore, we ALWAYS re-acquire the mutex before calling
 * `objc2_gil_maybe_drop()` to prevent racing with a foreign thread that
 * decremented `objc2_gil_sources` to 0 before releasing the mutex.
 */
static pthread_mutex_t objc2_gil = PTHREAD_MUTEX_INITIALIZER;
typedef struct {
  int32_t depth;
  int32_t base;
  int32_t foreign;
  int8_t is_main; /* 0 = unknown, 1 = main thread, -1 = worker thread */
} objc2_gil_tls_t;
static _Thread_local objc2_gil_tls_t objc2_gil_tls = {0, 0, 0, 0};
static _Atomic int64_t objc2_gil_sources = 0;
static _Atomic int32_t objc2_gil_waiters = 0;

/* Per-thread deferred native release queue so GC finalizers
 * (`objc2_object_finalize`, `objc2_block_finalize`, `objc2_cf_box_finalize`,
 * `objc2_fast_enum_finalize`) never invoke arbitrary `-dealloc` / Block dispose
 * / CF finalizers synchronously while `objc2_gil` is held (avoiding AB-BA
 * deadlock when teardown joins a background thread that enters
 * `objc2_gil_enter`), while preserving thread affinity (e.g. AppKit/UIKit
 * objects dropped on the main thread are released on the main thread). */
#define OBJC2_DEFERRED_OBJC_INLINE 64
enum {
  OBJC2_DEFER_REL_OBJC = 0,
  OBJC2_DEFER_REL_BLOCK = 1,
  OBJC2_DEFER_REL_CF = 2,
};
typedef struct {
  void *ptr;
  uint8_t kind;
} objc2_deferred_rel_item_t;
typedef struct {
  objc2_deferred_rel_item_t inline_buf[OBJC2_DEFERRED_OBJC_INLINE];
  objc2_deferred_rel_item_t *heap_buf;
  size_t heap_cap;
  size_t len;
  int32_t draining;
} objc2_deferred_objc_tls_t;
static _Thread_local objc2_deferred_objc_tls_t objc2_deferred_objc_tls = {
    {{NULL, 0}}, NULL, 0, 0, 0};
static _Atomic int32_t objc2_main_deferred_objc_scheduled = 0;

static void objc2_do_cf_release(const void *cf);
static void objc2_drain_deferred_objc_releases(void);

static dispatch_once_t objc2_rt_guard_once;
static int32_t objc2_rt_guard_abort = 0;

static void objc2_rt_guard_init_cb(void *ctx) {
  (void)ctx;
  const char *v = getenv("OBJC2_ABORT_ON_RT_GIL");
  objc2_rt_guard_abort =
      (v != NULL && v[0] != '\0' && !(v[0] == '0' && v[1] == '\0')) ? 1 : 0;
}

static inline int objc2_rt_guard_should_abort(void) {
  dispatch_once_f(&objc2_rt_guard_once, NULL, objc2_rt_guard_init_cb);
  return objc2_rt_guard_abort != 0;
}

int32_t objc2_is_realtime_thread(void) {
  thread_time_constraint_policy_data_t policy;
  mach_msg_type_number_t count = THREAD_TIME_CONSTRAINT_POLICY_COUNT;
  boolean_t get_default = FALSE;
  mach_port_t thread = mach_thread_self();
  kern_return_t kr = thread_policy_get(
      thread,
      THREAD_TIME_CONSTRAINT_POLICY,
      (thread_policy_t)&policy,
      &count,
      &get_default);
  mach_port_deallocate(mach_task_self(), thread);
  return (kr == KERN_SUCCESS && !get_default) ? 1 : 0;
}

static inline int objc2_is_main_thread_fast(objc2_gil_tls_t *tls) {
  if (__builtin_expect(tls->is_main == 0, 0)) {
    tls->is_main = pthread_main_np() != 0 ? 1 : -1;
  }
  return tls->is_main > 0;
}

static inline void objc2_gil_lock_raw(void) {
  if (__builtin_expect(pthread_mutex_trylock(&objc2_gil) != 0, 0)) {
    atomic_fetch_add_explicit(&objc2_gil_waiters, 1, memory_order_relaxed);
    pthread_mutex_lock(&objc2_gil);
    atomic_fetch_sub_explicit(&objc2_gil_waiters, 1, memory_order_relaxed);
  }
}

#define OBJC2_GIL_HELD_TLS(t) ((t)->depth > 0 || (t)->base != 0)
#define OBJC2_GIL_HELD() OBJC2_GIL_HELD_TLS(&objc2_gil_tls)

static inline void objc2_gil_maybe_drop_tls(objc2_gil_tls_t *t) {
  if (t->base &&
      atomic_load_explicit(&objc2_gil_sources, memory_order_acquire) <= 0) {
    t->base = 0;
    if (t->depth == 0) {
      pthread_mutex_unlock(&objc2_gil);
    }
  }
}

static void objc2_gil_source_acquire(void) {
  objc2_gil_tls_t *t = &objc2_gil_tls;
  atomic_fetch_add_explicit(&objc2_gil_sources, 1, memory_order_acq_rel);
  if (!t->foreign && !t->base && objc2_is_main_thread_fast(t)) {
    if (!OBJC2_GIL_HELD_TLS(t)) {
      objc2_gil_lock_raw();
    }
    t->base = 1;
  }
}

static void objc2_gil_source_release(void) {
  atomic_fetch_sub_explicit(&objc2_gil_sources, 1, memory_order_acq_rel);
  objc2_gil_maybe_drop_tls(&objc2_gil_tls);
}

int32_t objc2_gil_release(void) {
  objc2_gil_tls_t *t = &objc2_gil_tls;
  if (!OBJC2_GIL_HELD_TLS(t)) {
    objc2_drain_deferred_objc_releases();
    return 0;
  }
  int32_t token = (t->depth << 1) | (t->base ? 1 : 0);
  t->depth = 0;
  t->base = 0;
  pthread_mutex_unlock(&objc2_gil);
  objc2_drain_deferred_objc_releases();
  return token;
}

int32_t objc2_gil_leaf_release(void) {
  objc2_gil_tls_t *t = &objc2_gil_tls;
  if (!OBJC2_GIL_HELD_TLS(t)) {
    objc2_drain_deferred_objc_releases();
    return 0;
  }
  if (__builtin_expect(
          atomic_load_explicit(&objc2_gil_waiters, memory_order_relaxed) == 0,
          1)) {
    return 0;
  }
  int32_t token = (t->depth << 1) | (t->base ? 1 : 0);
  t->depth = 0;
  t->base = 0;
  pthread_mutex_unlock(&objc2_gil);
  objc2_drain_deferred_objc_releases();
  return token;
}

void objc2_gil_restore(int32_t token) {
  if (token <= 0) {
    return;
  }
  objc2_gil_tls_t *t = &objc2_gil_tls;
  if (!OBJC2_GIL_HELD_TLS(t)) {
    objc2_gil_lock_raw();
  }
  t->depth = token >> 1;
  if (token & 1) {
    t->base = 1;
  }
  objc2_gil_maybe_drop_tls(t);
}

void objc2_gil_restore_ptr(int32_t *token) {
  int32_t tok = *token;
  if (tok > 0) {
    objc2_gil_restore(tok);
  }
}

static _Atomic int64_t g_objc2_foreign_entries = 0;
static _Atomic int64_t g_objc2_affinity_violations = 0;
static _Atomic int64_t g_objc2_main_hops = 0;

int64_t objc2_foreign_entry_count(void) {
  return atomic_load_explicit(&g_objc2_foreign_entries, memory_order_relaxed);
}

void objc2_foreign_entry_reset(void) {
  atomic_store_explicit(&g_objc2_foreign_entries, 0, memory_order_relaxed);
}

int64_t objc2_affinity_violation_count(void) {
  return atomic_load_explicit(&g_objc2_affinity_violations, memory_order_relaxed);
}

void objc2_affinity_violation_reset(void) {
  atomic_store_explicit(&g_objc2_affinity_violations, 0, memory_order_relaxed);
}

int64_t objc2_main_hop_count(void) {
  return atomic_load_explicit(&g_objc2_main_hops, memory_order_relaxed);
}

#define OBJC2_HOP_TAG_SLOTS 64
typedef struct {
  const char *tag;
  int64_t count;
} objc2_hop_tag_entry_t;
static pthread_mutex_t g_objc2_hop_tags_mu = PTHREAD_MUTEX_INITIALIZER;
static objc2_hop_tag_entry_t g_objc2_hop_tags[OBJC2_HOP_TAG_SLOTS];
static int32_t g_objc2_hop_tags_len = 0;

void objc2_main_hop_reset(void) {
  atomic_store_explicit(&g_objc2_main_hops, 0, memory_order_relaxed);
  pthread_mutex_lock(&g_objc2_hop_tags_mu);
  g_objc2_hop_tags_len = 0;
  pthread_mutex_unlock(&g_objc2_hop_tags_mu);
}

void objc2_block_record_main_hop_tag(const char *tag) {
  atomic_fetch_add_explicit(&g_objc2_main_hops, 1, memory_order_relaxed);
  const char *t = (tag != NULL && tag[0] != '\0') ? tag : "<unknown>";
  pthread_mutex_lock(&g_objc2_hop_tags_mu);
  for (int32_t i = 0; i < g_objc2_hop_tags_len; i++) {
    if (g_objc2_hop_tags[i].tag == t ||
        strcmp(g_objc2_hop_tags[i].tag, t) == 0) {
      g_objc2_hop_tags[i].count += 1;
      pthread_mutex_unlock(&g_objc2_hop_tags_mu);
      return;
    }
  }
  if (g_objc2_hop_tags_len < OBJC2_HOP_TAG_SLOTS) {
    g_objc2_hop_tags[g_objc2_hop_tags_len].tag = t;
    g_objc2_hop_tags[g_objc2_hop_tags_len].count = 1;
    g_objc2_hop_tags_len++;
  }
  pthread_mutex_unlock(&g_objc2_hop_tags_mu);
}

void objc2_block_record_main_hop(void) {
  objc2_block_record_main_hop_tag("<anon>");
}

void *objc2_main_hop_report_utf8(void) {
  char buf[2048];
  size_t pos = 0;
  buf[0] = '\0';
  pthread_mutex_lock(&g_objc2_hop_tags_mu);
  for (int32_t i = 0; i < g_objc2_hop_tags_len; i++) {
    int n = snprintf(buf + pos, sizeof(buf) - pos, "%s%s=%lld",
                     (i > 0) ? "," : "", g_objc2_hop_tags[i].tag,
                     (long long)g_objc2_hop_tags[i].count);
    if (n <= 0 || (size_t)n >= sizeof(buf) - pos) {
      pos = sizeof(buf) - 1;
      break;
    }
    pos += (size_t)n;
  }
  pthread_mutex_unlock(&g_objc2_hop_tags_mu);
  return objc2_cstr_to_bytes(buf);
}

static _Atomic int32_t g_objc2_affinity_abort = -1;

int32_t objc2_set_affinity_abort(int32_t enabled) {
  return atomic_exchange_explicit(&g_objc2_affinity_abort, enabled ? 1 : 0,
                                  memory_order_acq_rel);
}

void objc2_restore_affinity_abort(int32_t prev_raw) {
  atomic_store_explicit(&g_objc2_affinity_abort, prev_raw,
                        memory_order_release);
}

static inline int objc2_should_affinity_abort(void) {
  int32_t v = atomic_load_explicit(&g_objc2_affinity_abort, memory_order_acquire);
  if (v >= 0) return v != 0;
  const char *env = getenv("OBJC2_AFFINITY_ABORT");
  int enabled = (env != NULL && env[0] != '\0' && env[0] != '0') ? 1 : 0;
  atomic_store_explicit(&g_objc2_affinity_abort, enabled, memory_order_release);
  return enabled;
}

void objc2_block_record_affinity_violation(const char *tag) {
  int64_t n = atomic_fetch_add_explicit(&g_objc2_affinity_violations, 1,
                                        memory_order_relaxed) + 1;
  if (objc2_should_affinity_abort()) {
    fprintf(stderr,
            "objc2: fatal: MainOnly Block/IMP '%s' invoked on non-main thread "
            "with non-hoppable return/out-pointer signature\n",
            tag ? tag : "<unknown>");
    abort();
  }
  if (n <= 8) {
    fprintf(stderr,
            "objc2: warn: MainOnly Block/IMP '%s' invoked on non-main thread "
            "(violation #%lld; set OBJC2_AFFINITY_ABORT=1 to abort)\n",
            tag ? tag : "<unknown>", (long long)n);
  }
}

/* --- §23 P3d `any_thread` Block pointer registry -------------------------
 * Default Blocks are MainOnly and NEVER enter this table. Only explicit
 * `any_thread` Blocks register here (mutex-protected open-addressing set).
 * Zero overhead on the main-thread fast path: `objc2_blk_is_any_thread` is
 * only called when `pthread_main_np() == 0`. */
static pthread_mutex_t g_any_thread_blks_mu = PTHREAD_MUTEX_INITIALIZER;
static const void **g_any_thread_blks = NULL;
static size_t g_any_thread_blks_cap = 0;
static size_t g_any_thread_blks_len = 0;
static _Atomic size_t g_any_thread_blks_len_atomic = 0;
static size_t g_any_thread_blks_tomb = 0;
static _Thread_local int32_t g_objc2_next_blk_any_thread = 0;

#define OBJC2_ANY_BLK_TOMB ((const void *)(uintptr_t)1)

static inline size_t objc2_ptr_hash(const void *p) {
  uintptr_t x = (uintptr_t)p;
  x ^= x >> 16;
  x *= (uintptr_t)0x45d9f3bu;
  x ^= x >> 16;
  return (size_t)x;
}

static void objc2_any_blk_rehash_locked(size_t new_cap) {
  const void **nt = (const void **)calloc(new_cap, sizeof(const void *));
  if (nt == NULL) {
    fprintf(stderr, "objc2: warn: any_thread_blks rehash(%zu) calloc failed\n",
            new_cap);
    return;
  }
  size_t mask = new_cap - 1;
  if (g_any_thread_blks != NULL) {
    for (size_t i = 0; i < g_any_thread_blks_cap; i++) {
      const void *k = g_any_thread_blks[i];
      if (k != NULL && k != OBJC2_ANY_BLK_TOMB) {
        size_t idx = objc2_ptr_hash(k) & mask;
        while (nt[idx] != NULL) idx = (idx + 1) & mask;
        nt[idx] = k;
      }
    }
    free(g_any_thread_blks);
  }
  g_any_thread_blks = nt;
  g_any_thread_blks_cap = new_cap;
  g_any_thread_blks_tomb = 0;
}

static void objc2_any_thread_blk_add(const void *blk) {
  if (blk == NULL || blk == OBJC2_ANY_BLK_TOMB) return;
  pthread_mutex_lock(&g_any_thread_blks_mu);
  if (g_any_thread_blks_cap == 0) {
    objc2_any_blk_rehash_locked(32);
  } else if ((g_any_thread_blks_len + g_any_thread_blks_tomb + 1) * 2 >=
             g_any_thread_blks_cap) {
    size_t next_cap = (g_any_thread_blks_len * 4 >= g_any_thread_blks_cap)
                          ? g_any_thread_blks_cap * 2
                          : g_any_thread_blks_cap;
    objc2_any_blk_rehash_locked(next_cap);
  }
  if (g_any_thread_blks_cap > 0) {
    size_t mask = g_any_thread_blks_cap - 1;
    size_t idx = objc2_ptr_hash(blk) & mask;
    size_t first_tomb = (size_t)-1;
    for (size_t probes = 0; probes < g_any_thread_blks_cap; probes++) {
      const void *cur = g_any_thread_blks[idx];
      if (cur == blk) {
        pthread_mutex_unlock(&g_any_thread_blks_mu);
        return;
      }
      if (cur == NULL) {
        size_t dst = (first_tomb != (size_t)-1) ? first_tomb : idx;
        if (first_tomb != (size_t)-1) g_any_thread_blks_tomb--;
        g_any_thread_blks[dst] = blk;
        g_any_thread_blks_len++;
        atomic_store_explicit(&g_any_thread_blks_len_atomic,
                              g_any_thread_blks_len, memory_order_relaxed);
        pthread_mutex_unlock(&g_any_thread_blks_mu);
        return;
      }
      if (cur == OBJC2_ANY_BLK_TOMB && first_tomb == (size_t)-1) {
        first_tomb = idx;
      }
      idx = (idx + 1) & mask;
    }
    if (first_tomb != (size_t)-1) {
      g_any_thread_blks_tomb--;
      g_any_thread_blks[first_tomb] = blk;
      g_any_thread_blks_len++;
      atomic_store_explicit(&g_any_thread_blks_len_atomic,
                            g_any_thread_blks_len, memory_order_relaxed);
    }
  }
  pthread_mutex_unlock(&g_any_thread_blks_mu);
}

static int32_t objc2_any_thread_blk_take(const void *blk) {
  if (blk == NULL || blk == OBJC2_ANY_BLK_TOMB) return 0;
  /* Lock-free fast path when no any_thread blocks are live. */
  if (atomic_load_explicit(&g_any_thread_blks_len_atomic,
                           memory_order_relaxed) == 0) {
    return 0;
  }
  pthread_mutex_lock(&g_any_thread_blks_mu);
  if (g_any_thread_blks_len == 0 || g_any_thread_blks_cap == 0) {
    pthread_mutex_unlock(&g_any_thread_blks_mu);
    return 0;
  }
  size_t mask = g_any_thread_blks_cap - 1;
  size_t idx = objc2_ptr_hash(blk) & mask;
  for (size_t probes = 0; probes < g_any_thread_blks_cap; probes++) {
    const void *cur = g_any_thread_blks[idx];
    if (cur == NULL) {
      pthread_mutex_unlock(&g_any_thread_blks_mu);
      return 0;
    }
    if (cur == blk) {
      g_any_thread_blks[idx] = OBJC2_ANY_BLK_TOMB;
      g_any_thread_blks_len--;
      atomic_store_explicit(&g_any_thread_blks_len_atomic,
                            g_any_thread_blks_len, memory_order_relaxed);
      g_any_thread_blks_tomb++;
      pthread_mutex_unlock(&g_any_thread_blks_mu);
      return 1;
    }
    idx = (idx + 1) & mask;
  }
  pthread_mutex_unlock(&g_any_thread_blks_mu);
  return 0;
}

int32_t objc2_block_set_next_any_thread(int32_t enabled) {
  int32_t prev = g_objc2_next_blk_any_thread;
  g_objc2_next_blk_any_thread = enabled ? 1 : 0;
  return prev;
}

int32_t objc2_blk_is_any_thread(const void *blk) {
  if (blk == NULL || blk == OBJC2_ANY_BLK_TOMB) return 0;
  if (atomic_load_explicit(&g_any_thread_blks_len_atomic,
                           memory_order_relaxed) == 0) {
    return 0;
  }
  pthread_mutex_lock(&g_any_thread_blks_mu);
  if (g_any_thread_blks_len == 0 || g_any_thread_blks_cap == 0) {
    pthread_mutex_unlock(&g_any_thread_blks_mu);
    return 0;
  }
  size_t mask = g_any_thread_blks_cap - 1;
  size_t idx = objc2_ptr_hash(blk) & mask;
  for (size_t probes = 0; probes < g_any_thread_blks_cap; probes++) {
    const void *cur = g_any_thread_blks[idx];
    if (cur == NULL) {
      pthread_mutex_unlock(&g_any_thread_blks_mu);
      return 0;
    }
    if (cur == blk) {
      pthread_mutex_unlock(&g_any_thread_blks_mu);
      return 1;
    }
    idx = (idx + 1) & mask;
  }
  pthread_mutex_unlock(&g_any_thread_blks_mu);
  return 0;
}

int64_t objc2_any_thread_registry_len(void) {
  return (int64_t)atomic_load_explicit(&g_any_thread_blks_len_atomic,
                                       memory_order_acquire);
}

int64_t objc2_any_thread_registry_cap(void) {
  pthread_mutex_lock(&g_any_thread_blks_mu);
  int64_t cap = (int64_t)g_any_thread_blks_cap;
  pthread_mutex_unlock(&g_any_thread_blks_mu);
  return cap;
}

typedef struct {
  void **ptrs;
  int32_t count;
  int32_t is_objc;
} objc2_async_release_batch_t;

static void objc2_async_release_batch_work(void *ctx) {
  objc2_async_release_batch_t *b = (objc2_async_release_batch_t *)ctx;
  if (b == NULL) return;
  for (int32_t i = 0; i < b->count; i++) {
    void *p = b->ptrs[i];
    if (p == NULL) continue;
    if (b->is_objc) {
      [(id)p release];
    } else {
      CFRelease((CFTypeRef)p);
    }
  }
  free(b->ptrs);
  free(b);
}

static uint64_t objc2_release_batch_prepare_impl(const uint64_t *ptrs,
                                                 int32_t count,
                                                 int32_t is_objc) {
  if (ptrs == NULL || count <= 0) return 0;
  int32_t len = Moonbit_array_length(ptrs);
  if (count > len) count = len;
  if (count <= 0) return 0;
  void **arr = (void **)malloc((size_t)count * sizeof(void *));
  if (arr == NULL) return 0;
  int32_t n = 0;
  for (int32_t i = 0; i < count; i++) {
    void *p = (void *)(uintptr_t)ptrs[i];
    if (p == NULL) continue;
    if (is_objc) {
      [(id)p retain];
    } else {
      CFRetain((CFTypeRef)p);
    }
    arr[n++] = p;
  }
  if (n == 0) {
    free(arr);
    return 0;
  }
  objc2_async_release_batch_t *b =
      (objc2_async_release_batch_t *)malloc(sizeof(*b));
  if (b == NULL) {
    for (int32_t i = 0; i < n; i++) {
      if (is_objc) [(id)arr[i] release];
      else CFRelease((CFTypeRef)arr[i]);
    }
    free(arr);
    return 0;
  }
  b->ptrs = arr;
  b->count = n;
  b->is_objc = is_objc;
  return (uint64_t)(uintptr_t)b;
}

uint64_t objc2_release_cf_batch_prepare(const uint64_t *ptrs, int32_t count) {
  return objc2_release_batch_prepare_impl(ptrs, count, 0);
}

uint64_t objc2_release_objc_batch_prepare(const uint64_t *ptrs, int32_t count) {
  return objc2_release_batch_prepare_impl(ptrs, count, 1);
}

void objc2_release_batch_submit(uint64_t batch_handle) {
  if (batch_handle == 0) return;
  objc2_async_release_batch_t *b =
      (objc2_async_release_batch_t *)(uintptr_t)batch_handle;
  /* Use QOS_CLASS_UTILITY so background deallocs never preempt render frames. */
  dispatch_async_f(
      dispatch_get_global_queue(QOS_CLASS_UTILITY, 0),
      b,
      objc2_async_release_batch_work);
}

int32_t objc2_gil_enter(void) {
  objc2_gil_tls_t *t = &objc2_gil_tls;
  if (OBJC2_GIL_HELD_TLS(t)) {
    t->depth += 1;
    return 0;
  }
  if (atomic_load_explicit(&objc2_gil_sources, memory_order_acquire) <= 0 &&
      objc2_is_main_thread_fast(t)) {
    return 2; /* single-threaded fast path */
  }
  if (__builtin_expect(objc2_rt_guard_should_abort(), 0) &&
      objc2_is_realtime_thread()) {
    fprintf(stderr,
            "objc2: fatal: attempted to acquire MoonBit GIL on a real-time "
            "(THREAD_TIME_CONSTRAINT_POLICY) thread (OBJC2_ABORT_ON_RT_GIL is set)\n");
    abort();
  }
  objc2_gil_lock_raw();
  t->depth = 1;
  if (!objc2_is_main_thread_fast(t)) {
    t->foreign += 1;
    atomic_fetch_add_explicit(&g_objc2_foreign_entries, 1, memory_order_relaxed);
  }
  return 1;
}

void objc2_gil_exit(int32_t acquired) {
  if (acquired == 2) {
    objc2_drain_deferred_objc_releases();
    return;
  }
  objc2_gil_tls_t *t = &objc2_gil_tls;
  if (acquired == 1 && !objc2_is_main_thread_fast(t) && t->foreign > 0) {
    t->foreign -= 1;
  }
  int unlocked = 0;
  if (t->depth > 0) {
    t->depth -= 1;
    if (!OBJC2_GIL_HELD_TLS(t)) {
      pthread_mutex_unlock(&objc2_gil);
      unlocked = 1;
    }
  }
  objc2_gil_maybe_drop_tls(t);
  if (unlocked || !OBJC2_GIL_HELD_TLS(t)) {
    objc2_drain_deferred_objc_releases();
  }
}

void objc2_gil_exit_ptr(int32_t *acquired) {
  int32_t acq = *acquired;
  if (acq != 2) {
    objc2_gil_exit(acq);
  }
}

static pthread_mutex_t objc2_deferred_mu = PTHREAD_MUTEX_INITIALIZER;
static void **objc2_deferred_ptrs = NULL;
static size_t objc2_deferred_len = 0;
static size_t objc2_deferred_cap = 0;
static _Atomic size_t objc2_deferred_pending = 0;

static void objc2_drain_deferred_decrefs(void) {
  OBJC2_GIL_HOLD_SCOPE;
  if (pthread_main_np() == 0) {
    return;
  }
  for (;;) {
    void **batch = NULL;
    size_t n = 0;
    pthread_mutex_lock(&objc2_deferred_mu);
    if (objc2_deferred_len > 0) {
      n = objc2_deferred_len;
      batch = (void **)malloc(n * sizeof(void *));
      if (batch != NULL) {
        memcpy(batch, objc2_deferred_ptrs, n * sizeof(void *));
        objc2_deferred_len = 0;
        atomic_store_explicit(&objc2_deferred_pending, 0, memory_order_release);
      }
    }
    pthread_mutex_unlock(&objc2_deferred_mu);
    if (batch == NULL || n == 0) {
      free(batch);
      break;
    }
    for (size_t i = 0; i < n; i++) {
      if (batch[i] != NULL) {
        moonbit_decref(batch[i]);
      }
    }
    free(batch);
  }
}

static void objc2_drain_deferred_async(void *ctx) {
  (void)ctx;
  objc2_drain_deferred_decrefs();
}

static inline void objc2_maybe_drain_deferred(void) {
  if (atomic_load_explicit(&objc2_deferred_pending, memory_order_acquire) != 0 &&
      pthread_main_np() != 0) {
    objc2_drain_deferred_decrefs();
  }
}

void objc2_release_mbt_ptr(void *p) {
  if (p == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    OBJC2_GIL_HOLD_SCOPE;
    objc2_maybe_drain_deferred();
    moonbit_decref(p);
    return;
  }
  int need_schedule = 0;
  pthread_mutex_lock(&objc2_deferred_mu);
  if (objc2_deferred_len == objc2_deferred_cap) {
    size_t next_cap = objc2_deferred_cap == 0 ? 16 : objc2_deferred_cap * 2;
    void **next = (void **)realloc(objc2_deferred_ptrs, next_cap * sizeof(void *));
    if (next != NULL) {
      objc2_deferred_ptrs = next;
      objc2_deferred_cap = next_cap;
    }
  }
  if (objc2_deferred_len < objc2_deferred_cap) {
    need_schedule = (objc2_deferred_len == 0);
    objc2_deferred_ptrs[objc2_deferred_len++] = p;
    atomic_store_explicit(&objc2_deferred_pending, objc2_deferred_len,
                          memory_order_release);
  }
  pthread_mutex_unlock(&objc2_deferred_mu);
  if (need_schedule) {
    dispatch_async_f(dispatch_get_main_queue(), NULL, objc2_drain_deferred_async);
  }
}

void objc2_callback_box_acquire(void *box) {
  OBJC2_GIL_HOLD_SCOPE;
  if (box != NULL) {
    moonbit_incref(box);
  }
}

void objc2_callback_box_release(void *box) {
  if (box != NULL) {
    objc2_release_mbt_ptr(box);
  }
}

typedef struct {
  id obj;
} objc2_object_t;

static void objc2_exec_deferred_rel_item(objc2_deferred_rel_item_t item) {
  if (item.ptr == NULL) {
    return;
  }
  @try {
    switch (item.kind) {
      case OBJC2_DEFER_REL_BLOCK:
        _Block_release(item.ptr);
        break;
      case OBJC2_DEFER_REL_CF:
        objc2_do_cf_release(item.ptr);
        break;
      default:
        [(id)item.ptr release];
        break;
    }
  } @catch (id objc2_ignored) {
    (void)objc2_ignored;
  }
}

static void objc2_drain_deferred_objc_releases(void) {
  objc2_deferred_objc_tls_t *q = &objc2_deferred_objc_tls;
  if (__builtin_expect(q->len == 0 || q->draining != 0, 1)) {
    return;
  }
  if (OBJC2_GIL_HELD()) {
    return;
  }
  q->draining = 1;
  for (;;) {
    size_t n = q->len;
    if (n == 0) {
      break;
    }
    objc2_deferred_rel_item_t stack_batch[OBJC2_DEFERRED_OBJC_INLINE];
    objc2_deferred_rel_item_t *batch = stack_batch;
    int heap_owned = 0;
    if (q->heap_buf != NULL) {
      batch = q->heap_buf;
      q->heap_buf = NULL;
      q->heap_cap = 0;
      heap_owned = 1;
    } else {
      memcpy(stack_batch, q->inline_buf,
             n * sizeof(objc2_deferred_rel_item_t));
    }
    q->len = 0;
    for (size_t i = 0; i < n; i++) {
      objc2_exec_deferred_rel_item(batch[i]);
    }
    if (heap_owned) {
      free(batch);
    }
  }
  if (q->heap_buf != NULL) {
    free(q->heap_buf);
    q->heap_buf = NULL;
    q->heap_cap = 0;
  }
  q->draining = 0;
}

static void objc2_drain_deferred_objc_async(void *ctx) {
  (void)ctx;
  atomic_store_explicit(&objc2_main_deferred_objc_scheduled, 0,
                        memory_order_release);
  OBJC2_GIL_RELEASE_SCOPE;
  objc2_drain_deferred_objc_releases();
}

static void objc2_defer_release_kind(void *ptr, uint8_t kind) {
  objc2_deferred_rel_item_t item = {ptr, kind};
  objc2_deferred_objc_tls_t *q = &objc2_deferred_objc_tls;
  if (q->heap_buf == NULL && q->len < OBJC2_DEFERRED_OBJC_INLINE) {
    q->inline_buf[q->len++] = item;
  } else {
    if (q->heap_buf == NULL) {
      size_t cap = OBJC2_DEFERRED_OBJC_INLINE * 2;
      objc2_deferred_rel_item_t *buf = (objc2_deferred_rel_item_t *)malloc(
          cap * sizeof(objc2_deferred_rel_item_t));
      if (buf == NULL) {
        objc2_exec_deferred_rel_item(item);
        return;
      }
      memcpy(buf, q->inline_buf, q->len * sizeof(objc2_deferred_rel_item_t));
      q->heap_buf = buf;
      q->heap_cap = cap;
    } else if (q->len == q->heap_cap) {
      size_t next_cap = q->heap_cap * 2;
      objc2_deferred_rel_item_t *next = (objc2_deferred_rel_item_t *)realloc(
          q->heap_buf, next_cap * sizeof(objc2_deferred_rel_item_t));
      if (next == NULL) {
        objc2_exec_deferred_rel_item(item);
        return;
      }
      q->heap_buf = next;
      q->heap_cap = next_cap;
    }
    q->heap_buf[q->len++] = item;
  }
  if (objc2_is_main_thread_fast(&objc2_gil_tls) &&
      atomic_exchange_explicit(&objc2_main_deferred_objc_scheduled, 1,
                               memory_order_acq_rel) == 0) {
    dispatch_async_f(dispatch_get_main_queue(), NULL,
                     objc2_drain_deferred_objc_async);
  }
}

/* Host / closure decrefs queued by background releases, not yet drained. */
int64_t objc2_deferred_release_pending(void) {
  return (int64_t)atomic_load_explicit(&objc2_deferred_pending,
                                       memory_order_acquire);
}

void objc2_drain_deferred_releases(void) {
  if (objc2_deferred_objc_tls.len > 0) {
    OBJC2_GIL_RELEASE_SCOPE;
    objc2_drain_deferred_objc_releases();
  }
  objc2_maybe_drain_deferred();
}

static void objc2_release_id_gil_safe(id obj) {
  if (obj == nil) {
    return;
  }
  if (OBJC2_GIL_HELD()) {
    objc2_defer_release_kind((void *)obj, OBJC2_DEFER_REL_OBJC);
  } else {
    [obj release];
  }
}

static void objc2_release_block_gil_safe(void *block) {
  if (block == NULL) {
    return;
  }
  if (OBJC2_GIL_HELD()) {
    objc2_defer_release_kind(block, OBJC2_DEFER_REL_BLOCK);
  } else {
    _Block_release(block);
  }
}

static void objc2_release_cf_gil_safe(const void *cf) {
  if (cf == NULL) {
    return;
  }
  if (OBJC2_GIL_HELD()) {
    objc2_defer_release_kind((void *)cf, OBJC2_DEFER_REL_CF);
  } else {
    objc2_do_cf_release(cf);
  }
}

static void objc2_object_finalize(void *p) {
  objc2_object_t *o = (objc2_object_t *)p;
  if (o->obj != nil) {
    id obj = o->obj;
    o->obj = nil;
    objc2_release_id_gil_safe(obj);
  }
}

static void *objc2_wrap(id obj) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_maybe_drain_deferred();
  if (obj == nil) {
    return NULL;
  }
  objc2_object_t *o =
      (objc2_object_t *)moonbit_make_external_object(objc2_object_finalize,
                                                     sizeof(id));
  o->obj = obj;
  return o;
}

#undef objc2_unwrap
void *objc2_unwrap(void *p) {
  return objc2_unwrap_inline(p);
}
#define objc2_unwrap(p) objc2_unwrap_inline(p)

void *objc2_unwrap_init(void *p) {
  id obj = (id)objc2_unwrap(p);
  if (obj != nil) {
    /*
     * Clang ARC `init` family is `ns_consumes_self`: `-init*` consumes +1 on
     * `self` and returns a +1 result. Retain `self` so the caller's `alloc`
     * `Object` wrapper still owns its +1 reference for GC finalization.
     */
    [obj retain];
  }
  return obj;
}

/* Toll-free bridging. Every CF object is an ObjC object on Apple, so the
 * bridge is a retain plus a re-wrap: NSString -> CFStringRef (+1, owned by
 * a MoonBit CFRetained) and CFTypeRef -> Object (+0 then retained). */
void *objc2_bridge_to_cf(void *wrapped) {
  id o = (id)objc2_unwrap(wrapped);
  return o == nil ? NULL : (void *)CFRetain((CFTypeRef)o);
}

void *objc2_bridge_from_cf(void *cf) {
  return cf == NULL ? NULL : objc2_wrap_returned(cf, 5 /* OTHER */);
}

int64_t objc2_object_retain_count(void *wrapped) {
  objc2_drain_deferred_releases();
  id o = (id)objc2_unwrap(wrapped);
  return o == nil ? 0 : (int64_t)CFGetRetainCount((CFTypeRef)o);
}

int64_t objc2_cf_retain_count(void *cf) {
  objc2_drain_deferred_releases();
  return cf == NULL ? 0 : (int64_t)CFGetRetainCount((CFTypeRef)cf);
}

int32_t objc2_is_null(void *p) { return p == NULL ? 1 : 0; }

int32_t objc2_ptr_eq(void *a, void *b) { return a == b ? 1 : 0; }

void *objc2_assume_object(void *p) { return p; }

void *objc2_clone_gc_handle(void *p) {
  OBJC2_GIL_HOLD_SCOPE;
  if (p != NULL) {
    moonbit_incref(p);
  }
  return p;
}

void *objc2_null_object(void) { return NULL; }

static void objc2_null_sentinel_finalize(void *p) { (void)p; }

void *objc2_null_sentinel(void) {
  OBJC2_GIL_HOLD_SCOPE;
  static void *p = NULL;
  if (p == NULL) {
    objc2_object_t *o =
        (objc2_object_t *)moonbit_make_external_object(
            objc2_null_sentinel_finalize, sizeof(id));
    o->obj = nil;
    p = o;
  }
  moonbit_incref(p);
  return p;
}

void *objc2_ptr_read_ptr(void *p, int64_t index) {
  if (p == NULL) {
    return NULL;
  }
  return ((void *const *)p)[index];
}

void *objc2_ptr_offset(void *p, int64_t bytes) {
  if (p == NULL) {
    return NULL;
  }
  return (char *)p + bytes;
}

void *objc2_ptr_from_addr(int64_t addr) {
  return (void *)(intptr_t)addr;
}

int64_t objc2_ptr_addr(void *p) {
  return (int64_t)(intptr_t)p;
}

#define OBJC2_PTR_READ_NUM(name, ctype, ret_ty)                                 \
  ret_ty name(void *p, int64_t offset) {                                       \
    if (p == NULL) {                                                           \
      return 0;                                                                \
    }                                                                          \
    ctype v = 0;                                                               \
    memcpy(&v, (const char *)p + offset, sizeof(v));                           \
    return (ret_ty)v;                                                          \
  }

#define OBJC2_PTR_WRITE_NUM(name, ctype, arg_ty)                               \
  void name(void *p, int64_t offset, arg_ty val) {                             \
    if (p == NULL) {                                                           \
      return;                                                                  \
    }                                                                          \
    ctype v = (ctype)val;                                                      \
    memcpy((char *)p + offset, &v, sizeof(v));                                 \
  }

OBJC2_PTR_READ_NUM(objc2_ptr_read_u8, uint8_t, int32_t)
OBJC2_PTR_READ_NUM(objc2_ptr_read_i8, int8_t, int32_t)
OBJC2_PTR_READ_NUM(objc2_ptr_read_u16, uint16_t, int32_t)
OBJC2_PTR_READ_NUM(objc2_ptr_read_i16, int16_t, int32_t)
OBJC2_PTR_READ_NUM(objc2_ptr_read_u32, uint32_t, int32_t)
OBJC2_PTR_READ_NUM(objc2_ptr_read_i32, int32_t, int32_t)
OBJC2_PTR_READ_NUM(objc2_ptr_read_u64, uint64_t, int64_t)
OBJC2_PTR_READ_NUM(objc2_ptr_read_i64, int64_t, int64_t)
OBJC2_PTR_READ_NUM(objc2_ptr_read_f32, float, double)
OBJC2_PTR_READ_NUM(objc2_ptr_read_f64, double, double)

OBJC2_PTR_WRITE_NUM(objc2_ptr_write_u8, uint8_t, int32_t)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_i8, int8_t, int32_t)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_u16, uint16_t, int32_t)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_i16, int16_t, int32_t)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_u32, uint32_t, int32_t)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_i32, int32_t, int32_t)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_u64, uint64_t, int64_t)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_i64, int64_t, int64_t)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_f32, float, double)
OBJC2_PTR_WRITE_NUM(objc2_ptr_write_f64, double, double)

void objc2_ptr_copy_from(void *dst, void *src, int32_t len) {
  if (dst == NULL || src == NULL || len <= 0) {
    return;
  }
  memmove(dst, src, (size_t)len);
}

void objc2_ptr_fill(void *dst, int32_t byte_val, int32_t len) {
  if (dst == NULL || len <= 0) {
    return;
  }
  memset(dst, byte_val & 0xFF, (size_t)len);
}

static inline float objc2_f16_to_f32(uint16_t h) {
  uint32_t sign = (uint32_t)(h & 0x8000u) << 16;
  uint32_t exp = (h >> 10) & 0x1Fu;
  uint32_t mant = h & 0x03FFu;
  uint32_t bits;
  if (exp == 0) {
    if (mant == 0) {
      bits = sign;
    } else {
      exp = 1;
      while ((mant & 0x0400u) == 0) {
        mant <<= 1;
        exp--;
      }
      mant &= 0x03FFu;
      uint32_t exp32 = (uint32_t)(127 - 15 + (int32_t)exp);
      bits = sign | (exp32 << 23) | (mant << 13);
    }
  } else if (exp == 31) {
    bits = sign | 0x7F800000u | (mant << 13);
  } else {
    uint32_t exp32 = exp + (127 - 15);
    bits = sign | (exp32 << 23) | (mant << 13);
  }
  float out;
  memcpy(&out, &bits, sizeof(out));
  return out;
}

static inline uint16_t objc2_f32_to_f16(float f) {
  uint32_t bits;
  memcpy(&bits, &f, sizeof(bits));
  uint16_t sign = (uint16_t)((bits >> 16) & 0x8000u);
  uint32_t exp = (bits >> 23) & 0xFFu;
  uint32_t mant = bits & 0x7FFFFFu;
  if (exp == 255) {
    if (mant == 0) {
      return sign | 0x7C00u;
    }
    uint16_t nan_mant = (uint16_t)(mant >> 13);
    if (nan_mant == 0) {
      nan_mant = 1;
    }
    return sign | 0x7C00u | 0x0200u | nan_mant;
  }
  int32_t new_exp = (int32_t)exp - 127 + 15;
  if (new_exp >= 31) {
    return sign | 0x7C00u;
  }
  if (new_exp <= 0) {
    if (new_exp < -10) {
      return sign;
    }
    uint32_t m = (mant | 0x800000u) >> (1 - new_exp);
    uint32_t round_bit = 1u << 12;
    uint32_t sticky_mask = round_bit - 1u;
    if ((m & round_bit) != 0 &&
        ((m & sticky_mask) != 0 || ((m >> 13) & 1u) != 0)) {
      m += (1u << 13);
    }
    return sign | (uint16_t)(m >> 13);
  }
  uint32_t h = ((uint32_t)new_exp << 10) | (mant >> 13);
  uint32_t rem = mant & 0x1FFFu;
  if (rem > 0x1000u || (rem == 0x1000u && (h & 1u) != 0)) {
    h++;
  }
  return sign | (uint16_t)h;
}

double objc2_ptr_read_f16(void *p, int64_t offset) {
  if (p == NULL) {
    return 0.0;
  }
  uint16_t h = 0;
  memcpy(&h, (const char *)p + offset, sizeof(h));
  return (double)objc2_f16_to_f32(h);
}

void objc2_ptr_write_f16(void *p, int64_t offset, double val) {
  if (p == NULL) {
    return;
  }
  uint16_t h = objc2_f32_to_f16((float)val);
  memcpy((char *)p + offset, &h, sizeof(h));
}

void objc2_ptr_copy_bytes_from(void *dst, int64_t offset, void *src,
                               int32_t len) {
  if (dst == NULL || src == NULL || len <= 0) {
    return;
  }
  int32_t avail = (int32_t)Moonbit_array_length((moonbit_bytes_t)src);
  int32_t n = len < avail ? len : avail;
  if (n > 0) {
    memcpy((char *)dst + offset, src, (size_t)n);
  }
}

/* --- WeakRef (GC-finalized weak reference; never #external) --- */

typedef struct {
  id obj;
} objc2_weak_t;

static void objc2_weak_finalize(void *p) {
  objc2_weak_t *w = (objc2_weak_t *)p;
  if (w != NULL) {
    objc_destroyWeak(&w->obj);
  }
}

void *objc2_weak_new(void *wrapped) {
  id target = (id)objc2_unwrap(wrapped);
  objc2_weak_t *w;
  {
    OBJC2_GIL_HOLD_SCOPE;
    objc2_maybe_drain_deferred();
    w = (objc2_weak_t *)moonbit_make_external_object(objc2_weak_finalize,
                                                     sizeof(objc2_weak_t));
    if (w != NULL) {
      w->obj = nil;
    }
  }
  if (w != NULL && target != nil) {
    OBJC2_GIL_LEAF_SCOPE;
    objc_initWeak(&w->obj, target);
  }
  return w;
}

void *objc2_weak_load(void *wp) {
  if (wp == NULL) {
    return NULL;
  }
  objc2_drain_deferred_releases();
  objc2_weak_t *w = (objc2_weak_t *)wp;
  id loaded = nil;
  {
    OBJC2_GIL_LEAF_SCOPE;
    loaded = objc_loadWeakRetained(&w->obj);
  }
  if (loaded == nil) {
    return NULL;
  }
  return objc2_wrap(loaded);
}

/* --- Associated Objects --- */

static objc_AssociationPolicy objc2_map_assoc_policy(int32_t policy) {
  switch (policy) {
  case 0:
    return OBJC_ASSOCIATION_ASSIGN;
  case 1:
    return OBJC_ASSOCIATION_RETAIN_NONATOMIC;
  case 2:
    return OBJC_ASSOCIATION_COPY_NONATOMIC;
  case 3:
    return OBJC_ASSOCIATION_RETAIN;
  case 4:
    return OBJC_ASSOCIATION_COPY;
  default:
    return OBJC_ASSOCIATION_RETAIN_NONATOMIC;
  }
}

void objc2_set_associated_object(void *obj, void *key, void *value,
                                 int32_t policy) {
  id target = (id)objc2_unwrap(obj);
  if (target == nil || key == NULL) {
    return;
  }
  id val = value == NULL ? nil : (id)objc2_unwrap(value);
  objc_AssociationPolicy p = objc2_map_assoc_policy(policy);
  OBJC2_GIL_LEAF_SCOPE; @try {
    objc_setAssociatedObject(target, key, val, p);
  }
  OBJC2_CATCH_VOID
}

void *objc2_get_associated_object(void *obj, void *key) {
  id target = (id)objc2_unwrap(obj);
  if (target == nil || key == NULL) {
    return NULL;
  }
  id val = nil;
  {
    OBJC2_GIL_LEAF_SCOPE; @try {
      val = objc_getAssociatedObject(target, key);
    }
    OBJC2_CATCH_RET(NULL)
  }
  return objc2_wrap_returned((void *)val, OBJC2_FAMILY_OTHER);
}

void objc2_remove_associated_objects(void *obj) {
  id target = (id)objc2_unwrap(obj);
  if (target == nil) {
    return;
  }
  OBJC2_GIL_LEAF_SCOPE; @try {
    objc_removeAssociatedObjects(target);
  }
  OBJC2_CATCH_VOID
}

void *objc2_object_set_class(void *obj, void *cls) {
  id target = (id)objc2_unwrap(obj);
  if (target == nil || cls == NULL) {
    return NULL;
  }
  Class prev = object_setClass(target, (Class)cls);
  return (void *)prev;
}

typedef void (*objc2_dealloc_invoke_fn)(void *box);

uint64_t objc2_image_id(void) {
  return (uint64_t)(uintptr_t)&objc2_gil_enter;
}

static Class objc2_dealloc_cls = Nil;
static ptrdiff_t objc2_dealloc_box_off = 0;
static ptrdiff_t objc2_dealloc_inv_off = 0;

static void objc2_dealloc_obs_disarm(id self, SEL _cmd) {
  (void)_cmd;
  if (self == nil) {
    return;
  }
  _Atomic(void *) *box_slot =
      (_Atomic(void *) *)((char *)(void *)self + objc2_dealloc_box_off);
  void *b = atomic_exchange_explicit(box_slot, NULL, memory_order_acq_rel);
  if (b != NULL) {
    objc2_callback_box_release(b);
  }
}

static void objc2_dealloc_obs_dealloc(id self, SEL _cmd) {
  _Atomic(void *) *box_slot =
      (_Atomic(void *) *)((char *)(void *)self + objc2_dealloc_box_off);
  objc2_dealloc_invoke_fn *inv_slot =
      (objc2_dealloc_invoke_fn *)((char *)(void *)self + objc2_dealloc_inv_off);
  void *b = atomic_exchange_explicit(box_slot, NULL, memory_order_acq_rel);
  if (b != NULL) {
    objc2_dealloc_invoke_fn inv = *inv_slot;
    if (inv != NULL) {
      if (pthread_main_np() == 0) {
        /* R2: dealloc on background thread hops callback + release to main queue. */
        objc2_block_record_main_hop_tag("objc2_dealloc_obs_dealloc");
        dispatch_async(dispatch_get_main_queue(), ^{
          OBJC2_GIL_HOLD_SCOPE;
          moonbit_incref(b);
          inv(b);
          moonbit_decref(b);
          objc2_callback_box_release(b);
        });
      } else {
        OBJC2_GIL_HOLD_SCOPE;
        moonbit_incref(b);
        inv(b);
        moonbit_decref(b);
        objc2_callback_box_release(b);
      }
    } else {
      objc2_callback_box_release(b);
    }
  }
  struct objc_super sup = {self, [NSObject class]};
  ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
}

static Class objc2_ensure_dealloc_observer_class(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    char cls_name[64];
    snprintf(cls_name, sizeof(cls_name), "Obc2DeallocObserver_%llx",
             (unsigned long long)objc2_image_id());
    Class cls = objc_lookUpClass(cls_name);
    if (cls == Nil) {
      cls = objc_allocateClassPair([NSObject class], cls_name, 0);
      if (cls != Nil) {
        uint8_t align = (uint8_t)__builtin_ctz((unsigned int)sizeof(void *));
        (void)class_addIvar(cls, "_box", sizeof(void *), align, "^v");
        (void)class_addIvar(cls, "_invoke", sizeof(void *), align, "^v");
        (void)class_addMethod(cls, sel_registerName("disarm"),
                              (IMP)objc2_dealloc_obs_disarm, "v@:");
        (void)class_addMethod(cls, sel_registerName("dealloc"),
                              (IMP)objc2_dealloc_obs_dealloc, "v@:");
        objc_registerClassPair(cls);
      }
    }
    if (cls != Nil) {
      Ivar iv_box = class_getInstanceVariable(cls, "_box");
      Ivar iv_inv = class_getInstanceVariable(cls, "_invoke");
      if (iv_box != NULL && iv_inv != NULL) {
        objc2_dealloc_box_off = ivar_getOffset(iv_box);
        objc2_dealloc_inv_off = ivar_getOffset(iv_inv);
        objc2_dealloc_cls = cls;
      }
    }
  });
  return objc2_dealloc_cls;
}

void *objc2_on_dealloc(void *obj, void *box, void (*invoke)(void *)) {
  id target = (id)objc2_unwrap(obj);
  if (target == nil || box == NULL || invoke == NULL) {
    return NULL;
  }
  Class cls = objc2_ensure_dealloc_observer_class();
  if (cls == Nil) {
    return NULL;
  }
  objc2_callback_box_acquire(box);
  id obs = [[cls alloc] init];
  if (obs == nil) {
    objc2_callback_box_release(box);
    return NULL;
  }
  _Atomic(void *) *box_slot =
      (_Atomic(void *) *)((char *)(void *)obs + objc2_dealloc_box_off);
  objc2_dealloc_invoke_fn *inv_slot =
      (objc2_dealloc_invoke_fn *)((char *)(void *)obs + objc2_dealloc_inv_off);
  atomic_init(box_slot, box);
  *inv_slot = invoke;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    objc_setAssociatedObject(target, obs, obs,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  }
  @catch (NSException *e) {
    (void)e;
    objc2_dealloc_obs_disarm(obs, NULL);
    [obs release];
    return NULL;
  }
  return objc2_wrap(obs);
}

void objc2_dealloc_observer_disarm(void *obs_wrapper) {
  id obs = (id)objc2_unwrap(obs_wrapper);
  if (obs != nil && objc2_dealloc_cls != Nil &&
      objc_opt_isKindOfClass(obs, objc2_dealloc_cls)) {
    objc2_dealloc_obs_disarm(obs, NULL);
  }
}

/* --- Dynamic loading (dlopen / dlsym / load_framework) and C argv --- */

static char *objc2_bytes_cstr(moonbit_bytes_t bytes);

void *objc2_dlopen(void *path) {
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)path);
  if (cstr == NULL) {
    return NULL;
  }
  void *h = NULL;
  if (cstr[0] != '\0') {
    OBJC2_GIL_RELEASE_SCOPE;
    h = dlopen(cstr, RTLD_LAZY | RTLD_LOCAL);
  }
  free(cstr);
  return h;
}

void *objc2_dlsym(void *handle, void *name) {
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL) {
    return NULL;
  }
  void *h = handle == NULL ? RTLD_DEFAULT : handle;
  void *sym = cstr[0] != '\0' ? dlsym(h, cstr) : NULL;
  free(cstr);
  return sym;
}

int32_t objc2_dlclose(void *handle) {
  if (handle == NULL || handle == RTLD_DEFAULT || handle == RTLD_NEXT) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE;
  return dlclose(handle) == 0 ? 1 : 0;
}

int32_t objc2_load_framework(void *name) {
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL || cstr[0] == '\0') {
    free(cstr);
    return 0;
  }
  void *h = NULL;
  if (strchr(cstr, '/') != NULL) {
    OBJC2_GIL_RELEASE_SCOPE;
    h = dlopen(cstr, RTLD_LAZY | RTLD_GLOBAL);
  } else {
    const char *prefix = "/System/Library/Frameworks/";
    const char *mid = ".framework/";
    size_t n = strlen(cstr);
    size_t len = strlen(prefix) + n + strlen(mid) + n + 1;
    char *buf = (char *)malloc(len);
    if (buf != NULL) {
      snprintf(buf, len, "%s%s%s%s", prefix, cstr, mid, cstr);
      OBJC2_GIL_RELEASE_SCOPE;
      h = dlopen(buf, RTLD_LAZY | RTLD_GLOBAL);
      free(buf);
    }
  }
  free(cstr);
  return h != NULL ? 1 : 0;
}

void *objc2_c_argv_alloc(void *bytes_arr, int32_t count) {
  if (count < 0) {
    return NULL;
  }
  char **argv = (char **)calloc((size_t)count + 1, sizeof(char *));
  if (argv == NULL) {
    return NULL;
  }
  moonbit_bytes_t *items = (moonbit_bytes_t *)bytes_arr;
  for (int32_t i = 0; i < count; i++) {
    argv[i] = items != NULL ? objc2_bytes_cstr(items[i]) : strdup("");
    if (argv[i] == NULL) {
      argv[i] = strdup("");
    }
  }
  argv[count] = NULL;
  return (void *)argv;
}

void objc2_c_argv_free(void *argv_p, int32_t count) {
  if (argv_p == NULL) {
    return;
  }
  char **argv = (char **)argv_p;
  for (int32_t i = 0; i < count; i++) {
    free(argv[i]);
  }
  free(argv);
}

void *objc2_ptr_read_bytes(void *p, int32_t len) {
  OBJC2_GIL_HOLD_SCOPE;
  if (p == NULL || len <= 0) {
    return moonbit_make_bytes(0, 0);
  }
  moonbit_bytes_t b = moonbit_make_bytes_raw(len);
  if (b != NULL) {
    memcpy(b, p, (size_t)len);
  }
  return b;
}

void objc2_ptr_write_bytes(void *dst, void *src) {
  OBJC2_GIL_HOLD_SCOPE;
  if (dst == NULL || src == NULL) {
    return;
  }
  int32_t n = (int32_t)Moonbit_array_length((moonbit_bytes_t)src);
  if (n > 0) {
    memcpy(dst, src, (size_t)n);
  }
}

void objc2_ptr_write_bytes_slice(void *dst, void *src, int32_t offset,
                                 int32_t len) {
  OBJC2_GIL_HOLD_SCOPE;
  if (dst == NULL || src == NULL || offset < 0 || len <= 0) {
    return;
  }
  int32_t total = (int32_t)Moonbit_array_length((moonbit_bytes_t)src);
  if (offset > total) {
    return;
  }
  int32_t avail = total - offset;
  int32_t n = len < avail ? len : avail;
  if (n > 0) {
    memcpy(dst, (const uint8_t *)src + offset, (size_t)n);
  }
}

void *objc2_wrap_returned(void *result, int32_t family) {
  id obj = (id)result;
  if (obj == nil) {
    return NULL;
  }
  switch (family) {
  case OBJC2_FAMILY_ALLOC:
  case OBJC2_FAMILY_NEW:
  case OBJC2_FAMILY_COPY:
  case OBJC2_FAMILY_MUTABLE_COPY:
  case OBJC2_FAMILY_INIT:
    return objc2_wrap(obj);
  case OBJC2_FAMILY_OTHER:
  default:
    return objc2_wrap([obj retain]);
  }
}

void *objc2_wrap_claimed(void *result) {
  return objc2_wrap((id)result);
}

int32_t objc2_try(void (*f)(void *), void *ctx, void **error) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
    f(ctx);
    if (error != NULL) {
      *error = NULL;
    }
    return 0;
  } @catch (id exception) {
    /* Retain while still inside @catch; ownership is not guaranteed after. */
    if (error != NULL) {
      *error = exception != nil ? [exception retain] : nil;
    }
    return 1;
  }
}

void *objc2_nserror_take(void *error) {
  return objc2_wrap_returned(error, OBJC2_FAMILY_OTHER);
}

static _Thread_local id objc2_tls_exception = nil;
static _Thread_local id objc2_tls_nserror = nil;

static void objc2_drop_tls(id *slot) {
  if (*slot != nil) {
    [*slot release];
    *slot = nil;
  }
}

static void objc2_store_tls(id *slot, id obj) {
  objc2_drop_tls(slot);
  if (obj != nil) {
    *slot = obj;
  }
}

void objc2_catch_store(void *e) {
  id obj = (id)e;
  objc2_store_tls(&objc2_tls_exception, obj != nil ? [obj retain] : nil);
}

/* TLS holds a +1 id. Wrap as-is (any +1 family). */
static void *objc2_take_tls(id *slot) {
  id obj = *slot;
  *slot = nil;
  return objc2_wrap_returned(obj, OBJC2_FAMILY_ALLOC);
}

/* Cocoa convention: the return value decides success; the `NSError **`
 * slot is only meaningful on failure (methods may write it and still return
 * YES / non-nil). A success never leaves an error in TLS. */
void objc2_stash_nserror_failed(void *error, int32_t failed) {
  objc2_drop_tls(&objc2_tls_nserror);
  if (!failed) {
    return;
  }
  if (error != nil) {
    objc2_store_tls(&objc2_tls_nserror, [(id)error retain]);
  } else {
    NSError *missing =
        [NSError errorWithDomain:@"__objc2.missingError" code:0 userInfo:nil];
    objc2_store_tls(&objc2_tls_nserror, [missing retain]);
  }
}

/* +1 `__objc2.missingError` for a nil result with no NSError (`nil_result`). */
void *objc2_missing_nserror(void) {
  return objc2_wrap(
      [[NSError errorWithDomain:@"__objc2.missingError" code:0 userInfo:nil]
          retain]);
}

/* Scalar-pointer C arguments arrive as MoonBit `Bytes`; an empty buffer
 * stands for NULL (optional out-params, CGGradient default locations). */
void *objc2_bytes_or_null(void *b) {
  if (b == NULL || Moonbit_array_length((moonbit_bytes_t)b) == 0) {
    return NULL;
  }
  return b;
}

void *objc2_cstr_to_bytes(const char *utf8) {
  OBJC2_GIL_HOLD_SCOPE;
  if (utf8 == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  size_t n = strlen(utf8);
  if (n > (size_t)INT32_MAX) {
    n = (size_t)INT32_MAX;
  }
  moonbit_bytes_t b = moonbit_make_bytes_raw((int32_t)n);
  if (n > 0 && b != NULL) {
    memcpy(b, utf8, n);
  }
  return b;
}

/* MoonBit UTF-16 `String` → UTF-8 `Bytes` with a trailing NUL (`cstring`).
 * Surrogate pairs combine; a lone surrogate is encoded as its own 3-byte
 * sequence, exactly like the MoonBit `for c in s` loop this replaces. */
void *objc2_mbt_string_to_cstring(void *s) {
  OBJC2_GIL_HOLD_SCOPE;
  const uint16_t *u = (const uint16_t *)s;
  int32_t n = u != NULL ? (int32_t)Moonbit_array_length(u) : 0;
  int64_t need = 1;
  for (int32_t i = 0; i < n; i++) {
    uint32_t c = u[i];
    if (c < 0x80) {
      need += 1;
    } else if (c < 0x800) {
      need += 2;
    } else if (c >= 0xD800 && c <= 0xDBFF && i + 1 < n && u[i + 1] >= 0xDC00 &&
               u[i + 1] <= 0xDFFF) {
      need += 4;
      i++;
    } else {
      need += 3;
    }
  }
  if (need > INT32_MAX) {
    need = INT32_MAX;
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)need);
  if (out == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  int64_t k = 0;
  for (int32_t i = 0; i < n && k < need - 1; i++) {
    uint32_t c = u[i];
    if (c < 0x80) {
      out[k++] = (uint8_t)c;
    } else if (c < 0x800) {
      if (k + 2 > need - 1) {
        break;
      }
      out[k++] = (uint8_t)(0xC0 | (c >> 6));
      out[k++] = (uint8_t)(0x80 | (c & 0x3F));
    } else if (c >= 0xD800 && c <= 0xDBFF && i + 1 < n && u[i + 1] >= 0xDC00 &&
               u[i + 1] <= 0xDFFF) {
      if (k + 4 > need - 1) {
        break;
      }
      uint32_t cp = 0x10000 + ((c - 0xD800) << 10) + (u[i + 1] - 0xDC00);
      i++;
      out[k++] = (uint8_t)(0xF0 | (cp >> 18));
      out[k++] = (uint8_t)(0x80 | ((cp >> 12) & 0x3F));
      out[k++] = (uint8_t)(0x80 | ((cp >> 6) & 0x3F));
      out[k++] = (uint8_t)(0x80 | (cp & 0x3F));
    } else {
      if (k + 3 > need - 1) {
        break;
      }
      out[k++] = (uint8_t)(0xE0 | (c >> 12));
      out[k++] = (uint8_t)(0x80 | ((c >> 6) & 0x3F));
      out[k++] = (uint8_t)(0x80 | (c & 0x3F));
    }
  }
  /* Explicitly NUL-terminate (and zero any clamped tail). */
  if (k < need - 1) {
    memset(out + k, 0, (size_t)(need - k));
  } else {
    out[k] = 0;
  }
  return out;
}

void *objc2_cstr_to_bytes_free(char *utf8) {
  void *b = objc2_cstr_to_bytes(utf8);
  free(utf8);
  return b;
}

static moonbit_bytes_t objc2_nsstring_bytes(NSString *s) {
  if (s == nil) {
    return objc2_cstr_to_bytes("");
  }
  return objc2_cstr_to_bytes([s UTF8String]);
}

static char *objc2_bytes_cstr(moonbit_bytes_t bytes) {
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

/* --- class_get / sel_register lookup cache ---
 *
 * Generated bindings call `sel_register(b"hash")` (and `class_get`) on every
 * method call. The libobjc lookups hash the string under a lock; together with
 * the NUL-terminated copy they cost ~3-5x the objc_msgSend itself.
 *
 * MoonBit `b"..."` literals are static objects (immortal RC, never freed or
 * moved) and Bytes are immutable, so the literal's address identifies its
 * contents for the life of the process. The cache is keyed on that address
 * and only ever holds static objects; any other Bytes takes the uncached path,
 * so a freed-and-reused heap address can never alias a stale entry.
 *
 * Insert-only open addressing: a slot's key is claimed once with a CAS and
 * never changes; the value is published after it (release) and readers treat
 * a zero value as a miss. No locks, no frees; a full probe window is a miss. */

#define OBJC2_LOOKUP_CACHE_BITS 12
#define OBJC2_LOOKUP_CACHE_SIZE (1u << OBJC2_LOOKUP_CACHE_BITS)
#define OBJC2_LOOKUP_CACHE_PROBES 8

typedef struct {
  _Atomic(uintptr_t) key;
  _Atomic(uintptr_t) value;
} objc2_lookup_slot_t;

static objc2_lookup_slot_t objc2_sel_cache[OBJC2_LOOKUP_CACHE_SIZE];
static objc2_lookup_slot_t objc2_class_cache[OBJC2_LOOKUP_CACHE_SIZE];
static objc2_lookup_slot_t objc2_sym_cache[OBJC2_LOOKUP_CACHE_SIZE];

static inline int objc2_bytes_is_static(moonbit_bytes_t b) {
#if defined(MOONBIT_STATIC_RC_COUNT) && defined(MOONBIT_RC_COUNT_SHIFT) &&     \
    defined(MOONBIT_RC_COUNT_VALUE_MASK)
  if (b == NULL) {
    return 0;
  }
  uint32_t rc = (uint32_t)Moonbit_object_header(b)->rc;
  return ((rc >> MOONBIT_RC_COUNT_SHIFT) & MOONBIT_RC_COUNT_VALUE_MASK) ==
         (uint32_t)MOONBIT_STATIC_RC_COUNT;
#else
  (void)b;
  return 0;
#endif
}

static inline uint32_t objc2_lookup_hash(uintptr_t key) {
  return (uint32_t)(((uint64_t)key * 0x9E3779B97F4A7C15ull) >>
                    (64 - OBJC2_LOOKUP_CACHE_BITS));
}

static inline void *objc2_lookup_get(objc2_lookup_slot_t *table,
                                     uintptr_t key) {
  uint32_t h = objc2_lookup_hash(key);
  for (uint32_t i = 0; i < OBJC2_LOOKUP_CACHE_PROBES; i++) {
    objc2_lookup_slot_t *s = &table[(h + i) & (OBJC2_LOOKUP_CACHE_SIZE - 1)];
    uintptr_t k = atomic_load_explicit(&s->key, memory_order_acquire);
    if (k == key) {
      return (void *)atomic_load_explicit(&s->value, memory_order_acquire);
    }
    if (k == 0) {
      return NULL;
    }
  }
  return NULL;
}

static inline void objc2_lookup_put(objc2_lookup_slot_t *table, uintptr_t key,
                                    void *value) {
  if (value == NULL) {
    return;
  }
  uint32_t h = objc2_lookup_hash(key);
  for (uint32_t i = 0; i < OBJC2_LOOKUP_CACHE_PROBES; i++) {
    objc2_lookup_slot_t *s = &table[(h + i) & (OBJC2_LOOKUP_CACHE_SIZE - 1)];
    uintptr_t expected = 0;
    if (atomic_compare_exchange_strong_explicit(&s->key, &expected, key,
                                                memory_order_acq_rel,
                                                memory_order_acquire) ||
        expected == key) {
      /* Every writer for `key` stores the same value (same name). */
      atomic_store_explicit(&s->value, (uintptr_t)value, memory_order_release);
      return;
    }
  }
}

/* Copy `name` into a NUL-terminated C string, on the stack when it fits. */
#define OBJC2_WITH_CSTR(name, cstr, body)                                      \
  do {                                                                         \
    int32_t objc2_n_ = (name) ? (int32_t)Moonbit_array_length(name) : 0;       \
    char objc2_buf_[128];                                                      \
    char *cstr = objc2_n_ < (int32_t)sizeof(objc2_buf_)                        \
                     ? objc2_buf_                                              \
                     : (char *)malloc((size_t)objc2_n_ + 1);                   \
    if (cstr != NULL) {                                                        \
      if (objc2_n_ > 0) {                                                      \
        memcpy(cstr, (name), (size_t)objc2_n_);                                \
      }                                                                        \
      cstr[objc2_n_] = '\0';                                                   \
      body;                                                                    \
      if (cstr != objc2_buf_) {                                                \
        free(cstr);                                                            \
      }                                                                        \
    }                                                                          \
  } while (0)

__attribute__((noinline))
static void *objc2_class_get_slow(moonbit_bytes_t name, int cacheable) {
  Class cls = Nil;
  OBJC2_WITH_CSTR(name, cstr, cls = objc_getClass(cstr));
  /* Only found classes are cached: a missing class may be registered later
   * (define_class, a framework loaded on demand). */
  if (cacheable && cls != Nil) {
    objc2_lookup_put(objc2_class_cache, (uintptr_t)name, (void *)cls);
  }
  return (void *)cls;
}

void *objc2_class_get(moonbit_bytes_t name) {
  int cacheable = objc2_bytes_is_static(name);
  if (__builtin_expect(cacheable != 0, 1)) {
    void *hit = objc2_lookup_get(objc2_class_cache, (uintptr_t)name);
    if (__builtin_expect(hit != NULL, 1)) {
      return hit;
    }
  }
  return objc2_class_get_slow(name, cacheable);
}

__attribute__((noinline))
static void *objc2_sel_register_slow(moonbit_bytes_t name, int cacheable) {
  SEL sel = NULL;
  OBJC2_WITH_CSTR(name, cstr, sel = sel_registerName(cstr));
  if (cacheable && sel != NULL) {
    objc2_lookup_put(objc2_sel_cache, (uintptr_t)name, (void *)sel);
  }
  return (void *)sel;
}

void *objc2_sel_register(moonbit_bytes_t name) {
  int cacheable = objc2_bytes_is_static(name);
  if (__builtin_expect(cacheable != 0, 1)) {
    void *hit = objc2_lookup_get(objc2_sel_cache, (uintptr_t)name);
    if (__builtin_expect(hit != NULL, 1)) {
      return hit;
    }
  }
  return objc2_sel_register_slow(name, cacheable);
}

__attribute__((noinline))
static void *objc2_sym_lookup_slow(moonbit_bytes_t name, int cacheable) {
  void *sym = NULL;
  OBJC2_WITH_CSTR(name, cstr, sym = dlsym(RTLD_DEFAULT, cstr));
  if (cacheable && sym != NULL) {
    objc2_lookup_put(objc2_sym_cache, (uintptr_t)name, sym);
  }
  return sym;
}

static inline void *objc2_sym_lookup(moonbit_bytes_t name) {
  int cacheable = objc2_bytes_is_static(name);
  if (__builtin_expect(cacheable != 0, 1)) {
    void *hit = objc2_lookup_get(objc2_sym_cache, (uintptr_t)name);
    if (__builtin_expect(hit != NULL, 1)) {
      return hit;
    }
  }
  return objc2_sym_lookup_slow(name, cacheable);
}

void *objc2_sel_name(void *sel) {
  if (sel == NULL) {
    return objc2_cstr_to_bytes("");
  }
  return objc2_cstr_to_bytes(sel_getName((SEL)sel));
}

void *objc2_class_name(void *cls) {
  if (cls == NULL) {
    return objc2_cstr_to_bytes("");
  }
  return objc2_cstr_to_bytes(class_getName((Class)cls));
}

static int objc2_instance(void *obj, void *sel, id *receiver, SEL *op) {
  *receiver = objc2_unwrap(obj);
  *op = (SEL)sel;
  return *receiver != nil && *op != NULL;
}

static int objc2_instance_family(void *obj, void *sel, int32_t family,
                                 id *receiver, SEL *op) {
  /* No send without a selector: do not take the init retain (it would leak). */
  *receiver = (family == OBJC2_FAMILY_INIT && sel != NULL)
                  ? (id)objc2_unwrap_init(obj)
                  : (id)objc2_unwrap(obj);
  *op = (SEL)sel;
  return *receiver != nil && *op != NULL;
}

void *objc2_msg_send_id(void *receiver, void *sel, int32_t family) {
  id obj = (id)receiver;
  SEL op = (SEL)sel;
  if (obj == nil || op == NULL) {
    return NULL;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL))objc_msgSend)(obj, op));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_id_object(void *obj, void *sel, int32_t family) {
  id receiver = (family == OBJC2_FAMILY_INIT && sel != NULL)
                    ? (id)objc2_unwrap_init(obj)
                    : (id)objc2_unwrap(obj);
  return objc2_msg_send_id(receiver, sel, family);
}

void objc2_msg_send_void(void *obj, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, SEL))objc_msgSend)(receiver, op);
  }
  OBJC2_CATCH_VOID
}

int32_t objc2_msg_send_bool(void *obj, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL result = ((BOOL (*)(id, SEL))objc_msgSend)(receiver, op);
    return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_msg_send_i32(void *obj, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return ((int32_t (*)(id, SEL))objc_msgSend)(receiver, op);
  }
  OBJC2_CATCH_RET(0)
}

int64_t objc2_msg_send_i64(void *obj, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return ((int64_t (*)(id, SEL))objc_msgSend)(receiver, op);
  }
  OBJC2_CATCH_RET(0)
}

double objc2_msg_send_f64(void *obj, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return 0.0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return ((double (*)(id, SEL))objc_msgSend)(receiver, op);
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_msg_send_f32(void *obj, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return 0.0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return (double)((float (*)(id, SEL))objc_msgSend)(receiver, op);
  }
  OBJC2_CATCH_RET(0.0)
}

void *objc2_msg_send_id_id(void *obj, void *sel, void *arg, int32_t family) {
  id receiver;
  SEL op;
  if (!objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id(*)(id, SEL, id))objc_msgSend)(receiver, op, objc2_unwrap(arg)));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_id_id_class(void *receiver, void *sel, void *arg,
                                int32_t family) {
  id obj = (id)receiver;
  SEL op = (SEL)sel;
  if (obj == nil || op == NULL) {
    return NULL;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id(*)(id, SEL, id))objc_msgSend)(obj, op, objc2_unwrap(arg)));
  }
  OBJC2_CATCH_RET(NULL)
}

int32_t objc2_msg_send_bool_id(void *obj, void *sel, void *arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL result =
        ((BOOL(*)(id, SEL, id))objc_msgSend)(receiver, op, objc2_unwrap(arg));
    return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

void *objc2_msg_send_cstr(void *obj, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return objc2_cstr_to_bytes("");
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    const char *utf8 = ((const char *(*)(id, SEL))objc_msgSend)(receiver, op);
    return objc2_cstr_to_bytes(utf8);
  }
  OBJC2_CATCH_RET(objc2_cstr_to_bytes(""))
}

void *objc2_msg_send_ptr(void *obj, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return NULL;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return ((void *(*)(id, SEL))objc_msgSend)(receiver, op);
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_id_cstr(void *receiver, void *sel, void *bytes,
                            int32_t family) {
  id obj = (id)receiver;
  SEL op = (SEL)sel;
  if (obj == nil || op == NULL) {
    return NULL;
  }
  /* `bytes` is borrowed by the calling MoonBit frame: copying it needs no
   * lock. The send itself runs with the MoonBit lock released like every
   * other trampoline (it used to hold it across objc_msgSend). */
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)bytes);
  if (cstr == NULL) {
    return NULL;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    if (family == OBJC2_FAMILY_OTHER) {
      id result = OBJC2_CLAIM_ARV(
          ((id(*)(id, SEL, const char *))objc_msgSend)(obj, op, cstr));
      free(cstr);
      return objc2_wrap_claimed(result);
    }
    id result = ((id(*)(id, SEL, const char *))objc_msgSend)(obj, op, cstr);
    free(cstr);
    return objc2_wrap_returned(result, family);
  } @catch (id objc2_caught) {
    free(cstr);
    objc2_catch_store(objc2_caught);
    return NULL;
  }
}

void *objc2_msg_send_id_u64(void *obj, void *sel, int64_t index,
                           int32_t family) {
  id receiver;
  SEL op;
  if (!objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id(*)(id, SEL, uint64_t))objc_msgSend)(receiver, op, (uint64_t)index));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_id_ptr_u64(void *receiver, void *sel, void *bytes,
                               int64_t len, int32_t family) {
  id obj = (id)receiver;
  SEL op = (SEL)sel;
  if (obj == nil || op == NULL) {
    return NULL;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id(*)(id, SEL, const void *, uint64_t))objc_msgSend)(
            obj, op, bytes, (uint64_t)len));
  }
  OBJC2_CATCH_RET(NULL)
}

/* Decode UTF-8 to UTF-16, replacing each maximal invalid subsequence with
 * U+FFFD (WHATWG / `String::from_utf8_lossy`). Caller frees. */
static unichar *objc2_utf8_lossy_utf16(const uint8_t *s, size_t n,
                                       size_t *out_len) {
  unichar *out = (unichar *)malloc((n > 0 ? n : 1) * sizeof(unichar));
  if (out == NULL) {
    return NULL;
  }
  size_t i = 0, k = 0;
  while (i < n) {
    uint8_t c = s[i];
    uint32_t cp;
    size_t need;
    uint8_t lo = 0x80, hi = 0xBF;
    if (c < 0x80) {
      out[k++] = c;
      i++;
      continue;
    } else if (c >= 0xC2 && c <= 0xDF) {
      need = 1;
      cp = c & 0x1F;
    } else if (c >= 0xE0 && c <= 0xEF) {
      need = 2;
      cp = c & 0x0F;
      if (c == 0xE0) lo = 0xA0;
      if (c == 0xED) hi = 0x9F;
    } else if (c >= 0xF0 && c <= 0xF4) {
      need = 3;
      cp = c & 0x07;
      if (c == 0xF0) lo = 0x90;
      if (c == 0xF4) hi = 0x8F;
    } else {
      out[k++] = 0xFFFD;
      i++;
      continue;
    }
    size_t j = 1;
    for (; j <= need; j++) {
      if (i + j >= n) break;
      uint8_t cc = s[i + j];
      if (cc < lo || cc > hi) break;
      lo = 0x80;
      hi = 0xBF;
      cp = (cp << 6) | (cc & 0x3F);
    }
    if (j <= need) {
      out[k++] = 0xFFFD;
      i += j;
      continue;
    }
    i += need + 1;
    if (cp >= 0x10000) {
      cp -= 0x10000;
      out[k++] = (unichar)(0xD800 + (cp >> 10));
      out[k++] = (unichar)(0xDC00 + (cp & 0x3FF));
    } else {
      out[k++] = (unichar)cp;
    }
  }
  *out_len = k;
  return out;
}

void *objc2_nsstring_from_utf8(moonbit_bytes_t utf8) {
  int32_t n = utf8 ? (int32_t)Moonbit_array_length(utf8) : 0;
  NSString *s = [[NSString alloc] initWithBytes:utf8
                                         length:(NSUInteger)n
                                       encoding:NSUTF8StringEncoding];
  if (s == nil) {
    /* Invalid UTF-8 makes -initWithBytes: return nil, but the MoonBit result
     * type is a non-nullable `Object`: a NULL here would crash on the first
     * use or decref. Decode lossily instead. */
    size_t len = 0;
    unichar *u = objc2_utf8_lossy_utf16((const uint8_t *)utf8, (size_t)n, &len);
    if (u != NULL) {
      s = [[NSString alloc] initWithCharacters:u length:(NSUInteger)len];
      free(u);
    }
    if (s == nil) {
      s = [@"" retain];
    }
  }
  return objc2_wrap_returned(s, OBJC2_FAMILY_INIT);
}

int32_t objc2_nsstring_length(void *obj) {
  NSString *s = objc2_unwrap(obj);
  if (s == nil) {
    return 0;
  }
  return (int32_t)s.length;
}

typedef struct {
  id receiver;
  SEL op;
  id result;
} objc2_try_send_t;

static void objc2_do_msg_send_void(void *p) {
  objc2_try_send_t *c = (objc2_try_send_t *)p;
  ((void (*)(id, SEL))objc_msgSend)(c->receiver, c->op);
}

static void objc2_do_msg_send_id(void *p) {
  objc2_try_send_t *c = (objc2_try_send_t *)p;
  c->result = ((id(*)(id, SEL))objc_msgSend)(c->receiver, c->op);
}

void *objc2_try_msg_send_void(void *obj, void *sel) {
  objc2_try_send_t ctx;
  if (!objc2_instance(obj, sel, &ctx.receiver, &ctx.op)) {
    return NULL;
  }
  ctx.result = nil;
  id caught = nil;
  if (objc2_try(objc2_do_msg_send_void, &ctx, (void **)&caught)) {
    return objc2_wrap_returned(caught, OBJC2_FAMILY_ALLOC);
  }
  return NULL;
}

void *objc2_try_msg_send_id_object(void *obj, void *sel, int32_t family) {
  objc2_drop_tls(&objc2_tls_exception);
  objc2_try_send_t ctx;
  if (!objc2_instance_family(obj, sel, family, &ctx.receiver, &ctx.op)) {
    return NULL;
  }
  ctx.result = nil;
  id caught = nil;
  if (objc2_try(objc2_do_msg_send_id, &ctx, (void **)&caught)) {
    objc2_store_tls(&objc2_tls_exception, caught);
    return NULL;
  }
  return objc2_wrap_returned(ctx.result, family);
}

void *objc2_take_exception(void) {
  return objc2_take_tls(&objc2_tls_exception);
}

/* Drop a stale caught exception (sends that do not surface it leave it in
 * TLS) before a send whose exception the caller will check. */
void objc2_clear_exception(void) { objc2_drop_tls(&objc2_tls_exception); }

/* errno-style status of the last generated C function whose status return
 * was folded into an out-param result (`CGLChoosePixelFormat` →
 * `CGLPixelFormatObj`, `OSStatus` + `T **`). */
static _Thread_local int32_t objc2_tls_last_status;

void objc2_set_last_status(int32_t status) { objc2_tls_last_status = status; }

int32_t objc2_last_status(void) { return objc2_tls_last_status; }

static moonbit_string_t objc2_copy_nsstring_utf16(NSString *ns);

/* `CFErrorRef *` out-parameter of generated C stubs. The stub passes this
 * slot (cleared first, dropping an error nobody took); the MoonBit wrapper
 * drains it with `objc2_take_cferror` (`CFError` is toll-free bridged to
 * `NSError`; the Create-rule +1 transfers to the wrapper). */
static _Thread_local void *objc2_tls_cferror = NULL;

void **objc2_cferror_slot(void) {
  if (objc2_tls_cferror != NULL) {
    CFRelease(objc2_tls_cferror);
    objc2_tls_cferror = NULL;
  }
  return &objc2_tls_cferror;
}

void *objc2_take_cferror(void) {
  void *e = objc2_tls_cferror;
  objc2_tls_cferror = NULL;
  if (e == NULL) {
    return NULL;
  }
  return objc2_wrap_returned(e, OBJC2_FAMILY_ALLOC);
}

/* `SecCopyErrorMessageString` (Security, looked up at run time so the
 * runtime does not link Security) for an `OSStatus`. Empty when the
 * function or a message is unavailable. */
typedef CFStringRef (*objc2_sec_msg_fn)(int32_t, void *);

static objc2_sec_msg_fn objc2_get_sec_msg(void) {
  static objc2_sec_msg_fn fn = NULL;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    void *h = dlopen("/System/Library/Frameworks/Security.framework/Security",
                     RTLD_LAZY | RTLD_LOCAL);
    if (h != NULL) {
      fn = (objc2_sec_msg_fn)dlsym(h, "SecCopyErrorMessageString");
    }
  });
  return fn;
}

void *objc2_sec_error_message(int32_t code) {
  objc2_sec_msg_fn fn = objc2_get_sec_msg();
  CFStringRef s = NULL;
  if (fn != NULL) {
    OBJC2_GIL_RELEASE_SCOPE;
    s = fn(code, NULL);
  }
  OBJC2_GIL_HOLD_SCOPE;
  if (s == NULL) {
    return moonbit_make_string_raw(0);
  }
  moonbit_string_t out = objc2_copy_nsstring_utf16((NSString *)s);
  CFRelease(s);
  return out;
}

/* `mach_error_string` (Mach and IOKit codes). */
void *objc2_mach_error_text(int32_t code) {
  const char *s = mach_error_string((mach_error_t)code);
  OBJC2_GIL_HOLD_SCOPE;
  CFStringRef cf = CFStringCreateWithCString(NULL, s != NULL ? s : "",
                                             kCFStringEncodingUTF8);
  if (cf == NULL) {
    return moonbit_make_string_raw(0);
  }
  moonbit_string_t out = objc2_copy_nsstring_utf16((NSString *)cf);
  CFRelease(cf);
  return out;
}

typedef struct {
  id receiver;
  SEL op;
  NSError *slot;
  id result;
} objc2_send_error_t;

static void objc2_do_msg_send_id_error(void *p) {
  objc2_send_error_t *c = (objc2_send_error_t *)p;
  c->result =
      ((id(*)(id, SEL, NSError **))objc_msgSend)(c->receiver, c->op, &c->slot);
}

void *objc2_msg_send_id_error(void *obj, void *sel, int32_t family) {
  objc2_drop_tls(&objc2_tls_nserror);
  objc2_drop_tls(&objc2_tls_exception);
  objc2_send_error_t ctx;
  if (!objc2_instance_family(obj, sel, family, &ctx.receiver, &ctx.op)) {
    return NULL;
  }
  ctx.slot = nil;
  ctx.result = nil;
  id caught = nil;
  if (objc2_try(objc2_do_msg_send_id_error, &ctx, (void **)&caught)) {
    objc2_store_tls(&objc2_tls_exception, caught);
    return NULL;
  }
  /* nil decides failure; an error written alongside a result is ignored. */
  objc2_stash_nserror_failed(ctx.result == nil ? ctx.slot : nil,
                             ctx.result == nil ? 1 : 0);
  return objc2_wrap_returned(ctx.result, family);
}

/* `stash_nserror_failed` for handwritten covers: GC `Object` / sentinel. */
void objc2_stash_nserror_failed_object(void *err, int32_t failed) {
  objc2_stash_nserror_failed(objc2_unwrap(err), failed);
}

void *objc2_take_nserror(void) {
  return objc2_take_tls(&objc2_tls_nserror);
}

int32_t objc2_exception_code(void *exc) {
  (void)exc;
  /* NSException has name/reason, not NSError.code. */
  return 0;
}

moonbit_bytes_t objc2_exception_message(void *exc) {
  NSException *e = objc2_unwrap(exc);
  if (e == nil) {
    return objc2_cstr_to_bytes("");
  }
  NSString *name = [e name];
  NSString *reason = [e reason];
  if (name != nil && reason != nil) {
    NSString *combined =
        [NSString stringWithFormat:@"%@: %@", name, reason];
    return objc2_nsstring_bytes(combined);
  }
  if (reason != nil) {
    return objc2_nsstring_bytes(reason);
  }
  return objc2_nsstring_bytes(name);
}

int32_t objc2_nserror_code(void *err) {
  NSError *e = objc2_unwrap(err);
  if (e == nil) {
    return 0;
  }
  return (int32_t)[e code];
}

moonbit_bytes_t objc2_nserror_domain(void *err) {
  NSError *e = objc2_unwrap(err);
  if (e == nil) {
    return objc2_cstr_to_bytes("");
  }
  return objc2_nsstring_bytes([e domain]);
}

moonbit_bytes_t objc2_nserror_message(void *err) {
  NSError *e = objc2_unwrap(err);
  if (e == nil) {
    return objc2_cstr_to_bytes("");
  }
  return objc2_nsstring_bytes([e localizedDescription]);
}

/*
 * Apple Block ABI (https://clang.llvm.org/docs/Block-ABI-Apple.html).
 * BLOCK_HAS_COPY_DISPOSE = 1<<25 so _Block_copy runs copy/dispose.
 * FuncRef `call` is a raw pointer; `closure` is a MoonBit GC object.
 */
#define OBJC2_BLOCK_HAS_COPY_DISPOSE (1 << 25)
/* Extended type signature in the descriptor (`_Block_signature`). XPC
 * (NSXPCConnection reply blocks) and NSInvocation-based Block callers
 * reject Blocks without one ("Block was not compiled using a compiler
 * that inserts type information"). */
#define OBJC2_BLOCK_HAS_SIGNATURE (1 << 30)

/* Signature strings use clang's layout (`v20@?0B8@12`); BOOL is `B` where
 * BOOL is bool (arm64, iOS) and `c` on x86_64 macOS. */
#if defined(OBJC_BOOL_IS_BOOL) && OBJC_BOOL_IS_BOOL
#define OBJC2_SIG_B "B"
#else
#define OBJC2_SIG_B "c"
#endif

/* struct objc2_block_descriptor / struct objc2_mbt_block: runtime.h. */

const char *_Block_signature(void *aBlock);

/* Invoke paths read `closure` through this (an acquire load) because the
 * dispose helper may clear it on another thread; see below. */
static inline void *objc2_blk_closure(struct objc2_mbt_block *b) {
  return __atomic_load_n(&b->closure, __ATOMIC_ACQUIRE);
}

/* The Block refcount lives in libsystem_blocks (uninstrumented), so the
 * happens-before between the copy on one thread and the final release on a
 * GCD worker is invisible to ThreadSanitizer. Accessing `closure` with
 * acquire/release atomics makes that ordering explicit (and costs nothing
 * on arm64 / x86_64 beyond a plain load / exchange). */
void objc2_block_copy_helper(void *dst, void *src) {
  OBJC2_GIL_HOLD_SCOPE;
  struct objc2_mbt_block *d = (struct objc2_mbt_block *)dst;
  (void)src;
  void *c = __atomic_load_n(&d->closure, __ATOMIC_ACQUIRE);
  if (c != NULL) {
    moonbit_incref(c);
    if (g_objc2_next_blk_any_thread != 0 || pthread_main_np() == 0) {
      objc2_any_thread_blk_add(d);
      objc2_gil_source_acquire();
    }
  }
  __atomic_store_n(&d->closure, c, __ATOMIC_RELEASE);
}

void objc2_block_dispose_helper(void *src) {
  struct objc2_mbt_block *s = (struct objc2_mbt_block *)src;
  void *c = __atomic_exchange_n(&s->closure, NULL, __ATOMIC_ACQ_REL);
  if (c != NULL) {
    int32_t was_any = objc2_any_thread_blk_take(s);
    objc2_release_mbt_ptr(c);
    if (was_any) {
      objc2_gil_source_release();
    }
  }
}

#define OBJC2_MBT_DESC(tag, sig)                                               \
  static struct objc2_block_descriptor objc2_mbt_desc_##tag = {                \
      0,                                                                       \
      sizeof(struct objc2_mbt_block),                                          \
      objc2_block_copy_helper,                                                 \
      objc2_block_dispose_helper,                                              \
      sig,                                                                     \
      NULL,                                                                    \
  }

OBJC2_MBT_DESC(void, "v8@?0");
OBJC2_MBT_DESC(id, "v16@?0@8");
OBJC2_MBT_DESC(id_id, "v24@?0@8@16");
OBJC2_MBT_DESC(id_id_id, "v32@?0@8@16@24");
OBJC2_MBT_DESC(bool_id, "v20@?0" OBJC2_SIG_B "8@12");
OBJC2_MBT_DESC(bool, "v12@?0" OBJC2_SIG_B "8");
OBJC2_MBT_DESC(i64, "v16@?0q8");
OBJC2_MBT_DESC(id_idx_stop, "v32@?0@8Q16^" OBJC2_SIG_B "24");
OBJC2_MBT_DESC(id_id_stop, "v32@?0@8@16^" OBJC2_SIG_B "24");
OBJC2_MBT_DESC(comparator, "q24@?0@8@16");
OBJC2_MBT_DESC(predicate, OBJC2_SIG_B "16@?0@8");
OBJC2_MBT_DESC(id_bool, "v20@?0@8" OBJC2_SIG_B "16");
OBJC2_MBT_DESC(f64, "v16@?0d8");
OBJC2_MBT_DESC(i32, "v12@?0i8");
OBJC2_MBT_DESC(u32, "v12@?0I8");
OBJC2_MBT_DESC(id_f64, "v24@?0@8d16");
OBJC2_MBT_DESC(ret_id, "@8@?0");
OBJC2_MBT_DESC(id_ret_id, "@16@?0@8");
OBJC2_MBT_DESC(f64_ret_id, "@16@?0d8");
OBJC2_MBT_DESC(i64_ret_id, "@16@?0q8");
OBJC2_MBT_DESC(ret_bool, OBJC2_SIG_B "8@?0");
OBJC2_MBT_DESC(ret_i64, "q8@?0");
OBJC2_MBT_DESC(id_ret_i64, "q16@?0@8");
OBJC2_MBT_DESC(ret_f64, "d8@?0");
OBJC2_MBT_DESC(id_ret_f64, "d16@?0@8");
OBJC2_MBT_DESC(f64_ret_f64, "d16@?0d8");
OBJC2_MBT_DESC(i64_id, "v24@?0q8@16");

static void objc2_block_finalize(void *p) {
  objc2_object_t *o = (objc2_object_t *)p;
  if (o->obj != nil) {
    void *blk = (void *)o->obj;
    o->obj = nil;
    objc2_release_block_gil_safe(blk);
  }
}

static void *objc2_wrap_block(id block) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_maybe_drain_deferred();
  if (block == nil) {
    return NULL;
  }
  objc2_object_t *o =
      (objc2_object_t *)moonbit_make_external_object(objc2_block_finalize,
                                                     sizeof(id));
  o->obj = block;
  return o;
}

void *objc2_wrap_block_returned(void *block) {
  id b = (id)block;
  if (b == nil) {
    return NULL;
  }
  return objc2_wrap_block((id)_Block_copy(b));
}

/* --- Zero-allocation static `_NSConcreteGlobalBlock` no-op blocks ---
 * Never allocate via `_Block_copy`, never increment `objc2_gil_sources`, and
 * never acquire `objc2_gil` on invoke (safe on Mach real-time threads). */
extern void *_NSConcreteGlobalBlock[];
#define OBJC2_BLOCK_IS_GLOBAL (1 << 28)

struct objc2_global_block_descriptor {
  unsigned long reserved;
  unsigned long size;
  const char *signature;
  const char *layout;
};

struct objc2_global_block {
  void *isa;
  int flags;
  int reserved;
  void (*invoke)(void *, ...);
  struct objc2_global_block_descriptor *descriptor;
};

static void objc2_noop_invoke_void(void *block) { (void)block; }
static void objc2_noop_invoke_id(void *block, id a0) {
  (void)block;
  (void)a0;
}
static void objc2_noop_invoke_bool(void *block, BOOL a0) {
  (void)block;
  (void)a0;
}
static void objc2_noop_invoke_bool_id(void *block, BOOL a0, id a1) {
  (void)block;
  (void)a0;
  (void)a1;
}

#define OBJC2_GLOBAL_NOOP_BLOCK(tag, fn, sig)                                  \
  static struct objc2_global_block_descriptor objc2_global_desc_##tag = {      \
      0, sizeof(struct objc2_global_block), sig, NULL};                        \
  static struct objc2_global_block objc2_global_blk_##tag = {                  \
      _NSConcreteGlobalBlock,                                                  \
      OBJC2_BLOCK_IS_GLOBAL | OBJC2_BLOCK_HAS_SIGNATURE,                       \
      0,                                                                       \
      (void (*)(void *, ...))fn,                                               \
      &objc2_global_desc_##tag,                                                \
  };                                                                           \
  void *objc2_block_noop_##tag(void) {                                         \
    return objc2_wrap_block((id)&objc2_global_blk_##tag);                      \
  }

OBJC2_GLOBAL_NOOP_BLOCK(void, objc2_noop_invoke_void, "v8@?0")
OBJC2_GLOBAL_NOOP_BLOCK(id, objc2_noop_invoke_id, "v16@?0@8")
OBJC2_GLOBAL_NOOP_BLOCK(bool, objc2_noop_invoke_bool, "v12@?0" OBJC2_SIG_B "8")
OBJC2_GLOBAL_NOOP_BLOCK(bool_id, objc2_noop_invoke_bool_id,
                        "v20@?0" OBJC2_SIG_B "8@12")

static pthread_mutex_t objc2_mbt_bg_mu;
static pthread_once_t objc2_mbt_bg_mu_once = PTHREAD_ONCE_INIT;

static void objc2_init_bg_mu(void) {
  pthread_mutexattr_t attr;
  pthread_mutexattr_init(&attr);
  pthread_mutexattr_settype(&attr, PTHREAD_MUTEX_RECURSIVE);
  pthread_mutex_init(&objc2_mbt_bg_mu, &attr);
  pthread_mutexattr_destroy(&attr);
}

/* Callbacks hold the MoonBit lock (OBJC2_GIL_HOLD_SCOPE); this only drains
 * deferred decrefs on the main thread. */
static inline void objc2_bg_enter(int on_main) {
  if (on_main) {
    objc2_maybe_drain_deferred();
  }
}

static inline void objc2_bg_leave(int on_main) { (void)on_main; }

/* §23.4 Step 2: MainOnly affinity enforcement BEFORE OBJC2_GIL_HOLD_SCOPE.
 * Zero overhead on the main thread (single predicted-not-taken branch). */
#define OBJC2_MAIN_HOP_VOID(blk, call_expr)                                    \
  if (__builtin_expect(pthread_main_np() == 0, 0) && (blk) != NULL &&          \
      !objc2_blk_is_any_thread((blk))) {                                       \
    objc2_block_record_main_hop_tag(__func__);                                 \
    struct objc2_mbt_block *objc2_bc_ =                                        \
        (struct objc2_mbt_block *)_Block_copy((blk));                          \
    dispatch_async(dispatch_get_main_queue(), ^{                               \
      call_expr;                                                               \
      _Block_release(objc2_bc_);                                               \
    });                                                                        \
    return;                                                                    \
  }

#define OBJC2_MAIN_AFFINITY_OR_RET(blk, tag, zero)                             \
  if (__builtin_expect(pthread_main_np() == 0, 0) && (blk) != NULL &&          \
      !objc2_blk_is_any_thread((blk))) {                                       \
    objc2_block_record_affinity_violation((tag));                              \
    return zero;                                                               \
  }

static void objc2_block_invoke_void(struct objc2_mbt_block *block) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_void(objc2_bc_))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    moonbit_incref(closure);
    ((void (*)(void *))block->call)(closure);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

static void objc2_block_invoke_id(struct objc2_mbt_block *block, id arg) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_id(objc2_bc_, arg))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *wrapped = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    ((void (*)(void *, void *))block->call)(closure, wrapped);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

void *objc2_block_from_closure(struct objc2_block_descriptor *desc,
                               void (*invoke)(void *, ...), void *call,
                               void *closure) {
  objc2_maybe_drain_deferred();
  struct objc2_mbt_block stack;
  stack.isa = _NSConcreteStackBlock;
  stack.flags = OBJC2_BLOCK_HAS_COPY_DISPOSE | OBJC2_BLOCK_HAS_SIGNATURE;
  stack.reserved = 0;
  stack.invoke = invoke;
  stack.descriptor = desc;
  stack.call = call;
  stack.closure = closure;
  id heap = (id)_Block_copy(&stack);
  return objc2_wrap_block(heap);
}

void *objc2_block_void(void (*invoke)(void *), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_void,
      (void (*)(void *, ...))objc2_block_invoke_void, (void *)invoke, closure);
}

void *objc2_block_id(void (*invoke)(void *, void *), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id,
      (void (*)(void *, ...))objc2_block_invoke_id,
                                  (void *)invoke, closure);
}

static void objc2_block_invoke_id_idx_stop(struct objc2_mbt_block *block,
                                           id arg, unsigned long idx,
                                           signed char *stop) {
  OBJC2_MAIN_AFFINITY_OR_RET(block, "id_idx_stop", )
  OBJC2_GIL_HOLD_SCOPE;
  int32_t should_stop;
  void *wrapped;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    wrapped = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    should_stop = ((int32_t (*)(void *, void *, int64_t))block->call)(
        closure, wrapped, (int64_t)idx);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
    if (should_stop && stop != NULL) {
      *stop = 1;
    }
  }
}

void *objc2_block_id_idx_stop(int32_t (*invoke)(void *, void *, int64_t),
                              void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id_idx_stop,
      (void (*)(void *, ...))objc2_block_invoke_id_idx_stop, (void *)invoke,
      closure);
}

static void objc2_block_invoke_id_id(struct objc2_mbt_block *block, id a,
                                     id b) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_id_id(objc2_bc_, a, b))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
    void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    ((void (*)(void *, void *, void *))block->call)(closure, wa, wb);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

void *objc2_block_id_id(void (*invoke)(void *, void *, void *), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id_id,
      (void (*)(void *, ...))objc2_block_invoke_id_id, (void *)invoke, closure);
}

static void objc2_block_invoke_bool_id(struct objc2_mbt_block *block, BOOL ok,
                                       id err) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_bool_id(objc2_bc_, ok, err))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *werr = objc2_wrap_returned(err, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    ((void (*)(void *, int32_t, void *))block->call)(closure, ok ? 1 : 0, werr);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

void *objc2_block_bool_id(void (*invoke)(void *, int32_t, void *),
                          void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_bool_id,
      (void (*)(void *, ...))objc2_block_invoke_bool_id, (void *)invoke,
      closure);
}

/* `void (^)(NSInteger, id)`: `(NSInteger, NSError *)` completions,
 * `(NSURLSessionAuthChallengeDisposition, NSURLCredential *)`. */
static void objc2_block_invoke_i64_id(struct objc2_mbt_block *block,
                                      NSInteger v, id obj) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_i64_id(objc2_bc_, v, obj))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *wobj = objc2_wrap_returned(obj, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    ((void (*)(void *, int64_t, void *))block->call)(closure, (int64_t)v, wobj);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

void *objc2_block_i64_id(void (*invoke)(void *, int64_t, void *),
                         void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_i64_id,
      (void (*)(void *, ...))objc2_block_invoke_i64_id, (void *)invoke,
      closure);
}

static void objc2_block_invoke_bool(struct objc2_mbt_block *block, BOOL v) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_bool(objc2_bc_, v))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    moonbit_incref(closure);
    ((void (*)(void *, int32_t))block->call)(closure, v ? 1 : 0);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

void *objc2_block_bool(void (*invoke)(void *, int32_t), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_bool,
      (void (*)(void *, ...))objc2_block_invoke_bool, (void *)invoke, closure);
}

static void objc2_block_invoke_i64(struct objc2_mbt_block *block, NSInteger v) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_i64(objc2_bc_, v))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    moonbit_incref(closure);
    ((void (*)(void *, int64_t))block->call)(closure, (int64_t)v);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

void *objc2_block_i64(void (*invoke)(void *, int64_t), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_i64,
      (void (*)(void *, ...))objc2_block_invoke_i64, (void *)invoke, closure);
}

static void objc2_block_invoke_id_id_id(struct objc2_mbt_block *block, id a,
                                        id b, id c) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_id_id_id(objc2_bc_, a, b, c))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
    void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
    void *wc = objc2_wrap_returned(c, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    ((void (*)(void *, void *, void *, void *))block->call)(closure, wa, wb, wc);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

void *objc2_block_id_id_id(void (*invoke)(void *, void *, void *, void *),
                           void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id_id_id,
      (void (*)(void *, ...))objc2_block_invoke_id_id_id, (void *)invoke,
      closure);
}

static NSComparisonResult objc2_block_invoke_comparator(
    struct objc2_mbt_block *block, id a, id b) {
  OBJC2_MAIN_AFFINITY_OR_RET(block, "comparator", NSOrderedSame)
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return NSOrderedSame;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
    void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    int64_t res = ((int64_t (*)(void *, void *, void *))block->call)(closure, wa,
                                                                     wb);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
    return (NSComparisonResult)res;
  }
}

void *objc2_block_comparator(int64_t (*invoke)(void *, void *, void *),
                             void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_comparator,
      (void (*)(void *, ...))objc2_block_invoke_comparator, (void *)invoke,
      closure);
}

static BOOL objc2_block_invoke_predicate(struct objc2_mbt_block *block,
                                         id arg) {
  OBJC2_MAIN_AFFINITY_OR_RET(block, "predicate", NO)
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return NO;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *wrapped = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    int32_t ok = ((int32_t (*)(void *, void *))block->call)(closure, wrapped);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
    return ok ? YES : NO;
  }
}

void *objc2_block_predicate(int32_t (*invoke)(void *, void *), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_predicate,
      (void (*)(void *, ...))objc2_block_invoke_predicate, (void *)invoke,
      closure);
}

static void objc2_block_invoke_id_bool(struct objc2_mbt_block *block, id arg,
                                       BOOL flag) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_id_bool(objc2_bc_, arg, flag))
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    ((void (*)(void *, void *, int32_t))block->call)(closure, warg,
                                                     flag ? 1 : 0);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
  }
}

void *objc2_block_id_bool(void (*invoke)(void *, void *, int32_t),
                          void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id_bool,
      (void (*)(void *, ...))objc2_block_invoke_id_bool, (void *)invoke,
      closure);
}

static void objc2_block_invoke_id_id_stop(struct objc2_mbt_block *block, id k,
                                          id v, BOOL *stop) {
  OBJC2_MAIN_AFFINITY_OR_RET(block, "id_id_stop", )
  OBJC2_GIL_HOLD_SCOPE;
  void *closure = block != NULL ? objc2_blk_closure(block) : NULL;
  if (block == NULL || block->call == NULL || closure == NULL) {
    return;
  }
  @autoreleasepool {
    int on_main = (pthread_main_np() != 0);
    objc2_bg_enter(on_main);
    void *wk = objc2_wrap_returned(k, OBJC2_FAMILY_OTHER);
    void *wv = objc2_wrap_returned(v, OBJC2_FAMILY_OTHER);
    moonbit_incref(closure);
    int32_t should_stop =
        ((int32_t (*)(void *, void *, void *))block->call)(closure, wk, wv);
    moonbit_decref(closure);
    objc2_bg_leave(on_main);
    if (should_stop && stop != NULL) {
      *stop = YES;
    }
  }
}

void *objc2_block_id_id_stop(int32_t (*invoke)(void *, void *, void *),
                             void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id_id_stop,
      (void (*)(void *, ...))objc2_block_invoke_id_id_stop, (void *)invoke,
      closure);
}

/* --- Exact-width and value-returning Blocks --------------------------------
 * Same GIL rule as the builders above: the C invoke takes the MoonBit lock
 * (any thread). Object returns follow Block convention (+0): the result is
 * retained inside the pool and autoreleased into the caller's pool. */

#define OBJC2_MBT_INVOKE_PROLOGUE(zero)                                        \
  OBJC2_MAIN_AFFINITY_OR_RET(block, __func__, zero)                            \
  OBJC2_GIL_HOLD_SCOPE;                                                        \
  void *objc2_closure = block != NULL ? objc2_blk_closure(block) : NULL;       \
  if (block == NULL || block->call == NULL || objc2_closure == NULL) {         \
    return zero;                                                               \
  }

static id objc2_block_take_mbt_result(void *wrapped) {
  id result = objc2_unwrap(wrapped);
  if (result != nil) {
    [result retain];
  }
  if (wrapped != NULL) {
    moonbit_decref(wrapped);
  }
  return result;
}

/* Helpers for the per-package Block builders the translator emits
 * (Objc2Tools/emit_block_gen.mbt); declared in runtime.h. */
void *objc2_block_take_result(void *wrapped) {
  return (void *)objc2_block_take_mbt_result(wrapped);
}

void *objc2_autorelease_ptr(void *obj) {
  return (void *)[(id)obj autorelease];
}

void objc2_block_closure_incref(void *closure) { moonbit_incref(closure); }

void objc2_block_closure_decref(void *closure) { moonbit_decref(closure); }

static void objc2_block_invoke_f64(struct objc2_mbt_block *block, double v) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_f64(objc2_bc_, v))
  OBJC2_MBT_INVOKE_PROLOGUE()
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    ((void (*)(void *, double))block->call)(objc2_closure, v);
    moonbit_decref(objc2_closure);
  }
}

static void objc2_block_invoke_i32(struct objc2_mbt_block *block, int32_t v) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_i32(objc2_bc_, v))
  OBJC2_MBT_INVOKE_PROLOGUE()
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    ((void (*)(void *, int32_t))block->call)(objc2_closure, v);
    moonbit_decref(objc2_closure);
  }
}

static void objc2_block_invoke_u32(struct objc2_mbt_block *block, uint32_t v) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_u32(objc2_bc_, v))
  OBJC2_MBT_INVOKE_PROLOGUE()
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    ((void (*)(void *, uint32_t))block->call)(objc2_closure, v);
    moonbit_decref(objc2_closure);
  }
}

static void objc2_block_invoke_id_f64(struct objc2_mbt_block *block, id arg,
                                      double v) {
  OBJC2_MAIN_HOP_VOID(block, objc2_block_invoke_id_f64(objc2_bc_, arg, v))
  OBJC2_MBT_INVOKE_PROLOGUE()
  @autoreleasepool {
    void *w = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(objc2_closure);
    ((void (*)(void *, void *, double))block->call)(objc2_closure, w, v);
    moonbit_decref(objc2_closure);
  }
}

static id objc2_block_invoke_ret_id(struct objc2_mbt_block *block) {
  OBJC2_MBT_INVOKE_PROLOGUE(nil)
  id result = nil;
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    void *r = ((void *(*)(void *))block->call)(objc2_closure);
    moonbit_decref(objc2_closure);
    result = objc2_block_take_mbt_result(r);
  }
  return [result autorelease];
}

static id objc2_block_invoke_id_ret_id(struct objc2_mbt_block *block, id arg) {
  OBJC2_MBT_INVOKE_PROLOGUE(nil)
  id result = nil;
  @autoreleasepool {
    void *w = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(objc2_closure);
    void *r = ((void *(*)(void *, void *))block->call)(objc2_closure, w);
    moonbit_decref(objc2_closure);
    result = objc2_block_take_mbt_result(r);
  }
  return [result autorelease];
}

static id objc2_block_invoke_f64_ret_id(struct objc2_mbt_block *block,
                                        double v) {
  OBJC2_MBT_INVOKE_PROLOGUE(nil)
  id result = nil;
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    void *r = ((void *(*)(void *, double))block->call)(objc2_closure, v);
    moonbit_decref(objc2_closure);
    result = objc2_block_take_mbt_result(r);
  }
  return [result autorelease];
}

static id objc2_block_invoke_i64_ret_id(struct objc2_mbt_block *block,
                                        NSInteger v) {
  OBJC2_MBT_INVOKE_PROLOGUE(nil)
  id result = nil;
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    void *r = ((void *(*)(void *, int64_t))block->call)(objc2_closure,
                                                        (int64_t)v);
    moonbit_decref(objc2_closure);
    result = objc2_block_take_mbt_result(r);
  }
  return [result autorelease];
}

static BOOL objc2_block_invoke_ret_bool(struct objc2_mbt_block *block) {
  OBJC2_MBT_INVOKE_PROLOGUE(NO)
  int32_t r;
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    r = ((int32_t (*)(void *))block->call)(objc2_closure);
    moonbit_decref(objc2_closure);
  }
  return r ? YES : NO;
}

static NSInteger objc2_block_invoke_ret_i64(struct objc2_mbt_block *block) {
  OBJC2_MBT_INVOKE_PROLOGUE(0)
  int64_t r;
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    r = ((int64_t (*)(void *))block->call)(objc2_closure);
    moonbit_decref(objc2_closure);
  }
  return (NSInteger)r;
}

static NSInteger objc2_block_invoke_id_ret_i64(struct objc2_mbt_block *block,
                                               id arg) {
  OBJC2_MBT_INVOKE_PROLOGUE(0)
  int64_t r;
  @autoreleasepool {
    void *w = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(objc2_closure);
    r = ((int64_t (*)(void *, void *))block->call)(objc2_closure, w);
    moonbit_decref(objc2_closure);
  }
  return (NSInteger)r;
}

static double objc2_block_invoke_ret_f64(struct objc2_mbt_block *block) {
  OBJC2_MBT_INVOKE_PROLOGUE(0.0)
  double r;
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    r = ((double (*)(void *))block->call)(objc2_closure);
    moonbit_decref(objc2_closure);
  }
  return r;
}

static double objc2_block_invoke_id_ret_f64(struct objc2_mbt_block *block,
                                            id arg) {
  OBJC2_MBT_INVOKE_PROLOGUE(0.0)
  double r;
  @autoreleasepool {
    void *w = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(objc2_closure);
    r = ((double (*)(void *, void *))block->call)(objc2_closure, w);
    moonbit_decref(objc2_closure);
  }
  return r;
}

static double objc2_block_invoke_f64_ret_f64(struct objc2_mbt_block *block,
                                             double v) {
  OBJC2_MBT_INVOKE_PROLOGUE(0.0)
  double r;
  @autoreleasepool {
    moonbit_incref(objc2_closure);
    r = ((double (*)(void *, double))block->call)(objc2_closure, v);
    moonbit_decref(objc2_closure);
  }
  return r;
}

#define OBJC2_MBT_BUILDER(tag)                                                 \
  void *objc2_block_##tag(void *invoke, void *closure) {                       \
    return objc2_block_from_closure(                                           \
        &objc2_mbt_desc_##tag,                                                 \
        (void (*)(void *, ...))objc2_block_invoke_##tag, invoke, closure);     \
  }

OBJC2_MBT_BUILDER(f64)
OBJC2_MBT_BUILDER(i32)
OBJC2_MBT_BUILDER(u32)
OBJC2_MBT_BUILDER(id_f64)
OBJC2_MBT_BUILDER(ret_id)
OBJC2_MBT_BUILDER(id_ret_id)
OBJC2_MBT_BUILDER(f64_ret_id)
OBJC2_MBT_BUILDER(i64_ret_id)
OBJC2_MBT_BUILDER(ret_bool)
OBJC2_MBT_BUILDER(ret_i64)
OBJC2_MBT_BUILDER(id_ret_i64)
OBJC2_MBT_BUILDER(ret_f64)
OBJC2_MBT_BUILDER(id_ret_f64)
OBJC2_MBT_BUILDER(f64_ret_f64)

/* Extended type signature of any Block (`_Block_signature`), "" if none. */
void *objc2_block_signature(void *block) {
  id b = objc2_unwrap(block);
  const char *sig = b != nil ? _Block_signature((void *)b) : NULL;
  return objc2_cstr_to_bytes(sig);
}

/* `-[NSMethodSignature numberOfArguments]` of the Block signature (self Block
 * included), or -1 when the signature is missing or unparsable. */
int32_t objc2_block_signature_nargs(void *block) {
  id b = objc2_unwrap(block);
  const char *sig = b != nil ? _Block_signature((void *)b) : NULL;
  if (sig == NULL) {
    return -1;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    NSMethodSignature *ms = [NSMethodSignature signatureWithObjCTypes:sig];
    return ms != nil ? (int32_t)[ms numberOfArguments] : -1;
  }
  OBJC2_CATCH_RET(-1)
}

/* Callers of the Blocks above (tests, returned Blocks). Object results are
 * +0 and wrapped with objc retain. */
#define OBJC2_BLOCK_FN(b, ty) ((ty)((struct objc2_mbt_block *)(b))->invoke)

void objc2_block_call_f64(void *block, double v) {
  id b = objc2_unwrap(block);
  if (b == nil) return;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    OBJC2_BLOCK_FN(b, void (*)(id, double))(b, v);
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_i32(void *block, int32_t v) {
  id b = objc2_unwrap(block);
  if (b == nil) return;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    OBJC2_BLOCK_FN(b, void (*)(id, int32_t))(b, v);
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_u32(void *block, uint32_t v) {
  id b = objc2_unwrap(block);
  if (b == nil) return;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    OBJC2_BLOCK_FN(b, void (*)(id, uint32_t))(b, v);
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_id_f64(void *block, void *arg, double v) {
  id b = objc2_unwrap(block);
  if (b == nil) return;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    OBJC2_BLOCK_FN(b, void (*)(id, id, double))(b, objc2_unwrap(arg), v);
  }
  OBJC2_CATCH_VOID
}

static void *objc2_block_wrap_call_result(id r) {
  return objc2_wrap_returned(r, OBJC2_FAMILY_OTHER);
}

void *objc2_block_call_ret_id(void *block) {
  id b = objc2_unwrap(block);
  if (b == nil) return NULL;
  id r = nil;
  {
    OBJC2_GIL_RELEASE_SCOPE; @try {
      r = OBJC2_BLOCK_FN(b, id (*)(id))(b);
    }
    OBJC2_CATCH_RET(NULL)
  }
  return objc2_block_wrap_call_result(r);
}

void *objc2_block_call_id_ret_id(void *block, void *arg) {
  id b = objc2_unwrap(block);
  if (b == nil) return NULL;
  id r = nil;
  {
    OBJC2_GIL_RELEASE_SCOPE; @try {
      r = OBJC2_BLOCK_FN(b, id (*)(id, id))(b, objc2_unwrap(arg));
    }
    OBJC2_CATCH_RET(NULL)
  }
  return objc2_block_wrap_call_result(r);
}

void *objc2_block_call_f64_ret_id(void *block, double v) {
  id b = objc2_unwrap(block);
  if (b == nil) return NULL;
  id r = nil;
  {
    OBJC2_GIL_RELEASE_SCOPE; @try {
      r = OBJC2_BLOCK_FN(b, id (*)(id, double))(b, v);
    }
    OBJC2_CATCH_RET(NULL)
  }
  return objc2_block_wrap_call_result(r);
}

void *objc2_block_call_i64_ret_id(void *block, int64_t v) {
  id b = objc2_unwrap(block);
  if (b == nil) return NULL;
  id r = nil;
  {
    OBJC2_GIL_RELEASE_SCOPE; @try {
      r = OBJC2_BLOCK_FN(b, id (*)(id, NSInteger))(b, (NSInteger)v);
    }
    OBJC2_CATCH_RET(NULL)
  }
  return objc2_block_wrap_call_result(r);
}

int32_t objc2_block_call_ret_bool(void *block) {
  id b = objc2_unwrap(block);
  if (b == nil) return 0;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_BLOCK_FN(b, BOOL (*)(id))(b) ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int64_t objc2_block_call_ret_i64(void *block) {
  id b = objc2_unwrap(block);
  if (b == nil) return 0;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return (int64_t)OBJC2_BLOCK_FN(b, NSInteger (*)(id))(b);
  }
  OBJC2_CATCH_RET(0)
}

int64_t objc2_block_call_id_ret_i64(void *block, void *arg) {
  id b = objc2_unwrap(block);
  if (b == nil) return 0;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return (int64_t)OBJC2_BLOCK_FN(b, NSInteger (*)(id, id))(b,
                                                             objc2_unwrap(arg));
  }
  OBJC2_CATCH_RET(0)
}

double objc2_block_call_ret_f64(void *block) {
  id b = objc2_unwrap(block);
  if (b == nil) return 0.0;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_BLOCK_FN(b, double (*)(id))(b);
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_block_call_id_ret_f64(void *block, void *arg) {
  id b = objc2_unwrap(block);
  if (b == nil) return 0.0;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_BLOCK_FN(b, double (*)(id, id))(b, objc2_unwrap(arg));
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_block_call_f64_ret_f64(void *block, double v) {
  id b = objc2_unwrap(block);
  if (b == nil) return 0.0;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_BLOCK_FN(b, double (*)(id, double))(b, v);
  }
  OBJC2_CATCH_RET(0.0)
}

void *objc2_block_copy(void *block) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return NULL;
  }
  return objc2_wrap_block((id)_Block_copy(b));
}

void objc2_msg_send_void_block(void *obj, void *sel, void *block) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op)) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, SEL, id))objc_msgSend)(receiver, op, objc2_unwrap(block));
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_void(void *block) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id))((struct objc2_mbt_block *)b)->invoke)(b);
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_id(void *block, void *arg) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, id))((struct objc2_mbt_block *)b)->invoke)(
        b, objc2_unwrap(arg));
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_id_id(void *block, void *a, void *b_arg) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, id, id))((struct objc2_mbt_block *)b)->invoke)(
        b, objc2_unwrap(a), objc2_unwrap(b_arg));
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_bool_id(void *block, int32_t ok, void *err) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, BOOL, id))((struct objc2_mbt_block *)b)->invoke)(
        b, ok ? YES : NO, objc2_unwrap(err));
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_i64_id(void *block, int64_t v, void *obj) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, NSInteger, id))((struct objc2_mbt_block *)b)->invoke)(
        b, (NSInteger)v, objc2_unwrap(obj));
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_bool(void *block, int32_t v) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, BOOL))((struct objc2_mbt_block *)b)->invoke)(
        b, v ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_i64(void *block, int64_t v) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, NSInteger))((struct objc2_mbt_block *)b)->invoke)(
        b, (NSInteger)v);
  }
  OBJC2_CATCH_VOID
}

void objc2_block_call_id_id_id(void *block, void *a, void *b_arg, void *c) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, id, id, id))((struct objc2_mbt_block *)b)->invoke)(
        b, objc2_unwrap(a), objc2_unwrap(b_arg), objc2_unwrap(c));
  }
  OBJC2_CATCH_VOID
}

int64_t objc2_block_call_comparator(void *block, void *a, void *b_arg) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return (int64_t)((NSComparisonResult (*)(id, id, id))(
        (struct objc2_mbt_block *)b)->invoke)(b, objc2_unwrap(a),
                                              objc2_unwrap(b_arg));
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_block_call_predicate(void *block, void *arg) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL ok = ((BOOL (*)(id, id))((struct objc2_mbt_block *)b)->invoke)(
        b, objc2_unwrap(arg));
    return ok ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

void objc2_block_call_id_bool(void *block, void *arg, int32_t flag) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, id, BOOL))((struct objc2_mbt_block *)b)->invoke)(
        b, objc2_unwrap(arg), flag ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

int32_t objc2_block_call_id_id_stop(void *block, void *k, void *v) {
  id b = objc2_unwrap(block);
  if (b == nil) {
    return 0;
  }
  BOOL stop = NO;
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(id, id, id, BOOL *))((struct objc2_mbt_block *)b)->invoke)(
        b, objc2_unwrap(k), objc2_unwrap(v), &stop);
    return stop ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

/*
 * define_class. IMPs jump to MoonBit `objc2_mbt_imp_*` (bound via FuncRef
 * in `objc2_class_bind_imps_ext`).
 */
#define OBJC2_IVAR_MBT "_mbt"

/* Non-NULL sentinel written into `_mbt` at the start of `objc2_imp_dealloc`
 * before chaining to `[super dealloc]`. Prevents overridden IMPs called during
 * superclass teardown (e.g. `-[NSClipView dealloc]` calling `[self isFlipped]`)
 * from falling back to `default_host`/`factory` and calling `[self retain]` on
 * a deallocating object (which would defer `[self release]` after `free(self)`). */
static char objc2_mbt_deallocating_sentinel = 0;
#define OBJC2_MBT_DEALLOCATING ((void *)&objc2_mbt_deallocating_sentinel)

static void (*objc2_mbt_imp_void_fn)(void *, void *, void *) = NULL;
static void (*objc2_mbt_imp_void_id_fn)(void *, void *, void *, void *) = NULL;
static void (*objc2_mbt_imp_void_id_id_fn)(void *, void *, void *, void *,
                                           void *) = NULL;
static void (*objc2_mbt_imp_void_id_id_id_fn)(void *, void *, void *, void *,
                                              void *, void *) = NULL;
static void (*objc2_mbt_imp_void_id_i64_fn)(void *, void *, void *, void *,
                                            int64_t) = NULL;
static void (*objc2_mbt_imp_void_id_id_i64_fn)(void *, void *, void *, void *,
                                               void *, int64_t) = NULL;
static void (*objc2_mbt_imp_void_id_id_id_i64_fn)(void *, void *, void *,
                                                  void *, void *, void *,
                                                  int64_t) = NULL;
static void (*objc2_mbt_imp_void_id_f64_fn)(void *, void *, void *, void *,
                                            double) = NULL;
static void (*objc2_mbt_imp_void_d4_fn)(void *, void *, void *, double, double,
                                        double, double) = NULL;
static void (*objc2_mbt_imp_void_id_d4_fn)(void *, void *, void *, void *,
                                           double, double, double,
                                           double) = NULL;
static void (*objc2_mbt_imp_void_d2_fn)(void *, void *, void *, double,
                                        double) = NULL;
static void (*objc2_mbt_imp_void_id_d2_fn)(void *, void *, void *, void *,
                                           double, double) = NULL;
static void *(*objc2_mbt_imp_id_fn)(void *, void *, void *) = NULL;
static void *(*objc2_mbt_imp_id_id_fn)(void *, void *, void *, void *) = NULL;
static void *(*objc2_mbt_imp_id_id_id_fn)(void *, void *, void *, void *,
                                          void *) = NULL;
static void *(*objc2_mbt_imp_id_id_i64_fn)(void *, void *, void *, void *,
                                           int64_t) = NULL;
static void *(*objc2_mbt_imp_id_id_id_i64_fn)(void *, void *, void *, void *,
                                              void *, int64_t) = NULL;
static int32_t (*objc2_mbt_imp_bool_fn)(void *, void *, void *) = NULL;
static int32_t (*objc2_mbt_imp_bool_id_fn)(void *, void *, void *,
                                           void *) = NULL;
static int32_t (*objc2_mbt_imp_bool_id_id_fn)(void *, void *, void *, void *,
                                              void *) = NULL;
static int64_t (*objc2_mbt_imp_i64_fn)(void *, void *, void *) = NULL;
static int64_t (*objc2_mbt_imp_i64_id_fn)(void *, void *, void *,
                                          void *) = NULL;
static int64_t (*objc2_mbt_imp_i64_id_i64_fn)(void *, void *, void *, void *,
                                              int64_t) = NULL;
static double (*objc2_mbt_imp_f64_id_i64_fn)(void *, void *, void *, void *,
                                             int64_t) = NULL;

void objc2_class_bind_imps_ext(
    void (*v)(void *, void *, void *),
    void (*v_id)(void *, void *, void *, void *),
    void (*v_id_id)(void *, void *, void *, void *, void *),
    void *(*i)(void *, void *, void *),
    void *(*i_id)(void *, void *, void *, void *),
    int32_t (*b)(void *, void *, void *),
    int32_t (*b_id)(void *, void *, void *, void *),
    int64_t (*q)(void *, void *, void *),
    int64_t (*q_id)(void *, void *, void *, void *)) {
  if (v != NULL) {
    objc2_mbt_imp_void_fn = v;
  }
  if (v_id != NULL) {
    objc2_mbt_imp_void_id_fn = v_id;
  }
  if (v_id_id != NULL) {
    objc2_mbt_imp_void_id_id_fn = v_id_id;
  }
  if (i != NULL) {
    objc2_mbt_imp_id_fn = i;
  }
  if (i_id != NULL) {
    objc2_mbt_imp_id_id_fn = i_id;
  }
  if (b != NULL) {
    objc2_mbt_imp_bool_fn = b;
  }
  if (b_id != NULL) {
    objc2_mbt_imp_bool_id_fn = b_id;
  }
  if (q != NULL) {
    objc2_mbt_imp_i64_fn = q;
  }
  if (q_id != NULL) {
    objc2_mbt_imp_i64_id_fn = q_id;
  }
}

void objc2_class_bind_imps_ext2(
    void (*v_id_id_id)(void *, void *, void *, void *, void *, void *),
    void (*v_id_i64)(void *, void *, void *, void *, int64_t),
    void (*v_id_id_i64)(void *, void *, void *, void *, void *, int64_t),
    void (*v_id_id_id_i64)(void *, void *, void *, void *, void *, void *,
                           int64_t),
    void (*v_id_f64)(void *, void *, void *, void *, double),
    void (*v_d4)(void *, void *, void *, double, double, double, double),
    void (*v_id_d4)(void *, void *, void *, void *, double, double, double,
                    double),
    void *(*i_id_id)(void *, void *, void *, void *, void *),
    void *(*i_id_i64)(void *, void *, void *, void *, int64_t),
    void *(*i_id_id_i64)(void *, void *, void *, void *, void *, int64_t),
    int32_t (*b_id_id)(void *, void *, void *, void *, void *),
    int64_t (*q_id_i64)(void *, void *, void *, void *, int64_t),
    double (*d_id_i64)(void *, void *, void *, void *, int64_t)) {
  if (v_id_id_id != NULL) {
    objc2_mbt_imp_void_id_id_id_fn = v_id_id_id;
  }
  if (v_id_i64 != NULL) {
    objc2_mbt_imp_void_id_i64_fn = v_id_i64;
  }
  if (v_id_id_i64 != NULL) {
    objc2_mbt_imp_void_id_id_i64_fn = v_id_id_i64;
  }
  if (v_id_id_id_i64 != NULL) {
    objc2_mbt_imp_void_id_id_id_i64_fn = v_id_id_id_i64;
  }
  if (v_id_f64 != NULL) {
    objc2_mbt_imp_void_id_f64_fn = v_id_f64;
  }
  if (v_d4 != NULL) {
    objc2_mbt_imp_void_d4_fn = v_d4;
  }
  if (v_id_d4 != NULL) {
    objc2_mbt_imp_void_id_d4_fn = v_id_d4;
  }
  if (i_id_id != NULL) {
    objc2_mbt_imp_id_id_id_fn = i_id_id;
  }
  if (i_id_i64 != NULL) {
    objc2_mbt_imp_id_id_i64_fn = i_id_i64;
  }
  if (i_id_id_i64 != NULL) {
    objc2_mbt_imp_id_id_id_i64_fn = i_id_id_i64;
  }
  if (b_id_id != NULL) {
    objc2_mbt_imp_bool_id_id_fn = b_id_id;
  }
  if (q_id_i64 != NULL) {
    objc2_mbt_imp_i64_id_i64_fn = q_id_i64;
  }
  if (d_id_i64 != NULL) {
    objc2_mbt_imp_f64_id_i64_fn = d_id_i64;
  }
}

void objc2_class_bind_imps_ext3(
    void (*v_d2)(void *, void *, void *, double, double),
    void (*v_id_d2)(void *, void *, void *, void *, double, double)) {
  if (v_d2 != NULL) {
    objc2_mbt_imp_void_d2_fn = v_d2;
  }
  if (v_id_d2 != NULL) {
    objc2_mbt_imp_void_id_d2_fn = v_id_d2;
  }
}

typedef struct {
  id receiver;
  SEL cmd;
  Class target_cls;
} objc2_super_dispatch_t;

static _Thread_local objc2_super_dispatch_t objc2_super_ctx = {nil, NULL, Nil};
static _Thread_local id objc2_creating_for = nil;

typedef struct {
  objc2_super_dispatch_t prev;
} objc2_super_guard_t;

static inline void objc2_super_restore(objc2_super_guard_t *g) {
  objc2_super_ctx = g->prev;
}

#define OBJC2_SUPER_SCOPE(r, op, sup)                                          \
  objc2_super_guard_t objc2_sg_                                                \
      __attribute__((cleanup(objc2_super_restore), unused)) = {                \
          objc2_super_ctx};                                                    \
  objc2_super_ctx = (objc2_super_dispatch_t){(r), (op), (Class)(sup)}

typedef struct {
  Class cls;
  void *default_host;
  void *factory;
  uint8_t has_gil;
} objc2_class_entry_t;

static int objc2_class_is_any_thread(Class cls);
static int objc2_obj_is_any_thread(id obj);

static pthread_mutex_t objc2_class_table_mu = PTHREAD_MUTEX_INITIALIZER;
static objc2_class_entry_t *objc2_class_entries = NULL;
static size_t objc2_class_entries_len = 0;
static size_t objc2_class_entries_cap = 0;
static void *(*objc2_mbt_factory_invoke_fn)(void *, void *) = NULL;

void objc2_class_bind_factory_ext(void *(*invoke_factory)(void *, void *)) {
  if (invoke_factory != NULL) {
    objc2_mbt_factory_invoke_fn = invoke_factory;
  }
}

static objc2_class_entry_t *objc2_class_find_locked(Class cls) {
  for (size_t i = 0; i < objc2_class_entries_len; i++) {
    if (objc2_class_entries[i].cls == cls) {
      return &objc2_class_entries[i];
    }
  }
  return NULL;
}

static objc2_class_entry_t *objc2_class_ensure_locked(Class cls) {
  objc2_class_entry_t *e = objc2_class_find_locked(cls);
  if (e != NULL) {
    return e;
  }
  if (objc2_class_entries_len == objc2_class_entries_cap) {
    size_t next_cap =
        objc2_class_entries_cap == 0 ? 16 : objc2_class_entries_cap * 2;
    objc2_class_entry_t *next = (objc2_class_entry_t *)realloc(
        objc2_class_entries, next_cap * sizeof(objc2_class_entry_t));
    if (next == NULL) {
      return NULL;
    }
    objc2_class_entries = next;
    objc2_class_entries_cap = next_cap;
  }
  e = &objc2_class_entries[objc2_class_entries_len++];
  e->cls = cls;
  e->default_host = NULL;
  e->factory = NULL;
  e->has_gil = 0;
  return e;
}

void objc2_class_register_default(void *cls_p, void *host, int32_t overwrite) {
  OBJC2_GIL_HOLD_SCOPE;
  Class cls = (Class)cls_p;
  if (cls == Nil || host == NULL) {
    return;
  }
  void *old_host = NULL;
  int acquired = 0;
  /* §22.2 R3: only AnyThread classes count as a GIL source. */
  int any_thread = objc2_class_is_any_thread(cls);
  pthread_mutex_lock(&objc2_class_table_mu);
  objc2_class_entry_t *e = objc2_class_ensure_locked(cls);
  if (e != NULL && (e->default_host == NULL || overwrite)) {
    if (e->default_host != host) {
      old_host = e->default_host;
      moonbit_incref(host);
      e->default_host = host;
    }
    if (!e->has_gil && any_thread) {
      e->has_gil = 1;
      acquired = 1;
    }
  }
  pthread_mutex_unlock(&objc2_class_table_mu);
  if (old_host != NULL) {
    moonbit_decref(old_host);
  }
  if (acquired) {
    objc2_gil_source_acquire();
  }
}

void objc2_class_set_factory(void *cls_p, void *factory) {
  OBJC2_GIL_HOLD_SCOPE;
  Class cls = (Class)cls_p;
  if (cls == Nil || factory == NULL) {
    return;
  }
  void *old_factory = NULL;
  int acquired = 0;
  int any_thread = objc2_class_is_any_thread(cls);
  pthread_mutex_lock(&objc2_class_table_mu);
  objc2_class_entry_t *e = objc2_class_ensure_locked(cls);
  if (e != NULL) {
    if (e->factory != factory) {
      old_factory = e->factory;
      moonbit_incref(factory);
      e->factory = factory;
    }
    if (!e->has_gil && any_thread) {
      e->has_gil = 1;
      acquired = 1;
    }
  }
  pthread_mutex_unlock(&objc2_class_table_mu);
  if (old_factory != NULL) {
    moonbit_decref(old_factory);
  }
  if (acquired) {
    objc2_gil_source_acquire();
  }
}

static int objc2_class_has_entry(Class cls) {
  if (cls == Nil) {
    return 0;
  }
  pthread_mutex_lock(&objc2_class_table_mu);
  int found = objc2_class_find_locked(cls) != NULL;
  pthread_mutex_unlock(&objc2_class_table_mu);
  return found;
}

static int objc2_class_get_entry_copy(Class cls, void **out_host,
                                      void **out_factory) {
  *out_host = NULL;
  *out_factory = NULL;
  if (cls == Nil) {
    return 0;
  }
  pthread_mutex_lock(&objc2_class_table_mu);
  objc2_class_entry_t *e = objc2_class_find_locked(cls);
  if (e != NULL) {
    *out_host = e->default_host;
    *out_factory = e->factory;
    pthread_mutex_unlock(&objc2_class_table_mu);
    return 1;
  }
  pthread_mutex_unlock(&objc2_class_table_mu);
  return 0;
}

static Ivar objc2_find_mbt_ivar_slow(Class cls) {
  Class cur = cls;
  while (cur != Nil) {
    Ivar ivar = class_getInstanceVariable(cur, OBJC2_IVAR_MBT);
    if (ivar != NULL) {
      return ivar;
    }
    cur = class_getSuperclass(cur);
  }
  return NULL;
}

/*
 * `class_getInstanceVariable` walks every ivar of the hierarchy with a
 * strcmp (hundreds for an NSControl subclass) and every MoonBit IMP needs the
 * `_mbt` ivar, so the lookup is memoized per registered class.
 *
 * Insert-only open-addressing table of immutable heap pairs published with a
 * CAS: lock-free readers, no ABA (entries are never freed or rewritten). Only
 * positive results are cached: a registered class cannot gain ivars, and a
 * class without the ivar stays on the slow path.
 */
typedef struct objc2_ivar_cache_entry {
  Class cls;
  Ivar ivar;
} objc2_ivar_cache_entry_t;
#define OBJC2_IVAR_CACHE_SLOTS 1024u
static _Atomic(objc2_ivar_cache_entry_t *)
    objc2_ivar_cache[OBJC2_IVAR_CACHE_SLOTS];

static Ivar objc2_find_mbt_ivar(Class cls) {
  if (cls == Nil) {
    return NULL;
  }
  uintptr_t h = ((uintptr_t)cls >> 4) * (uintptr_t)0x9E3779B97F4A7C15ull;
  unsigned idx = (unsigned)(h >> 40) & (OBJC2_IVAR_CACHE_SLOTS - 1u);
  for (unsigned probe = 0; probe < 16u; probe++) {
    unsigned slot = (idx + probe) & (OBJC2_IVAR_CACHE_SLOTS - 1u);
    objc2_ivar_cache_entry_t *e =
        atomic_load_explicit(&objc2_ivar_cache[slot], memory_order_acquire);
    if (e == NULL) {
      Ivar ivar = objc2_find_mbt_ivar_slow(cls);
      if (ivar == NULL) {
        return NULL;
      }
      objc2_ivar_cache_entry_t *fresh = malloc(sizeof(*fresh));
      if (fresh == NULL) {
        return ivar;
      }
      fresh->cls = cls;
      fresh->ivar = ivar;
      objc2_ivar_cache_entry_t *expected = NULL;
      if (!atomic_compare_exchange_strong_explicit(
              &objc2_ivar_cache[slot], &expected, fresh, memory_order_release,
              memory_order_relaxed)) {
        free(fresh);
      }
      return ivar;
    }
    if (e->cls == cls) {
      return e->ivar;
    }
  }
  return objc2_find_mbt_ivar_slow(cls);
}

static int objc2_class_owns_sel(Class cls, SEL sel) {
  if (cls == Nil || sel == NULL) {
    return 0;
  }
  unsigned int count = 0;
  Method *list = class_copyMethodList(cls, &count);
  int found = 0;
  if (list != NULL) {
    for (unsigned int i = 0; i < count; i++) {
      if (method_getName(list[i]) == sel) {
        found = 1;
        break;
      }
    }
    free(list);
  }
  return found;
}

static void *objc2_class_host_ptr(id self) {
  if (self == nil) {
    return NULL;
  }
  Ivar ivar = objc2_find_mbt_ivar(object_getClass(self));
  if (ivar != NULL) {
    return object_getIvar(self, ivar);
  }
  return NULL;
}

static void *objc2_class_host_for_cls_fallback(Class cls, id self) {
  Class cur = cls;
  while (cur != Nil) {
    void *def_host = NULL;
    void *factory = NULL;
    if (objc2_class_get_entry_copy(cur, &def_host, &factory)) {
      if (factory != NULL && objc2_mbt_factory_invoke_fn != NULL &&
          self != nil && objc2_creating_for != self) {
        id prev_creating = objc2_creating_for;
        objc2_creating_for = self;
        moonbit_incref(factory);
        void *me = objc2_wrap([self retain]);
        void *inst_host = objc2_mbt_factory_invoke_fn(factory, me);
        if (me != NULL) {
          moonbit_decref(me);
        }
        moonbit_decref(factory);
        objc2_creating_for = prev_creating;
        if (inst_host != NULL) {
          Ivar ivar = objc2_find_mbt_ivar(object_getClass(self));
          if (ivar != NULL && object_getIvar(self, ivar) == NULL) {
            object_setIvar(self, ivar, inst_host);
            if (objc2_obj_is_any_thread(self)) {
              objc2_gil_source_acquire();
            }
            return inst_host;
          }
          moonbit_decref(inst_host);
          if (ivar != NULL) {
            void *existing = object_getIvar(self, ivar);
            if (existing != NULL) {
              return existing;
            }
          }
        }
      }
      if (def_host != NULL) {
        return def_host;
      }
    }
    cur = class_getSuperclass(cur);
  }
  return NULL;
}

static void *objc2_class_host_ptr_cmd(id self, SEL _cmd, id first_arg) {
  OBJC2_GIL_HOLD_SCOPE;
  if (self == nil) {
    return NULL;
  }
  /* Never dispatch into MoonBit or retain `self` once `-dealloc` has begun. */
  void *inst_h = objc2_class_host_ptr(self);
  if (inst_h == OBJC2_MBT_DEALLOCATING) {
    return NULL;
  }
  Class dyn_cls = object_getClass(self);
  SEL lookup_sel = _cmd;
  static _Atomic(SEL) cached_fwd_sel = NULL;
  SEL fwd_sel = atomic_load_explicit(&cached_fwd_sel, memory_order_relaxed);
  if (fwd_sel == NULL) {
    fwd_sel = sel_registerName("forwardInvocation:");
    atomic_store_explicit(&cached_fwd_sel, fwd_sel, memory_order_relaxed);
  }
  if (_cmd == fwd_sel && first_arg != nil) {
    SEL inv_sel = NULL;
    @try {
      if (objc_opt_isKindOfClass(first_arg, [NSInvocation class])) {
        inv_sel = [(NSInvocation *)first_arg selector];
      }
    } @catch (id ignored) {
      (void)ignored;
    }
    if (inv_sel != NULL) {
      lookup_sel = inv_sel;
    }
  }
  /* 1. `[super ...]` call targeting an ancestor MoonBit class. */
  if (objc2_super_ctx.target_cls != Nil && objc2_super_ctx.receiver == self &&
      (objc2_super_ctx.cmd == _cmd || objc2_super_ctx.cmd == lookup_sel)) {
    Class start_cls = objc2_super_ctx.target_cls;
    objc2_super_ctx.target_cls = Nil;
    Class cur = start_cls;
    while (cur != Nil && objc2_class_has_entry(cur)) {
      if (objc2_class_owns_sel(cur, lookup_sel)) {
        void *h = NULL;
        void *f = NULL;
        if (objc2_class_get_entry_copy(cur, &h, &f) && h != NULL) {
          return h;
        }
      }
      cur = class_getSuperclass(cur);
    }
    void *super_h = objc2_class_host_for_cls_fallback(start_cls, self);
    if (super_h != NULL) {
      return super_h;
    }
  }
  /* 2. Multi-level MoonBit subclass inheriting a selector from an ancestor. */
  Class sup_cls = class_getSuperclass(dyn_cls);
  if (sup_cls != Nil && objc2_class_has_entry(sup_cls)) {
    Class cur = dyn_cls;
    while (cur != Nil && objc2_class_has_entry(cur)) {
      if (objc2_class_owns_sel(cur, lookup_sel)) {
        if (cur != dyn_cls) {
          void *h = NULL;
          void *f = NULL;
          if (objc2_class_get_entry_copy(cur, &h, &f) && h != NULL) {
            return h;
          }
        }
        break;
      }
      cur = class_getSuperclass(cur);
    }
  }
  /* 3. Normal instance `_mbt` slot, then class default / lazy factory. */
  if (inst_h != NULL) {
    return inst_h;
  }
  return objc2_class_host_for_cls_fallback(dyn_cls, self);
}

/* --- §22.2 R3 ClassDecl thread affinity -----------------------------------
 * A MoonBit-defined class is MainOnly unless ClassDecl::any_thread() added it
 * to this set right after objc_allocateClassPair (before any instance
 * exists, so source acquire / release stay balanced). Subclasses inherit the
 * affinity. MainOnly classes acquire no GIL source; their IMPs invoked off
 * the main thread hop (void, id / scalar arguments) or record a violation. */
static const char *objc2_skip_type_qualifiers(const char *t);
static pthread_mutex_t objc2_any_cls_mu = PTHREAD_MUTEX_INITIALIZER;
static Class *objc2_any_cls = NULL;
static size_t objc2_any_cls_len = 0;
static size_t objc2_any_cls_cap = 0;
static _Atomic size_t objc2_any_cls_count = 0;

static int objc2_any_cls_contains_locked(Class cls) {
  for (size_t i = 0; i < objc2_any_cls_len; i++) {
    if (objc2_any_cls[i] == cls) return 1;
  }
  return 0;
}

int32_t objc2_class_set_any_thread(void *cls_p) {
  Class cls = (Class)cls_p;
  if (cls == Nil) return 0;
  pthread_mutex_lock(&objc2_any_cls_mu);
  if (!objc2_any_cls_contains_locked(cls)) {
    if (objc2_any_cls_len == objc2_any_cls_cap) {
      size_t next = objc2_any_cls_cap == 0 ? 16 : objc2_any_cls_cap * 2;
      Class *n = (Class *)realloc(objc2_any_cls, next * sizeof(Class));
      if (n == NULL) {
        pthread_mutex_unlock(&objc2_any_cls_mu);
        return 0;
      }
      objc2_any_cls = n;
      objc2_any_cls_cap = next;
    }
    objc2_any_cls[objc2_any_cls_len++] = cls;
    atomic_store_explicit(&objc2_any_cls_count, objc2_any_cls_len,
                          memory_order_release);
  }
  pthread_mutex_unlock(&objc2_any_cls_mu);
  return 1;
}

/* 1 when cls or one of its superclasses is an AnyThread MoonBit class. */
static int objc2_class_is_any_thread(Class cls) {
  if (cls == Nil ||
      atomic_load_explicit(&objc2_any_cls_count, memory_order_acquire) == 0) {
    return 0;
  }
  int found = 0;
  pthread_mutex_lock(&objc2_any_cls_mu);
  for (Class cur = cls; cur != Nil && !found; cur = class_getSuperclass(cur)) {
    found = objc2_any_cls_contains_locked(cur);
  }
  pthread_mutex_unlock(&objc2_any_cls_mu);
  return found;
}

int32_t objc2_class_is_any_thread_ext(void *cls_p) {
  return objc2_class_is_any_thread((Class)cls_p);
}

static int objc2_obj_is_any_thread(id obj) {
  return obj != nil && objc2_class_is_any_thread(object_getClass(obj));
}

/* Interned "imp:<selector>" tags (the hop histogram keeps tag pointers). */
#define OBJC2_IMP_TAG_SLOTS 256
static pthread_mutex_t objc2_imp_tag_mu = PTHREAD_MUTEX_INITIALIZER;
static struct {
  SEL sel;
  char *tag;
} objc2_imp_tags[OBJC2_IMP_TAG_SLOTS];
static int32_t objc2_imp_tags_len = 0;

static const char *objc2_imp_tag_for(SEL sel) {
  if (sel == NULL) return "imp:<null>";
  pthread_mutex_lock(&objc2_imp_tag_mu);
  for (int32_t i = 0; i < objc2_imp_tags_len; i++) {
    if (objc2_imp_tags[i].sel == sel) {
      const char *t = objc2_imp_tags[i].tag;
      pthread_mutex_unlock(&objc2_imp_tag_mu);
      return t;
    }
  }
  const char *t = "imp:<other>";
  if (objc2_imp_tags_len < OBJC2_IMP_TAG_SLOTS) {
    const char *name = sel_getName(sel);
    size_t n = strlen(name) + 5;
    char *buf = (char *)malloc(n);
    if (buf != NULL) {
      snprintf(buf, n, "imp:%s", name);
      objc2_imp_tags[objc2_imp_tags_len].sel = sel;
      objc2_imp_tags[objc2_imp_tags_len].tag = buf;
      objc2_imp_tags_len++;
      t = buf;
    }
  }
  pthread_mutex_unlock(&objc2_imp_tag_mu);
  return t;
}

/* Off-main gate for IMP trampolines (called only when pthread_main_np()==0).
 * 0: run inline (AnyThread class); 1: MainOnly, hop / violation;
 * 2: -dealloc has begun, do nothing (never retain a deallocating self). */
static int objc2_imp_offmain_gate(id self) {
  if (self == nil) return 2;
  if (objc2_class_host_ptr(self) == OBJC2_MBT_DEALLOCATING) return 2;
  return objc2_obj_is_any_thread(self) ? 0 : 1;
}

#define OBJC2_IMP_MAIN_HOP(call_expr)                                          \
  if (__builtin_expect(pthread_main_np() == 0, 0)) {                           \
    int objc2_gate_ = objc2_imp_offmain_gate(self);                            \
    if (objc2_gate_ == 2) return;                                              \
    if (objc2_gate_ == 1) {                                                    \
      objc2_block_record_main_hop_tag(objc2_imp_tag_for(_cmd));                \
      dispatch_async(dispatch_get_main_queue(), ^{                             \
        call_expr;                                                             \
      });                                                                      \
      return;                                                                  \
    }                                                                          \
  }

#define OBJC2_IMP_AFFINITY_OR_RET(zero)                                        \
  if (__builtin_expect(pthread_main_np() == 0, 0)) {                           \
    int objc2_gate_ = objc2_imp_offmain_gate(self);                            \
    if (objc2_gate_ == 2) return zero;                                         \
    if (objc2_gate_ == 1) {                                                    \
      objc2_block_record_affinity_violation(objc2_imp_tag_for(_cmd));          \
      return zero;                                                             \
    }                                                                          \
  }

/* -forwardInvocation: hops only a void method whose arguments the
 * invocation can own (objects, Blocks, classes, selectors, scalars and
 * pointer-free structs) after -retainArguments; pointer / out-slot arguments
 * or a non-void result are a violation. */
static int objc2_inv_type_hoppable(const char *t) {
  t = objc2_skip_type_qualifiers(t);
  if (t == NULL || *t == 0) return 0;
  switch (*t) {
  case '@': case '#': case ':':
  case 'c': case 'C': case 's': case 'S': case 'i': case 'I':
  case 'l': case 'L': case 'q': case 'Q': case 'f': case 'd': case 'B':
    return 1;
  case '{':
    return strpbrk(t, "^*@") == NULL;
  default:
    return 0;
  }
}

static int objc2_inv_hoppable(NSInvocation *inv) {
  NSMethodSignature *sig = [inv methodSignature];
  if (sig == nil) return 0;
  const char *ret = objc2_skip_type_qualifiers([sig methodReturnType]);
  if (ret == NULL || *ret != 'v') return 0;
  /* KVO's context is an opaque token the observer only compares, never a
   * buffer: the one void * argument that may cross a hop. */
  static SEL kvo_sel = NULL;
  if (kvo_sel == NULL) {
    kvo_sel = sel_registerName("observeValueForKeyPath:ofObject:change:context:");
  }
  int opaque_ctx_ok = [inv selector] == kvo_sel;
  NSUInteger n = [sig numberOfArguments];
  for (NSUInteger i = 2; i < n; i++) {
    const char *t = [sig getArgumentTypeAtIndex:i];
    if (opaque_ctx_ok && i == n - 1) {
      const char *u = objc2_skip_type_qualifiers(t);
      if (u != NULL && u[0] == '^' && u[1] == 'v') continue;
    }
    if (!objc2_inv_type_hoppable(t)) return 0;
  }
  return 1;
}

static int objc2_has_family_prefix(const char *s, const char *prefix) {
  size_t n = strlen(prefix);
  if (strncmp(s, prefix, n) != 0) {
    return 0;
  }
  char next = s[n];
  return !(next >= 'a' && next <= 'z');
}

static int objc2_sel_is_owning_family(SEL sel) {
  if (sel == NULL) {
    return 0;
  }
  const char *s = sel_getName(sel);
  if (s == NULL) {
    return 0;
  }
  while (*s == '_') {
    s++;
  }
  return objc2_has_family_prefix(s, "alloc") ||
         objc2_has_family_prefix(s, "new") ||
         objc2_has_family_prefix(s, "copy") ||
         objc2_has_family_prefix(s, "mutableCopy") ||
         objc2_has_family_prefix(s, "init");
}

/* Extract a retained (+1) ObjC `id` from a MoonBit wrapper while holding the
 * GIL, then release the MoonBit wrapper. Callers exit `OBJC2_GIL_HOLD_SCOPE`
 * before returning so `-O2` tail-calls `objc_autoreleaseReturnValue(result)`
 * with the caller's exact return address intact (zero-pool ARC handshake). */
static inline id objc2_imp_extract_retained_id(void *wrapped, SEL _cmd,
                                               int *out_owning) {
  id result = objc2_unwrap(wrapped);
  int owning = 0;
  if (result != nil) {
    owning = objc2_sel_is_owning_family(_cmd);
    [result retain];
  }
  if (wrapped != NULL) {
    moonbit_decref(wrapped);
  }
  *out_owning = owning;
  return result;
}

static void objc2_imp_void(id self, SEL _cmd) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void(self, _cmd))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  moonbit_incref(host);
  objc2_mbt_imp_void_fn(host, me, _cmd);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id(id self, SEL _cmd, id arg) {
  if (__builtin_expect(pthread_main_np() == 0, 0)) {
    int objc2_gate_ = objc2_imp_offmain_gate(self);
    if (objc2_gate_ == 2) return;
    if (objc2_gate_ == 1) {
      SEL objc2_tag_sel_ = _cmd;
      if (_cmd == @selector(forwardInvocation:) && arg != nil) {
        NSInvocation *objc2_inv_ = (NSInvocation *)arg;
        objc2_tag_sel_ = [objc2_inv_ selector];
        if (!objc2_inv_hoppable(objc2_inv_)) {
          objc2_block_record_affinity_violation(
              objc2_imp_tag_for(objc2_tag_sel_));
          return;
        }
        [objc2_inv_ retainArguments];
      }
      objc2_block_record_main_hop_tag(objc2_imp_tag_for(objc2_tag_sel_));
      dispatch_async(dispatch_get_main_queue(), ^{
        objc2_imp_void_id(self, _cmd, arg);
      });
      return;
    }
  }
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, arg);
  if (host == NULL || objc2_mbt_imp_void_id_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_fn(host, me, _cmd, warg);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id_id(id self, SEL _cmd, id a, id b) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_id_id(self, _cmd, a, b))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_id_id_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
  void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_id_fn(host, me, _cmd, wa, wb);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id_id_id(id self, SEL _cmd, id a, id b, id c) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_id_id_id(self, _cmd, a, b, c))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_id_id_id_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
  void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
  void *wc = objc2_wrap_returned(c, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_id_id_fn(host, me, _cmd, wa, wb, wc);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id_i64(id self, SEL _cmd, id arg, int64_t x) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_id_i64(self, _cmd, arg, x))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_id_i64_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_i64_fn(host, me, _cmd, warg, x);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id_id_i64(id self, SEL _cmd, id a, id b, int64_t x) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_id_id_i64(self, _cmd, a, b, x))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_id_id_i64_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
  void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_id_i64_fn(host, me, _cmd, wa, wb, x);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id_id_id_i64(id self, SEL _cmd, id a, id b, id c,
                                        int64_t x) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_id_id_id_i64(self, _cmd, a, b, c, x))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_id_id_id_i64_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
  void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
  void *wc = objc2_wrap_returned(c, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_id_id_i64_fn(host, me, _cmd, wa, wb, wc, x);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id_f64(id self, SEL _cmd, id arg, double x) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_id_f64(self, _cmd, arg, x))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_id_f64_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_f64_fn(host, me, _cmd, warg, x);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

typedef struct {
  double f0;
  double f1;
  double f2;
  double f3;
} objc2_imp_d4_t;

static void objc2_imp_void_d4(id self, SEL _cmd, double a, double b, double c,
                              double d) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_d4(self, _cmd, a, b, c, d))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_d4_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  moonbit_incref(host);
  objc2_mbt_imp_void_d4_fn(host, me, _cmd, a, b, c, d);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_rect(id self, SEL _cmd, objc2_imp_d4_t r) {
  objc2_imp_void_d4(self, _cmd, r.f0, r.f1, r.f2, r.f3);
}

static void objc2_imp_void_id_d4(id self, SEL _cmd, id arg, double a, double b,
                                 double c, double d) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_id_d4(self, _cmd, arg, a, b, c, d))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_id_d4_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_d4_fn(host, me, _cmd, warg, a, b, c, d);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id_rect(id self, SEL _cmd, id arg,
                                   objc2_imp_d4_t r) {
  objc2_imp_void_id_d4(self, _cmd, arg, r.f0, r.f1, r.f2, r.f3);
}

typedef struct {
  double f0;
  double f1;
} objc2_imp_d2_t;

static void objc2_imp_void_d2(id self, SEL _cmd, double a, double b) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_d2(self, _cmd, a, b))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_d2_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  moonbit_incref(host);
  objc2_mbt_imp_void_d2_fn(host, me, _cmd, a, b);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_size(id self, SEL _cmd, objc2_imp_d2_t r) {
  objc2_imp_void_d2(self, _cmd, r.f0, r.f1);
}

static void objc2_imp_void_id_d2(id self, SEL _cmd, id arg, double a,
                                 double b) {
  OBJC2_IMP_MAIN_HOP(objc2_imp_void_id_d2(self, _cmd, arg, a, b))
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_void_id_d2_fn == NULL) {
    return;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  objc2_mbt_imp_void_id_d2_fn(host, me, _cmd, warg, a, b);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
}

static void objc2_imp_void_id_size(id self, SEL _cmd, id arg,
                                   objc2_imp_d2_t r) {
  objc2_imp_void_id_d2(self, _cmd, arg, r.f0, r.f1);
}

static id objc2_imp_id(id self, SEL _cmd) {
  OBJC2_IMP_AFFINITY_OR_RET(nil)
  id result = nil;
  int owning = 0;
  {
    OBJC2_GIL_HOLD_SCOPE;
    void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
    if (host == NULL || objc2_mbt_imp_id_fn == NULL) {
      return nil;
    }
    void *me = objc2_wrap([self retain]);
    moonbit_incref(host);
    void *wrapped = objc2_mbt_imp_id_fn(host, me, _cmd);
    moonbit_decref(host);
    if (me != NULL) {
      moonbit_decref(me);
    }
    result = objc2_imp_extract_retained_id(wrapped, _cmd, &owning);
  }
  if (result == nil || owning) {
    return result;
  }
  return objc_autoreleaseReturnValue(result);
}

static id objc2_imp_copy_with_zone(id self, SEL _cmd, void *zone) {
  (void)zone;
  return objc2_imp_id(self, _cmd);
}

static id objc2_imp_id_id(id self, SEL _cmd, id arg) {
  OBJC2_IMP_AFFINITY_OR_RET(nil)
  id result = nil;
  int owning = 0;
  {
    OBJC2_GIL_HOLD_SCOPE;
    void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
    if (host == NULL || objc2_mbt_imp_id_id_fn == NULL) {
      return nil;
    }
    void *me = objc2_wrap([self retain]);
    void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(host);
    void *wrapped = objc2_mbt_imp_id_id_fn(host, me, _cmd, warg);
    moonbit_decref(host);
    if (me != NULL) {
      moonbit_decref(me);
    }
    result = objc2_imp_extract_retained_id(wrapped, _cmd, &owning);
  }
  if (result == nil || owning) {
    return result;
  }
  return objc_autoreleaseReturnValue(result);
}

static id objc2_imp_id_id_id(id self, SEL _cmd, id a, id b) {
  OBJC2_IMP_AFFINITY_OR_RET(nil)
  id result = nil;
  int owning = 0;
  {
    OBJC2_GIL_HOLD_SCOPE;
    void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
    if (host == NULL || objc2_mbt_imp_id_id_id_fn == NULL) {
      return nil;
    }
    void *me = objc2_wrap([self retain]);
    void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
    void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
    moonbit_incref(host);
    void *wrapped = objc2_mbt_imp_id_id_id_fn(host, me, _cmd, wa, wb);
    moonbit_decref(host);
    if (me != NULL) {
      moonbit_decref(me);
    }
    result = objc2_imp_extract_retained_id(wrapped, _cmd, &owning);
  }
  if (result == nil || owning) {
    return result;
  }
  return objc_autoreleaseReturnValue(result);
}

static id objc2_imp_id_id_i64(id self, SEL _cmd, id arg, int64_t x) {
  OBJC2_IMP_AFFINITY_OR_RET(nil)
  id result = nil;
  int owning = 0;
  {
    OBJC2_GIL_HOLD_SCOPE;
    void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
    if (host == NULL || objc2_mbt_imp_id_id_i64_fn == NULL) {
      return nil;
    }
    void *me = objc2_wrap([self retain]);
    void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
    moonbit_incref(host);
    void *wrapped = objc2_mbt_imp_id_id_i64_fn(host, me, _cmd, warg, x);
    moonbit_decref(host);
    if (me != NULL) {
      moonbit_decref(me);
    }
    result = objc2_imp_extract_retained_id(wrapped, _cmd, &owning);
  }
  if (result == nil || owning) {
    return result;
  }
  return objc_autoreleaseReturnValue(result);
}

static id objc2_imp_id_id_id_i64(id self, SEL _cmd, id a, id b, int64_t x) {
  OBJC2_IMP_AFFINITY_OR_RET(nil)
  id result = nil;
  int owning = 0;
  {
    OBJC2_GIL_HOLD_SCOPE;
    void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
    if (host == NULL || objc2_mbt_imp_id_id_id_i64_fn == NULL) {
      return nil;
    }
    void *me = objc2_wrap([self retain]);
    void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
    void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
    moonbit_incref(host);
    void *wrapped = objc2_mbt_imp_id_id_id_i64_fn(host, me, _cmd, wa, wb, x);
    moonbit_decref(host);
    if (me != NULL) {
      moonbit_decref(me);
    }
    result = objc2_imp_extract_retained_id(wrapped, _cmd, &owning);
  }
  if (result == nil || owning) {
    return result;
  }
  return objc_autoreleaseReturnValue(result);
}

static BOOL objc2_imp_bool(id self, SEL _cmd) {
  OBJC2_IMP_AFFINITY_OR_RET(NO)
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_bool_fn == NULL) {
    return NO;
  }
  void *me = objc2_wrap([self retain]);
  moonbit_incref(host);
  int32_t result = objc2_mbt_imp_bool_fn(host, me, _cmd);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
  return result ? YES : NO;
}

static BOOL objc2_imp_bool_id(id self, SEL _cmd, id arg) {
  OBJC2_IMP_AFFINITY_OR_RET(NO)
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_bool_id_fn == NULL) {
    return NO;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  int32_t result = objc2_mbt_imp_bool_id_fn(host, me, _cmd, warg);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
  return result ? YES : NO;
}

static BOOL objc2_imp_bool_id_id(id self, SEL _cmd, id a, id b) {
  OBJC2_IMP_AFFINITY_OR_RET(NO)
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_bool_id_id_fn == NULL) {
    return NO;
  }
  void *me = objc2_wrap([self retain]);
  void *wa = objc2_wrap_returned(a, OBJC2_FAMILY_OTHER);
  void *wb = objc2_wrap_returned(b, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  int32_t result = objc2_mbt_imp_bool_id_id_fn(host, me, _cmd, wa, wb);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
  return result ? YES : NO;
}

static int64_t objc2_imp_i64(id self, SEL _cmd) {
  OBJC2_IMP_AFFINITY_OR_RET(0)
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_i64_fn == NULL) {
    return 0;
  }
  void *me = objc2_wrap([self retain]);
  moonbit_incref(host);
  int64_t result = objc2_mbt_imp_i64_fn(host, me, _cmd);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
  return result;
}

static int64_t objc2_imp_i64_id(id self, SEL _cmd, id arg) {
  OBJC2_IMP_AFFINITY_OR_RET(0)
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_i64_id_fn == NULL) {
    return 0;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  int64_t result = objc2_mbt_imp_i64_id_fn(host, me, _cmd, warg);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
  return result;
}

static int64_t objc2_imp_i64_id_i64(id self, SEL _cmd, id arg, int64_t x) {
  OBJC2_IMP_AFFINITY_OR_RET(0)
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_i64_id_i64_fn == NULL) {
    return 0;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  int64_t result = objc2_mbt_imp_i64_id_i64_fn(host, me, _cmd, warg, x);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
  return result;
}

static double objc2_imp_f64_id_i64(id self, SEL _cmd, id arg, int64_t x) {
  OBJC2_IMP_AFFINITY_OR_RET(0.0)
  OBJC2_GIL_HOLD_SCOPE;
  void *host = objc2_class_host_ptr_cmd(self, _cmd, nil);
  if (host == NULL || objc2_mbt_imp_f64_id_i64_fn == NULL) {
    return 0.0;
  }
  void *me = objc2_wrap([self retain]);
  void *warg = objc2_wrap_returned(arg, OBJC2_FAMILY_OTHER);
  moonbit_incref(host);
  double result = objc2_mbt_imp_f64_id_i64_fn(host, me, _cmd, warg, x);
  moonbit_decref(host);
  if (me != NULL) {
    moonbit_decref(me);
  }
  return result;
}

static void objc2_imp_dealloc(id self, SEL _cmd) {
  Class cls = object_getClass(self);
  while (cls != Nil) {
    Ivar ivar = class_getInstanceVariable(cls, OBJC2_IVAR_MBT);
    if (ivar != NULL) {
      void *host = object_getIvar(self, ivar);
      object_setIvar(self, ivar, (id)OBJC2_MBT_DEALLOCATING);
      if (host != NULL && host != OBJC2_MBT_DEALLOCATING) {
        /* Off-main (any class) this only queues the decref for the main
         * thread: no MoonBit lock, no moonbit_decref here. */
        objc2_release_mbt_ptr(host);
        if (objc2_obj_is_any_thread(self)) {
          objc2_gil_source_release();
        }
      }
      break;
    }
    cls = class_getSuperclass(cls);
  }
  /*
   * Chain to the first ancestor whose -dealloc is not this IMP. Sending to
   * [object_getClass(self) superclass] is wrong once a define_class class is
   * itself subclassed by define_class: the parent's -dealloc is this IMP again
   * and the send would recurse forever.
   */
  Class supercls = class_getSuperclass(object_getClass(self));
  while (supercls != Nil &&
         class_getMethodImplementation(supercls, _cmd) ==
             (IMP)objc2_imp_dealloc) {
    supercls = class_getSuperclass(supercls);
  }
  if (supercls != Nil) {
    struct objc_super s = {self, supercls};
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, _cmd);
  }
}

static uint8_t objc2_log2_align(size_t n) {
  uint8_t a = 0;
  size_t x = 1;
  while (x < n) {
    x <<= 1;
    a++;
  }
  return a;
}

static void objc2_normalize_method_types(const char *src, char *dst,
                                         size_t cap) {
  size_t j = 0;
  int in_brace = 0;
  for (size_t i = 0; src[i] != '\0' && j + 1 < cap; i++) {
    char c = src[i];
    if (c == '{') {
      in_brace++;
    } else if (c == '}' && in_brace > 0) {
      in_brace--;
    }
    if (!in_brace) {
      if (c >= '0' && c <= '9') {
        continue;
      }
      if (c == 'r' || c == 'n' || c == 'N' || c == 'o' || c == 'O' ||
          c == 'R' || c == 'V') {
        continue;
      }
    }
    dst[j++] = c;
  }
  dst[j] = '\0';
}

/* Match a single homogeneous 4-double struct encoding (`{CGRect={CGPoint=dd}{CGSize=dd}}`,
 * `{NSRect={NSPoint=dd}{NSSize=dd}}`, `{CGRect=dddd}`, etc.) at the end of `norm`. */
static int objc2_is_d4_struct_only(const char *s) {
  if (s == NULL || s[0] != '{') {
    return 0;
  }
  int depth = 0;
  int in_tag = 0;
  int in_quote = 0;
  int doubles = 0;
  for (size_t i = 0; s[i] != '\0'; i++) {
    char c = s[i];
    if (in_quote) {
      if (c == '"') {
        in_quote = 0;
      }
      continue;
    }
    if (c == '"') {
      in_quote = 1;
      continue;
    }
    if (c == '{') {
      if (depth > 0 && in_tag) {
        return 0;
      }
      depth++;
      in_tag = 1;
    } else if (c == '=') {
      if (!in_tag) {
        return 0;
      }
      in_tag = 0;
    } else if (c == '}') {
      if (depth <= 0 || in_tag) {
        return 0;
      }
      depth--;
      if (depth == 0) {
        return s[i + 1] == '\0' && doubles == 4;
      }
    } else if (!in_tag) {
      if (c == 'd') {
        doubles++;
      } else {
        return 0;
      }
    }
  }
  return 0;
}

/* Same as the 4-double matcher, for `{CGSize=dd}` / `{CGPoint=dd}`. */
static int objc2_is_d2_struct_only(const char *s) {
  if (s == NULL || s[0] != '{') {
    return 0;
  }
  int depth = 0;
  int in_tag = 0;
  int in_quote = 0;
  int doubles = 0;
  for (size_t i = 0; s[i] != '\0'; i++) {
    char c = s[i];
    if (in_quote) {
      if (c == '"') {
        in_quote = 0;
      }
      continue;
    }
    if (c == '"') {
      in_quote = 1;
      continue;
    }
    if (c == '{') {
      if (depth > 0 && in_tag) {
        return 0;
      }
      depth++;
      in_tag = 1;
    } else if (c == '=') {
      if (!in_tag) {
        return 0;
      }
      in_tag = 0;
    } else if (c == '}') {
      if (depth <= 0 || in_tag) {
        return 0;
      }
      depth--;
      if (depth == 0) {
        return s[i + 1] == '\0' && doubles == 2;
      }
    } else if (!in_tag) {
      if (c == 'd') {
        doubles++;
      } else {
        return 0;
      }
    }
  }
  return 0;
}

static IMP objc2_imp_from_types(const char *types) {
  if (types == NULL || types[0] == '\0') {
    return NULL;
  }
  char norm[256];
  objc2_normalize_method_types(types, norm, sizeof(norm));
  if (strcmp(norm, "v@:") == 0) {
    return (IMP)objc2_imp_void;
  }
  if (strcmp(norm, "v@:@") == 0) {
    return (IMP)objc2_imp_void_id;
  }
  if (strcmp(norm, "v@:@@") == 0) {
    return (IMP)objc2_imp_void_id_id;
  }
  if (strcmp(norm, "v@:@@@") == 0) {
    return (IMP)objc2_imp_void_id_id_id;
  }
  if (strcmp(norm, "v@:@q") == 0 || strcmp(norm, "v@:@Q") == 0) {
    return (IMP)objc2_imp_void_id_i64;
  }
  if (strcmp(norm, "v@:@@q") == 0 || strcmp(norm, "v@:@@Q") == 0) {
    return (IMP)objc2_imp_void_id_id_i64;
  }
  if (strcmp(norm, "v@:@@@q") == 0 || strcmp(norm, "v@:@@@Q") == 0) {
    return (IMP)objc2_imp_void_id_id_id_i64;
  }
  if (strcmp(norm, "v@:@d") == 0) {
    return (IMP)objc2_imp_void_id_f64;
  }
  if (strcmp(norm, "v@:dd") == 0) {
    return (IMP)objc2_imp_void_d2;
  }
  if (strncmp(norm, "v@:", 3) == 0 && objc2_is_d2_struct_only(norm + 3)) {
    return (IMP)objc2_imp_void_size;
  }
  if (strcmp(norm, "v@:@dd") == 0) {
    return (IMP)objc2_imp_void_id_d2;
  }
  if (strncmp(norm, "v@:@", 4) == 0 && objc2_is_d2_struct_only(norm + 4)) {
    return (IMP)objc2_imp_void_id_size;
  }
  if (strcmp(norm, "v@:dddd") == 0) {
    return (IMP)objc2_imp_void_d4;
  }
  if (strncmp(norm, "v@:", 3) == 0 && objc2_is_d4_struct_only(norm + 3)) {
    return (IMP)objc2_imp_void_rect;
  }
  if (strcmp(norm, "v@:@dddd") == 0) {
    return (IMP)objc2_imp_void_id_d4;
  }
  if (strncmp(norm, "v@:@", 4) == 0 && objc2_is_d4_struct_only(norm + 4)) {
    return (IMP)objc2_imp_void_id_rect;
  }
  if (strcmp(norm, "B@:") == 0 || strcmp(norm, "c@:") == 0) {
    return (IMP)objc2_imp_bool;
  }
  if (strcmp(norm, "B@:@") == 0 || strcmp(norm, "c@:@") == 0) {
    return (IMP)objc2_imp_bool_id;
  }
  if (strcmp(norm, "B@:@@") == 0 || strcmp(norm, "c@:@@") == 0) {
    return (IMP)objc2_imp_bool_id_id;
  }
  if (strcmp(norm, "@@:") == 0) {
    return (IMP)objc2_imp_id;
  }
  if (strcmp(norm, "@@:^v") == 0 || strncmp(norm, "@@:^{_NSZone", 12) == 0) {
    return (IMP)objc2_imp_copy_with_zone;
  }
  if (strcmp(norm, "@@:@") == 0) {
    return (IMP)objc2_imp_id_id;
  }
  if (strcmp(norm, "@@:@@") == 0) {
    return (IMP)objc2_imp_id_id_id;
  }
  if (strcmp(norm, "@@:@q") == 0 || strcmp(norm, "@@:@Q") == 0) {
    return (IMP)objc2_imp_id_id_i64;
  }
  if (strcmp(norm, "@@:@@q") == 0 || strcmp(norm, "@@:@@Q") == 0) {
    return (IMP)objc2_imp_id_id_id_i64;
  }
  if (strcmp(norm, "q@:") == 0 || strcmp(norm, "Q@:") == 0) {
    return (IMP)objc2_imp_i64;
  }
  if (strcmp(norm, "q@:@") == 0 || strcmp(norm, "Q@:@") == 0) {
    return (IMP)objc2_imp_i64_id;
  }
  if (strcmp(norm, "q@:@q") == 0 || strcmp(norm, "q@:@Q") == 0 ||
      strcmp(norm, "Q@:@q") == 0 || strcmp(norm, "Q@:@Q") == 0) {
    return (IMP)objc2_imp_i64_id_i64;
  }
  if (strcmp(norm, "d@:@q") == 0 || strcmp(norm, "d@:@Q") == 0) {
    return (IMP)objc2_imp_f64_id_i64;
  }
  return NULL;
}

/* Tag numbers are ImpSig in methods.mbt. 0 = no trampoline. */
static int32_t objc2_imp_tag(IMP imp) {
  if (imp == (IMP)objc2_imp_void) return 1;
  if (imp == (IMP)objc2_imp_void_id) return 2;
  if (imp == (IMP)objc2_imp_void_id_id) return 3;
  if (imp == (IMP)objc2_imp_void_id_id_id) return 4;
  if (imp == (IMP)objc2_imp_void_id_i64) return 5;
  if (imp == (IMP)objc2_imp_void_id_id_i64) return 6;
  if (imp == (IMP)objc2_imp_void_id_id_id_i64) return 7;
  if (imp == (IMP)objc2_imp_void_id_f64) return 8;
  if (imp == (IMP)objc2_imp_void_d4) return 9;
  if (imp == (IMP)objc2_imp_void_rect) return 9;
  if (imp == (IMP)objc2_imp_void_id_d4) return 10;
  if (imp == (IMP)objc2_imp_void_id_rect) return 10;
  if (imp == (IMP)objc2_imp_void_d2) return 24;
  if (imp == (IMP)objc2_imp_void_size) return 24;
  if (imp == (IMP)objc2_imp_void_id_d2) return 25;
  if (imp == (IMP)objc2_imp_void_id_size) return 25;
  if (imp == (IMP)objc2_imp_bool) return 11;
  if (imp == (IMP)objc2_imp_bool_id) return 12;
  if (imp == (IMP)objc2_imp_bool_id_id) return 13;
  if (imp == (IMP)objc2_imp_id) return 14;
  if (imp == (IMP)objc2_imp_copy_with_zone) return 15;
  if (imp == (IMP)objc2_imp_id_id) return 16;
  if (imp == (IMP)objc2_imp_id_id_id) return 17;
  if (imp == (IMP)objc2_imp_id_id_i64) return 18;
  if (imp == (IMP)objc2_imp_id_id_id_i64) return 19;
  if (imp == (IMP)objc2_imp_i64) return 20;
  if (imp == (IMP)objc2_imp_i64_id) return 21;
  if (imp == (IMP)objc2_imp_i64_id_i64) return 22;
  if (imp == (IMP)objc2_imp_f64_id_i64) return 23;
  return 0;
}

int32_t objc2_encoding_sig(moonbit_bytes_t types) {
  char *t = objc2_bytes_cstr(types);
  if (t == NULL) {
    return 0;
  }
  int32_t tag = objc2_imp_tag(objc2_imp_from_types(t));
  free(t);
  return tag;
}

void *objc2_define_class(moonbit_bytes_t name, void *superclass) {
  char *cstr = objc2_bytes_cstr(name);
  if (cstr == NULL) {
    return NULL;
  }
  Class cls = objc_allocateClassPair((Class)superclass, cstr, 0);
  free(cstr);
  if (cls == Nil) {
    return NULL;
  }
  if (objc2_find_mbt_ivar((Class)superclass) == NULL) {
    class_addIvar(cls, OBJC2_IVAR_MBT, sizeof(void *),
                  objc2_log2_align(sizeof(void *)), "^v");
  }
  class_addMethod(cls, sel_registerName("dealloc"), (IMP)objc2_imp_dealloc,
                  "v@:");
  return (void *)cls;
}

int32_t objc2_class_add_method(void *cls, void *sel, moonbit_bytes_t types) {
  if (cls == NULL || sel == NULL || types == NULL) {
    return 0;
  }
  char *t = objc2_bytes_cstr(types);
  if (t == NULL) {
    return 0;
  }
  IMP imp = objc2_imp_from_types(t);
  if (imp == NULL) {
    free(t);
    return 0;
  }
  BOOL ok = class_addMethod((Class)cls, (SEL)sel, imp, t);
  free(t);
  return ok ? 1 : 0;
}

static BOOL objc2_imp_const_yes(id self, SEL _cmd) {
  (void)self;
  (void)_cmd;
  return YES;
}

static BOOL objc2_imp_const_no(id self, SEL _cmd) {
  (void)self;
  (void)_cmd;
  return NO;
}

/*
 * Install a constant `-(BOOL)sel` on `cls` implemented in pure C: no GIL, no
 * wrapper allocation, no MoonBit call. For answers AppKit asks on hot paths
 * (`-isFlipped` once per ancestor per coordinate conversion). Replaces a
 * MoonBit IMP of the same selector on this class if there is one.
 */
int32_t objc2_class_set_const_bool(void *cls, void *sel, int32_t value) {
  if (cls == NULL || sel == NULL) {
    return 0;
  }
  const char *types = @encode(BOOL) [0] == 'B' ? "B@:" : "c@:";
  Method inherited = class_getInstanceMethod((Class)cls, (SEL)sel);
  if (inherited != NULL && method_getTypeEncoding(inherited) != NULL) {
    types = method_getTypeEncoding(inherited);
  }
  IMP imp = value ? (IMP)objc2_imp_const_yes : (IMP)objc2_imp_const_no;
  if (inherited != NULL && method_getImplementation(inherited) == imp) {
    /* Already answered by this constant (here or in a superclass): replacing
     * again would only flush the method caches. */
    return 1;
  }
  (void)class_replaceMethod((Class)cls, (SEL)sel, imp, types);
  return 1;
}

static id objc2_imp_const_nil(id self, SEL _cmd) {
  (void)self;
  (void)_cmd;
  return nil;
}

#define OBJC2_NIL_OVERRIDE_MAX 64
static Class objc2_nil_override_classes[OBJC2_NIL_OVERRIDE_MAX];
static SEL objc2_nil_override_sels[OBJC2_NIL_OVERRIDE_MAX];
static int objc2_nil_override_count = 0;

/*
 * Per-instance "answer -sel with nil" switch (-hitTest: passthrough): isa-swap
 * 'obj' to a subclass of its class that adds no ivars (same instance layout)
 * and implements 'sel' with a constant C IMP returning nil; 'on == 0' swaps
 * back to the original class. One subclass per (class, selector), created on
 * first use. Returns 1 when the object is in the requested state, 0 when it
 * cannot be switched (nil, or an isa-swizzled object such as a KVO subject).
 * Main-thread use (view hierarchy) only.
 */
int32_t objc2_object_set_nil_override(void *obj, void *sel, int32_t on) {
  id o = (id)objc2_unwrap(obj);
  if (o == nil || sel == NULL) {
    return 0;
  }
  Class cur = object_getClass(o);
  int found = -1;
  for (int i = 0; i < objc2_nil_override_count; i++) {
    if (objc2_nil_override_classes[i] == cur &&
        objc2_nil_override_sels[i] == (SEL)sel) {
      found = i;
      break;
    }
  }
  if (!on) {
    if (found >= 0) {
      object_setClass(o, class_getSuperclass(cur));
    }
    return 1;
  }
  if (found >= 0) {
    return 1;
  }
  if ([o class] != cur) {
    /* Already isa-swizzled by someone else (KVO): leave it alone. */
    return 0;
  }
  Class sub = Nil;
  for (int i = 0; i < objc2_nil_override_count; i++) {
    if (objc2_nil_override_sels[i] == (SEL)sel &&
        class_getSuperclass(objc2_nil_override_classes[i]) == cur) {
      sub = objc2_nil_override_classes[i];
      break;
    }
  }
  if (sub == Nil) {
    if (objc2_nil_override_count >= OBJC2_NIL_OVERRIDE_MAX) {
      return 0;
    }
    Method inherited = class_getInstanceMethod(cur, (SEL)sel);
    if (inherited == NULL || method_getTypeEncoding(inherited) == NULL ||
        method_getTypeEncoding(inherited)[0] != '@') {
      /* Only object-returning selectors can answer nil. */
      return 0;
    }
    char name[256];
    snprintf(name, sizeof(name), "%s_MbtNil%d", class_getName(cur),
             objc2_nil_override_count);
    sub = objc_allocateClassPair(cur, name, 0);
    if (sub == Nil) {
      return 0;
    }
    (void)class_addMethod(sub, (SEL)sel, (IMP)objc2_imp_const_nil,
                          method_getTypeEncoding(inherited));
    /* -class keeps answering the original class, like KVO's subclasses. */
    objc_registerClassPair(sub);
    objc2_nil_override_classes[objc2_nil_override_count] = sub;
    objc2_nil_override_sels[objc2_nil_override_count] = (SEL)sel;
    objc2_nil_override_count++;
  }
  object_setClass(o, sub);
  return 1;
}

void objc2_register_class_pair(void *cls) {
  if (cls != NULL) {
    objc_registerClassPair((Class)cls);
  }
}

void *objc2_class_new(void *cls, void *host) {
  OBJC2_GIL_HOLD_SCOPE;
  Class c = (Class)cls;
  if (c == Nil) {
    return NULL;
  }
  id allocated = nil;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      allocated = [c alloc];
    } @catch (id objc2_caught) {
      objc2_catch_store(objc2_caught);
      return NULL;
    }
  }
  if (allocated == nil) {
    return NULL;
  }
  Ivar ivar = objc2_find_mbt_ivar(c);
  id weak_allocated = nil;
  if (ivar != NULL && host != NULL) {
    moonbit_incref(host);
    object_setIvar(allocated, ivar, host);
    if (objc2_class_is_any_thread(c)) {
      objc2_gil_source_acquire();
    }
    objc_initWeak(&weak_allocated, allocated);
  }
  id obj = nil;
  int init_threw = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      obj = [allocated init];
    } @catch (id objc2_caught) {
      objc2_catch_store(objc2_caught);
      init_threw = 1;
    }
  }
  if (init_threw || obj == nil) {
    if (ivar != NULL && host != NULL) {
      id still_alive = objc_loadWeakRetained(&weak_allocated);
      objc_destroyWeak(&weak_allocated);
      if (still_alive != nil) {
        if (object_getIvar(still_alive, ivar) == host) {
          object_setIvar(still_alive, ivar, NULL);
          objc2_release_mbt_ptr(host);
          if (objc2_class_is_any_thread(c)) {
            objc2_gil_source_release();
          }
        }
        /* Balance only `objc_loadWeakRetained`: under Cocoa ns_consumes_self,
         * `-init` may already have released `allocated` before returning nil
         * or throwing (with an outer autorelease/weak ref keeping it alive). */
        OBJC2_GIL_RELEASE_SCOPE;
        @try {
          [still_alive release];
        } @catch (id objc2_ignored) {
          (void)objc2_ignored;
        }
      }
    }
    return NULL;
  }
  if (ivar != NULL && host != NULL) {
    objc_destroyWeak(&weak_allocated);
  }
  if (obj != allocated) {
    Ivar obj_ivar = objc2_find_mbt_ivar(object_getClass(obj));
    if (obj_ivar != NULL && host != NULL && object_getIvar(obj, obj_ivar) == NULL) {
      moonbit_incref(host);
      object_setIvar(obj, obj_ivar, host);
      if (objc2_obj_is_any_thread(obj)) {
        objc2_gil_source_acquire();
      }
    }
  }
  return objc2_wrap(obj);
}

void *objc2_protocol_get(void *name) {
  OBJC2_GIL_HOLD_SCOPE;
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL) {
    return NULL;
  }
  Protocol *proto = objc_getProtocol(cstr);
  free(cstr);
  return (void *)proto;
}

int32_t objc2_class_add_protocol(void *cls, void *proto) {
  if (cls == NULL || proto == NULL) {
    return 0;
  }
  return class_addProtocol((Class)cls, (Protocol *)proto) ? 1 : 0;
}

int32_t objc2_class_conforms_to_protocol(void *cls, void *proto) {
  if (cls == NULL || proto == NULL) {
    return 0;
  }
  return class_conformsToProtocol((Class)cls, (Protocol *)proto) ? 1 : 0;
}

/* Apple's encoding for an instance method, required first then optional.
 * Empty bytes means the protocol has no such method. */
void *objc2_protocol_instance_encoding(void *proto, void *sel) {
  if (proto == NULL || sel == NULL) {
    return objc2_cstr_to_bytes("");
  }
  struct objc_method_description d = protocol_getMethodDescription(
      (Protocol *)proto, (SEL)sel, YES, YES);
  if (d.types == NULL) {
    d = protocol_getMethodDescription((Protocol *)proto, (SEL)sel, NO, YES);
  }
  if (d.types == NULL) {
    return objc2_cstr_to_bytes("");
  }
  return objc2_cstr_to_bytes(d.types);
}

/* `dlsym` of a CFStringRef exported symbol (`kCFRunLoopCommonModes`, …).
 * The symbol is the address of the pointer; the string is retained for the
 * MoonBit wrapper. */
void *objc2_cfstring_symbol(moonbit_bytes_t symbol) {
  void **slot = (void **)objc2_sym_lookup(symbol);
  if (slot == NULL || *slot == NULL) {
    return NULL;
  }
  return objc2_wrap([(id)*slot retain]);
}

#if defined(__x86_64__)
#define OBJC2_MSGSENDSUPER_STRET objc_msgSendSuper_stret
#else
#define OBJC2_MSGSENDSUPER_STRET objc_msgSendSuper
#endif

void objc2_msg_send_super_void(void *obj, void *superclass, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, op);
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_id(void *obj, void *superclass, void *sel,
                                  void *arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(
        &s, op, (id)objc2_unwrap(arg));
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_id_id(void *obj, void *superclass, void *sel,
                                     void *a, void *b) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, id, id))objc_msgSendSuper)(
        &s, op, (id)objc2_unwrap(a), (id)objc2_unwrap(b));
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_bool(void *obj, void *superclass, void *sel,
                                    int32_t v) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, BOOL))objc_msgSendSuper)(
        &s, op, v ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_i64(void *obj, void *superclass, void *sel,
                                   int64_t x) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, int64_t))objc_msgSendSuper)(&s, op, x);
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_f64(void *obj, void *superclass, void *sel,
                                   double x) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, double))objc_msgSendSuper)(&s, op, x);
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_d2(void *obj, void *superclass, void *sel,
                                  double d0, double d1) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  objc2_d2 a = {d0, d1};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, objc2_d2))objc_msgSendSuper)(&s, op,
                                                                      a);
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_d4(void *obj, void *superclass, void *sel,
                                  double d0, double d1, double d2, double d3) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  objc2_d4 a = {d0, d1, d2, d3};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, objc2_d4))objc_msgSendSuper)(&s, op,
                                                                      a);
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_id_bool(void *obj, void *superclass, void *sel,
                                       void *arg, int32_t v) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, id, BOOL))objc_msgSendSuper)(
        &s, op, (id)objc2_unwrap(arg), v ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

void objc2_msg_send_super_void_d4_id(void *obj, void *superclass, void *sel,
                                     double d0, double d1, double d2, double d3,
                                     void *arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return;
  }
  struct objc_super s = {receiver, (Class)superclass};
  objc2_d4 a = {d0, d1, d2, d3};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    ((void (*)(struct objc_super *, SEL, objc2_d4, id))objc_msgSendSuper)(
        &s, op, a, (id)objc2_unwrap(arg));
  }
  OBJC2_CATCH_VOID
}

void *objc2_msg_send_super_id(void *obj, void *superclass, void *sel,
                              int32_t family) {
  id receiver;
  SEL op;
  if (superclass == NULL ||
      !objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family, ((id (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, op));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_super_id_id(void *obj, void *superclass, void *sel,
                                 void *arg, int32_t family) {
  id receiver;
  SEL op;
  if (superclass == NULL ||
      !objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(
            &s, op, (id)objc2_unwrap(arg)));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_super_id_id_id(void *obj, void *superclass, void *sel,
                                    void *a, void *b, int32_t family) {
  id receiver;
  SEL op;
  if (superclass == NULL ||
      !objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id (*)(struct objc_super *, SEL, id, id))objc_msgSendSuper)(
            &s, op, (id)objc2_unwrap(a), (id)objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_super_id_d2(void *obj, void *superclass, void *sel,
                                 double d0, double d1, int32_t family) {
  id receiver;
  SEL op;
  if (superclass == NULL ||
      !objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  struct objc_super s = {receiver, (Class)superclass};
  objc2_d2 a = {d0, d1};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id (*)(struct objc_super *, SEL, objc2_d2))objc_msgSendSuper)(&s, op,
                                                                        a));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_super_id_d4(void *obj, void *superclass, void *sel,
                                 double d0, double d1, double d2, double d3,
                                 int32_t family) {
  id receiver;
  SEL op;
  if (superclass == NULL ||
      !objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  struct objc_super s = {receiver, (Class)superclass};
  objc2_d4 a = {d0, d1, d2, d3};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id (*)(struct objc_super *, SEL, objc2_d4))objc_msgSendSuper)(&s, op,
                                                                        a));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_super_id_d2_id(void *obj, void *superclass, void *sel,
                                    double d0, double d1, void *arg,
                                    int32_t family) {
  id receiver;
  SEL op;
  if (superclass == NULL ||
      !objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  struct objc_super s = {receiver, (Class)superclass};
  objc2_d2 a = {d0, d1};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id (*)(struct objc_super *, SEL, objc2_d2, id))objc_msgSendSuper)(
            &s, op, a, (id)objc2_unwrap(arg)));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_super_id_i64(void *obj, void *superclass, void *sel,
                                  int64_t x, int32_t family) {
  id receiver;
  SEL op;
  if (superclass == NULL ||
      !objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id (*)(struct objc_super *, SEL, int64_t))objc_msgSendSuper)(&s, op,
                                                                       x));
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_msg_send_super_id_id_sel(void *obj, void *superclass, void *sel,
                                     void *arg, void *sel_arg, int32_t family) {
  id receiver;
  SEL op;
  if (superclass == NULL ||
      !objc2_instance_family(obj, sel, family, &receiver, &op)) {
    return NULL;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return OBJC2_SEND_ID_FAMILY(
        family,
        ((id (*)(struct objc_super *, SEL, id, SEL))objc_msgSendSuper)(
            &s, op, (id)objc2_unwrap(arg), (SEL)sel_arg));
  }
  OBJC2_CATCH_RET(NULL)
}

int32_t objc2_msg_send_super_bool(void *obj, void *superclass, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL r = ((BOOL (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, op);
    return r ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_msg_send_super_bool_id(void *obj, void *superclass, void *sel,
                                     void *arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL r = ((BOOL (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(
        &s, op, (id)objc2_unwrap(arg));
    return r ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_msg_send_super_bool_sel(void *obj, void *superclass, void *sel,
                                      void *sel_arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL r = ((BOOL (*)(struct objc_super *, SEL, SEL))objc_msgSendSuper)(
        &s, op, (SEL)sel_arg);
    return r ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_msg_send_super_bool_sel_id(void *obj, void *superclass, void *sel,
                                         void *sel_arg, void *arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL r = ((BOOL (*)(struct objc_super *, SEL, SEL, id))objc_msgSendSuper)(
        &s, op, (SEL)sel_arg, (id)objc2_unwrap(arg));
    return r ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_msg_send_super_bool_d2_id(void *obj, void *superclass, void *sel,
                                        double d0, double d1, void *arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  objc2_d2 a = {d0, d1};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL r =
        ((BOOL (*)(struct objc_super *, SEL, objc2_d2, id))objc_msgSendSuper)(
            &s, op, a, (id)objc2_unwrap(arg));
    return r ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_msg_send_super_bool_id_id(void *obj, void *superclass, void *sel,
                                        void *a, void *b) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL r = ((BOOL (*)(struct objc_super *, SEL, id, id))objc_msgSendSuper)(
        &s, op, (id)objc2_unwrap(a), (id)objc2_unwrap(b));
    return r ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_msg_send_super_bool_i64(void *obj, void *superclass, void *sel,
                                      int64_t x) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    BOOL r = ((BOOL (*)(struct objc_super *, SEL, int64_t))objc_msgSendSuper)(
        &s, op, x);
    return r ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int64_t objc2_msg_send_super_i64(void *obj, void *superclass, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return ((int64_t (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, op);
  }
  OBJC2_CATCH_RET(0)
}

int64_t objc2_msg_send_super_i64_id(void *obj, void *superclass, void *sel,
                                    void *arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return ((int64_t (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(
        &s, op, (id)objc2_unwrap(arg));
  }
  OBJC2_CATCH_RET(0)
}

double objc2_msg_send_super_f64(void *obj, void *superclass, void *sel) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0.0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return ((double (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, op);
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_msg_send_super_f64_id(void *obj, void *superclass, void *sel,
                                   void *arg) {
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0.0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return ((double (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(
        &s, op, (id)objc2_unwrap(arg));
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_msg_send_super_d2_pack(void *obj, void *superclass, void *sel) {
  objc2_set_lane_f64(1, 0.0);
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0.0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    objc2_d2 r =
        ((objc2_d2 (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, op);
    objc2_set_lane_f64(1, r.f1);
    return r.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_msg_send_super_d2_id_pack(void *obj, void *superclass, void *sel,
                                       void *arg) {
  objc2_set_lane_f64(1, 0.0);
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0.0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    objc2_d2 r =
        ((objc2_d2 (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(
            &s, op, (id)objc2_unwrap(arg));
    objc2_set_lane_f64(1, r.f1);
    return r.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_msg_send_super_d4_pack(void *obj, void *superclass, void *sel) {
  objc2_set_lane_f64(1, 0.0);
  objc2_set_lane_f64(2, 0.0);
  objc2_set_lane_f64(3, 0.0);
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0.0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    objc2_d4 r = ((objc2_d4 (*)(struct objc_super *, SEL))
                      OBJC2_MSGSENDSUPER_STRET)(&s, op);
    objc2_set_lane_f64(1, r.f1);
    objc2_set_lane_f64(2, r.f2);
    objc2_set_lane_f64(3, r.f3);
    return r.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_msg_send_super_d4_id_pack(void *obj, void *superclass, void *sel,
                                       void *arg) {
  objc2_set_lane_f64(1, 0.0);
  objc2_set_lane_f64(2, 0.0);
  objc2_set_lane_f64(3, 0.0);
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0.0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    objc2_d4 r = ((objc2_d4 (*)(struct objc_super *, SEL, id))
                      OBJC2_MSGSENDSUPER_STRET)(&s, op, (id)objc2_unwrap(arg));
    objc2_set_lane_f64(1, r.f1);
    objc2_set_lane_f64(2, r.f2);
    objc2_set_lane_f64(3, r.f3);
    return r.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

double objc2_msg_send_super_d4_d4_pack(void *obj, void *superclass, void *sel,
                                       double d0, double d1, double d2,
                                       double d3) {
  objc2_set_lane_f64(1, 0.0);
  objc2_set_lane_f64(2, 0.0);
  objc2_set_lane_f64(3, 0.0);
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0.0;
  }
  objc2_d4 arg = {d0, d1, d2, d3};
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    objc2_d4 r = ((objc2_d4 (*)(struct objc_super *, SEL, objc2_d4))
                      OBJC2_MSGSENDSUPER_STRET)(&s, op, arg);
    objc2_set_lane_f64(1, r.f1);
    objc2_set_lane_f64(2, r.f2);
    objc2_set_lane_f64(3, r.f3);
    return r.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

int64_t objc2_msg_send_super_q2_pack(void *obj, void *superclass, void *sel) {
  objc2_set_lane_i64(1, 0);
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    objc2_q2 r =
        ((objc2_q2 (*)(struct objc_super *, SEL))objc_msgSendSuper)(&s, op);
    objc2_set_lane_i64(1, r.f1);
    return r.f0;
  }
  OBJC2_CATCH_RET(0)
}

int64_t objc2_msg_send_super_q2_id_pack(void *obj, void *superclass, void *sel,
                                        void *arg) {
  objc2_set_lane_i64(1, 0);
  id receiver;
  SEL op;
  if (!objc2_instance(obj, sel, &receiver, &op) || superclass == NULL) {
    return 0;
  }
  struct objc_super s = {receiver, (Class)superclass};
  OBJC2_SUPER_SCOPE(receiver, op, superclass);
  OBJC2_GIL_RELEASE_SCOPE; @try {
    objc2_q2 r =
        ((objc2_q2 (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(
            &s, op, (id)objc2_unwrap(arg));
    objc2_set_lane_i64(1, r.f1);
    return r.f0;
  }
  OBJC2_CATCH_RET(0)
}

/* --- Universal NSObject helpers (Eq / Hash / Show / isKindOfClass:) --- */

int32_t objc2_object_is_equal(void *a, void *b) {
  id ia = (id)objc2_unwrap(a);
  id ib = (id)objc2_unwrap(b);
  if (ia == ib) {
    return 1;
  }
  if (ia == nil || ib == nil) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return [ia isEqual:ib] ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_object_hash(void *a) {
  id ia = (id)objc2_unwrap(a);
  if (ia == nil) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    uint64_t h = (uint64_t)[ia hash];
    return (int32_t)(h ^ (h >> 32));
  }
  OBJC2_CATCH_RET(0)
}

static moonbit_string_t objc2_copy_nsstring_utf16_held(NSString *ns) {
  if (ns == nil) {
    return moonbit_make_string_raw(0);
  }
  CFIndex n = CFStringGetLength((CFStringRef)ns);
  if (n <= 0) {
    return moonbit_make_string_raw(0);
  }
  if (n > (CFIndex)INT32_MAX) {
    n = (CFIndex)INT32_MAX;
  }
  moonbit_string_t out = moonbit_make_string_raw((int32_t)n);
  if (out != NULL) {
    const UniChar *ptr = CFStringGetCharactersPtr((CFStringRef)ns);
    if (ptr != NULL) {
      memcpy(out, ptr, (size_t)n * sizeof(UniChar));
    } else {
      CFStringGetCharacters((CFStringRef)ns, CFRangeMake(0, n), (UniChar *)out);
    }
  }
  return out;
}

static moonbit_string_t objc2_copy_nsstring_utf16(NSString *ns) {
  OBJC2_GIL_HOLD_SCOPE;
  return objc2_copy_nsstring_utf16_held(ns);
}

/* MoonBit Strings for `CocoaError` (Show, domain(), message()). */
void *objc2_nserror_domain_str(void *err) {
  OBJC2_GIL_HOLD_SCOPE;
  NSError *e = objc2_unwrap(err);
  if (e == nil || [e domain] == nil) {
    return moonbit_make_string_raw(0);
  }
  return objc2_copy_nsstring_utf16([e domain]);
}

void *objc2_nserror_message_str(void *err) {
  OBJC2_GIL_HOLD_SCOPE;
  NSError *e = objc2_unwrap(err);
  if (e == nil) {
    return moonbit_make_string_raw(0);
  }
  @try {
    NSString *s = [e localizedDescription];
    return s == nil ? moonbit_make_string_raw(0) : objc2_copy_nsstring_utf16(s);
  }
  OBJC2_CATCH_RET(moonbit_make_string_raw(0))
}

int64_t objc2_nserror_code64(void *err) {
  NSError *e = objc2_unwrap(err);
  return e == nil ? 0 : (int64_t)[e code];
}

void *objc2_exception_name_str(void *exc) {
  OBJC2_GIL_HOLD_SCOPE;
  NSException *e = objc2_unwrap(exc);
  if (e == nil || [e name] == nil) {
    return moonbit_make_string_raw(0);
  }
  return objc2_copy_nsstring_utf16([e name]);
}

void *objc2_exception_reason_str(void *exc) {
  OBJC2_GIL_HOLD_SCOPE;
  NSException *e = objc2_unwrap(exc);
  if (e == nil || [e reason] == nil) {
    return moonbit_make_string_raw(0);
  }
  return objc2_copy_nsstring_utf16([e reason]);
}

void *objc2_nserror_failure_reason(void *err) {
  NSError *e = objc2_unwrap(err);
  if (e == nil) {
    return NULL;
  }
  @try {
    return objc2_wrap_returned([e localizedFailureReason], OBJC2_FAMILY_OTHER);
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_nserror_recovery_suggestion(void *err) {
  NSError *e = objc2_unwrap(err);
  if (e == nil) {
    return NULL;
  }
  @try {
    return objc2_wrap_returned([e localizedRecoverySuggestion], OBJC2_FAMILY_OTHER);
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_nserror_help_anchor(void *err) {
  NSError *e = objc2_unwrap(err);
  if (e == nil) {
    return NULL;
  }
  @try {
    return objc2_wrap_returned([e helpAnchor], OBJC2_FAMILY_OTHER);
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_nserror_user_info(void *err) {
  NSError *e = objc2_unwrap(err);
  if (e == nil) {
    return NULL;
  }
  @try {
    NSDictionary *d = [e userInfo];
    return d == nil ? NULL : objc2_wrap_returned(d, OBJC2_FAMILY_OTHER);
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_exception_reason_obj(void *exc) {
  NSException *e = objc2_unwrap(exc);
  if (e == nil) {
    return NULL;
  }
  @try {
    return objc2_wrap_returned([e reason], OBJC2_FAMILY_OTHER);
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_exception_user_info(void *exc) {
  NSException *e = objc2_unwrap(exc);
  if (e == nil) {
    return NULL;
  }
  @try {
    NSDictionary *d = [e userInfo];
    return d == nil ? NULL : objc2_wrap_returned(d, OBJC2_FAMILY_OTHER);
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_dict_string_for_key(void *dict_obj, void *key_obj) {
  NSDictionary *d = objc2_unwrap(dict_obj);
  id k = objc2_unwrap(key_obj);
  if (d == nil || k == nil || !objc_opt_isKindOfClass(d, [NSDictionary class])) {
    return NULL;
  }
  @try {
    id v = OBJC2_CLAIM_ARV([d objectForKey:k]);
    if (v != nil) {
      if (objc_opt_isKindOfClass(v, [NSString class])) {
        return objc2_wrap_claimed(v);
      }
      [v release];
    }
    return NULL;
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_dict_underlying_nserror(void *dict_obj) {
  NSDictionary *d = objc2_unwrap(dict_obj);
  if (d == nil || !objc_opt_isKindOfClass(d, [NSDictionary class])) {
    return NULL;
  }
  @try {
    id u = OBJC2_CLAIM_ARV([d objectForKey:NSUnderlyingErrorKey]);
    if (u != nil) {
      if (objc_opt_isKindOfClass(u, [NSError class])) {
        return objc2_wrap_claimed(u);
      }
      [u release];
    }
    return NULL;
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_object_description_str(void *a) {
  OBJC2_GIL_HOLD_SCOPE;
  id ia = (id)objc2_unwrap(a);
  if (ia == nil) {
    return moonbit_make_string_raw(0);
  }
  @try {
    return objc2_copy_nsstring_utf16([ia description]);
  }
  OBJC2_CATCH_RET(moonbit_make_string_raw(0))
}

int32_t objc2_object_is_kind_of(void *a, void *cls) {
  id ia = (id)objc2_unwrap(a);
  if (ia == nil || cls == NULL) {
    return 0;
  }
  OBJC2_GIL_LEAF_SCOPE; @try {
    return objc_opt_isKindOfClass(ia, (Class)cls) ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

int32_t objc2_object_responds_to(void *a, void *sel) {
  id ia = (id)objc2_unwrap(a);
  if (ia == nil || sel == NULL) {
    return 0;
  }
  OBJC2_GIL_LEAF_SCOPE; @try {
    return objc_opt_respondsToSelector(ia, (SEL)sel) ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

void *objc2_object_class(void *a) {
  id ia = (id)objc2_unwrap(a);
  if (ia == nil) {
    return NULL;
  }
  OBJC2_GIL_LEAF_SCOPE; @try {
    return (void *)objc_opt_class(ia);
  }
  OBJC2_CATCH_RET(NULL)
}

int32_t objc2_is_cfboolean(void *a) {
  OBJC2_GIL_LEAF_SCOPE;
  id ia = (id)objc2_unwrap(a);
  if (ia == nil) {
    return -1;
  }
  if (CFGetTypeID((CFTypeRef)ia) == CFBooleanGetTypeID()) {
    return CFBooleanGetValue((CFBooleanRef)ia) ? 1 : 0;
  }
  return -1;
}

/* --- Zero-transcode UTF-16 MoonBit String ↔ NSString / CFString --- */

void *objc2_nsstring_from_mbt_string(void *s) {
  OBJC2_GIL_HOLD_SCOPE;
  moonbit_string_t str = (moonbit_string_t)s;
  int32_t len = str != NULL ? (int32_t)Moonbit_array_length(str) : 0;
  static const UniChar empty_ch = 0;
  const UniChar *chars = len > 0 ? (const UniChar *)str : &empty_ch;
  CFStringRef cf =
      CFStringCreateWithCharacters(kCFAllocatorDefault, chars, (CFIndex)len);
  NSString *ns = cf != NULL ? (NSString *)cf : [@"" retain];
  return objc2_wrap(ns);
}

void *objc2_nsstring_from_mbt_string_slice(void *s, int32_t offset,
                                           int32_t len) {
  OBJC2_GIL_HOLD_SCOPE;
  moonbit_string_t str = (moonbit_string_t)s;
  int32_t total = str != NULL ? (int32_t)Moonbit_array_length(str) : 0;
  int32_t off = offset < 0 ? 0 : (offset > total ? total : offset);
  int32_t avail = total - off;
  int32_t n = len <= 0 ? 0 : (len < avail ? len : avail);
  static const UniChar empty_ch = 0;
  const UniChar *chars = n > 0 ? (const UniChar *)str + off : &empty_ch;
  CFStringRef cf =
      CFStringCreateWithCharacters(kCFAllocatorDefault, chars, (CFIndex)n);
  NSString *ns = cf != NULL ? (NSString *)cf : [@"" retain];
  return objc2_wrap(ns);
}

void *objc2_nsstring_to_mbt_string(void *obj) {
  OBJC2_GIL_HOLD_SCOPE;
  NSString *ns = (NSString *)objc2_unwrap(obj);
  if (ns == nil) {
    return moonbit_make_string_raw(0);
  }
  @try {
    return objc2_copy_nsstring_utf16(ns);
  }
  OBJC2_CATCH_RET(moonbit_make_string_raw(0))
}

void *objc2_nsstring_copy_utf16(void *ns) {
  return objc2_copy_nsstring_utf16((NSString *)ns);
}

void *objc2_nsstring_copy_utf16_held(void *ns) {
  return objc2_copy_nsstring_utf16_held((NSString *)ns);
}

void objc2_release_obj(void *obj) {
  if (obj != NULL) {
    [(id)obj release];
  }
}

void *objc2_cfstring_from_mbt_string(void *s) {
  OBJC2_GIL_HOLD_SCOPE;
  moonbit_string_t str = (moonbit_string_t)s;
  int32_t len = str != NULL ? (int32_t)Moonbit_array_length(str) : 0;
  static const unichar empty_ch = 0;
  const unichar *chars = (len > 0) ? (const unichar *)str : &empty_ch;
  @try {
    /* NSString* is toll-free bridged to +1 CFStringRef without linking CF. */
    NSString *ns = [[NSString alloc] initWithCharacters:chars
                                                 length:(NSUInteger)len];
    return (void *)ns;
  }
  OBJC2_CATCH_RET(NULL)
}

void *objc2_cfstring_to_mbt_string(void *cf) {
  OBJC2_GIL_HOLD_SCOPE;
  if (cf == NULL) {
    return moonbit_make_string_raw(0);
  }
  @try {
    return objc2_copy_nsstring_utf16((NSString *)cf);
  }
  OBJC2_CATCH_RET(moonbit_make_string_raw(0))
}

/* --- CoreFoundation GC box (`CFRetained[T]`) ---
 * Resolved lazily via dlsym so downstream packages do not need to add
 * `-framework CoreFoundation` to their moon.pkg link flags.
 */

typedef const void *(*objc2_cf_retain_fn)(const void *);
typedef void (*objc2_cf_release_fn)(const void *);
typedef const void *(*objc2_cf_autorelease_fn)(const void *);
typedef unsigned char (*objc2_cf_equal_fn)(const void *, const void *);

static objc2_cf_retain_fn objc2_get_cf_retain(void) {
  static _Atomic(objc2_cf_retain_fn) fn = NULL;
  objc2_cf_retain_fn cur = atomic_load_explicit(&fn, memory_order_acquire);
  if (cur == NULL) {
    cur = (objc2_cf_retain_fn)dlsym(RTLD_DEFAULT, "CFRetain");
    if (cur != NULL) {
      atomic_store_explicit(&fn, cur, memory_order_release);
    }
  }
  return cur;
}

static objc2_cf_release_fn objc2_get_cf_release(void) {
  static _Atomic(objc2_cf_release_fn) fn = NULL;
  objc2_cf_release_fn cur = atomic_load_explicit(&fn, memory_order_acquire);
  if (cur == NULL) {
    cur = (objc2_cf_release_fn)dlsym(RTLD_DEFAULT, "CFRelease");
    if (cur != NULL) {
      atomic_store_explicit(&fn, cur, memory_order_release);
    }
  }
  return cur;
}

static objc2_cf_autorelease_fn objc2_get_cf_autorelease(void) {
  static _Atomic(objc2_cf_autorelease_fn) fn = NULL;
  objc2_cf_autorelease_fn cur = atomic_load_explicit(&fn, memory_order_acquire);
  if (cur == NULL) {
    cur = (objc2_cf_autorelease_fn)dlsym(RTLD_DEFAULT, "CFAutorelease");
    if (cur != NULL) {
      atomic_store_explicit(&fn, cur, memory_order_release);
    }
  }
  return cur;
}

static objc2_cf_equal_fn objc2_get_cf_equal(void) {
  static _Atomic(objc2_cf_equal_fn) fn = NULL;
  objc2_cf_equal_fn cur = atomic_load_explicit(&fn, memory_order_acquire);
  if (cur == NULL) {
    cur = (objc2_cf_equal_fn)dlsym(RTLD_DEFAULT, "CFEqual");
    if (cur != NULL) {
      atomic_store_explicit(&fn, cur, memory_order_release);
    }
  }
  return cur;
}

static void objc2_do_cf_release(const void *cf) {
  if (cf == NULL) {
    return;
  }
  objc2_cf_release_fn rel = objc2_get_cf_release();
  if (rel != NULL) {
    rel(cf);
  } else {
    [(id)cf release];
  }
}

static const void *objc2_do_cf_retain(const void *cf) {
  if (cf == NULL) {
    return NULL;
  }
  objc2_cf_retain_fn ret = objc2_get_cf_retain();
  if (ret != NULL) {
    return ret(cf);
  }
  return (const void *)[(id)cf retain];
}

typedef struct {
  const void *cf;
} objc2_cf_box_t;

static void objc2_cf_box_finalize(void *p) {
  objc2_cf_box_t *b = (objc2_cf_box_t *)p;
  if (b->cf != NULL) {
    const void *cf = b->cf;
    b->cf = NULL;
    objc2_release_cf_gil_safe(cf);
  }
}

void *objc2_cf_box_adopt(void *cf) {
  OBJC2_GIL_HOLD_SCOPE;
  if (cf == NULL) {
    return NULL;
  }
  objc2_cf_box_t *b = (objc2_cf_box_t *)moonbit_make_external_object(
      objc2_cf_box_finalize, sizeof(void *));
  b->cf = cf;
  return b;
}

void *objc2_cf_box_retain(void *cf) {
  if (cf == NULL) {
    return NULL;
  }
  return objc2_cf_box_adopt((void *)objc2_do_cf_retain(cf));
}

void *objc2_cf_box_raw(void *box) {
  return objc2_cf_retained_raw(NULL, box);
}

void *objc2_cf_retained_raw(void *outer, void *box) {
  if (box == NULL) {
    return NULL;
  }
  const void *cf = ((objc2_cf_box_t *)box)->cf;
  if (cf != NULL &&
      (outer == NULL || Moonbit_rc_count(Moonbit_object_header(outer)) <= 1) &&
      Moonbit_rc_count(Moonbit_object_header(box)) <= 1) {
    /*
     * MoonBit's Perceus RC consumes `self` at its last syntactic use (`x.raw()`),
     * dropping `outer` and `box` as soon as `raw` returns — BEFORE the outer C
     * FFI call receives the raw pointer! Extend lifetime through the current
     * autorelease pool only when BOTH `outer` and `box` are uniquely owned here.
     * When `outer` has rc >= 2 (non-last-use) or `box` is shared (`cast_unchecked`),
     * the caller keeps `cf` alive without touching the autorelease pool.
     */
    const void *kept = objc2_do_cf_retain(cf);
    objc2_cf_autorelease_fn ar = objc2_get_cf_autorelease();
    if (ar != NULL) {
      ar(kept);
    } else {
      [(id)kept autorelease];
    }
  }
  return (void *)cf;
}

void objc2_keep_alive(void *p) { (void)p; }

void mbt_objc2_exit_process(int32_t code) { exit((int)code); }

#if defined(_WIN32) || !TARGET_OS_OSX
#ifdef _WIN32
static int32_t objc2_pty_errno_tls = 0;
#else
static _Thread_local int32_t objc2_pty_errno_tls = 0;
#endif
int32_t objc2_pty_last_errno(void) { return objc2_pty_errno_tls; }
moonbit_bytes_t objc2_pty_strerror(int32_t err) {
  const char *msg = strerror((int)err);
  return objc2_cstr_to_bytes(msg != NULL ? msg : "unknown error");
}
int32_t objc2_pty_open(void) {
  objc2_pty_errno_tls = ENOSYS;
  return -1;
}
moonbit_bytes_t objc2_pty_pts_name(int32_t fd) {
  (void)fd;
  return objc2_cstr_to_bytes("");
}
int32_t objc2_pty_read(int32_t fd, moonbit_bytes_t buf, int32_t cap) {
  (void)fd;
  (void)buf;
  (void)cap;
  objc2_pty_errno_tls = ENOSYS;
  return -1;
}
int32_t objc2_pty_write_slice(int32_t fd, moonbit_bytes_t bytes, int32_t offset,
                              int32_t len) {
  (void)fd;
  (void)bytes;
  (void)offset;
  (void)len;
  objc2_pty_errno_tls = ENOSYS;
  return -1;
}
int32_t objc2_pty_set_winsize(int32_t fd, int32_t cols, int32_t rows) {
  (void)fd;
  (void)cols;
  (void)rows;
  objc2_pty_errno_tls = ENOSYS;
  return -1;
}
void objc2_pty_close(int32_t fd) { (void)fd; }
int32_t objc2_pty_open_rw(moonbit_bytes_t path) {
  (void)path;
  return -1;
}
int64_t objc2_pty_get_winsize(int32_t fd) {
  (void)fd;
  return -1;
}
#else
static _Thread_local int32_t objc2_pty_errno_tls = 0;

int32_t objc2_pty_last_errno(void) { return objc2_pty_errno_tls; }

moonbit_bytes_t objc2_pty_strerror(int32_t err) {
  const char *msg = strerror((int)err);
  return objc2_cstr_to_bytes(msg != NULL ? msg : "unknown error");
}

int32_t objc2_pty_open(void) {
  int fd = posix_openpt(O_RDWR | O_NOCTTY);
  if (fd < 0) {
    objc2_pty_errno_tls = errno;
    return -1;
  }
  (void)fcntl(fd, F_SETFD, FD_CLOEXEC);
  if (grantpt(fd) != 0 || unlockpt(fd) != 0) {
    objc2_pty_errno_tls = errno;
    (void)close(fd);
    return -1;
  }
  objc2_pty_errno_tls = 0;
  return (int32_t)fd;
}

moonbit_bytes_t objc2_pty_pts_name(int32_t fd) {
  char buf[256];
  buf[0] = '\0';
  if (fd >= 0) {
    if (ptsname_r(fd, buf, sizeof(buf)) != 0) {
      const char *p = ptsname(fd);
      if (p != NULL) {
        snprintf(buf, sizeof(buf), "%s", p);
      }
    }
  }
  return objc2_cstr_to_bytes(buf);
}

int32_t objc2_pty_read(int32_t fd, moonbit_bytes_t buf, int32_t cap) {
  if (fd < 0 || buf == NULL || cap <= 0) {
    if (cap == 0 && fd >= 0) {
      return 0;
    }
    objc2_pty_errno_tls = EBADF;
    return -1;
  }
  int32_t avail = (int32_t)Moonbit_array_length(buf);
  int32_t max_len = cap < avail ? cap : avail;
  ssize_t n;
  int saved_errno = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    do {
      n = read((int)fd, buf, (size_t)max_len);
    } while (n < 0 && errno == EINTR);
    if (n < 0) {
      saved_errno = errno;
    }
  }
  if (n < 0) {
    objc2_pty_errno_tls = saved_errno;
    return -1;
  }
  objc2_pty_errno_tls = 0;
  return (int32_t)n;
}

int32_t objc2_pty_write_slice(int32_t fd, moonbit_bytes_t bytes, int32_t offset,
                              int32_t len) {
  if (fd < 0) {
    objc2_pty_errno_tls = EBADF;
    return -1;
  }
  if (len <= 0) {
    objc2_pty_errno_tls = 0;
    return 0;
  }
  int32_t total = bytes != NULL ? (int32_t)Moonbit_array_length(bytes) : 0;
  if (bytes == NULL || offset < 0 || offset > total || len > total - offset) {
    objc2_pty_errno_tls = EINVAL;
    return -1;
  }
  const uint8_t *src = (const uint8_t *)bytes + offset;
  ssize_t n;
  int saved_errno = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    do {
      n = write((int)fd, src, (size_t)len);
    } while (n < 0 && errno == EINTR);
    if (n < 0) {
      saved_errno = errno;
    }
  }
  if (n < 0) {
    objc2_pty_errno_tls = saved_errno;
    return -1;
  }
  objc2_pty_errno_tls = 0;
  return (int32_t)n;
}

int32_t objc2_pty_set_winsize(int32_t fd, int32_t cols, int32_t rows) {
  if (fd < 0 || cols <= 0 || rows <= 0) {
    objc2_pty_errno_tls = fd < 0 ? EBADF : EINVAL;
    return -1;
  }
  struct winsize ws;
  memset(&ws, 0, sizeof(ws));
  ws.ws_col = (unsigned short)cols;
  ws.ws_row = (unsigned short)rows;
  if (ioctl((int)fd, TIOCSWINSZ, &ws) != 0) {
    objc2_pty_errno_tls = errno;
    return -1;
  }
  objc2_pty_errno_tls = 0;
  return 0;
}

void objc2_pty_close(int32_t fd) {
  if (fd >= 0) {
    (void)close((int)fd);
  }
}

int32_t objc2_pty_open_rw(moonbit_bytes_t path) {
  if (path == NULL) {
    return -1;
  }
  int32_t len = (int32_t)Moonbit_array_length(path);
  if (len <= 0) {
    return -1;
  }
  int fd = -1;
  OBJC2_WITH_CSTR(path, cpath, {
    OBJC2_GIL_RELEASE_SCOPE;
    fd = open(cpath, O_RDWR | O_NOCTTY | O_CLOEXEC);
  });
  return (int32_t)fd;
}

int64_t objc2_pty_get_winsize(int32_t fd) {
  struct winsize ws;
  memset(&ws, 0, sizeof(ws));
  if (fd < 0 || ioctl((int)fd, TIOCGWINSZ, &ws) != 0) {
    return -1;
  }
  return ((int64_t)ws.ws_col) | (((int64_t)ws.ws_row) << 32);
}
#endif

typedef struct {
  _Atomic int32_t fd;
} objc2_pty_fd_t;

static void objc2_pty_fd_finalize(void *p) {
  objc2_pty_fd_t *h = (objc2_pty_fd_t *)p;
  if (h != NULL) {
    int32_t fd = atomic_exchange_explicit(&h->fd, -1, memory_order_acq_rel);
    if (fd >= 0) {
      objc2_pty_close(fd);
    }
  }
}

void *objc2_pty_fd_wrap(int32_t fd) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_pty_fd_t *h = (objc2_pty_fd_t *)moonbit_make_external_object(
      objc2_pty_fd_finalize, sizeof(objc2_pty_fd_t));
  if (h == NULL) {
    if (fd >= 0) {
      objc2_pty_close(fd);
    }
    return NULL;
  }
  atomic_init(&h->fd, fd);
  return h;
}

int32_t objc2_pty_fd_get(void *handle) {
  objc2_pty_fd_t *h = (objc2_pty_fd_t *)handle;
  return h != NULL ? atomic_load_explicit(&h->fd, memory_order_acquire) : -1;
}

void objc2_pty_fd_close(void *handle) {
  objc2_pty_fd_t *h = (objc2_pty_fd_t *)handle;
  if (h != NULL) {
    int32_t fd = atomic_exchange_explicit(&h->fd, -1, memory_order_acq_rel);
    if (fd >= 0) {
      objc2_pty_close(fd);
    }
  }
}

MOONBIT_FFI_EXPORT
void *objc2_nsdata_from_bytes_slice(moonbit_bytes_t bytes, int32_t offset,
                                    int32_t len) {
  int32_t total = bytes != NULL ? (int32_t)Moonbit_array_length(bytes) : 0;
  NSUInteger n = (bytes != NULL && offset >= 0 && len > 0 &&
                  offset <= total && len <= total - offset)
                     ? (NSUInteger)len
                     : 0;
  const void *ptr = n > 0 ? (const uint8_t *)bytes + offset : NULL;
  @try {
    /* +1 alloc/init avoids leaking autoreleased NSData into a root pool. */
    NSData *data = [[NSData alloc] initWithBytes:ptr length:n];
    return objc2_wrap_returned(data, OBJC2_FAMILY_ALLOC);
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_nsmutabledata_append_bytes_slice(void *target, moonbit_bytes_t bytes,
                                            int32_t offset, int32_t len) {
  NSMutableData *dst = (NSMutableData *)objc2_unwrap(target);
  if (dst == nil || bytes == NULL || offset < 0 || len <= 0) {
    return;
  }
  int32_t total = (int32_t)Moonbit_array_length(bytes);
  if (offset > total || len > total - offset) {
    return;
  }
  OBJC2_TRY
  [dst appendBytes:(const uint8_t *)bytes + offset length:(NSUInteger)len];
  OBJC2_END_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void *objc2_nsdata_to_bytes(void *data_obj) {
  OBJC2_GIL_HOLD_SCOPE;
  NSData *d = (NSData *)objc2_unwrap(data_obj);
  if (d == nil) {
    return moonbit_make_bytes_raw(0);
  }
  NSUInteger len = 0;
  @try {
    len = [d length];
  } @catch (id e) {
    (void)e;
    return moonbit_make_bytes_raw(0);
  }
  if (len == 0) {
    return moonbit_make_bytes_raw(0);
  }
  if (len > (NSUInteger)INT32_MAX) {
    len = (NSUInteger)INT32_MAX;
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)len);
  if (out == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  @try {
    [d getBytes:out length:len];
  } @catch (id e) {
    (void)e;
    moonbit_decref(out);
    return moonbit_make_bytes_raw(0);
  }
  return out;
}

/* The raw pointer with no lifetime extension. For callers that keep the box
 * alive themselves (`with_raw` + keep_alive) or only test it for NULL
 * (`is_released`): `objc2_cf_box_raw` would push a retain into the
 * autorelease pool on every call, which leaks where no pool drains. */
void *objc2_cf_box_peek(void *box) {
  return box == NULL ? NULL : (void *)((objc2_cf_box_t *)box)->cf;
}

/* --- Autorelease pools (`autoreleasepool(f)`) ---
 * Other-family returns are retained into their MoonBit wrapper, but the
 * callee's autorelease still sits in the current pool. App run loops drain a
 * pool per event; command-line programs and tests have none, so without an
 * explicit pool those +1s are never released. Push / pop must pair on one
 * thread; the MoonBit wrapper guarantees that. */
void *objc_autoreleasePoolPush(void);
void objc_autoreleasePoolPop(void *context);

int64_t objc2_autorelease_pool_push(void) {
  return (int64_t)(intptr_t)objc_autoreleasePoolPush();
}

void objc2_autorelease_pool_pop(int64_t token) {
  /* Popping can run arbitrary -dealloc; like any ObjC call it runs with the
   * MoonBit lock released (MoonBit-touching finalizers take it back). */
  OBJC2_GIL_RELEASE_SCOPE;
  @try {
    objc_autoreleasePoolPop((void *)(intptr_t)token);
  }
  OBJC2_CATCH_VOID
}

void objc2_cf_box_release_now(void *box) {
  if (box == NULL) {
    return;
  }
  objc2_cf_box_t *b = (objc2_cf_box_t *)box;
  if (b->cf != NULL) {
    const void *cf = b->cf;
    b->cf = NULL;
    objc2_do_cf_release(cf);
  }
}

/* Give up ownership: return the +1 pointer and clear the box (GC
 * finalization and `release_now` become no-ops). */
void *objc2_cf_box_take(void *box) {
  if (box == NULL) {
    return NULL;
  }
  objc2_cf_box_t *b = (objc2_cf_box_t *)box;
  const void *cf = b->cf;
  b->cf = NULL;
  return (void *)cf;
}

typedef unsigned long (*objc2_cf_hash_fn)(const void *);
typedef const void *(*objc2_cf_copy_desc_fn)(const void *);

static objc2_cf_hash_fn objc2_get_cf_hash(void) {
  static objc2_cf_hash_fn fn = NULL;
  if (fn == NULL) {
    fn = (objc2_cf_hash_fn)dlsym(RTLD_DEFAULT, "CFHash");
  }
  return fn;
}

static objc2_cf_copy_desc_fn objc2_get_cf_copy_description(void) {
  static objc2_cf_copy_desc_fn fn = NULL;
  if (fn == NULL) {
    fn = (objc2_cf_copy_desc_fn)dlsym(RTLD_DEFAULT, "CFCopyDescription");
  }
  return fn;
}

/* `CFEqual` / `CFHash` can reach `-isEqual:` / `-hash` of a toll-free
 * bridged (or MoonBit-defined) ObjC object, so like `objc2_object_is_equal`
 * they run with the MoonBit lock released and inside `@try`. */
int32_t objc2_cf_equal(void *a, void *b) {
  if (a == b) {
    return 1;
  }
  if (a == NULL || b == NULL) {
    return 0;
  }
  objc2_cf_equal_fn eq = objc2_get_cf_equal();
  if (eq == NULL) {
    return 0;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return eq(a, b) ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

uint64_t objc2_cf_hash(void *cf) {
  if (cf == NULL) {
    return 0;
  }
  objc2_cf_hash_fn fn = objc2_get_cf_hash();
  if (fn == NULL) {
    return (uint64_t)(uintptr_t)cf;
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
    return (uint64_t)fn(cf);
  }
  OBJC2_CATCH_RET((uint64_t)(uintptr_t)cf)
}

/* `CFCopyDescription(cf)` as a MoonBit String (empty for NULL). Holds the
 * MoonBit lock like `objc2_object_description_str` (it allocates). */
void *objc2_cf_description(void *cf) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_cf_copy_desc_fn fn = objc2_get_cf_copy_description();
  if (cf == NULL || fn == NULL) {
    return moonbit_make_string_raw(0);
  }
  @try {
    const void *desc = fn(cf);
    if (desc == NULL) {
      return moonbit_make_string_raw(0);
    }
    moonbit_string_t s = objc2_copy_nsstring_utf16((NSString *)desc);
    objc2_do_cf_release(desc);
    return s;
  }
  OBJC2_CATCH_RET(moonbit_make_string_raw(0))
}

void objc2_cf_raw_release(void *cf) { objc2_do_cf_release(cf); }

/* --- Dynamic extern symbol lookup (`extern NSString * const`, etc.) --- */

void *objc2_symbol_id(void *name) {
  void **sym = (void **)objc2_sym_lookup((moonbit_bytes_t)name);
  if (sym == NULL || *sym == NULL) {
    return NULL;
  }
  return objc2_wrap_returned(*sym, OBJC2_FAMILY_OTHER);
}

void *objc2_symbol_cf(void *name) {
  void **sym = (void **)objc2_sym_lookup((moonbit_bytes_t)name);
  return sym != NULL ? *sym : NULL;
}

double objc2_symbol_f64(void *name) {
  double *sym = (double *)objc2_sym_lookup((moonbit_bytes_t)name);
  return sym != NULL ? *sym : 0.0;
}

/* Integer `extern const` variables (`kCFStreamErrorDomainHTTP`), read at
 * their declared width: `kind` is the @encode char (i I s S q Q l L c C B).
 * Missing symbol → 0. */
int64_t objc2_symbol_int(void *name, int32_t kind) {
  OBJC2_GIL_HOLD_SCOPE;
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL) {
    return 0;
  }
  void *sym = dlsym(RTLD_DEFAULT, cstr);
  free(cstr);
  if (sym == NULL) {
    return 0;
  }
  switch (kind) {
  case 'i': return (int64_t)*(int32_t *)sym;
  case 'I': return (int64_t)*(uint32_t *)sym;
  case 's': return (int64_t)*(int16_t *)sym;
  case 'S': return (int64_t)*(uint16_t *)sym;
  case 'c': return (int64_t)*(int8_t *)sym;
  case 'C': case 'B': return (int64_t)*(uint8_t *)sym;
  default: return *(int64_t *)sym; /* q Q l L (LP64) */
  }
}

/* `extern const float X`. Missing symbol → 0. */
double objc2_symbol_f32(void *name) {
  OBJC2_GIL_HOLD_SCOPE;
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL) {
    return 0.0;
  }
  float *sym = (float *)dlsym(RTLD_DEFAULT, cstr);
  free(cstr);
  return sym != NULL ? (double)*sym : 0.0;
}

/* `extern const unsigned char X[]` (`FSKitVersionString`): the symbol is the
 * NUL-terminated array itself. Missing symbol → empty Bytes. */
void *objc2_symbol_cstr(void *name) {
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL) {
    return objc2_cstr_to_bytes(NULL);
  }
  const char *sym = (const char *)dlsym(RTLD_DEFAULT, cstr);
  free(cstr);
  return objc2_cstr_to_bytes(sym);
}

/* `extern const char *const X`: the symbol holds a C-string pointer. */
void *objc2_symbol_cstr_ptr(void *name) {
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL) {
    return objc2_cstr_to_bytes(NULL);
  }
  const char *const *sym = (const char *const *)dlsym(RTLD_DEFAULT, cstr);
  free(cstr);
  return objc2_cstr_to_bytes(sym != NULL ? *sym : NULL);
}

/* --- Weak C functions (generated `.m`, Objc2Tools `weak_fns`) ---
 * A C function missing from one union SDK slice (API_UNAVAILABLE, or the
 * framework is absent there) is called through a pointer resolved here once:
 * the real symbol when the running platform has it, else the stub's typed
 * fallback returning zero / NULL. No undefined symbol reaches the linker. */

/* Compile-time platform of this binary (TargetConditionals.h):
 * 0 macOS, 1 iOS, 2 tvOS, 3 watchOS, 4 visionOS, 5 Mac Catalyst. */
int32_t objc2_current_platform(void) {
#if TARGET_OS_MACCATALYST
  return 5;
#elif TARGET_OS_OSX
  return 0;
#elif TARGET_OS_VISION
  return 4;
#elif TARGET_OS_WATCH
  return 3;
#elif TARGET_OS_TV
  return 2;
#else
  return 1;
#endif
}

int32_t objc2_is_simulator(void) {
#if TARGET_OS_SIMULATOR
  return 1;
#else
  return 0;
#endif
}

void objc2_symbol_missing(const char *name) {
  fprintf(stderr, "objc2: %s is not available on this platform (its framework is missing)\n", name);
  abort();
}

void *objc2_weak_symbol(void **cache, const char *name, void *fallback) {
  void *p = __atomic_load_n(cache, __ATOMIC_ACQUIRE);
  if (p != NULL) {
    return p;
  }
  p = dlsym(RTLD_DEFAULT, name);
  if (p == NULL) {
    p = fallback;
  }
  __atomic_store_n(cache, p, __ATOMIC_RELEASE);
  return p;
}

/* Checked CF downcast: CFGetTypeID(cf) == <Type>GetTypeID(), the latter
 * resolved by name at run time (the runtime links no framework but
 * Foundation). Missing symbol or NULL cf → 0. */
int32_t objc2_cf_is_type(void *cf, void *type_id_fn) {
  if (cf == NULL) {
    return 0;
  }
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)type_id_fn);
  if (cstr == NULL) {
    return 0;
  }
  CFTypeID (*get)(void) = (CFTypeID (*)(void))dlsym(RTLD_DEFAULT, cstr);
  free(cstr);
  if (get == NULL) {
    return 0;
  }
  return CFGetTypeID((CFTypeRef)cf) == get() ? 1 : 0;
}

/* Platform the binary was compiled for (TargetConditionals). Matches
 * `TargetOs` in object.mbt. */
#include <TargetConditionals.h>
int32_t objc2_target_os(void) {
#if TARGET_OS_MACCATALYST
  return 5;
#elif TARGET_OS_OSX
  return 0;
#elif TARGET_OS_VISION
  return 4;
#elif TARGET_OS_WATCH
  return 3;
#elif TARGET_OS_TV
  return 2;
#else
  return 1;
#endif
}

/* --- Deployment-floor guards (`require_os`, scripts/min-os.env) --- */

/* Running OS version packed major*10000 + minor*100 + patch, read once.
 * Mac Catalyst reports the iOS-equivalent version (macOS 14 = iOS 17; the
 * numbering is shared from 26 on), matching `maccatalyst(...)` /
 * `ios(...)` availability. */
static int32_t objc2_os_version_cache = 0;

int32_t objc2_os_version(void) {
  int32_t v = __atomic_load_n(&objc2_os_version_cache, __ATOMIC_RELAXED);
  if (v != 0) {
    return v;
  }
  @autoreleasepool {
    NSOperatingSystemVersion ov =
        [[NSProcessInfo processInfo] operatingSystemVersion];
    long major = (long)ov.majorVersion;
#if TARGET_OS_MACCATALYST
    if (major >= 11 && major < 26) {
      major += 3;
    }
#endif
    v = (int32_t)(major * 10000 + (long)ov.minorVersion * 100 +
                  (long)ov.patchVersion);
  }
  __atomic_store_n(&objc2_os_version_cache, v, __ATOMIC_RELAXED);
  return v;
}

/* 0 when the running OS meets this platform's requirement (one of the six
 * packed versions, 0 = none), otherwise the required version. The platform
 * is a compile-time constant, so this is a select plus one cached compare. */
int32_t objc2_os_below(int32_t macos, int32_t ios, int32_t tvos,
                       int32_t watchos, int32_t visionos, int32_t catalyst) {
  int32_t need;
#if TARGET_OS_MACCATALYST
  need = catalyst;
  (void)macos, (void)ios, (void)tvos, (void)watchos, (void)visionos;
#elif TARGET_OS_OSX
  need = macos;
  (void)ios, (void)tvos, (void)watchos, (void)visionos, (void)catalyst;
#elif TARGET_OS_VISION
  need = visionos;
  (void)macos, (void)ios, (void)tvos, (void)watchos, (void)catalyst;
#elif TARGET_OS_WATCH
  need = watchos;
  (void)macos, (void)ios, (void)tvos, (void)visionos, (void)catalyst;
#elif TARGET_OS_TV
  need = tvos;
  (void)macos, (void)ios, (void)watchos, (void)visionos, (void)catalyst;
#else
  need = ios;
  (void)macos, (void)tvos, (void)watchos, (void)visionos, (void)catalyst;
#endif
  if (need == 0) {
    return 0;
  }
  if (need < 0) {
    return -1;
  }
  return objc2_os_version() >= need ? 0 : need;
}

/* +1 NSError (NSCocoaErrorDomain, NSFeatureUnsupportedError): "<api>
 * requires macOS 15.0, running 14.5" or "<api> is unavailable on macOS".
 * `api` is a MoonBit String. */
void *objc2_os_unavailable_error(void *api, int32_t need) {
  moonbit_string_t s = (moonbit_string_t)api;
  int32_t len = s != NULL ? (int32_t)Moonbit_array_length(s) : 0;
  int32_t have = objc2_os_version();
#if TARGET_OS_MACCATALYST
  const char *os = "Mac Catalyst";
#elif TARGET_OS_OSX
  const char *os = "macOS";
#elif TARGET_OS_VISION
  const char *os = "visionOS";
#elif TARGET_OS_WATCH
  const char *os = "watchOS";
#elif TARGET_OS_TV
  const char *os = "tvOS";
#else
  const char *os = "iOS";
#endif
  @autoreleasepool {
    NSString *name = [[[NSString alloc] initWithCharacters:(const unichar *)s
                                                    length:(NSUInteger)len]
        autorelease];
    NSString *msg = need < 0
        ? [NSString stringWithFormat:@"%@ is unavailable on %s", name, os]
        : [NSString
              stringWithFormat:@"%@ requires %s %d.%d, running %d.%d.%d", name,
                               os, need / 10000, need / 100 % 100, have / 10000,
                               have / 100 % 100, have % 100];
    NSError *err = [NSError
        errorWithDomain:NSCocoaErrorDomain
                   code:NSFeatureUnsupportedError
               userInfo:@{NSLocalizedDescriptionKey : msg}];
    return objc2_wrap([err retain]);
  }
}

/* +1 NSError (NSPOSIXErrorDomain, ETIMEDOUT) for `with_timeout`. */
void *objc2_timeout_nserror(int32_t ms) {
  @autoreleasepool {
    NSString *msg = [NSString stringWithFormat:@"Timed out after %d ms", ms];
    NSError *err =
        [NSError errorWithDomain:NSPOSIXErrorDomain
                            code:ETIMEDOUT
                        userInfo:@{NSLocalizedDescriptionKey : msg}];
    return objc2_wrap([err retain]);
  }
}

/* +1 NSError (NSPOSIXErrorDomain, errno) for POSIX C wrappers (e.g. Darwin). */
void *objc2_posix_nserror(int32_t errnum, void *ctx_bytes) {
  @autoreleasepool {
    char errbuf[256];
    errbuf[0] = '\0';
    if (strerror_r(errnum, errbuf, sizeof(errbuf)) != 0 || errbuf[0] == '\0') {
      snprintf(errbuf, sizeof(errbuf), "POSIX error %d", errnum);
    }
    NSString *desc = nil;
    if (ctx_bytes != NULL &&
        Moonbit_array_length((moonbit_bytes_t)ctx_bytes) > 0) {
      char *ctx = objc2_bytes_cstr((moonbit_bytes_t)ctx_bytes);
      if (ctx != NULL) {
        if (ctx[0] != '\0') {
          desc = [NSString stringWithFormat:@"%s: %s", ctx, errbuf];
        }
        free(ctx);
      }
    }
    if (desc == nil) {
      desc = [NSString stringWithUTF8String:errbuf];
    }
    NSError *err = [NSError
        errorWithDomain:NSPOSIXErrorDomain
                   code:(NSInteger)errnum
               userInfo:desc != nil ? @{NSLocalizedDescriptionKey : desc} : nil];
    return objc2_wrap([err retain]);
  }
}

int32_t objc2_target_simulator(void) {
#if TARGET_OS_SIMULATOR
  return 1;
#else
  return 0;
#endif
}

int32_t objc2_symbol_available(void *name) {
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL) {
    return 0;
  }
  void *sym = dlsym(RTLD_DEFAULT, cstr);
  free(cstr);
  return sym != NULL ? 1 : 0;
}

/* --- TLS slots for ObjC `out` / `inout` `id *` (`^@`) parameters --- */

static _Thread_local id objc2_tls_out_id[4] = {nil, nil, nil, nil};

void objc2_stash_out_id(int32_t idx, void *obj) {
  if (idx < 0 || idx >= 4) {
    return;
  }
  objc2_drop_tls(&objc2_tls_out_id[idx]);
  if (obj != NULL) {
    objc2_tls_out_id[idx] = [(id)obj retain];
  }
}

void *objc2_take_out_id(int32_t idx) {
  if (idx < 0 || idx >= 4) {
    return NULL;
  }
  return objc2_take_tls(&objc2_tls_out_id[idx]);
}

/* A MoonBit `NSError` handle (typed Block closure that raised) → out slot. */
void objc2_stash_out_wrapped(int32_t idx, void *wrapped) {
  objc2_stash_out_id(idx, wrapped == NULL ? NULL : objc2_unwrap(wrapped));
}

void objc2_stash_out_exception_error(int32_t idx, void *wrapped) {
  NSException *e = wrapped == NULL ? nil : (NSException *)objc2_unwrap(wrapped);
  if (e == nil) {
    return;
  }
  @autoreleasepool {
    NSString *domain = [e name] != nil ? [e name] : @"NSException";
    NSString *reason = [e reason] != nil ? [e reason] : @"";
    NSError *err = [NSError errorWithDomain:domain
                                       code:0
                                   userInfo:@{NSLocalizedDescriptionKey : reason}];
    objc2_stash_out_id(idx, err);
  }
}

/* --- TLS scalar lanes (0..15) for single-call struct tuple returns --- */

static _Thread_local double objc2_tls_f64_lanes[16] = {0};
static _Thread_local int64_t objc2_tls_i64_lanes[16] = {0};

void objc2_set_lane_f64(int32_t idx, double v) {
  if (idx >= 0 && idx < 16) {
    objc2_tls_f64_lanes[idx] = v;
  }
}

double objc2_lane_f64(int32_t idx) {
  if (idx >= 0 && idx < 16) {
    return objc2_tls_f64_lanes[idx];
  }
  return 0.0;
}

void objc2_set_lane_i64(int32_t idx, int64_t v) {
  if (idx >= 0 && idx < 16) {
    objc2_tls_i64_lanes[idx] = v;
  }
}

int64_t objc2_lane_i64(int32_t idx) {
  if (idx >= 0 && idx < 16) {
    return objc2_tls_i64_lanes[idx];
  }
  return 0;
}

void *objc2_lane_ptr(int32_t idx) {
  return (void *)(intptr_t)objc2_lane_i64(idx);
}

/* --- Main-queue hopping Blocks (`block_main_*`) --- */

enum {
  OBJC2_HOP_VOID = 0,
  OBJC2_HOP_BOOL = 1,
  OBJC2_HOP_I64 = 2,
  OBJC2_HOP_ID = 3,
  OBJC2_HOP_ID_ID = 4,
  OBJC2_HOP_ID_ID_ID = 5,
  OBJC2_HOP_BOOL_ID = 6,
  OBJC2_HOP_ID_BOOL = 7,
  OBJC2_HOP_I64_ID = 8,
};

struct objc2_main_hop_pkt {
  int32_t kind;
  int32_t flag;
  int64_t i64_val;
  id block_copy;
  id a;
  id b;
  id c;
};

static void objc2_main_hop_trampoline(void *ctx) {
  struct objc2_main_hop_pkt *pkt = (struct objc2_main_hop_pkt *)ctx;
  if (pkt == NULL) {
    return;
  }
  objc2_drain_deferred_decrefs();
  struct objc2_mbt_block *b = (struct objc2_mbt_block *)pkt->block_copy;
  switch (pkt->kind) {
  case OBJC2_HOP_VOID:
    objc2_block_invoke_void(b);
    break;
  case OBJC2_HOP_BOOL:
    objc2_block_invoke_bool(b, pkt->flag ? YES : NO);
    break;
  case OBJC2_HOP_I64:
    objc2_block_invoke_i64(b, (NSInteger)pkt->i64_val);
    break;
  case OBJC2_HOP_ID:
    objc2_block_invoke_id(b, pkt->a);
    break;
  case OBJC2_HOP_ID_ID:
    objc2_block_invoke_id_id(b, pkt->a, pkt->b);
    break;
  case OBJC2_HOP_ID_ID_ID:
    objc2_block_invoke_id_id_id(b, pkt->a, pkt->b, pkt->c);
    break;
  case OBJC2_HOP_BOOL_ID:
    objc2_block_invoke_bool_id(b, pkt->flag ? YES : NO, pkt->a);
    break;
  case OBJC2_HOP_ID_BOOL:
    objc2_block_invoke_id_bool(b, pkt->a, pkt->flag ? YES : NO);
    break;
  case OBJC2_HOP_I64_ID:
    objc2_block_invoke_i64_id(b, (NSInteger)pkt->i64_val, pkt->a);
    break;
  default:
    break;
  }
  if (pkt->a != nil) {
    [pkt->a release];
  }
  if (pkt->b != nil) {
    [pkt->b release];
  }
  if (pkt->c != nil) {
    [pkt->c release];
  }
  if (pkt->block_copy != nil) {
    _Block_release(pkt->block_copy);
  }
  free(pkt);
}

static void objc2_dispatch_hop(int32_t kind, struct objc2_mbt_block *block,
                               int32_t flag, int64_t i64_val, id a, id b,
                               id c) {
  struct objc2_main_hop_pkt *pkt =
      (struct objc2_main_hop_pkt *)calloc(1, sizeof(*pkt));
  if (pkt == NULL) {
    return;
  }
  pkt->kind = kind;
  pkt->flag = flag;
  pkt->i64_val = i64_val;
  pkt->block_copy = (id)_Block_copy(block);
  pkt->a = a != nil ? [a retain] : nil;
  pkt->b = b != nil ? [b retain] : nil;
  pkt->c = c != nil ? [c retain] : nil;
  dispatch_async_f(dispatch_get_main_queue(), pkt, objc2_main_hop_trampoline);
}

static void objc2_dispatch_main_cb(void *ctx) {
  struct objc2_mbt_block *b = (struct objc2_mbt_block *)ctx;
  objc2_block_invoke_void(b);
  _Block_release(b);
}

void objc2_dispatch_main_block(void *blk) {
  id b = objc2_unwrap(blk);
  if (b == nil) {
    return;
  }
  void *copy = _Block_copy((const void *)b);
  if (copy == NULL) {
    return;
  }
  dispatch_async_f(dispatch_get_main_queue(), copy, objc2_dispatch_main_cb);
}

static void objc2_block_main_invoke_void(struct objc2_mbt_block *block) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_void(block);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_VOID, block, 0, 0, nil, nil, nil);
  }
}

static void objc2_block_main_invoke_bool(struct objc2_mbt_block *block,
                                         BOOL v) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_bool(block, v);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_BOOL, block, v ? 1 : 0, 0, nil, nil, nil);
  }
}

static void objc2_block_main_invoke_i64(struct objc2_mbt_block *block,
                                        NSInteger v) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_i64(block, v);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_I64, block, 0, (int64_t)v, nil, nil, nil);
  }
}

static void objc2_block_main_invoke_id(struct objc2_mbt_block *block, id a) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_id(block, a);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_ID, block, 0, 0, a, nil, nil);
  }
}

static void objc2_block_main_invoke_id_id(struct objc2_mbt_block *block, id a,
                                          id b) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_id_id(block, a, b);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_ID_ID, block, 0, 0, a, b, nil);
  }
}

static void objc2_block_main_invoke_id_id_id(struct objc2_mbt_block *block,
                                             id a, id b, id c) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_id_id_id(block, a, b, c);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_ID_ID_ID, block, 0, 0, a, b, c);
  }
}

static void objc2_block_main_invoke_bool_id(struct objc2_mbt_block *block,
                                            BOOL ok, id err) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_bool_id(block, ok, err);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_BOOL_ID, block, ok ? 1 : 0, 0, err, nil, nil);
  }
}

static void objc2_block_main_invoke_id_bool(struct objc2_mbt_block *block,
                                            id arg, BOOL flag) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_id_bool(block, arg, flag);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_ID_BOOL, block, flag ? 1 : 0, 0, arg, nil,
                       nil);
  }
}

static void objc2_block_main_invoke_i64_id(struct objc2_mbt_block *block,
                                           NSInteger v, id obj) {
  if (block == NULL || block->call == NULL || objc2_blk_closure(block) == NULL) {
    return;
  }
  if (pthread_main_np() != 0) {
    objc2_block_invoke_i64_id(block, v, obj);
  } else {
    objc2_dispatch_hop(OBJC2_HOP_I64_ID, block, 0, (int64_t)v, obj, nil, nil);
  }
}

void *objc2_block_main_i64_id(void (*invoke)(void *, int64_t, void *),
                              void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_i64_id,
      (void (*)(void *, ...))objc2_block_main_invoke_i64_id, (void *)invoke,
      closure);
}

void *objc2_block_main_void(void (*invoke)(void *), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_void,
      (void (*)(void *, ...))objc2_block_main_invoke_void, (void *)invoke,
      closure);
}

void *objc2_block_main_bool(void (*invoke)(void *, int32_t), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_bool,
      (void (*)(void *, ...))objc2_block_main_invoke_bool, (void *)invoke,
      closure);
}

void *objc2_block_main_i64(void (*invoke)(void *, int64_t), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_i64,
      (void (*)(void *, ...))objc2_block_main_invoke_i64, (void *)invoke,
      closure);
}

void *objc2_block_main_id(void (*invoke)(void *, void *), void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id,
      (void (*)(void *, ...))objc2_block_main_invoke_id, (void *)invoke,
      closure);
}

void *objc2_block_main_id_id(void (*invoke)(void *, void *, void *),
                             void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id_id,
      (void (*)(void *, ...))objc2_block_main_invoke_id_id, (void *)invoke,
      closure);
}

void *objc2_block_main_id_id_id(void (*invoke)(void *, void *, void *, void *),
                                void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id_id_id,
      (void (*)(void *, ...))objc2_block_main_invoke_id_id_id, (void *)invoke,
      closure);
}

void *objc2_block_main_bool_id(void (*invoke)(void *, int32_t, void *),
                               void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_bool_id,
      (void (*)(void *, ...))objc2_block_main_invoke_bool_id, (void *)invoke,
      closure);
}

void *objc2_block_main_id_bool(void (*invoke)(void *, void *, int32_t),
                               void *closure) {
  return objc2_block_from_closure(&objc2_mbt_desc_id_bool,
      (void (*)(void *, ...))objc2_block_main_invoke_id_bool, (void *)invoke,
      closure);
}

/* --- Main-queue hop of translator-generated completion Blocks --- */

struct objc2_gen_hop {
  void *block;
  void *pkt;
  void (*run)(void *block, void *pkt);
};

static void objc2_gen_hop_trampoline(void *ctx) {
  struct objc2_gen_hop *h = (struct objc2_gen_hop *)ctx;
  if (h == NULL) {
    return;
  }
  objc2_drain_deferred_decrefs();
  h->run(h->block, h->pkt);
  if (h->block != NULL) {
    _Block_release(h->block);
  }
  free(h);
}

void objc2_block_main_hop(void *block, void *pkt,
                          void (*run)(void *block, void *pkt)) {
  struct objc2_gen_hop *h =
      (struct objc2_gen_hop *)calloc(1, sizeof(struct objc2_gen_hop));
  if (h == NULL) {
    /* Drop the call; `run` with no Block only frees the packet. */
    run(NULL, pkt);
    return;
  }
  h->block = block != NULL ? _Block_copy(block) : NULL;
  h->pkt = pkt;
  h->run = run;
  dispatch_async_f(dispatch_get_main_queue(), h, objc2_gen_hop_trampoline);
}

void *objc2_hop_alloc(int64_t size) {
  return calloc(1, size > 0 ? (size_t)size : 1);
}

void objc2_hop_free(void *p) { free(p); }

void *objc2_hop_retain(void *obj) {
  return obj == NULL ? NULL : (void *)[(id)obj retain];
}

void objc2_hop_release(void *obj) {
  if (obj != NULL) {
    [(id)obj release];
  }
}

void *objc2_hop_cf_retain(void *cf) {
  return cf == NULL ? NULL : (void *)CFRetain((CFTypeRef)cf);
}

void objc2_hop_cf_release(void *cf) {
  if (cf != NULL) {
    CFRelease((CFTypeRef)cf);
  }
}

void *objc2_hop_strdup(const char *s) {
  return s == NULL ? NULL : (void *)strdup(s);
}

/* --- Zero-worker-RC `AsyncBox` one-shot completion slot --- */

struct objc2_async_box_raw {
  pthread_mutex_t mu;
  _Atomic int32_t refs;
  int32_t completed;
  int32_t wakeup_fd;
  int64_t i0;
  int64_t i1;
  id obj0;
  id obj1;
  id err;
  const void *cf0;
  /* -cancel receiver when the awaiting coroutine is cancelled (retained). */
  id cancel_target;
};

typedef struct {
  struct objc2_async_box_raw *raw;
} objc2_async_box_ext_t;

static void objc2_async_box_retain_raw(struct objc2_async_box_raw *raw) {
  if (raw != NULL) {
    atomic_fetch_add_explicit(&raw->refs, 1, memory_order_relaxed);
  }
}

static void objc2_async_box_release_raw(struct objc2_async_box_raw *raw) {
  if (raw == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&raw->refs, 1, memory_order_acq_rel) == 1) {
    objc2_release_id_gil_safe(raw->obj0);
    objc2_release_id_gil_safe(raw->obj1);
    objc2_release_id_gil_safe(raw->err);
    if (raw->cf0 != NULL) {
      objc2_release_cf_gil_safe(raw->cf0);
    }
    objc2_release_id_gil_safe(raw->cancel_target);
    pthread_mutex_destroy(&raw->mu);
    free(raw);
  }
}

static void objc2_async_box_finalize(void *p) {
  objc2_async_box_ext_t *ext = (objc2_async_box_ext_t *)p;
  if (ext != NULL && ext->raw != NULL) {
    struct objc2_async_box_raw *raw = ext->raw;
    ext->raw = NULL;
    objc2_async_box_release_raw(raw);
  }
}

static struct objc2_async_box_raw *objc2_async_box_unwrap(void *box) {
  if (box == NULL) {
    return NULL;
  }
  return ((objc2_async_box_ext_t *)box)->raw;
}

void *objc2_async_box_new(void) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_maybe_drain_deferred();
  /* The generated `*_async` checks for an exception right after its send
   * (`AsyncBox::raise_if_thrown`); start from a clean slot. */
  objc2_clear_exception();
  struct objc2_async_box_raw *raw =
      (struct objc2_async_box_raw *)calloc(1, sizeof(*raw));
  if (raw == NULL) {
    abort();
  }
  pthread_mutex_init(&raw->mu, NULL);
  atomic_init(&raw->refs, 1);
  raw->wakeup_fd = -1;
  objc2_async_box_ext_t *ext =
      (objc2_async_box_ext_t *)moonbit_make_external_object(
          objc2_async_box_finalize, sizeof(void *));
  ext->raw = raw;
  return ext;
}

static void objc2_async_box_complete_raw(struct objc2_async_box_raw *raw,
                                         int64_t i0, int64_t i1, id obj0,
                                         id obj1, id err, const void *cf0) {
  if (raw == NULL) {
    return;
  }
  pthread_mutex_lock(&raw->mu);
  if (raw->completed) {
    pthread_mutex_unlock(&raw->mu);
    return;
  }
  raw->completed = 1;
  /* Done: nothing left to -cancel. Dropping it here also breaks the
   * box -> operation -> completion Block -> box cycle. */
  id cancel_target = raw->cancel_target;
  raw->cancel_target = nil;
  raw->i0 = i0;
  raw->i1 = i1;
  raw->obj0 = obj0 != nil ? [obj0 retain] : nil;
  raw->obj1 = obj1 != nil ? [obj1 retain] : nil;
  raw->err = err != nil ? [err retain] : nil;
  raw->cf0 = cf0 != NULL ? objc2_do_cf_retain(cf0) : NULL;
  if (raw->wakeup_fd >= 0) {
    uint8_t one = 1;
    ssize_t wr;
    do {
      wr = write(raw->wakeup_fd, &one, 1);
    } while (wr < 0 && errno == EINTR);
    raw->wakeup_fd = -1;
  }
  pthread_mutex_unlock(&raw->mu);
  if (cancel_target != nil) {
    [cancel_target release];
  }
}

int32_t objc2_async_box_is_ready(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return 1;
  }
  pthread_mutex_lock(&raw->mu);
  int32_t done = raw->completed;
  pthread_mutex_unlock(&raw->mu);
  return done;
}

int64_t objc2_async_open_pipe(void) {
  int fds[2];
  if (pipe(fds) != 0) {
    return -1;
  }
  (void)fcntl(fds[0], F_SETFD, FD_CLOEXEC);
  (void)fcntl(fds[1], F_SETFD, FD_CLOEXEC);
  return ((int64_t)(uint32_t)fds[0]) | (((int64_t)(uint32_t)fds[1]) << 32);
}

int32_t objc2_async_fd_from_int(int32_t fd) { return fd; }

void objc2_async_close_fd(int32_t fd) {
  if (fd >= 0) {
    (void)close(fd);
  }
}

int32_t objc2_async_box_arm_fd(void *box, int32_t fd) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return 1;
  }
  pthread_mutex_lock(&raw->mu);
  if (raw->completed) {
    pthread_mutex_unlock(&raw->mu);
    return 1;
  }
  raw->wakeup_fd = fd;
  pthread_mutex_unlock(&raw->mu);
  return 0;
}

void objc2_async_box_disarm_fd(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return;
  }
  pthread_mutex_lock(&raw->mu);
  raw->wakeup_fd = -1;
  pthread_mutex_unlock(&raw->mu);
}

int64_t objc2_async_box_get_i0(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return 0;
  }
  pthread_mutex_lock(&raw->mu);
  int64_t v = raw->i0;
  pthread_mutex_unlock(&raw->mu);
  return v;
}

int64_t objc2_async_box_get_i1(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return 0;
  }
  pthread_mutex_lock(&raw->mu);
  int64_t v = raw->i1;
  pthread_mutex_unlock(&raw->mu);
  return v;
}

void *objc2_async_box_take_id0(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return NULL;
  }
  pthread_mutex_lock(&raw->mu);
  id o = raw->obj0;
  raw->obj0 = nil;
  pthread_mutex_unlock(&raw->mu);
  return objc2_wrap_returned(o, OBJC2_FAMILY_ALLOC);
}

void *objc2_async_box_take_id1(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return NULL;
  }
  pthread_mutex_lock(&raw->mu);
  id o = raw->obj1;
  raw->obj1 = nil;
  pthread_mutex_unlock(&raw->mu);
  return objc2_wrap_returned(o, OBJC2_FAMILY_ALLOC);
}

void *objc2_async_box_take_error(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return NULL;
  }
  pthread_mutex_lock(&raw->mu);
  id e = raw->err;
  raw->err = nil;
  pthread_mutex_unlock(&raw->mu);
  if (e == nil) {
    return NULL;
  }
  void *wrapped = objc2_nserror_take(e);
  [e release];
  return wrapped;
}

void *objc2_async_box_take_cf0(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return NULL;
  }
  pthread_mutex_lock(&raw->mu);
  const void *cf = raw->cf0;
  raw->cf0 = NULL;
  pthread_mutex_unlock(&raw->mu);
  return (void *)cf;
}

struct objc2_async_c_block {
  void *isa;
  int32_t flags;
  int32_t reserved;
  void (*invoke)(void *, ...);
  struct objc2_block_descriptor *descriptor;
  struct objc2_async_box_raw *raw;
};

static void objc2_async_c_block_copy(void *dst, void *src) {
  struct objc2_async_c_block *d = (struct objc2_async_c_block *)dst;
  (void)src;
  objc2_async_box_retain_raw(d->raw);
}

static void objc2_async_c_block_dispose(void *src) {
  struct objc2_async_c_block *s = (struct objc2_async_c_block *)src;
  /* No write to the dying block: its last invoke may have run on another
   * thread, synchronized only by libsystem_blocks' refcount. */
  if (s->raw != NULL) {
    objc2_async_box_release_raw(s->raw);
  }
}

#define OBJC2_ASYNC_DESC(tag, sig)                                             \
  static struct objc2_block_descriptor objc2_async_desc_##tag = {              \
      0,                                                                       \
      sizeof(struct objc2_async_c_block),                                      \
      objc2_async_c_block_copy,                                                \
      objc2_async_c_block_dispose,                                             \
      sig,                                                                     \
      NULL,                                                                    \
  }

OBJC2_ASYNC_DESC(void, "v8@?0");
OBJC2_ASYNC_DESC(bool, "v12@?0" OBJC2_SIG_B "8");
OBJC2_ASYNC_DESC(i32, "v12@?0i8");
OBJC2_ASYNC_DESC(i64, "v16@?0q8");
OBJC2_ASYNC_DESC(id, "v16@?0@8");
OBJC2_ASYNC_DESC(id_bool, "v20@?0@8" OBJC2_SIG_B "16");
OBJC2_ASYNC_DESC(id_id, "v24@?0@8@16");
OBJC2_ASYNC_DESC(error, "v16@?0@8");
OBJC2_ASYNC_DESC(bool_error, "v20@?0" OBJC2_SIG_B "8@12");
OBJC2_ASYNC_DESC(i64_error, "v24@?0q8@16");
OBJC2_ASYNC_DESC(id_error, "v24@?0@8@16");
OBJC2_ASYNC_DESC(id_id_error, "v32@?0@8@16@24");
OBJC2_ASYNC_DESC(av_cgimage,
                 "v80@?0{?=qiIq}8^{CGImage=}32{?=qiIq}40q64@72");

static void *objc2_async_c_block_make(struct objc2_block_descriptor *desc,
                                      void (*invoke)(void *, ...), void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return NULL;
  }
  struct objc2_async_c_block stack;
  stack.isa = _NSConcreteStackBlock;
  stack.flags = OBJC2_BLOCK_HAS_COPY_DISPOSE | OBJC2_BLOCK_HAS_SIGNATURE;
  stack.reserved = 0;
  stack.invoke = invoke;
  stack.descriptor = desc;
  stack.raw = raw;
  id heap = (id)_Block_copy(&stack);
  return objc2_wrap_block(heap);
}

static void objc2_async_cb_void(struct objc2_async_c_block *b) {
  objc2_async_box_complete_raw(b->raw, 0, 0, nil, nil, nil, NULL);
}

static void objc2_async_cb_bool(struct objc2_async_c_block *b, BOOL v) {
  objc2_async_box_complete_raw(b->raw, v ? 1 : 0, 0, nil, nil, nil, NULL);
}

static void objc2_async_cb_i32(struct objc2_async_c_block *b, int32_t v) {
  objc2_async_box_complete_raw(b->raw, (int64_t)v, 0, nil, nil, nil, NULL);
}

static void objc2_async_cb_i64(struct objc2_async_c_block *b, NSInteger v) {
  objc2_async_box_complete_raw(b->raw, (int64_t)v, 0, nil, nil, nil, NULL);
}

static void objc2_async_cb_id(struct objc2_async_c_block *b, id obj) {
  objc2_async_box_complete_raw(b->raw, 0, 0, obj, nil, nil, NULL);
}

static void objc2_async_cb_id_bool(struct objc2_async_c_block *b, id obj,
                                   BOOL flag) {
  objc2_async_box_complete_raw(b->raw, flag ? 1 : 0, 0, obj, nil, nil, NULL);
}

static void objc2_async_cb_id_id(struct objc2_async_c_block *b, id a, id b_obj) {
  objc2_async_box_complete_raw(b->raw, 0, 0, a, b_obj, nil, NULL);
}

static void objc2_async_cb_error(struct objc2_async_c_block *b, id err) {
  objc2_async_box_complete_raw(b->raw, err == nil ? 1 : 0, 0, nil, nil, err,
                               NULL);
}

/* `(BOOL, NSError *)` completions: the BOOL is often a result, not a status
 * (`granted` = NO with no error is "denied"), so it is kept in i0 and only
 * a non-nil error fails the wait. */
static void objc2_async_cb_bool_error(struct objc2_async_c_block *b, BOOL ok,
                                      id err) {
  objc2_async_box_complete_raw(b->raw, ok ? 1 : 0, 0, nil, nil, err, NULL);
}

static void objc2_async_cb_i64_error(struct objc2_async_c_block *b,
                                     NSInteger val, id err) {
  objc2_async_box_complete_raw(b->raw, (int64_t)val, 0, nil, nil, err, NULL);
}

static void objc2_async_cb_id_error(struct objc2_async_c_block *b, id obj,
                                    id err) {
  objc2_async_box_complete_raw(b->raw, err == nil ? 1 : 0, 0, obj, nil, err,
                               NULL);
}

static void objc2_async_cb_id_id_error(struct objc2_async_c_block *b, id a,
                                       id resp, id err) {
  id out_err = err;
  if (a == nil && resp == nil && out_err == nil) {
    out_err = [NSError errorWithDomain:@"__objc2.missingError"
                                  code:0
                              userInfo:nil];
  }
  objc2_async_box_complete_raw(b->raw, out_err == nil ? 1 : 0, 0, a, resp,
                               out_err, NULL);
}

typedef struct {
  int64_t value;
  int32_t timescale;
  uint32_t flags;
  int64_t epoch;
} objc2_cmtime_abi_t;

static void objc2_async_cb_av_cgimage(struct objc2_async_c_block *b,
                                      objc2_cmtime_abi_t requested_time,
                                      const void *cg_image,
                                      objc2_cmtime_abi_t actual_time,
                                      NSInteger result, id err) {
  (void)requested_time;
  id out_err = err;
  if ((result != 0 || cg_image == NULL) && out_err == nil) {
    out_err = [NSError errorWithDomain:@"__objc2.avAssetImageGenerator"
                                  code:(NSInteger)result
                              userInfo:nil];
  }
  objc2_async_box_complete_raw(b->raw, actual_time.value,
                               (int64_t)actual_time.timescale, nil, nil,
                               out_err, result == 0 ? cg_image : NULL);
}

void *objc2_async_box_block_void(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_void,
      (void (*)(void *, ...))objc2_async_cb_void,
                                  box);
}

void *objc2_async_box_block_bool(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_bool,
      (void (*)(void *, ...))objc2_async_cb_bool,
                                  box);
}

void *objc2_async_box_block_i32(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_i32,
      (void (*)(void *, ...))objc2_async_cb_i32,
                                  box);
}

void *objc2_async_box_block_i64(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_i64,
      (void (*)(void *, ...))objc2_async_cb_i64,
                                  box);
}

void *objc2_async_box_block_id(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_id,
      (void (*)(void *, ...))objc2_async_cb_id,
                                  box);
}

void *objc2_async_box_block_id_bool(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_id_bool,
      (void (*)(void *, ...))objc2_async_cb_id_bool,
                                  box);
}

void *objc2_async_box_block_id_id(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_id_id,
      (void (*)(void *, ...))objc2_async_cb_id_id,
                                  box);
}

void *objc2_async_box_block_error(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_error,
      (void (*)(void *, ...))objc2_async_cb_error,
                                  box);
}

void *objc2_async_box_block_bool_error(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_bool_error,
      (void (*)(void *, ...))objc2_async_cb_bool_error, box);
}

void *objc2_async_box_block_i64_error(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_i64_error,
      (void (*)(void *, ...))objc2_async_cb_i64_error, box);
}

void *objc2_async_box_block_id_error(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_id_error,
      (void (*)(void *, ...))objc2_async_cb_id_error, box);
}

void *objc2_async_box_block_id_id_error(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_id_id_error,
      (void (*)(void *, ...))objc2_async_cb_id_id_error, box);
}

void *objc2_async_box_block_av_cgimage(void *box) {
  return objc2_async_c_block_make(&objc2_async_desc_av_cgimage,
      (void (*)(void *, ...))objc2_async_cb_av_cgimage, box);
}

/* --- Background GCD offload for synchronous `-[target sel:arg error:&err]` --- */

struct objc2_bg_id_err_ctx {
  id target;
  SEL sel;
  id arg;
  struct objc2_async_box_raw *raw;
};

static void objc2_bg_id_err_work(void *p) {
  struct objc2_bg_id_err_ctx *ctx = (struct objc2_bg_id_err_ctx *)p;
  @autoreleasepool {
    id slot = nil;
    BOOL ok = NO;
    OBJC2_GIL_RELEASE_SCOPE; @try {
      typedef BOOL (*Send)(id, SEL, id, id *);
      ok = ((Send)objc_msgSend)(ctx->target, ctx->sel, ctx->arg, &slot);
    } @catch (id caught) {
      NSString *desc = [caught description] ?: @"ObjC exception";
      slot = [NSError errorWithDomain:@"__objc2.exception"
                                 code:-1
                             userInfo:@{NSLocalizedDescriptionKey : desc}];
      ok = NO;
    }
    if (!ok && slot == nil) {
      slot = [NSError errorWithDomain:@"__objc2.missingError"
                                 code:0
                             userInfo:nil];
    }
    objc2_async_box_complete_raw(ctx->raw, ok ? 1 : 0, 0, nil, nil,
                                 ok ? nil : slot, NULL);
    [ctx->target release];
    if (ctx->arg != nil) {
      [ctx->arg release];
    }
    objc2_async_box_release_raw(ctx->raw);
    free(ctx);
  }
}

void objc2_dispatch_bg_bool_id_error(void *target, void *sel, void *arg,
                                     void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  id t = objc2_unwrap(target);
  if (raw == NULL || t == nil || sel == NULL) {
    if (raw != NULL) {
      NSError *e = [NSError errorWithDomain:@"__objc2.nullTarget"
                                       code:-1
                                   userInfo:nil];
      objc2_async_box_complete_raw(raw, 0, 0, nil, nil, e, NULL);
    }
    return;
  }
  struct objc2_bg_id_err_ctx *ctx =
      (struct objc2_bg_id_err_ctx *)calloc(1, sizeof(*ctx));
  if (ctx == NULL) {
    return;
  }
  ctx->target = [t retain];
  ctx->sel = (SEL)sel;
  id a = objc2_unwrap(arg);
  ctx->arg = a != nil ? [a retain] : nil;
  objc2_async_box_retain_raw(raw);
  ctx->raw = raw;
  dispatch_async_f(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ctx,
                   objc2_bg_id_err_work);
}

/* --- CFRunLoop / NSRunLoop integration for MoonBit `@async` --- */

int32_t objc2_is_main_thread(void) { return pthread_main_np() != 0 ? 1 : 0; }

typedef void *(*objc2_cfrl_get_main_fn)(void);
typedef void (*objc2_cfrl_wakeup_fn)(void *rl);
typedef int32_t (*objc2_cfrl_run_in_mode_fn)(const void *mode, double seconds,
                                             uint8_t return_after_source);
typedef struct {
  long version;
  void *info;
  const void *(*retain)(const void *info);
  void (*release)(const void *info);
  const void *(*copyDescription)(const void *info);
  uint8_t (*equal)(const void *info1, const void *info2);
  unsigned long (*hash)(const void *info);
  void (*schedule)(void *info, void *rl, const void *mode);
  void (*cancel)(void *info, void *rl, const void *mode);
  void (*perform)(void *info);
} objc2_cfrl_source_ctx_t;
typedef void *(*objc2_cfrl_source_create_fn)(const void *alloc, long order,
                                             objc2_cfrl_source_ctx_t *ctx);
typedef void (*objc2_cfrl_add_source_fn)(void *rl, void *src, const void *mode);
typedef void (*objc2_cfrl_rem_source_fn)(void *rl, void *src, const void *mode);
typedef void (*objc2_cfrl_sig_source_fn)(void *src);

static _Atomic int32_t objc2_cfrl_pending_wakeup = 0;
static void *objc2_cfrl_wake_source = NULL;

static void objc2_cfrl_noop_perform(void *info) { (void)info; }

static struct {
  objc2_cfrl_get_main_fn get_main;
  objc2_cfrl_wakeup_fn wakeup;
  objc2_cfrl_run_in_mode_fn run_in_mode;
  objc2_cfrl_source_create_fn source_create;
  objc2_cfrl_add_source_fn add_source;
  objc2_cfrl_rem_source_fn rem_source;
  objc2_cfrl_sig_source_fn sig_source;
  const void *default_mode;
} objc2_cfrl_syms;

static void objc2_cfrl_ensure_syms(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    objc2_cfrl_syms.get_main =
        (objc2_cfrl_get_main_fn)dlsym(RTLD_DEFAULT, "CFRunLoopGetMain");
    objc2_cfrl_syms.wakeup =
        (objc2_cfrl_wakeup_fn)dlsym(RTLD_DEFAULT, "CFRunLoopWakeUp");
    objc2_cfrl_syms.run_in_mode =
        (objc2_cfrl_run_in_mode_fn)dlsym(RTLD_DEFAULT, "CFRunLoopRunInMode");
    objc2_cfrl_syms.source_create = (objc2_cfrl_source_create_fn)dlsym(
        RTLD_DEFAULT, "CFRunLoopSourceCreate");
    objc2_cfrl_syms.add_source =
        (objc2_cfrl_add_source_fn)dlsym(RTLD_DEFAULT, "CFRunLoopAddSource");
    objc2_cfrl_syms.rem_source =
        (objc2_cfrl_rem_source_fn)dlsym(RTLD_DEFAULT, "CFRunLoopRemoveSource");
    objc2_cfrl_syms.sig_source =
        (objc2_cfrl_sig_source_fn)dlsym(RTLD_DEFAULT, "CFRunLoopSourceSignal");
    void **mode_sym = (void **)dlsym(RTLD_DEFAULT, "kCFRunLoopDefaultMode");
    if (mode_sym != NULL) {
      objc2_cfrl_syms.default_mode = *mode_sym;
    }
    if (objc2_cfrl_syms.source_create != NULL) {
      objc2_cfrl_source_ctx_t ctx;
      memset(&ctx, 0, sizeof(ctx));
      ctx.version = 0;
      ctx.perform = objc2_cfrl_noop_perform;
      objc2_cfrl_wake_source = objc2_cfrl_syms.source_create(NULL, 0, &ctx);
    }
  });
}

static _Atomic int objc2_cfrl_gil_source_held = 0;

int32_t objc2_cfrunloop_driver_init(void) {
  objc2_cfrl_ensure_syms();
  atomic_store_explicit(&objc2_cfrl_pending_wakeup, 0, memory_order_release);
  void *rl =
      objc2_cfrl_syms.get_main != NULL ? objc2_cfrl_syms.get_main() : NULL;
  if (rl == NULL) {
    return -1;
  }
  /* R4: CFRunLoopDriver wakeup is pure C (`CFRunLoopSourceSignal` +
   * `CFRunLoopWakeUp`), so no conservative GIL source is needed here. */
  if (objc2_cfrl_wake_source != NULL && objc2_cfrl_syms.add_source != NULL &&
      objc2_cfrl_syms.default_mode != NULL) {
    objc2_cfrl_syms.add_source(rl, objc2_cfrl_wake_source,
                               objc2_cfrl_syms.default_mode);
  }
  return 0;
}

void objc2_cfrunloop_driver_destroy(void) {
  objc2_cfrl_ensure_syms();
  void *rl =
      objc2_cfrl_syms.get_main != NULL ? objc2_cfrl_syms.get_main() : NULL;
  if (rl != NULL && objc2_cfrl_wake_source != NULL &&
      objc2_cfrl_syms.rem_source != NULL &&
      objc2_cfrl_syms.default_mode != NULL) {
    objc2_cfrl_syms.rem_source(rl, objc2_cfrl_wake_source,
                               objc2_cfrl_syms.default_mode);
  }
  atomic_store_explicit(&objc2_cfrl_pending_wakeup, 0, memory_order_release);
}

void objc2_cfrunloop_driver_wakeup(void) {
  /*
   * Invoked from MoonBit `@async`'s foreign waiter thread: MUST NOT perform any
   * MoonBit reference counting or allocation.
   */
  objc2_cfrl_ensure_syms();
  atomic_store_explicit(&objc2_cfrl_pending_wakeup, 1, memory_order_release);
  if (objc2_cfrl_wake_source != NULL && objc2_cfrl_syms.sig_source != NULL) {
    objc2_cfrl_syms.sig_source(objc2_cfrl_wake_source);
  }
  void *rl =
      objc2_cfrl_syms.get_main != NULL ? objc2_cfrl_syms.get_main() : NULL;
  if (objc2_cfrl_syms.wakeup != NULL && rl != NULL) {
    objc2_cfrl_syms.wakeup(rl);
  }
}

void objc2_cfrunloop_driver_poll(int32_t timeout_ms) {
  objc2_maybe_drain_deferred();
  {
    OBJC2_GIL_RELEASE_SCOPE;
    objc2_cfrl_ensure_syms();
    int32_t was_woken =
        atomic_exchange_explicit(&objc2_cfrl_pending_wakeup, 0,
                                 memory_order_acq_rel);
    double secs = 0.0;
    if (!was_woken) {
      if (timeout_ms == 0) {
        secs = 0.0;
      } else if (timeout_ms > 0) {
        secs = (double)timeout_ms / 1000.0;
      } else {
        secs = 3600.0;
      }
    }
    /* Timers / performSelector sources run user ObjC code: an exception they
     * raise must not unwind into MoonBit. Park it for take_exception(). */
    @try {
      @autoreleasepool {
        if (objc2_cfrl_syms.run_in_mode != NULL &&
            objc2_cfrl_syms.default_mode != NULL) {
          (void)objc2_cfrl_syms.run_in_mode(objc2_cfrl_syms.default_mode, secs,
                                            1);
        } else {
          [[NSRunLoop mainRunLoop]
                 runMode:NSDefaultRunLoopMode
              beforeDate:[NSDate dateWithTimeIntervalSinceNow:secs]];
        }
      }
    } @catch (id objc2_caught) {
      objc2_catch_store(objc2_caught);
    }
  }
  objc2_maybe_drain_deferred();
}

void *objc2_async_box_retain_handle(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  objc2_async_box_retain_raw(raw);
  return raw;
}

void objc2_async_box_release_handle(void *raw_handle) {
  objc2_async_box_release_raw((struct objc2_async_box_raw *)raw_handle);
}

void objc2_async_box_complete_handle(void *raw_handle, int64_t i0, int64_t i1,
                                     void *obj0, void *obj1, void *err) {
  objc2_async_box_complete_raw((struct objc2_async_box_raw *)raw_handle, i0, i1,
                               (id)obj0, (id)obj1, (id)err, NULL);
}

/* --- Zero-worker-RC multi-event MPSC `AsyncStream` --- */

struct objc2_stream_node {
  struct objc2_stream_node *next;
  int64_t i0;
  int64_t i1;
  id obj0;
  id obj1;
  id err;
};

struct objc2_async_stream_raw {
  pthread_mutex_t mu;
  _Atomic int32_t refs;
  int32_t closed;
  int32_t wakeup_fd;
  struct objc2_stream_node *head;
  struct objc2_stream_node *tail;
  /* Bound: 0 = unbounded. When full, drop the oldest buffered event (or,
   * with drop_newest, the incoming one); `dropped` counts both. */
  int32_t capacity;
  int32_t drop_newest;
  int32_t count;
  int64_t dropped;
};

typedef struct {
  struct objc2_async_stream_raw *raw;
} objc2_async_stream_ext_t;

static void objc2_stream_free_node(struct objc2_stream_node *n) {
  if (n == NULL) {
    return;
  }
  objc2_release_id_gil_safe(n->obj0);
  objc2_release_id_gil_safe(n->obj1);
  objc2_release_id_gil_safe(n->err);
  free(n);
}

static void objc2_async_stream_retain_raw(struct objc2_async_stream_raw *raw) {
  if (raw != NULL) {
    atomic_fetch_add_explicit(&raw->refs, 1, memory_order_relaxed);
  }
}

static void objc2_async_stream_release_raw(struct objc2_async_stream_raw *raw) {
  if (raw == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&raw->refs, 1, memory_order_acq_rel) == 1) {
    struct objc2_stream_node *cur = raw->head;
    while (cur != NULL) {
      struct objc2_stream_node *nxt = cur->next;
      objc2_stream_free_node(cur);
      cur = nxt;
    }
    pthread_mutex_destroy(&raw->mu);
    free(raw);
  }
}

static void objc2_async_stream_finalize(void *p) {
  objc2_async_stream_ext_t *ext = (objc2_async_stream_ext_t *)p;
  if (ext != NULL && ext->raw != NULL) {
    struct objc2_async_stream_raw *raw = ext->raw;
    ext->raw = NULL;
    objc2_async_stream_release_raw(raw);
  }
}

static struct objc2_async_stream_raw *objc2_async_stream_unwrap(void *stream) {
  if (stream == NULL) {
    return NULL;
  }
  return ((objc2_async_stream_ext_t *)stream)->raw;
}

void *objc2_async_stream_new_bounded(int32_t capacity, int32_t drop_newest);

void *objc2_async_stream_new(void) {
  return objc2_async_stream_new_bounded(0, 0);
}

void *objc2_async_stream_new_bounded(int32_t capacity, int32_t drop_newest) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_maybe_drain_deferred();
  struct objc2_async_stream_raw *raw =
      (struct objc2_async_stream_raw *)calloc(1, sizeof(*raw));
  if (raw == NULL) {
    abort();
  }
  pthread_mutex_init(&raw->mu, NULL);
  atomic_init(&raw->refs, 1);
  raw->wakeup_fd = -1;
  raw->capacity = capacity > 0 ? capacity : 0;
  raw->drop_newest = drop_newest != 0;
  objc2_async_stream_ext_t *ext =
      (objc2_async_stream_ext_t *)moonbit_make_external_object(
          objc2_async_stream_finalize, sizeof(void *));
  ext->raw = raw;
  return ext;
}

static void objc2_async_stream_notify_locked(
    struct objc2_async_stream_raw *raw) {
  if (raw->wakeup_fd >= 0) {
    uint8_t one = 1;
    ssize_t wr;
    do {
      wr = write(raw->wakeup_fd, &one, 1);
    } while (wr < 0 && errno == EINTR);
    raw->wakeup_fd = -1;
  }
}

static void objc2_async_stream_push_raw(struct objc2_async_stream_raw *raw,
                                        int64_t i0, int64_t i1, id obj0,
                                        id obj1, id err) {
  if (raw == NULL) {
    return;
  }
  pthread_mutex_lock(&raw->mu);
  if (raw->closed) {
    pthread_mutex_unlock(&raw->mu);
    return;
  }
  struct objc2_stream_node *evicted = NULL;
  if (raw->capacity > 0 && raw->count >= raw->capacity) {
    raw->dropped++;
    if (raw->drop_newest || raw->head == NULL) {
      pthread_mutex_unlock(&raw->mu);
      return;
    }
    evicted = raw->head;
    raw->head = evicted->next;
    if (raw->head == NULL) {
      raw->tail = NULL;
    }
    raw->count--;
  }
  struct objc2_stream_node *node =
      (struct objc2_stream_node *)calloc(1, sizeof(*node));
  if (node == NULL) {
    raw->dropped++;
    pthread_mutex_unlock(&raw->mu);
    objc2_stream_free_node(evicted);
    return;
  }
  node->i0 = i0;
  node->i1 = i1;
  node->obj0 = obj0 != nil ? [obj0 retain] : nil;
  node->obj1 = obj1 != nil ? [obj1 retain] : nil;
  node->err = err != nil ? [err retain] : nil;
  if (raw->tail != NULL) {
    raw->tail->next = node;
    raw->tail = node;
  } else {
    raw->head = node;
    raw->tail = node;
  }
  raw->count++;
  objc2_async_stream_notify_locked(raw);
  pthread_mutex_unlock(&raw->mu);
  /* Release outside the lock: -dealloc of an evicted object may run code. */
  objc2_stream_free_node(evicted);
}

/* Buffered (not yet popped) events. */
int32_t objc2_async_stream_pending(void *stream) {
  struct objc2_async_stream_raw *raw = objc2_async_stream_unwrap(stream);
  if (raw == NULL) {
    return 0;
  }
  pthread_mutex_lock(&raw->mu);
  int32_t n = raw->count;
  pthread_mutex_unlock(&raw->mu);
  return n;
}

/* Events lost to the capacity bound (or allocation failure). */
int64_t objc2_async_stream_dropped(void *stream) {
  struct objc2_async_stream_raw *raw = objc2_async_stream_unwrap(stream);
  if (raw == NULL) {
    return 0;
  }
  pthread_mutex_lock(&raw->mu);
  int64_t n = raw->dropped;
  pthread_mutex_unlock(&raw->mu);
  return n;
}

static void objc2_async_stream_close_raw(struct objc2_async_stream_raw *raw) {
  if (raw == NULL) {
    return;
  }
  pthread_mutex_lock(&raw->mu);
  if (!raw->closed) {
    raw->closed = 1;
    objc2_async_stream_notify_locked(raw);
  }
  pthread_mutex_unlock(&raw->mu);
}

void objc2_async_stream_close(void *stream) {
  objc2_async_stream_close_raw(objc2_async_stream_unwrap(stream));
}

int32_t objc2_async_stream_is_closed(void *stream) {
  struct objc2_async_stream_raw *raw = objc2_async_stream_unwrap(stream);
  if (raw == NULL) {
    return 1;
  }
  pthread_mutex_lock(&raw->mu);
  int32_t c = raw->closed;
  pthread_mutex_unlock(&raw->mu);
  return c;
}

int32_t objc2_async_stream_arm_fd(void *stream, int32_t fd) {
  struct objc2_async_stream_raw *raw = objc2_async_stream_unwrap(stream);
  if (raw == NULL) {
    return 1;
  }
  pthread_mutex_lock(&raw->mu);
  if (raw->head != NULL || raw->closed) {
    pthread_mutex_unlock(&raw->mu);
    return 1;
  }
  raw->wakeup_fd = fd;
  pthread_mutex_unlock(&raw->mu);
  return 0;
}

void objc2_async_stream_disarm_fd(void *stream) {
  struct objc2_async_stream_raw *raw = objc2_async_stream_unwrap(stream);
  if (raw == NULL) {
    return;
  }
  pthread_mutex_lock(&raw->mu);
  raw->wakeup_fd = -1;
  pthread_mutex_unlock(&raw->mu);
}

static _Thread_local int64_t objc2_tls_stream_i0 = 0;
static _Thread_local int64_t objc2_tls_stream_i1 = 0;
static _Thread_local id objc2_tls_stream_id0 = nil;
static _Thread_local id objc2_tls_stream_id1 = nil;
static _Thread_local id objc2_tls_stream_err = nil;

static void objc2_clear_tls_stream_item(void) {
  objc2_tls_stream_i0 = 0;
  objc2_tls_stream_i1 = 0;
  if (objc2_tls_stream_id0 != nil) {
    [objc2_tls_stream_id0 release];
    objc2_tls_stream_id0 = nil;
  }
  if (objc2_tls_stream_id1 != nil) {
    [objc2_tls_stream_id1 release];
    objc2_tls_stream_id1 = nil;
  }
  if (objc2_tls_stream_err != nil) {
    [objc2_tls_stream_err release];
    objc2_tls_stream_err = nil;
  }
}

int32_t objc2_async_stream_try_pop(void *stream) {
  objc2_clear_tls_stream_item();
  struct objc2_async_stream_raw *raw = objc2_async_stream_unwrap(stream);
  if (raw == NULL) {
    return -1;
  }
  pthread_mutex_lock(&raw->mu);
  struct objc2_stream_node *node = raw->head;
  if (node != NULL) {
    raw->head = node->next;
    if (raw->head == NULL) {
      raw->tail = NULL;
    }
    raw->count--;
    pthread_mutex_unlock(&raw->mu);
    objc2_tls_stream_i0 = node->i0;
    objc2_tls_stream_i1 = node->i1;
    objc2_tls_stream_id0 = node->obj0;
    objc2_tls_stream_id1 = node->obj1;
    objc2_tls_stream_err = node->err;
    free(node);
    return 1;
  }
  int32_t closed = raw->closed;
  pthread_mutex_unlock(&raw->mu);
  return closed ? -1 : 0;
}

int64_t objc2_async_stream_popped_i0(void) { return objc2_tls_stream_i0; }

int64_t objc2_async_stream_popped_i1(void) { return objc2_tls_stream_i1; }

void *objc2_async_stream_take_popped_id0(void) {
  id o = objc2_tls_stream_id0;
  objc2_tls_stream_id0 = nil;
  return objc2_wrap_returned(o, OBJC2_FAMILY_ALLOC);
}

void *objc2_async_stream_take_popped_id1(void) {
  id o = objc2_tls_stream_id1;
  objc2_tls_stream_id1 = nil;
  return objc2_wrap_returned(o, OBJC2_FAMILY_ALLOC);
}

void *objc2_async_stream_take_popped_error(void) {
  id e = objc2_tls_stream_err;
  objc2_tls_stream_err = nil;
  if (e == nil) {
    return NULL;
  }
  void *wrapped = objc2_nserror_take(e);
  [e release];
  return wrapped;
}

struct objc2_async_stream_c_block {
  void *isa;
  int32_t flags;
  int32_t reserved;
  void (*invoke)(void *, ...);
  struct objc2_block_descriptor *descriptor;
  struct objc2_async_stream_raw *raw;
};

static void objc2_async_stream_c_block_copy(void *dst, void *src) {
  struct objc2_async_stream_c_block *d =
      (struct objc2_async_stream_c_block *)dst;
  (void)src;
  objc2_async_stream_retain_raw(d->raw);
}

static void objc2_async_stream_c_block_dispose(void *src) {
  struct objc2_async_stream_c_block *s =
      (struct objc2_async_stream_c_block *)src;
  if (s->raw != NULL) {
    struct objc2_async_stream_raw *raw = s->raw;
    s->raw = NULL;
    objc2_async_stream_release_raw(raw);
  }
}

#define OBJC2_STREAM_DESC(tag, sig)                                            \
  static struct objc2_block_descriptor objc2_stream_desc_##tag = {             \
      0,                                                                       \
      sizeof(struct objc2_async_stream_c_block),                               \
      objc2_async_stream_c_block_copy,                                         \
      objc2_async_stream_c_block_dispose,                                      \
      sig,                                                                     \
      NULL,                                                                    \
  }

OBJC2_STREAM_DESC(void, "v8@?0");
OBJC2_STREAM_DESC(i64, "v16@?0q8");
OBJC2_STREAM_DESC(id, "v16@?0@8");
OBJC2_STREAM_DESC(id_id, "v24@?0@8@16");

static void *objc2_async_stream_c_block_make(
    struct objc2_block_descriptor *desc, void (*invoke)(void *, ...),
    void *stream) {
  struct objc2_async_stream_raw *raw = objc2_async_stream_unwrap(stream);
  if (raw == NULL) {
    return NULL;
  }
  struct objc2_async_stream_c_block stack;
  stack.isa = _NSConcreteStackBlock;
  stack.flags = OBJC2_BLOCK_HAS_COPY_DISPOSE | OBJC2_BLOCK_HAS_SIGNATURE;
  stack.reserved = 0;
  stack.invoke = invoke;
  stack.descriptor = desc;
  stack.raw = raw;
  id heap = (id)_Block_copy(&stack);
  return objc2_wrap_block(heap);
}

static void objc2_stream_cb_void(struct objc2_async_stream_c_block *b) {
  objc2_async_stream_push_raw(b->raw, 0, 0, nil, nil, nil);
}

static void objc2_stream_cb_i64(struct objc2_async_stream_c_block *b,
                                NSInteger v) {
  objc2_async_stream_push_raw(b->raw, (int64_t)v, 0, nil, nil, nil);
}

static void objc2_stream_cb_id(struct objc2_async_stream_c_block *b, id obj) {
  objc2_async_stream_push_raw(b->raw, 0, 0, obj, nil, nil);
}

static void objc2_stream_cb_id_id(struct objc2_async_stream_c_block *b, id a,
                                  id b_obj) {
  objc2_async_stream_push_raw(b->raw, 0, 0, a, b_obj, nil);
}

void *objc2_async_stream_block_void(void *stream) {
  return objc2_async_stream_c_block_make(&objc2_stream_desc_void,
      (void (*)(void *, ...))objc2_stream_cb_void, stream);
}

void *objc2_async_stream_block_i64(void *stream) {
  return objc2_async_stream_c_block_make(&objc2_stream_desc_i64,
      (void (*)(void *, ...))objc2_stream_cb_i64, stream);
}

void *objc2_async_stream_block_id(void *stream) {
  return objc2_async_stream_c_block_make(&objc2_stream_desc_id,
      (void (*)(void *, ...))objc2_stream_cb_id, stream);
}

void *objc2_async_stream_block_id_id(void *stream) {
  return objc2_async_stream_c_block_make(&objc2_stream_desc_id_id,
      (void (*)(void *, ...))objc2_stream_cb_id_id, stream);
}

void *objc2_async_stream_retain_handle(void *stream) {
  struct objc2_async_stream_raw *raw = objc2_async_stream_unwrap(stream);
  objc2_async_stream_retain_raw(raw);
  return raw;
}

void objc2_async_stream_release_handle(void *raw_handle) {
  objc2_async_stream_release_raw((struct objc2_async_stream_raw *)raw_handle);
}

void objc2_async_stream_push_handle(void *raw_handle, int64_t i0, int64_t i1,
                                    void *obj0, void *obj1, void *err) {
  objc2_async_stream_push_raw((struct objc2_async_stream_raw *)raw_handle, i0,
                              i1, (id)obj0, (id)obj1, (id)err);
}

void objc2_async_stream_close_handle(void *raw_handle) {
  objc2_async_stream_close_raw((struct objc2_async_stream_raw *)raw_handle);
}

/*
 * NSFastEnumeration (objc2 `iter.rs` FastEnumeratorHelper). The state,
 * the 16-slot stack buffer, and the retained collection live in one
 * MoonBit external object; the finalizer releases the collection.
 * `objc2_fast_enum_advance` positions the cursor and returns
 *   1 item ready, 0 done, -1 mutation detected (`*mutationsPtr` changed),
 *   -2 `itemsPtr` NULL, -3 ObjC exception (stashed in TLS).
 * `objc2_fast_enum_current` wraps the item at the cursor (+0 → retain).
 */
#define OBJC2_FAST_ENUM_BUF 16

typedef struct {
  id collection;
  NSFastEnumerationState state;
  id buf[OBJC2_FAST_ENUM_BUF];
  NSUInteger items_count;
  NSUInteger current;
  unsigned long mutations;
  int32_t has_mutations;
  int32_t done;
} objc2_fast_enum_t;

static void objc2_fast_enum_finalize(void *p) {
  objc2_fast_enum_t *e = (objc2_fast_enum_t *)p;
  if (e->collection != nil) {
    id col = e->collection;
    e->collection = nil;
    objc2_release_id_gil_safe(col);
  }
}

void *objc2_fast_enum_new(void *collection) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_fast_enum_t *e = (objc2_fast_enum_t *)moonbit_make_external_object(
      objc2_fast_enum_finalize, sizeof(objc2_fast_enum_t));
  memset(e, 0, sizeof(objc2_fast_enum_t));
  id obj = (id)objc2_unwrap(collection);
  e->collection = obj != nil ? [obj retain] : nil;
  e->done = obj == nil ? 1 : 0;
  return e;
}

int32_t objc2_fast_enum_advance(void *p) {
  objc2_fast_enum_t *e = (objc2_fast_enum_t *)p;
  if (e == NULL || e->done) {
    return 0;
  }
  if (e->current >= e->items_count) {
    NSUInteger n = 0;
    {
      OBJC2_GIL_RELEASE_SCOPE; @try {
        n = [(id<NSFastEnumeration>)e->collection
            countByEnumeratingWithState:&e->state
                                objects:e->buf
                                  count:OBJC2_FAST_ENUM_BUF];
      }
      @catch (id objc2_caught) {
        objc2_catch_store(objc2_caught);
        e->done = 1;
        return -3;
      }
    }
    /* Set after the send so a throwing send leaves no stale batch. */
    e->items_count = n;
    e->current = 0;
    if (n == 0) {
      e->done = 1;
      return 0;
    }
    if (e->state.itemsPtr == NULL) {
      return -2;
    }
  }
  if (e->state.mutationsPtr != NULL) {
    unsigned long now;
    memcpy(&now, e->state.mutationsPtr, sizeof(now));
    if (!e->has_mutations) {
      e->mutations = now;
      e->has_mutations = 1;
    } else if (e->mutations != now) {
      return -1;
    }
  }
  e->current += 1;
  return 1;
}

void *objc2_fast_enum_current(void *p) {
  objc2_fast_enum_t *e = (objc2_fast_enum_t *)p;
  if (e == NULL || e->current == 0 || e->current > e->items_count ||
      e->state.itemsPtr == NULL) {
    return NULL;
  }
  id obj;
  memcpy(&obj, &e->state.itemsPtr[e->current - 1], sizeof(obj));
  return objc2_wrap_returned(obj, OBJC2_FAMILY_OTHER);
}

/*
 * Root classes (objc2 `ClassBuilder::root`): a class with no superclass,
 * so no NSObject retain/release/forwarding. Instances must not go through
 * `objc2_wrap_returned(OTHER)` (no `-retain` unless the class adds one).
 * Methods are stock C IMPs (`objc2_root_imp_*`): IMPs are hand-written in
 * the runtime, never function pointers from MoonBit.
 */
enum {
  OBJC2_ROOT_IMP_CLASS_NEW = 0,            /* +new: class_createInstance */
  OBJC2_ROOT_IMP_DOES_NOT_RECOGNIZE = 1,   /* -doesNotRecognizeSelector: throws */
  OBJC2_ROOT_IMP_FORWARD_INVOCATION = 2,   /* -forwardInvocation: throws */
  OBJC2_ROOT_IMP_RELEASE_DISPOSE = 3,      /* -release: object_dispose */
  OBJC2_ROOT_IMP_IDENTITY_HASH = 4,        /* -hash: pointer */
  OBJC2_ROOT_IMP_IDENTITY_IS_EQUAL = 5,    /* -isEqual: pointer equality */
  OBJC2_ROOT_IMP_COPY_CREATE_INSTANCE = 6, /* -copyWithZone: class_createInstance */
  OBJC2_ROOT_IMP_COPY_SEND_NEW = 7,        /* -copyWithZone: [cls new] */
  OBJC2_ROOT_IMP_RETAIN_SELF = 8,          /* -retain / -autorelease: self */
};

static void objc2_root_imp_initialize(Class cls, SEL _cmd) {
  (void)cls;
  (void)_cmd;
}

static id objc2_root_imp_class_new(Class cls, SEL _cmd) {
  (void)_cmd;
  return class_createInstance(cls, 0);
}

static void objc2_root_raise_unrecognized(id obj, SEL sel) {
  NSString *reason = [NSString
      stringWithFormat:@"does not recognize: -[%s %s]",
                       class_getName(object_getClass(obj)),
                       sel != NULL ? sel_getName(sel) : "(null)"];
  @throw [NSException exceptionWithName:NSInvalidArgumentException
                                 reason:reason
                               userInfo:nil];
}

static void objc2_root_imp_does_not_recognize(id self, SEL _cmd, SEL sel) {
  (void)_cmd;
  objc2_root_raise_unrecognized(self, sel);
}

static void objc2_root_imp_forward_invocation(id self, SEL _cmd,
                                              NSInvocation *inv) {
  (void)_cmd;
  objc2_root_raise_unrecognized(self, inv != nil ? [inv selector] : NULL);
}

static void objc2_root_imp_release_dispose(id self, SEL _cmd) {
  (void)_cmd;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
  object_dispose(self);
#pragma clang diagnostic pop
}

static NSUInteger objc2_root_imp_identity_hash(id self, SEL _cmd) {
  (void)_cmd;
  return (NSUInteger)(uintptr_t)self;
}

static BOOL objc2_root_imp_identity_is_equal(id self, SEL _cmd, id other) {
  (void)_cmd;
  return self == other ? YES : NO;
}

static id objc2_root_imp_copy_create_instance(id self, SEL _cmd, void *zone) {
  (void)_cmd;
  (void)zone;
  return class_createInstance(object_getClass(self), 0);
}

static id objc2_root_imp_copy_send_new(id self, SEL _cmd, void *zone) {
  (void)_cmd;
  (void)zone;
  return ((id(*)(id, SEL))objc_msgSend)((id)object_getClass(self),
                                        sel_registerName("new"));
}

static id objc2_root_imp_retain_self(id self, SEL _cmd) {
  (void)_cmd;
  return self;
}

void *objc2_root_class_allocate(void *name) {
  char *cstr = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (cstr == NULL) {
    return NULL;
  }
  Class cls = objc_allocateClassPair(Nil, cstr, 0);
  free(cstr);
  if (cls == Nil) {
    return NULL;
  }
  /* The runtime sends +initialize before the first message; a root class
   * has nothing to inherit it from. */
  class_addMethod(object_getClass((id)cls), sel_registerName("initialize"),
                  (IMP)objc2_root_imp_initialize, "v@:");
  return (void *)cls;
}

int32_t objc2_root_class_add_stock(void *cls_p, void *sel_p, int32_t which) {
  Class cls = (Class)cls_p;
  SEL sel = (SEL)sel_p;
  if (cls == Nil || sel == NULL) {
    return 0;
  }
  BOOL ok = NO;
  switch (which) {
  case OBJC2_ROOT_IMP_CLASS_NEW:
    ok = class_addMethod(object_getClass((id)cls), sel,
                         (IMP)objc2_root_imp_class_new, "@@:");
    break;
  case OBJC2_ROOT_IMP_DOES_NOT_RECOGNIZE:
    ok = class_addMethod(cls, sel, (IMP)objc2_root_imp_does_not_recognize,
                         "v@::");
    break;
  case OBJC2_ROOT_IMP_FORWARD_INVOCATION:
    ok = class_addMethod(cls, sel, (IMP)objc2_root_imp_forward_invocation,
                         "v@:@");
    break;
  case OBJC2_ROOT_IMP_RELEASE_DISPOSE:
    ok = class_addMethod(cls, sel, (IMP)objc2_root_imp_release_dispose, "v@:");
    break;
  case OBJC2_ROOT_IMP_IDENTITY_HASH:
    ok = class_addMethod(cls, sel, (IMP)objc2_root_imp_identity_hash, "Q@:");
    break;
  case OBJC2_ROOT_IMP_IDENTITY_IS_EQUAL:
    ok = class_addMethod(cls, sel, (IMP)objc2_root_imp_identity_is_equal,
                         "B@:@");
    break;
  case OBJC2_ROOT_IMP_COPY_CREATE_INSTANCE:
    ok = class_addMethod(cls, sel, (IMP)objc2_root_imp_copy_create_instance,
                         "@@:^{_NSZone=}");
    break;
  case OBJC2_ROOT_IMP_COPY_SEND_NEW:
    ok = class_addMethod(cls, sel, (IMP)objc2_root_imp_copy_send_new,
                         "@@:^{_NSZone=}");
    break;
  case OBJC2_ROOT_IMP_RETAIN_SELF:
    ok = class_addMethod(cls, sel, (IMP)objc2_root_imp_retain_self, "@@:");
    break;
  default:
    ok = NO;
  }
  return ok ? 1 : 0;
}

/* `class_createInstance(cls, 0)` as a +1 Object (no `-retain` sent). */
void *objc2_class_create_instance(void *cls) {
  Class c = (Class)cls;
  if (c == Nil) {
    return NULL;
  }
  return objc2_wrap(class_createInstance(c, 0));
}

int64_t objc2_gil_source_count(void) {
  return atomic_load_explicit(&objc2_gil_sources, memory_order_acquire);
}

/* ---- Invocation methods (ClassDecl / Methods::add_invocation) ----------
 * A selector whose shape has no typed trampoline is added with the
 * forwarding IMP and its SDK types, so -respondsToSelector: is YES and
 * NSObject's -methodSignatureForSelector: reads the types back; the class's
 * -forwardInvocation: (a void_id IMP, GIL held) hands the NSInvocation to
 * MoonBit, which reads typed arguments and sets the result here. */
int32_t objc2_class_add_forwarded(void *cls, void *sel, moonbit_bytes_t types) {
  if (cls == NULL || sel == NULL || types == NULL) {
    return 0;
  }
  char *t = objc2_bytes_cstr(types);
  if (t == NULL) {
    return 0;
  }
  BOOL ok = class_addMethod((Class)cls, (SEL)sel, _objc_msgForward, t);
  free(t);
  return ok ? 1 : 0;
}

static const char *objc2_skip_type_qualifiers(const char *t) {
  while (t != NULL && *t != 0 && strchr("rnNoORVA", *t) != NULL) {
    t++;
  }
  return t;
}

static const char *objc2_inv_arg_type(NSInvocation *inv, int32_t i,
                                      NSUInteger *out_index) {
  if (inv == nil || i < 0) {
    return NULL;
  }
  NSMethodSignature *sig = [inv methodSignature];
  NSUInteger idx = (NSUInteger)i + 2;
  if (sig == nil || idx >= [sig numberOfArguments]) {
    return NULL;
  }
  *out_index = idx;
  return objc2_skip_type_qualifiers([sig getArgumentTypeAtIndex:idx]);
}

void *objc2_inv_selector(void *w) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  return inv == nil ? NULL : (void *)[inv selector];
}

int32_t objc2_inv_arg_count(void *w) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  if (inv == nil) {
    return 0;
  }
  NSUInteger n = [[inv methodSignature] numberOfArguments];
  return n >= 2 ? (int32_t)(n - 2) : 0;
}

int64_t objc2_inv_arg_int(void *w, int32_t i) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  NSUInteger idx = 0;
  const char *t = objc2_inv_arg_type(inv, i, &idx);
  if (t == NULL) {
    return 0;
  }
#define OBJC2_INV_GET(T) { T v = 0; [inv getArgument:&v atIndex:idx]; return (int64_t)v; }
  switch (*t) {
  case 'c': OBJC2_INV_GET(signed char)
  case 'C': OBJC2_INV_GET(unsigned char)
  case 'B': { bool v = 0; [inv getArgument:&v atIndex:idx]; return v ? 1 : 0; }
  case 's': OBJC2_INV_GET(short)
  case 'S': OBJC2_INV_GET(unsigned short)
  case 'i': OBJC2_INV_GET(int)
  case 'I': OBJC2_INV_GET(unsigned int)
  case 'l': OBJC2_INV_GET(long)
  case 'L': OBJC2_INV_GET(unsigned long)
  case 'q': OBJC2_INV_GET(long long)
  case 'Q': OBJC2_INV_GET(unsigned long long)
  default: return 0;
  }
#undef OBJC2_INV_GET
}

double objc2_inv_arg_double(void *w, int32_t i) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  NSUInteger idx = 0;
  const char *t = objc2_inv_arg_type(inv, i, &idx);
  if (t == NULL) {
    return 0;
  }
  if (*t == 'd') {
    double v = 0;
    [inv getArgument:&v atIndex:idx];
    return v;
  }
  if (*t == 'f') {
    float v = 0;
    [inv getArgument:&v atIndex:idx];
    return (double)v;
  }
  return 0;
}

/* +1 wrapper (retained; Blocks are copied to the heap), NULL for nil. */
void *objc2_inv_arg_object(void *w, int32_t i) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  NSUInteger idx = 0;
  const char *t = objc2_inv_arg_type(inv, i, &idx);
  if (t == NULL || (*t != '@' && *t != '#')) {
    return NULL;
  }
  id v = nil;
  [inv getArgument:&v atIndex:idx];
  if (v == nil) {
    return NULL;
  }
  if (t[0] == '@' && t[1] == '?') {
    return objc2_wrap_returned((void *)[v copy], OBJC2_FAMILY_NEW);
  }
  return objc2_wrap_returned((void *)v, OBJC2_FAMILY_OTHER);
}

void *objc2_inv_arg_sel(void *w, int32_t i) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  NSUInteger idx = 0;
  const char *t = objc2_inv_arg_type(inv, i, &idx);
  if (t == NULL || *t != ':') {
    return NULL;
  }
  SEL v = NULL;
  [inv getArgument:&v atIndex:idx];
  return (void *)v;
}

/* A by-value struct argument copied into `out` (`n` doubles max):
 * CGRect / CGPoint / CGSize / NSEdgeInsets are all-double on 64-bit. */
void objc2_inv_arg_doubles(void *w, int32_t i, double *out, int32_t n) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  NSUInteger idx = 0;
  const char *t = objc2_inv_arg_type(inv, i, &idx);
  if (t == NULL || *t != '{' || out == NULL || n <= 0 ||
      Moonbit_array_length(out) < n) {
    return;
  }
  NSUInteger size = 0;
  NSGetSizeAndAlignment(t, &size, NULL);
  if (size == 0) {
    return;
  }
  void *buf = calloc(1, size);
  if (buf == NULL) {
    return;
  }
  [inv getArgument:buf atIndex:idx];
  size_t want = (size_t)n * sizeof(double);
  memcpy(out, buf, size < want ? size : want);
  free(buf);
}

static const char *objc2_inv_ret_type(NSInvocation *inv) {
  if (inv == nil) {
    return NULL;
  }
  return objc2_skip_type_qualifiers([[inv methodSignature] methodReturnType]);
}

void objc2_inv_ret_int(void *w, int64_t v) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  const char *t = objc2_inv_ret_type(inv);
  if (t == NULL) {
    return;
  }
#define OBJC2_INV_SET(T) { T x = (T)v; [inv setReturnValue:&x]; return; }
  switch (*t) {
  case 'c': OBJC2_INV_SET(signed char)
  case 'C': OBJC2_INV_SET(unsigned char)
  case 'B': { bool x = v != 0; [inv setReturnValue:&x]; return; }
  case 's': OBJC2_INV_SET(short)
  case 'S': OBJC2_INV_SET(unsigned short)
  case 'i': OBJC2_INV_SET(int)
  case 'I': OBJC2_INV_SET(unsigned int)
  case 'l': OBJC2_INV_SET(long)
  case 'L': OBJC2_INV_SET(unsigned long)
  case 'q': OBJC2_INV_SET(long long)
  case 'Q': OBJC2_INV_SET(unsigned long long)
  default: return;
  }
#undef OBJC2_INV_SET
}

void objc2_inv_ret_double(void *w, double v) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  const char *t = objc2_inv_ret_type(inv);
  if (t == NULL) {
    return;
  }
  if (*t == 'd') {
    [inv setReturnValue:&v];
  } else if (*t == 'f') {
    float f = (float)v;
    [inv setReturnValue:&f];
  }
}

/* Respect Cocoa selector ownership families: alloc/new/copy/mutableCopy/init
 * return +1 retained, while other selectors return +0 autoreleased. */
void objc2_inv_ret_object(void *w, void *obj) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  const char *t = objc2_inv_ret_type(inv);
  if (t == NULL || (*t != '@' && *t != '#')) {
    return;
  }
  id o = obj == NULL ? nil : (id)objc2_unwrap(obj);
  if (o != nil) {
    if (objc2_sel_is_owning_family([inv selector])) {
      o = [o retain];
    } else {
      o = [[o retain] autorelease];
    }
  }
  [inv setReturnValue:&o];
}

void *objc2_inv_arg_ptr(void *w, int32_t i) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  NSUInteger idx = 0;
  const char *t = objc2_inv_arg_type(inv, i, &idx);
  if (t == NULL || (*t != '^' && *t != '*')) {
    return NULL;
  }
  void *v = NULL;
  [inv getArgument:&v atIndex:idx];
  return v;
}

void objc2_inv_arg_u64s(void *w, int32_t i, int64_t *out, int32_t n) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  NSUInteger idx = 0;
  const char *t = objc2_inv_arg_type(inv, i, &idx);
  if (t == NULL || *t != '{' || out == NULL || n <= 0 ||
      Moonbit_array_length(out) < n) {
    return;
  }
  NSUInteger size = 0;
  NSGetSizeAndAlignment(t, &size, NULL);
  if (size == 0) {
    return;
  }
  uint64_t stack_buf[32];
  void *buf = size <= sizeof(stack_buf) ? (void *)stack_buf : calloc(1, size);
  if (buf == NULL) {
    return;
  }
  memset(buf, 0, size);
  [inv getArgument:buf atIndex:idx];
  size_t want = (size_t)n * sizeof(int64_t);
  memcpy(out, buf, size < want ? size : want);
  if (buf != stack_buf) {
    free(buf);
  }
}

void objc2_inv_ret_doubles(void *w, double *vals, int32_t n) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  const char *t = objc2_inv_ret_type(inv);
  if (t == NULL || *t != '{' || vals == NULL || n <= 0 ||
      Moonbit_array_length(vals) < n) {
    return;
  }
  NSUInteger size = 0;
  NSGetSizeAndAlignment(t, &size, NULL);
  if (size == 0) {
    return;
  }
  uint64_t stack_buf[32];
  void *buf = size <= sizeof(stack_buf) ? (void *)stack_buf : calloc(1, size);
  if (buf == NULL) {
    return;
  }
  memset(buf, 0, size);
  size_t have = (size_t)n * sizeof(double);
  memcpy(buf, vals, size < have ? size : have);
  [inv setReturnValue:buf];
  if (buf != stack_buf) {
    free(buf);
  }
}

void objc2_inv_ret_u64s(void *w, int64_t *vals, int32_t n) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  const char *t = objc2_inv_ret_type(inv);
  if (t == NULL || *t != '{' || vals == NULL || n <= 0 ||
      Moonbit_array_length(vals) < n) {
    return;
  }
  NSUInteger size = 0;
  NSGetSizeAndAlignment(t, &size, NULL);
  if (size == 0) {
    return;
  }
  uint64_t stack_buf[32];
  void *buf = size <= sizeof(stack_buf) ? (void *)stack_buf : calloc(1, size);
  if (buf == NULL) {
    return;
  }
  memset(buf, 0, size);
  size_t have = (size_t)n * sizeof(int64_t);
  memcpy(buf, vals, size < have ? size : have);
  [inv setReturnValue:buf];
  if (buf != stack_buf) {
    free(buf);
  }
}

void objc2_inv_ret_ptr(void *w, void *p) {
  NSInvocation *inv = (NSInvocation *)objc2_unwrap(w);
  const char *t = objc2_inv_ret_type(inv);
  if (t == NULL || (*t != '^' && *t != '*')) {
    return;
  }
  [inv setReturnValue:&p];
}
/* Store `host` in an initialized instance's `_mbt` ivar (ClassDecl::
 * instance_with); no-op when the ivar is absent or already set. */
int32_t objc2_class_attach_host(void *w, void *host) {
  OBJC2_GIL_HOLD_SCOPE;
  id obj = (id)objc2_unwrap(w);
  if (obj == nil || host == NULL) {
    return 0;
  }
  Class cur = object_getClass(obj);
  while (cur != Nil) {
    Ivar ivar = class_getInstanceVariable(cur, OBJC2_IVAR_MBT);
    if (ivar != NULL) {
      if (object_getIvar(obj, ivar) != NULL) {
        return 0;
      }
      moonbit_incref(host);
      object_setIvar(obj, ivar, host);
      if (objc2_obj_is_any_thread(obj)) {
        objc2_gil_source_acquire();
      }
      return 1;
    }
    cur = class_getSuperclass(cur);
  }
  return 0;
}

/* AsyncBox::cancel_with: remember the operation to -cancel if the awaiting
 * coroutine is cancelled before the completion fires. */
void objc2_async_box_set_cancel(void *box, void *w) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return;
  }
  id obj = w == NULL ? nil : (id)objc2_unwrap(w);
  if (obj != nil) {
    [obj retain];
  }
  pthread_mutex_lock(&raw->mu);
  id old = raw->cancel_target;
  /* Already completed (the API called back synchronously): keep nothing. */
  id drop = raw->completed ? obj : nil;
  raw->cancel_target = raw->completed ? nil : obj;
  pthread_mutex_unlock(&raw->mu);
  if (old != nil) {
    [old release];
  }
  if (drop != nil) {
    [drop release];
  }
}

/* The cancel target (+1 wrapper) when the box has not completed, else NULL;
 * clears the slot either way. */
void *objc2_async_box_take_cancel(void *box) {
  struct objc2_async_box_raw *raw = objc2_async_box_unwrap(box);
  if (raw == NULL) {
    return NULL;
  }
  pthread_mutex_lock(&raw->mu);
  id t = raw->cancel_target;
  raw->cancel_target = nil;
  int32_t done = raw->completed;
  pthread_mutex_unlock(&raw->mu);
  if (t == nil) {
    return NULL;
  }
  if (done) {
    [t release];
    return NULL;
  }
  return objc2_wrap(t);
}

/* --- Main-runloop CFRunLoopTimer support (`on_timeout`) --- */

typedef struct {
  _Atomic int32_t refcnt;
  _Atomic(void *) box;
  void *teardown_timer;
  void *teardown_box;
  void (*invoke)(void *);
  int32_t once;
  _Atomic int32_t active;
} objc2_timer_state_t;

typedef struct {
  void *timer;
  objc2_timer_state_t *state;
} objc2_timer_wrap_t;

typedef double (*objc2_cf_abs_time_fn)(void);
typedef void *(*objc2_cfrl_timer_create_fn)(const void *alloc, double fire_date,
                                            double interval, CFOptionFlags flags,
                                            CFIndex order,
                                            void (*callout)(void *timer, void *info),
                                            CFRunLoopTimerContext *context);
typedef void (*objc2_cfrl_timer_invalidate_fn)(void *timer);
typedef void (*objc2_cfrl_add_timer_fn)(void *rl, void *timer, const void *mode);
typedef void (*objc2_cf_timer_release_fn)(const void *cf);

static struct {
  objc2_cf_abs_time_fn abs_time;
  objc2_cfrl_timer_create_fn timer_create;
  objc2_cfrl_timer_invalidate_fn timer_invalidate;
  objc2_cfrl_add_timer_fn add_timer;
  objc2_cf_timer_release_fn cf_release;
  const void *common_modes;
} objc2_timer_syms;

static void objc2_timer_ensure_syms(void) {
  objc2_cfrl_ensure_syms();
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    objc2_timer_syms.abs_time =
        (objc2_cf_abs_time_fn)dlsym(RTLD_DEFAULT, "CFAbsoluteTimeGetCurrent");
    objc2_timer_syms.timer_create =
        (objc2_cfrl_timer_create_fn)dlsym(RTLD_DEFAULT, "CFRunLoopTimerCreate");
    objc2_timer_syms.timer_invalidate = (objc2_cfrl_timer_invalidate_fn)dlsym(
        RTLD_DEFAULT, "CFRunLoopTimerInvalidate");
    objc2_timer_syms.add_timer =
        (objc2_cfrl_add_timer_fn)dlsym(RTLD_DEFAULT, "CFRunLoopAddTimer");
    objc2_timer_syms.cf_release =
        (objc2_cf_timer_release_fn)dlsym(RTLD_DEFAULT, "CFRelease");
    void **mode_sym = (void **)dlsym(RTLD_DEFAULT, "kCFRunLoopCommonModes");
    if (mode_sym != NULL) {
      objc2_timer_syms.common_modes = *mode_sym;
    }
  });
}

static void objc2_timer_state_release(objc2_timer_state_t *st) {
  if (st == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&st->refcnt, 1, memory_order_acq_rel) == 1) {
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    free(st);
  }
}

static void objc2_timer_ctx_release(const void *info) {
  objc2_timer_state_t *st = (objc2_timer_state_t *)info;
  if (st != NULL) {
    atomic_store_explicit(&st->active, 0, memory_order_release);
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    objc2_timer_state_release(st);
  }
}

static void objc2_timer_async_teardown(void *raw) {
  objc2_timer_state_t *st = (objc2_timer_state_t *)raw;
  if (st == NULL) {
    return;
  }
  void *timer = st->teardown_timer;
  st->teardown_timer = NULL;
  void *b = st->teardown_box;
  st->teardown_box = NULL;
  if (timer != NULL) {
    if (objc2_timer_syms.timer_invalidate != NULL) {
      objc2_timer_syms.timer_invalidate(timer);
    }
    if (objc2_timer_syms.cf_release != NULL) {
      objc2_timer_syms.cf_release(timer);
    }
  }
  if (b != NULL) {
    objc2_callback_box_release(b);
  }
  objc2_timer_state_release(st);
}

static void objc2_timer_wrap_finalize(void *p) {
  objc2_timer_wrap_t *w = (objc2_timer_wrap_t *)p;
  void *timer = w->timer;
  w->timer = NULL;
  objc2_timer_state_t *st = w->state;
  w->state = NULL;
  if (st != NULL && !st->once) {
    if (atomic_exchange_explicit(&st->active, 0, memory_order_acq_rel) != 0) {
      /* Repeating timer dropped without cancel(): disarm immediately and
       * invalidate on the main queue without releasing the GIL in finalizer. */
      st->teardown_timer = timer;
      st->teardown_box =
          atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
      dispatch_async_f(dispatch_get_main_queue(), st,
                       objc2_timer_async_teardown);
      return;
    }
  }
  if (timer != NULL && objc2_timer_syms.cf_release != NULL) {
    objc2_timer_syms.cf_release(timer);
  }
  if (st != NULL) {
    objc2_timer_state_release(st);
  }
}

static void objc2_timer_fire(void *timer, void *info) {
  objc2_timer_state_t *st = (objc2_timer_state_t *)info;
  if (st == NULL) {
    return;
  }
  atomic_fetch_add_explicit(&st->refcnt, 1, memory_order_relaxed);
  if (st->once) {
    atomic_store_explicit(&st->active, 0, memory_order_release);
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    void (*inv)(void *) = st->invoke;
    if (b != NULL) {
      if (inv != NULL) {
        OBJC2_GIL_HOLD_SCOPE;
        moonbit_incref(b);
        inv(b);
        moonbit_decref(b);
      }
      objc2_callback_box_release(b);
    }
    if (objc2_timer_syms.timer_invalidate != NULL && timer != NULL) {
      objc2_timer_syms.timer_invalidate(timer);
    }
  } else {
    OBJC2_GIL_HOLD_SCOPE;
    if (atomic_load_explicit(&st->active, memory_order_acquire) != 0) {
      void *b = atomic_load_explicit(&st->box, memory_order_acquire);
      void (*inv)(void *) = st->invoke;
      if (b != NULL && inv != NULL) {
        moonbit_incref(b);
        inv(b);
        moonbit_decref(b);
      }
    }
  }
  objc2_timer_state_release(st);
}

void *objc2_on_timeout(int32_t ms, int32_t once, void *box,
                       void (*invoke)(void *)) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_timer_ensure_syms();
  objc2_timer_wrap_t *w = (objc2_timer_wrap_t *)moonbit_make_external_object(
      objc2_timer_wrap_finalize, sizeof(objc2_timer_wrap_t));
  w->timer = NULL;
  w->state = NULL;
  void *rl = objc2_cfrl_syms.get_main != NULL ? objc2_cfrl_syms.get_main() : NULL;
  if (box == NULL || invoke == NULL || rl == NULL ||
      objc2_timer_syms.abs_time == NULL ||
      objc2_timer_syms.timer_create == NULL ||
      objc2_timer_syms.add_timer == NULL ||
      objc2_timer_syms.common_modes == NULL) {
    return w;
  }
  objc2_timer_state_t *st =
      (objc2_timer_state_t *)calloc(1, sizeof(objc2_timer_state_t));
  if (st == NULL) {
    return w;
  }
  atomic_init(&st->refcnt, 2); /* 1 for CFRunLoopTimerContext, 1 for wrapper `w` */
  objc2_callback_box_acquire(box);
  atomic_init(&st->box, box);
  st->invoke = invoke;
  st->once = once ? 1 : 0;
  atomic_init(&st->active, 1);

  double delay_sec = ms <= 0 ? 0.0 : ((double)ms / 1000.0);
  double repeat_sec = st->once ? 0.0 : (ms <= 0 ? 0.001 : delay_sec);
  double fire_date = objc2_timer_syms.abs_time() + delay_sec;

  CFRunLoopTimerContext ctx;
  memset(&ctx, 0, sizeof(ctx));
  ctx.version = 0;
  ctx.info = st;
  ctx.release = objc2_timer_ctx_release;

  void *timer = objc2_timer_syms.timer_create(NULL, fire_date, repeat_sec, 0, 0,
                                              objc2_timer_fire, &ctx);
  if (timer == NULL) {
    atomic_store_explicit(&st->active, 0, memory_order_release);
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    free(st);
    return w;
  }
  w->timer = timer;
  w->state = st;
  objc2_timer_syms.add_timer(rl, timer, objc2_timer_syms.common_modes);
  if (objc2_cfrl_syms.wakeup != NULL) {
    objc2_cfrl_syms.wakeup(rl);
  }
  return w;
}

void objc2_timer_cancel(void *wrap_ptr) {
  if (wrap_ptr == NULL) {
    return;
  }
  objc2_timer_wrap_t *w = (objc2_timer_wrap_t *)wrap_ptr;
  objc2_timer_state_t *st = w->state;
  void *timer = w->timer;
  if (st != NULL) {
    atomic_store_explicit(&st->active, 0, memory_order_release);
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
  }
  if (timer != NULL && objc2_timer_syms.timer_invalidate != NULL) {
    OBJC2_GIL_RELEASE_SCOPE;
    objc2_timer_syms.timer_invalidate(timer);
  }
}

int32_t objc2_timer_is_active(void *wrap_ptr) {
  if (wrap_ptr == NULL) {
    return 0;
  }
  objc2_timer_wrap_t *w = (objc2_timer_wrap_t *)wrap_ptr;
  if (w->state == NULL) {
    return 0;
  }
  return atomic_load_explicit(&w->state->active, memory_order_acquire) != 0 ? 1
                                                                            : 0;
}

/* --- Symmetric lock-free MainLoopWaker (`CFRunLoopSource`) --- */

typedef struct {
  _Atomic int32_t refcnt;
  _Atomic int32_t wake_refs;
  void *source;
  void *rl;
  _Atomic(void *) box;
  void *teardown_box;
  void (*invoke)(void *);
  _Atomic int32_t active;
  _Atomic int32_t pending;
} objc2_waker_state_t;

typedef struct {
  _Atomic(objc2_waker_state_t *) state;
} objc2_waker_wrap_t;

typedef void (*objc2_cfrl_src_invalidate_fn)(void *src);

static objc2_cfrl_src_invalidate_fn objc2_cfrl_src_invalidate = NULL;

static void objc2_waker_ensure_syms(void) {
  objc2_timer_ensure_syms();
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    objc2_cfrl_src_invalidate = (objc2_cfrl_src_invalidate_fn)dlsym(
        RTLD_DEFAULT, "CFRunLoopSourceInvalidate");
  });
}

static void objc2_waker_state_release(objc2_waker_state_t *st) {
  if (st == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&st->refcnt, 1, memory_order_acq_rel) == 1) {
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    free(st);
  }
}

static int objc2_waker_try_retain_pair(objc2_waker_state_t *st) {
  if (st == NULL) {
    return 0;
  }
  int32_t cur = atomic_load_explicit(&st->wake_refs, memory_order_acquire);
  while (cur > 0) {
    if (atomic_compare_exchange_weak_explicit(
            &st->wake_refs, &cur, cur + 1, memory_order_acq_rel,
            memory_order_acquire)) {
      atomic_fetch_add_explicit(&st->refcnt, 1, memory_order_relaxed);
      return 1;
    }
  }
  return 0;
}

static void objc2_waker_release_pair(objc2_waker_state_t *st) {
  if (st == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&st->wake_refs, 1, memory_order_acq_rel) == 1) {
    void *src = st->source;
    st->source = NULL;
    if (src != NULL && objc2_timer_syms.cf_release != NULL) {
      objc2_timer_syms.cf_release(src);
    }
  }
  objc2_waker_state_release(st);
}

static void objc2_waker_ctx_release(const void *info) {
  objc2_waker_state_t *st = (objc2_waker_state_t *)info;
  if (st != NULL) {
    atomic_store_explicit(&st->active, 0, memory_order_release);
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    objc2_waker_state_release(st);
  }
}

static void objc2_waker_perform(void *info) {
  objc2_waker_state_t *st = (objc2_waker_state_t *)info;
  if (st == NULL) {
    return;
  }
  if (atomic_load_explicit(&st->active, memory_order_acquire) == 0) {
    return;
  }
  /* Clear pending before acquiring MoonBit GIL so concurrent worker wakes
     occurring during on_wake() re-arm cleanly for the next loop turn. */
  atomic_store_explicit(&st->pending, 0, memory_order_release);
  OBJC2_GIL_HOLD_SCOPE;
  if (atomic_load_explicit(&st->active, memory_order_acquire) == 0) {
    return;
  }
  void *b = atomic_load_explicit(&st->box, memory_order_acquire);
  void (*inv)(void *) = st->invoke;
  if (b == NULL || inv == NULL) {
    return;
  }
  moonbit_incref(b);
  inv(b);
  moonbit_decref(b);
}

static void objc2_waker_async_teardown(void *raw) {
  objc2_waker_state_t *st = (objc2_waker_state_t *)raw;
  if (st == NULL) {
    return;
  }
  void *b = st->teardown_box;
  st->teardown_box = NULL;
  if (st->source != NULL && objc2_cfrl_src_invalidate != NULL) {
    objc2_cfrl_src_invalidate(st->source);
  }
  if (b != NULL) {
    objc2_callback_box_release(b);
  }
  objc2_waker_release_pair(st);
}

static void objc2_waker_wrap_finalize(void *p) {
  objc2_waker_wrap_t *w = (objc2_waker_wrap_t *)p;
  objc2_waker_state_t *st =
      atomic_exchange_explicit(&w->state, NULL, memory_order_acq_rel);
  if (st == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&st->active, 0, memory_order_acq_rel) != 0) {
    /* Dropped without close(): never release GIL inside a GC finalizer; hand
     * source invalidation and box release to the main queue. */
    st->teardown_box =
        atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    dispatch_async_f(dispatch_get_main_queue(), st, objc2_waker_async_teardown);
    return;
  }
  objc2_waker_release_pair(st);
}

void *objc2_main_loop_waker_new(void *box, void (*invoke)(void *)) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_waker_ensure_syms();
  objc2_waker_wrap_t *w = (objc2_waker_wrap_t *)moonbit_make_external_object(
      objc2_waker_wrap_finalize, sizeof(objc2_waker_wrap_t));
  atomic_init(&w->state, NULL);
  void *rl = objc2_cfrl_syms.get_main != NULL ? objc2_cfrl_syms.get_main() : NULL;
  if (box == NULL || invoke == NULL || rl == NULL ||
      objc2_cfrl_syms.source_create == NULL ||
      objc2_cfrl_syms.add_source == NULL ||
      objc2_timer_syms.common_modes == NULL) {
    return w;
  }
  objc2_waker_state_t *st =
      (objc2_waker_state_t *)calloc(1, sizeof(objc2_waker_state_t));
  if (st == NULL) {
    return w;
  }
  atomic_init(&st->refcnt, 2);    /* 1 for CFRunLoopSourceContext, 1 for `w` */
  atomic_init(&st->wake_refs, 1); /* 1 for `w` (owns CFRunLoopSource +1 ref) */
  objc2_callback_box_acquire(box);
  atomic_init(&st->box, box);
  st->invoke = invoke;
  atomic_init(&st->active, 1);
  atomic_init(&st->pending, 0);

  objc2_cfrl_source_ctx_t ctx;
  memset(&ctx, 0, sizeof(ctx));
  ctx.version = 0;
  ctx.info = st;
  ctx.release = objc2_waker_ctx_release;
  ctx.perform = objc2_waker_perform;

  void *src = objc2_cfrl_syms.source_create(NULL, 0, &ctx);
  if (src == NULL) {
    atomic_store_explicit(&st->active, 0, memory_order_release);
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    free(st);
    return w;
  }
  st->source = src;
  st->rl = rl;
  objc2_cfrl_syms.add_source(rl, src, objc2_timer_syms.common_modes);
  atomic_store_explicit(&w->state, st, memory_order_release);
  return w;
}

void *objc2_main_loop_waker_raw_handle(void *wrap_ptr) {
  if (wrap_ptr == NULL) {
    return NULL;
  }
  objc2_waker_wrap_t *w = (objc2_waker_wrap_t *)wrap_ptr;
  return (void *)atomic_load_explicit(&w->state, memory_order_acquire);
}

void *objc2_main_loop_waker_retain(void *raw_waker) {
  objc2_waker_state_t *st = (objc2_waker_state_t *)raw_waker;
  return objc2_waker_try_retain_pair(st) ? raw_waker : NULL;
}

void objc2_main_loop_waker_release(void *raw_waker) {
  objc2_waker_release_pair((objc2_waker_state_t *)raw_waker);
}

void objc2_main_loop_waker_wake_raw(void *raw_waker) {
  /* 100% lock-free & heap-free: safe from any thread holding a retained
   * `raw_waker` (`objc2_main_loop_waker_retain`), without MoonBit GIL. */
  objc2_waker_state_t *st = (objc2_waker_state_t *)raw_waker;
  if (st == NULL || st->source == NULL || st->rl == NULL) {
    return;
  }
  if (atomic_load_explicit(&st->active, memory_order_acquire) == 0) {
    return;
  }
  if (atomic_exchange_explicit(&st->pending, 1, memory_order_acq_rel) == 0) {
    if (atomic_load_explicit(&st->active, memory_order_acquire) != 0) {
      if (objc2_cfrl_syms.sig_source != NULL) {
        objc2_cfrl_syms.sig_source(st->source);
      }
      if (objc2_cfrl_syms.wakeup != NULL) {
        objc2_cfrl_syms.wakeup(st->rl);
      }
    }
  }
}

uint64_t objc2_main_loop_waker_wake_raw_addr(void) {
  return (uint64_t)(uintptr_t)&objc2_main_loop_waker_wake_raw;
}

uint64_t objc2_main_loop_waker_retain_u64(void *wrap_ptr) {
  void *raw = objc2_main_loop_waker_raw_handle(wrap_ptr);
  if (raw == NULL) return 0;
  void *retained = objc2_main_loop_waker_retain(raw);
  return (uint64_t)(uintptr_t)retained;
}

void objc2_main_loop_waker_release_u64(uint64_t raw_waker_u64) {
  if (raw_waker_u64 == 0) return;
  objc2_main_loop_waker_release((void *)(uintptr_t)raw_waker_u64);
}

void objc2_main_loop_waker_wake(void *wrap_ptr) {
  if (wrap_ptr == NULL) {
    return;
  }
  objc2_waker_wrap_t *w = (objc2_waker_wrap_t *)wrap_ptr;
  objc2_waker_state_t *st =
      atomic_load_explicit(&w->state, memory_order_acquire);
  if (!objc2_waker_try_retain_pair(st)) {
    return;
  }
  objc2_main_loop_waker_wake_raw(st);
  objc2_waker_release_pair(st);
}

int32_t objc2_main_loop_waker_is_active(void *wrap_ptr) {
  if (wrap_ptr == NULL) {
    return 0;
  }
  objc2_waker_wrap_t *w = (objc2_waker_wrap_t *)wrap_ptr;
  objc2_waker_state_t *st =
      atomic_load_explicit(&w->state, memory_order_acquire);
  if (st == NULL) {
    return 0;
  }
  return atomic_load_explicit(&st->active, memory_order_acquire) != 0 ? 1 : 0;
}

void objc2_main_loop_waker_close(void *wrap_ptr) {
  if (wrap_ptr == NULL) {
    return;
  }
  objc2_waker_wrap_t *w = (objc2_waker_wrap_t *)wrap_ptr;
  objc2_waker_state_t *st =
      atomic_load_explicit(&w->state, memory_order_acquire);
  /* Retain (wake_refs, refcnt) before clearing `active` and releasing the GIL
   * so a concurrent GC finalize cannot CFRelease(st->source) / free(st) while
   * CFRunLoopSourceInvalidate(st->source) is in flight. */
  if (!objc2_waker_try_retain_pair(st)) {
    return;
  }
  if (atomic_exchange_explicit(&st->active, 0, memory_order_acq_rel) != 0) {
    void *b = atomic_exchange_explicit(&st->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    if (st->source != NULL && objc2_cfrl_src_invalidate != NULL) {
      OBJC2_GIL_RELEASE_SCOPE;
      objc2_cfrl_src_invalidate(st->source);
    }
  }
  objc2_waker_release_pair(st);
}

int32_t objc2_env_nonempty(void *name) {
  if (name == NULL) {
    return 0;
  }
  char *key = objc2_bytes_cstr((moonbit_bytes_t)name);
  if (key == NULL) {
    return 0;
  }
  const char *val = getenv(key);
  free(key);
  return (val != NULL && val[0] != '\0') ? 1 : 0;
}

uint64_t objc2_uptime_ns(void) {
  return clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
}

static void *objc2_rt_probe_worker(void *arg) {
  int32_t *res = (int32_t *)arg;
  int32_t flags = 0;
  if (objc2_is_realtime_thread() == 0) {
    flags |= 1;
  }
  mach_timebase_info_data_t tb = {1, 1};
  mach_timebase_info(&tb);
  double ns_to_abs =
      (tb.numer > 0) ? ((double)tb.denom / (double)tb.numer) : 1.0;
  thread_time_constraint_policy_data_t policy;
  policy.period = 0;
  policy.computation = (uint32_t)(500000.0 * ns_to_abs);
  policy.constraint = (uint32_t)(1000000.0 * ns_to_abs);
  if (policy.computation == 0) {
    policy.computation = 10000;
  }
  if (policy.constraint < policy.computation) {
    policy.constraint = policy.computation * 2;
  }
  policy.preemptible = TRUE;
  mach_port_t self_thread = mach_thread_self();
  kern_return_t kr = thread_policy_set(
      self_thread,
      THREAD_TIME_CONSTRAINT_POLICY,
      (thread_policy_t)&policy,
      THREAD_TIME_CONSTRAINT_POLICY_COUNT);
  mach_port_deallocate(mach_task_self(), self_thread);
  if (kr == KERN_SUCCESS) {
    flags |= 2;
    if (objc2_is_realtime_thread() == 1) {
      flags |= 4;
      /* Verify static `_NSConcreteGlobalBlock` no-op blocks never enter GIL on RT threads. */
      void (^noop_v)(void) = (__bridge void (^)(void))&objc2_global_blk_void;
      void (^noop_bi)(BOOL, id) =
          (__bridge void (^)(BOOL, id))&objc2_global_blk_bool_id;
      noop_v();
      noop_bi(YES, nil);
    }
  }
  *res = flags;
  return NULL;
}

int32_t objc2_test_realtime_thread_probe(void) {
  pthread_t th;
  int32_t result = 0;
  OBJC2_GIL_RELEASE_SCOPE;
  if (pthread_create(&th, NULL, objc2_rt_probe_worker, &result) != 0) {
    return 0;
  }
  pthread_join(th, NULL);
  return result;
}

int32_t objc2_test_is_tsan(void) {
#if defined(__has_feature)
#if __has_feature(thread_sanitizer)
  return 1;
#endif
#endif
  return 0;
}

void *objc2_id_array_alloc(int64_t n) {
  if (n <= 0 || (uint64_t)n > (UINT64_MAX / sizeof(void *))) {
    abort();
  }
  void *p = malloc((size_t)n * sizeof(void *));
  if (p == NULL) {
    abort();
  }
  return p;
}

void objc2_id_array_free_ptr(void ***p) {
  if (p != NULL && *p != NULL) {
    free(*p);
    *p = NULL;
  }
}
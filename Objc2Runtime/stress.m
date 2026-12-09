/*
 * Stress / soak probes (`Objc2Runtime/stress_support.mbt`): process RSS and
 * a GCD fan-out that invokes one MoonBit Block from many worker threads.
 * Test support only; nothing in the runtime proper calls these. Kept out of
 * runtime.m so the probes stay separate from the object / Block / GIL core.
 */
#include "runtime.h"
#include <Block.h>
#include <dispatch/dispatch.h>
#include <mach/mach.h>
#include <moonbit.h>
#include <stdlib.h>

uint64_t objc2_rss_bytes(void) {
  struct mach_task_basic_info info;
  mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
  if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info,
                &count) != KERN_SUCCESS) {
    return 0;
  }
  return (uint64_t)info.resident_size;
}

typedef struct {
  dispatch_group_t group;
  void *block_copy;
} objc2_stress_group_t;

void *objc2_stress_dispatch_start(void *block_box, int32_t threads,
                                  int32_t iters_per_thread) {
  id block = objc2_unwrap(block_box);
  if (block == nil || threads <= 0 || iters_per_thread <= 0) {
    return NULL;
  }
  objc2_stress_group_t *sg =
      (objc2_stress_group_t *)calloc(1, sizeof(objc2_stress_group_t));
  if (sg == NULL) {
    return NULL;
  }
  sg->group = dispatch_group_create();
  sg->block_copy = _Block_copy((__bridge void *)block);
  dispatch_queue_t q =
      dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
  void *blk = sg->block_copy;
  for (int32_t t = 0; t < threads; t++) {
    dispatch_group_async(sg->group, q, ^{
      void (^fn)(void) = (__bridge void (^)(void))blk;
      for (int32_t i = 0; i < iters_per_thread; i++) {
        fn();
      }
    });
  }
  return (void *)sg;
}

void objc2_stress_dispatch_wait(void *handle) {
  objc2_stress_group_t *sg = (objc2_stress_group_t *)handle;
  if (sg == NULL) {
    return;
  }
  {
    OBJC2_GIL_RELEASE_SCOPE;
    dispatch_group_wait(sg->group, DISPATCH_TIME_FOREVER);
  }
  if (sg->block_copy != NULL) {
    _Block_release(sg->block_copy);
  }
  dispatch_release(sg->group);
  free(sg);
}

/* ---------------------------------------------------------------------------
 * §25.3 / §26.4 affinity probes.
 * ------------------------------------------------------------------------- */
#include <errno.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef __has_feature
#define __has_feature(x) 0
#endif

#ifndef OBJC2_BLOCK_HAS_COPY_DISPOSE
#define OBJC2_BLOCK_HAS_COPY_DISPOSE (1 << 25)
#endif
#ifndef OBJC2_BLOCK_HAS_SIGNATURE
#define OBJC2_BLOCK_HAS_SIGNATURE (1 << 30)
#endif

/* Integer environment knob for the stress executables (no libc String FFI on
 * the MoonBit side). Unset / unparsable -> dflt. */
int64_t objc2_stress_env_i64(moonbit_bytes_t name, int64_t dflt) {
  if (name == NULL) return dflt;
  const char *v = getenv((const char *)name);
  if (v == NULL || v[0] == '\0') return dflt;
  char *end = NULL;
  long long n = strtoll(v, &end, 10);
  return (end != NULL && *end == '\0') ? (int64_t)n : dflt;
}

static void *objc2_probe_call_ret_id(void *blk) {
  id (^fn)(void) = (__bridge id (^)(void))blk;
  (void)fn();
  return NULL;
}

/* §25.3 #1: fork a child that sets OBJC2_AFFINITY_ABORT=1 (forcing the env to
 * be re-read) and invokes the MainOnly ret_id Block from a non-main pthread.
 * The violation check runs before the MoonBit lock, so the child never needs
 * the parent's GIL. Returns (status << 32) | stderr_len, where status is the
 * terminating signal, or 1000 + exit code for a normal exit. -1: probe could
 * not run; -2: skipped (ThreadSanitizer does not support threads after a
 * multi-threaded fork). */
static int64_t objc2_probe_fork(void *(*thread_fn)(void *), void *blk,
                                moonbit_bytes_t buf, int32_t cap) {
#if __has_feature(thread_sanitizer)
  (void)thread_fn;
  (void)blk;
  (void)buf;
  (void)cap;
  return -2;
#else
  if (blk == NULL || buf == NULL || cap <= 0) return -1;
  int fds[2];
  if (pipe(fds) != 0) return -1;
  fflush(stdout);
  fflush(stderr);
  pid_t pid = fork();
  if (pid < 0) {
    close(fds[0]);
    close(fds[1]);
    return -1;
  }
  if (pid == 0) {
    /* Child: route the crash straight to the default disposition (no
     * ReportCrash round trip) and capture stderr through the pipe. */
    task_set_exception_ports(mach_task_self(), EXC_MASK_CRASH, MACH_PORT_NULL,
                             EXCEPTION_DEFAULT, THREAD_STATE_NONE);
    close(fds[0]);
    dup2(fds[1], STDERR_FILENO);
    close(fds[1]);
    setenv("OBJC2_AFFINITY_ABORT", "1", 1);
    objc2_restore_affinity_abort(-1);
    pthread_t th;
    if (pthread_create(&th, NULL, thread_fn, blk) != 0) _exit(2);
    pthread_join(th, NULL);
    _exit(3); /* the violation did not abort */
  }
  close(fds[1]);
  int32_t len = 0;
  char sink[256];
  for (;;) {
    ssize_t n = len < cap ? read(fds[0], (char *)buf + len, (size_t)(cap - len))
                          : read(fds[0], sink, sizeof sink);
    if (n > 0) {
      if (len < cap) len += (int32_t)n;
      continue;
    }
    if (n < 0 && errno == EINTR) continue;
    break;
  }
  close(fds[0]);
  int st = 0;
  while (waitpid(pid, &st, 0) < 0) {
    if (errno != EINTR) return -1;
  }
  int64_t status = WIFSIGNALED(st) ? (int64_t)WTERMSIG(st)
                                    : 1000 + (int64_t)WEXITSTATUS(st);
  return (status << 32) | (int64_t)(uint32_t)len;
#endif
}

int64_t objc2_stress_affinity_abort_probe(void *block_box, moonbit_bytes_t buf,
                                          int32_t cap) {
  id block = objc2_unwrap(block_box);
  return objc2_probe_fork(objc2_probe_call_ret_id, (__bridge void *)block, buf,
                          cap);
}

/* §22.2 R3: the same child, sending id-returning selector sel (no
 * arguments) to obj from a non-main thread. */
typedef struct {
  id obj;
  SEL sel;
} objc2_probe_send_t;

static void *objc2_probe_send_ret_id(void *p) {
  objc2_probe_send_t *s = (objc2_probe_send_t *)p;
  (void)((id (*)(id, SEL))objc_msgSend)(s->obj, s->sel);
  return NULL;
}

int64_t objc2_stress_affinity_abort_probe_send(void *obj_box, void *sel,
                                               moonbit_bytes_t buf,
                                               int32_t cap) {
  objc2_probe_send_t s = {(id)objc2_unwrap(obj_box), (SEL)sel};
  if (s.obj == nil || s.sel == NULL) return -1;
  return objc2_probe_fork(objc2_probe_send_ret_id, &s, buf, cap);
}

/* MoonBit refcount of any MoonBit heap object. */
int32_t objc2_stress_mbt_rc(void *obj) {
  return obj != NULL ? Moonbit_object_header(obj)->rc : -1;
}

/* Hand the last reference of obj to a background pthread: start retains it
 * and parks the thread; finish (MoonBit lock released) lets it release and
 * joins. Returns 1 when the release ran off the main thread. */
typedef struct {
  id obj;
  dispatch_semaphore_t go;
  pthread_t th;
  int32_t off_main;
} objc2_stress_bg_release_t;

static void *objc2_stress_bg_release_worker(void *p) {
  objc2_stress_bg_release_t *s = (objc2_stress_bg_release_t *)p;
  dispatch_semaphore_wait(s->go, DISPATCH_TIME_FOREVER);
  s->off_main = pthread_main_np() == 0;
  [s->obj release];
  return NULL;
}

void *objc2_stress_bg_release_start(void *obj_box) {
  id o = (id)objc2_unwrap(obj_box);
  if (o == nil) return NULL;
  objc2_stress_bg_release_t *s =
      (objc2_stress_bg_release_t *)calloc(1, sizeof *s);
  if (s == NULL) return NULL;
  s->obj = [o retain];
  s->go = dispatch_semaphore_create(0);
  if (pthread_create(&s->th, NULL, objc2_stress_bg_release_worker, s) != 0) {
    [s->obj release];
    dispatch_release(s->go);
    free(s);
    return NULL;
  }
  return s;
}

int32_t objc2_stress_bg_release_finish(void *handle) {
  objc2_stress_bg_release_t *s = (objc2_stress_bg_release_t *)handle;
  if (s == NULL) return 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    dispatch_semaphore_signal(s->go);
    pthread_join(s->th, NULL);
  }
  int32_t off = s->off_main;
  dispatch_release(s->go);
  free(s);
  return off;
}

/* Send void selector sel(id arg) to obj from threads pthreads, iters times
 * each (MoonBit lock released while they run). For a MainOnly class every
 * call hops to the main queue; drain it afterwards. */
typedef struct {
  id obj;
  SEL sel;
  id arg;
  int32_t iters;
} objc2_stress_send_t;

static void *objc2_stress_send_worker(void *p) {
  objc2_stress_send_t *s = (objc2_stress_send_t *)p;
  for (int32_t i = 0; i < s->iters; i++) {
    ((void (*)(id, SEL, id))objc_msgSend)(s->obj, s->sel, s->arg);
  }
  return NULL;
}

void objc2_stress_send_void_id(void *obj_box, void *sel, void *arg_box,
                               int32_t threads, int32_t iters) {
  objc2_stress_send_t s = {(id)objc2_unwrap(obj_box), (SEL)sel,
                           arg_box != NULL ? (id)objc2_unwrap(arg_box) : nil,
                           iters};
  if (s.obj == nil || s.sel == NULL || threads <= 0 || iters <= 0) return;
  pthread_t *ths = (pthread_t *)calloc((size_t)threads, sizeof(pthread_t));
  if (ths == NULL) return;
  OBJC2_GIL_RELEASE_SCOPE;
  int32_t started = 0;
  for (int32_t t = 0; t < threads; t++) {
    if (pthread_create(&ths[t], NULL, objc2_stress_send_worker, &s) == 0) {
      started++;
    } else {
      break;
    }
  }
  for (int32_t t = 0; t < started; t++) pthread_join(ths[t], NULL);
  free(ths);
}

/* §25.3 #2: any_thread registry churn. Each of threads workers builds
 * iters heap Blocks from the template's stack image (copy on a background
 * thread => copy_helper registers it as any_thread), adds copies extra
 * references, and hands the Block to the next worker, which drops every
 * reference (dispose => registry take + deferred closure decref). The main
 * thread keeps probing objc2_blk_is_any_thread / len / cap with the MoonBit
 * lock released, and drains deferred decrefs between probe rounds. */
#define OBJC2_STRESS_RING_CAP 1024

typedef struct {
  pthread_mutex_t mu;
  void *items[OBJC2_STRESS_RING_CAP];
  size_t head;
  size_t len;
} objc2_stress_ring_t;

typedef struct {
  struct objc2_mbt_block tmpl;
  int32_t threads;
  int32_t iters;
  int32_t copies;
  objc2_stress_ring_t *rings;
  _Atomic(void *) last;
  _Atomic int32_t done;
  _Atomic int64_t unregistered;
} objc2_stress_reg_t;

typedef struct {
  objc2_stress_reg_t *s;
  int32_t idx;
} objc2_stress_reg_arg_t;

static void objc2_stress_drop(void *h, int32_t refs) {
  for (int32_t r = 0; r < refs; r++) _Block_release(h);
}

static int objc2_stress_ring_push(objc2_stress_ring_t *r, void *h) {
  pthread_mutex_lock(&r->mu);
  int ok = r->len < OBJC2_STRESS_RING_CAP;
  if (ok) {
    r->items[(r->head + r->len) % OBJC2_STRESS_RING_CAP] = h;
    r->len++;
  }
  pthread_mutex_unlock(&r->mu);
  return ok;
}

static void *objc2_stress_ring_pop(objc2_stress_ring_t *r) {
  void *h = NULL;
  pthread_mutex_lock(&r->mu);
  if (r->len > 0) {
    h = r->items[r->head];
    r->head = (r->head + 1) % OBJC2_STRESS_RING_CAP;
    r->len--;
  }
  pthread_mutex_unlock(&r->mu);
  return h;
}

static void *objc2_stress_reg_worker(void *p) {
  objc2_stress_reg_arg_t *a = (objc2_stress_reg_arg_t *)p;
  objc2_stress_reg_t *s = a->s;
  int32_t refs = s->copies + 1;
  objc2_stress_ring_t *mine = &s->rings[a->idx];
  objc2_stress_ring_t *next = &s->rings[(a->idx + 1) % s->threads];
  for (int32_t i = 0; i < s->iters; i++) {
    struct objc2_mbt_block stack = s->tmpl;
    void *h = _Block_copy(&stack);
    for (int32_t c = 0; c < s->copies; c++) (void)_Block_copy(h);
    if (!objc2_blk_is_any_thread(h)) {
      atomic_fetch_add_explicit(&s->unregistered, 1, memory_order_relaxed);
    }
    atomic_store_explicit(&s->last, h, memory_order_release);
    if (!objc2_stress_ring_push(next, h)) objc2_stress_drop(h, refs);
    void *other = objc2_stress_ring_pop(mine);
    if (other != NULL) objc2_stress_drop(other, refs);
  }
  atomic_fetch_add_explicit(&s->done, 1, memory_order_acq_rel);
  return NULL;
}

/* out[0] = max cap seen, out[1] = final registry len, out[2] = Blocks that
 * were not registered right after their background copy, out[3] = main-thread
 * probes that found a live entry, out[4] = main-thread probe rounds. */
void objc2_stress_any_thread_registry(void *block_box, int32_t threads,
                                      int32_t iters, int32_t copies,
                                      int64_t *out) {
  for (int i = 0; i < 5; i++) out[i] = -1;
  id block = objc2_unwrap(block_box);
  if (block == nil || threads <= 0 || iters <= 0 || copies < 0) return;
  struct objc2_mbt_block *src = (__bridge struct objc2_mbt_block *)block;
  objc2_stress_reg_t *s = (objc2_stress_reg_t *)calloc(1, sizeof *s);
  objc2_stress_reg_arg_t *args =
      (objc2_stress_reg_arg_t *)calloc((size_t)threads, sizeof *args);
  pthread_t *ths = (pthread_t *)calloc((size_t)threads, sizeof *ths);
  s->rings = (objc2_stress_ring_t *)calloc((size_t)threads, sizeof *s->rings);
  if (s == NULL || args == NULL || ths == NULL || s->rings == NULL) abort();
  s->tmpl.isa = _NSConcreteStackBlock;
  s->tmpl.flags = OBJC2_BLOCK_HAS_COPY_DISPOSE | OBJC2_BLOCK_HAS_SIGNATURE;
  s->tmpl.reserved = 0;
  s->tmpl.invoke = src->invoke;
  s->tmpl.descriptor = src->descriptor;
  s->tmpl.call = src->call;
  s->tmpl.closure = __atomic_load_n(&src->closure, __ATOMIC_ACQUIRE);
  s->threads = threads;
  s->iters = iters;
  s->copies = copies;
  for (int32_t t = 0; t < threads; t++) {
    pthread_mutex_init(&s->rings[t].mu, NULL);
  }
  int64_t max_cap = objc2_any_thread_registry_cap();
  int64_t hits = 0;
  int64_t rounds = 0;
  int32_t started = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    for (int32_t t = 0; t < threads; t++) {
      args[t].s = s;
      args[t].idx = t;
      if (pthread_create(&ths[t], NULL, objc2_stress_reg_worker, &args[t]) != 0) {
        abort();
      }
      started++;
    }
  }
  while (atomic_load_explicit(&s->done, memory_order_acquire) < started) {
    {
      OBJC2_GIL_RELEASE_SCOPE;
      for (int k = 0; k < 2048; k++) {
        void *h = atomic_load_explicit(&s->last, memory_order_acquire);
        if (h != NULL && objc2_blk_is_any_thread(h)) hits++;
        (void)objc2_any_thread_registry_len();
      }
      int64_t cap = objc2_any_thread_registry_cap();
      if (cap > max_cap) max_cap = cap;
      rounds++;
    }
    objc2_drain_deferred_releases();
  }
  {
    OBJC2_GIL_RELEASE_SCOPE;
    for (int32_t t = 0; t < started; t++) pthread_join(ths[t], NULL);
  }
  for (int32_t t = 0; t < threads; t++) {
    void *h;
    while ((h = objc2_stress_ring_pop(&s->rings[t])) != NULL) {
      objc2_stress_drop(h, copies + 1);
    }
    pthread_mutex_destroy(&s->rings[t].mu);
  }
  objc2_drain_deferred_releases();
  int64_t cap = objc2_any_thread_registry_cap();
  if (cap > max_cap) max_cap = cap;
  out[0] = max_cap;
  out[1] = objc2_any_thread_registry_len();
  out[2] = atomic_load_explicit(&s->unregistered, memory_order_relaxed);
  out[3] = hits;
  out[4] = rounds;
  free(s->rings);
  free(ths);
  free(args);
  free(s);
}

/* §25.3 #3: a MainOnly heap Block shared with background threads that only
 * _Block_copy / _Block_release it (no copy helper, no MoonBit lock), while
 * the main thread keeps running MoonBit. */
typedef struct {
  void *blk;
  int32_t threads;
  int32_t iters;
  _Atomic int32_t done;
  pthread_t *ths;
} objc2_stress_rc_t;

static void *objc2_stress_rc_worker(void *p) {
  objc2_stress_rc_t *s = (objc2_stress_rc_t *)p;
  for (int32_t i = 0; i < s->iters; i++) {
    void *a = _Block_copy(s->blk);
    void *b = _Block_copy(a);
    _Block_release(b);
    _Block_release(a);
  }
  atomic_fetch_add_explicit(&s->done, 1, memory_order_acq_rel);
  return NULL;
}

void *objc2_stress_block_rc_start(void *block_box, int32_t threads,
                                  int32_t iters_per_thread) {
  id block = objc2_unwrap(block_box);
  if (block == nil || threads <= 0 || iters_per_thread <= 0) return NULL;
  objc2_stress_rc_t *s = (objc2_stress_rc_t *)calloc(1, sizeof *s);
  if (s == NULL) return NULL;
  s->ths = (pthread_t *)calloc((size_t)threads, sizeof(pthread_t));
  if (s->ths == NULL) {
    free(s);
    return NULL;
  }
  s->blk = _Block_copy((__bridge void *)block); /* the workers' own ref */
  s->threads = threads;
  s->iters = iters_per_thread;
  for (int32_t t = 0; t < threads; t++) {
    if (pthread_create(&s->ths[t], NULL, objc2_stress_rc_worker, s) != 0) abort();
  }
  return s;
}

int32_t objc2_stress_block_rc_done(void *handle) {
  objc2_stress_rc_t *s = (objc2_stress_rc_t *)handle;
  if (s == NULL) return 1;
  return atomic_load_explicit(&s->done, memory_order_acquire) >= s->threads;
}

void objc2_stress_block_rc_wait(void *handle) {
  objc2_stress_rc_t *s = (objc2_stress_rc_t *)handle;
  if (s == NULL) return;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    for (int32_t t = 0; t < s->threads; t++) pthread_join(s->ths[t], NULL);
  }
  _Block_release(s->blk);
  free(s->ths);
  free(s);
}

/* MoonBit refcount of the closure a MoonBit Block holds (-1: none). */
int32_t objc2_stress_block_closure_rc(void *block_box) {
  id block = objc2_unwrap(block_box);
  if (block == nil) return -1;
  struct objc2_mbt_block *b = (__bridge struct objc2_mbt_block *)block;
  void *c = __atomic_load_n(&b->closure, __ATOMIC_ACQUIRE);
  return c != NULL ? Moonbit_object_header(c)->rc : -1;
}

/* §22.2 R3 stress: a batch of objects whose last references are dropped by
 * threads background threads at once (MainOnly ClassDecl -dealloc off
 * main: host decrefs go to the deferred queue). */
typedef struct {
  id *objs;
  size_t len;
  size_t cap;
} objc2_stress_pool_t;

void *objc2_stress_bg_pool_new(void) {
  return calloc(1, sizeof(objc2_stress_pool_t));
}

void objc2_stress_bg_pool_add(void *pool, void *obj_box) {
  objc2_stress_pool_t *p = (objc2_stress_pool_t *)pool;
  id o = (id)objc2_unwrap(obj_box);
  if (p == NULL || o == nil) return;
  if (p->len == p->cap) {
    size_t next = p->cap == 0 ? 1024 : p->cap * 2;
    id *n = (id *)realloc(p->objs, next * sizeof(id));
    if (n == NULL) return;
    p->objs = n;
    p->cap = next;
  }
  p->objs[p->len++] = [o retain];
}

typedef struct {
  objc2_stress_pool_t *p;
  int32_t idx;
  int32_t threads;
} objc2_stress_pool_arg_t;

static void *objc2_stress_pool_worker(void *a) {
  objc2_stress_pool_arg_t *arg = (objc2_stress_pool_arg_t *)a;
  for (size_t i = (size_t)arg->idx; i < arg->p->len; i += (size_t)arg->threads) {
    [arg->p->objs[i] release];
  }
  return NULL;
}

/* Releases every pooled object from threads pthreads (MoonBit lock
 * released), frees the pool; returns how many were released. */
int64_t objc2_stress_bg_pool_release(void *pool, int32_t threads) {
  objc2_stress_pool_t *p = (objc2_stress_pool_t *)pool;
  if (p == NULL) return 0;
  if (threads <= 0) threads = 1;
  pthread_t *ths = (pthread_t *)calloc((size_t)threads, sizeof(pthread_t));
  objc2_stress_pool_arg_t *args =
      (objc2_stress_pool_arg_t *)calloc((size_t)threads, sizeof *args);
  if (ths == NULL || args == NULL) abort();
  {
    OBJC2_GIL_RELEASE_SCOPE;
    for (int32_t t = 0; t < threads; t++) {
      args[t].p = p;
      args[t].idx = t;
      args[t].threads = threads;
      if (pthread_create(&ths[t], NULL, objc2_stress_pool_worker, &args[t]) != 0) {
        abort();
      }
    }
    for (int32_t t = 0; t < threads; t++) pthread_join(ths[t], NULL);
  }
  int64_t n = (int64_t)p->len;
  free(ths);
  free(args);
  free(p->objs);
  free(p);
  return n;
}

/* Forwarded-method probes (WCSessionDelegate-style): a void
 * -message:replyHandler: sent from a background pthread with a STACK Block
 * (it captures a __block variable, so it is never copied by the sender), and
 * a BOOL-returning forwarded method sent from a background pthread. */
static _Atomic int64_t g_objc2_stress_reply_calls = 0;

int64_t objc2_stress_reply_calls(void) {
  return atomic_load_explicit(&g_objc2_stress_reply_calls, memory_order_acquire);
}

typedef struct {
  id obj;
  SEL sel;
  id arg;
  int32_t result;
} objc2_stress_fwd_t;

static void *objc2_stress_stack_reply_worker(void *p) {
  objc2_stress_fwd_t *s = (objc2_stress_fwd_t *)p;
  __block int64_t bump = 1;
  void (^reply)(id) = ^(id v) {
    (void)v;
    atomic_fetch_add_explicit(&g_objc2_stress_reply_calls, bump,
                              memory_order_acq_rel);
  };
  ((void (*)(id, SEL, id, id))objc_msgSend)(s->obj, s->sel, s->arg, (id)reply);
  /* Scribble over the frame the stack Block lived in before the hop runs. */
  volatile char scrub[4096];
  memset((void *)scrub, 0xA5, sizeof scrub);
  return NULL;
}

static void *objc2_stress_bool_worker(void *p) {
  objc2_stress_fwd_t *s = (objc2_stress_fwd_t *)p;
  s->result = ((BOOL (*)(id, SEL, id))objc_msgSend)(s->obj, s->sel, s->arg);
  return NULL;
}

static int32_t objc2_stress_fwd_run(void *(*fn)(void *), void *obj_box,
                                    void *sel, void *arg_box) {
  objc2_stress_fwd_t s = {(id)objc2_unwrap(obj_box), (SEL)sel,
                          arg_box != NULL ? (id)objc2_unwrap(arg_box) : nil, -1};
  if (s.obj == nil || s.sel == NULL) return -1;
  OBJC2_GIL_RELEASE_SCOPE;
  pthread_t th;
  if (pthread_create(&th, NULL, fn, &s) != 0) return -1;
  pthread_join(th, NULL);
  return s.result;
}

void objc2_stress_send_with_stack_reply(void *obj_box, void *sel,
                                        void *arg_box) {
  (void)objc2_stress_fwd_run(objc2_stress_stack_reply_worker, obj_box, sel,
                             arg_box);
}

int32_t objc2_stress_send_bool_id_bg(void *obj_box, void *sel, void *arg_box) {
  return objc2_stress_fwd_run(objc2_stress_bool_worker, obj_box, sel, arg_box);
}

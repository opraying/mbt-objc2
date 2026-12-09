#ifndef OBJC2_RUNTIME_H
#define OBJC2_RUNTIME_H

#include <stdint.h>

#if !defined(__LP64__)
#error "opraying/objc2 requires a 64-bit LP64 Apple target (arm64_32/ILP32 is unsupported)"
#endif

enum {
  OBJC2_FAMILY_ALLOC = 0,
  OBJC2_FAMILY_NEW = 1,
  OBJC2_FAMILY_COPY = 2,
  OBJC2_FAMILY_MUTABLE_COPY = 3,
  OBJC2_FAMILY_INIT = 4,
  OBJC2_FAMILY_OTHER = 5,
};

/*
 * Wrap an ObjC `id` return for MoonBit.
 * Nil → NULL (never wrap). +1 families wrap as-is; Other retains then wraps.
 * `result` is void* so this header does not require objc.h.
 */
void *objc2_wrap_returned(void *result, int32_t family);
void *objc2_wrap_claimed(void *owned_or_nil);

/*
 * Wrap a returned Block. Nil → NULL. `_Block_copy` then the Block
 * finalizer (`_Block_release`). Not `objc2_wrap_returned` (objc retain).
 */
void *objc2_wrap_block_returned(void *block);

/*
 * Unwrap a MoonBit `Object` / `Block` payload to the inner `id`.
 * NULL / empty payload → NULL. Not for `#external` Class/Sel.
 */
void *objc2_unwrap(void *p);

/*
 * Stash a caught ObjC exception (+1) into TLS for `objc2_take_exception`.
 * `e` is `id`. Shared by runtime.m and send.m trampolines.
 */
void objc2_catch_store(void *e);

/*
 * MoonBit lock ("GIL"). MoonBit's native RC is single-threaded, so at most one
 * thread runs MoonBit code at a time. The main thread holds the lock while it
 * runs MoonBit and releases it for the duration of every ObjC send
 * (`OBJC2_TRY`, send.m trampolines); callbacks into MoonBit (Blocks,
 * define_class IMPs) take it on whatever thread they run. Helpers that touch
 * the MoonBit heap take it themselves (`OBJC2_GIL_HOLD_SCOPE`).
 */
int32_t objc2_gil_release(void);
int32_t objc2_gil_leaf_release(void);
void objc2_gil_restore(int32_t token);
void objc2_gil_restore_ptr(int32_t *token);
int32_t objc2_gil_enter(void);
void objc2_gil_exit(int32_t acquired);
void objc2_gil_exit_ptr(int32_t *acquired);
int32_t objc2_is_realtime_thread(void);
#define OBJC2_GIL_RELEASE_SCOPE                                                \
  int32_t objc2_gil_tok_ __attribute__((cleanup(objc2_gil_restore_ptr),       \
                                        unused)) = objc2_gil_release()
#define OBJC2_GIL_LEAF_SCOPE                                                   \
  int32_t objc2_gil_tok_ __attribute__((cleanup(objc2_gil_restore_ptr),       \
                                        unused)) = objc2_gil_leaf_release()
#define OBJC2_GIL_HOLD_SCOPE                                                   \
  int32_t objc2_gil_acq_ __attribute__((cleanup(objc2_gil_exit_ptr),          \
                                        unused)) = objc2_gil_enter()

#ifdef __OBJC__
#if defined(__arm64__)
id objc_claimAutoreleasedReturnValue(id val);
#define OBJC2_CLAIM_ARV(expr) objc_claimAutoreleasedReturnValue((expr))
#else
id objc_retainAutoreleasedReturnValue(id val);
#define OBJC2_CLAIM_ARV(expr) objc_retainAutoreleasedReturnValue((expr))
#endif
#define OBJC2_SEND_ID_FAMILY(family, call_expr)                                \
  ((family) == OBJC2_FAMILY_OTHER                                              \
       ? objc2_wrap_claimed((void *)OBJC2_CLAIM_ARV(call_expr))                \
       : objc2_wrap_returned((void *)(call_expr), (family)))
#define OBJC2_CATCH_RET(zero)                                                  \
  @catch (id objc2_caught) {                                                   \
    objc2_catch_store(objc2_caught);                                           \
    return zero;                                                               \
  }
/* `…_error` trampolines: an exception is also a failure (`Err`). */
#define OBJC2_CATCH_ERR_RET(zero)                                              \
  @catch (id objc2_caught) {                                                   \
    objc2_catch_store(objc2_caught);                                           \
    objc2_stash_nserror_failed(0, 1);                                          \
    return zero;                                                               \
  }
#define OBJC2_CATCH_VOID                                                       \
  @catch (id objc2_caught) {                                                   \
    objc2_catch_store(objc2_caught);                                           \
  }
#define OBJC2_TRY OBJC2_GIL_RELEASE_SCOPE; @try {
#define OBJC2_END_CATCH_RET(zero) } OBJC2_CATCH_RET(zero)
#define OBJC2_END_CATCH_ERR_RET(zero)                                          \
  }                                                                            \
  @catch (id objc2_caught) {                                                   \
    objc2_catch_store(objc2_caught);                                           \
    objc2_stash_nserror_failed(0, 1);                                          \
    return zero;                                                               \
  }
#define OBJC2_END_CATCH_ERR_VOID                                               \
  }                                                                            \
  @catch (id objc2_caught) {                                                   \
    objc2_catch_store(objc2_caught);                                           \
    objc2_stash_nserror_failed(0, 1);                                          \
  }
#define OBJC2_END_CATCH_ZERO(ty)                                               \
  }                                                                            \
  @catch (id objc2_caught) {                                                   \
    objc2_catch_store(objc2_caught);                                           \
    ty objc2_zero;                                                             \
    __builtin_memset(&objc2_zero, 0, sizeof(objc2_zero));                      \
    return objc2_zero;                                                         \
  }
#define OBJC2_END_CATCH_VOID } OBJC2_CATCH_VOID
#else
#define OBJC2_TRY {
#define OBJC2_END_CATCH_RET(zero) }
#define OBJC2_END_CATCH_ERR_RET(zero) }
#define OBJC2_END_CATCH_ERR_VOID }
#define OBJC2_END_CATCH_ZERO(ty) }
#define OBJC2_END_CATCH_VOID }
#endif

/* NullableObject FFI: Object? has no C ABI. NULL or a wrapped Object. */
void *objc2_unwrap(void *p);
static inline void *objc2_unwrap_inline(void *p) {
  return p == (void *)0 ? (void *)0 : *(void *const *)p;
}
#ifndef OBJC2_NO_INLINE_UNWRAP
#define objc2_unwrap(p) objc2_unwrap_inline(p)
#endif
void *objc2_unwrap_init(void *p);
int32_t objc2_is_null(void *p);
int32_t objc2_ptr_eq(void *a, void *b);
void *objc2_assume_object(void *p);
void *objc2_clone_gc_handle(void *p);
void *objc2_null_object(void);
void *objc2_null_sentinel(void);
void *objc2_sel_name(void *sel);
void *objc2_class_name(void *cls);

/* Interior Ptr memory access (`NSData.bytes`, `MTLBuffer.contents`, etc.). */
void *objc2_ptr_read_bytes(void *p, int32_t len);
void objc2_ptr_write_bytes(void *dst, void *src);
void objc2_ptr_write_bytes_slice(void *dst, void *src, int32_t offset,
                                 int32_t len);

/* Copy a C string into MoonBit Bytes. NULL → empty. Used by generated
 * `-UTF8String` stubs and C-string free functions; `_free` frees malloc'd
 * `_copy` C strings (`nw_endpoint_copy_port_string`, etc.). */
void *objc2_cstr_to_bytes(const char *utf8);
void *objc2_bytes_or_null(void *b);
void *objc2_cstr_to_bytes_free(char *utf8);
void *objc2_mbt_string_to_cstring(void *s);

/*
 * Run f(ctx) inside @try/@catch. 0 = ok, 1 = ObjC exception.
 * On catch, *error is a +1 id (retained exception); caller owns it.
 * Does not wrap for MoonBit. Generated stubs should call this around
 * objc_msgSend so an exception does not unwind into MoonBit.
 */
int32_t objc2_try(void (*f)(void *), void *ctx, void **error);

/*
 * Wrap an NSError * from an NSError ** stack slot (Cocoa +0).
 * Nil → NULL. Generated stubs: NSError *slot = nil; msg(..., &slot);
 * then objc2_nserror_take(slot). Last-arg marker is a translator concern.
 */
void *objc2_nserror_take(void *error);

/*
 * Stash an NSError ** slot into TLS for the following MoonBit
 * `take_nserror`. `error` is Cocoa +0. `failed` non-zero with a nil
 * slot synthesizes `__objc2.missingError` (objc2 issue 653).
 */
void objc2_stash_nserror_failed(void *error, int32_t failed);
void *objc2_missing_nserror(void);
/* `CFErrorRef *` slot for generated C stubs (drained by `take_cferror`). */
void **objc2_cferror_slot(void);
void objc2_clear_exception(void);
void objc2_set_last_status(int32_t status);
int32_t objc2_last_status(void);

/*
 * Blocks use Apple's C ABI: isa = _NSConcreteStackBlock, then
 * _Block_copy / _Block_release. Invoke is a C trampoline; MoonBit
 * FuncRef cannot capture. Copy/dispose moonbit_incref/decref the
 * captured MoonBit closure. Constructors are MoonBit FFI in runtime.m.
 */

/*
 * define_class: objc_allocateClassPair / class_addMethod /
 * objc_registerClassPair. One ivar `_mbt` (void *) holds a MoonBit
 * object (incref). IMPs are C trampolines that jump to C-callable
 * MoonBit `objc2_mbt_imp_void` / `_id` / `_bool` (`link.native.exports`;
 * `#export_name` needs foreign_library).
 */

/*
 * Extra typed sends used by generated Foundation facades (B4/C2).
 * Instance helpers unwrap Object. Class-receiver helpers take id.
 * cstr copies UTF-8 into MoonBit Bytes. ptr is an interior pointer
 * (not wrapped). MoonBit never calls objc_msgSend.
 */
int32_t objc2_msg_send_bool_id(void *obj, void *sel, void *arg);
void *objc2_msg_send_cstr(void *obj, void *sel);
void *objc2_msg_send_ptr(void *obj, void *sel);
void *objc2_msg_send_id_cstr(void *receiver, void *sel, void *bytes,
                            int32_t family);
void *objc2_msg_send_id_u64(void *obj, void *sel, int64_t index,
                           int32_t family);
void *objc2_msg_send_id_ptr_u64(void *receiver, void *sel, void *bytes,
                               int64_t len, int32_t family);

/*
 * Class-receiver `id` send with one object argument
 * (`+[NSArray arrayWithObject:]`). Receiver is already `id` (Class).
 * Arg is a wrapped Object.
 */
void *objc2_msg_send_id_id_class(void *receiver, void *sel, void *arg,
                                int32_t family);

/*
 * MoonBit-closure Blocks (Apple Block ABI). Shared by the hand-written
 * `objc2_block_*` builders in runtime.m and the per-package builders the
 * translator emits into `.generated.m` (`Objc2Tools/emit_block_gen.mbt`;
 * those files include no headers and repeat these declarations).
 * `call` is a MoonBit `FuncRef`, `closure` the MoonBit closure it is
 * handed; copy/dispose keep `closure` alive for the Block's lifetime.
 */
struct objc2_block_descriptor {
  unsigned long reserved;
  unsigned long size;
  void (*copy)(void *dst, void *src);
  void (*dispose)(void *src);
  const char *signature;
  const char *layout;
};

struct objc2_mbt_block {
  void *isa;
  int flags;
  int reserved;
  void (*invoke)(void *, ...);
  struct objc2_block_descriptor *descriptor;
  void *call;
  void *closure;
};

void objc2_block_copy_helper(void *dst, void *src);
void objc2_block_dispose_helper(void *src);
/* Heap Block (wrapped as a MoonBit `Block`) for `desc` / `invoke`. */
void *objc2_block_from_closure(struct objc2_block_descriptor *desc,
                               void (*invoke)(void *, ...), void *call,
                               void *closure);
/* A MoonBit `Object` result (owned) → its `id`, retained (+1). */
void *objc2_block_take_result(void *wrapped);
/* `[obj autorelease]` (nil-safe). */
void *objc2_autorelease_ptr(void *obj);
/* `moonbit_incref` / `moonbit_decref` of a Block's closure. */
void objc2_block_closure_incref(void *closure);
void objc2_block_closure_decref(void *closure);

/* Zero-allocation static `_NSConcreteGlobalBlock` no-op completion blocks. */
void *objc2_block_noop_void(void);
void *objc2_block_noop_id(void);
void *objc2_block_noop_bool(void);
void *objc2_block_noop_bool_id(void);

/*
 * Invoke typed Blocks. Used by runtime tests and callers holding returned
 * Blocks; generated facades send Blocks as arguments via `id`/Block slots.
 */
void objc2_block_call_void(void *block);
void objc2_block_call_id(void *block, void *arg);
void objc2_block_call_id_id(void *block, void *a, void *b);
void objc2_block_call_bool_id(void *block, int32_t ok, void *err);
void objc2_block_call_bool(void *block, int32_t v);
void objc2_block_call_i64(void *block, int64_t v);
void objc2_block_call_id_id_id(void *block, void *a, void *b, void *c);
int64_t objc2_block_call_comparator(void *block, void *a, void *b);
int32_t objc2_block_call_predicate(void *block, void *arg);
void objc2_block_call_id_bool(void *block, void *arg, int32_t flag);
int32_t objc2_block_call_id_id_stop(void *block, void *k, void *v);

/*
 * `void (^)(id, NSUInteger, BOOL *)` (NSArray
 * `enumerateObjectsUsingBlock:`). MoonBit returns non-zero to stop.
 */
void *objc2_block_id_idx_stop(int32_t (*invoke)(void *, void *, int64_t),
                              void *closure);

/*
 * Common completion, predicate, comparator, and enumeration Blocks:
 *   `void (^)(id, id)` (`NSError *` is `id`)
 *   `void (^)(BOOL, id)`
 *   `void (^)(BOOL)`
 *   `void (^)(NSInteger)`
 *   `void (^)(id, id, id)` (NSURLSession data/response/error)
 *   `NSComparisonResult (^)(id, id)` (`NSComparator`)
 *   `BOOL (^)(id)` (predicate)
 *   `void (^)(id, BOOL)`
 *   `void (^)(id, id, BOOL *)` (NSDictionary enumerateKeysAndObjectsUsingBlock:)
 *   `void (^)(NSInteger, id)` (`(NSInteger, NSError *)` completions)
 */
void *objc2_block_id_id(void (*invoke)(void *, void *, void *), void *closure);
void *objc2_block_bool_id(void (*invoke)(void *, int32_t, void *),
                          void *closure);
void *objc2_block_bool(void (*invoke)(void *, int32_t), void *closure);
void *objc2_block_i64(void (*invoke)(void *, int64_t), void *closure);
void *objc2_block_id_id_id(void (*invoke)(void *, void *, void *, void *),
                           void *closure);
void *objc2_block_comparator(int64_t (*invoke)(void *, void *, void *),
                             void *closure);
void *objc2_block_predicate(int32_t (*invoke)(void *, void *), void *closure);
void *objc2_block_id_bool(void (*invoke)(void *, void *, int32_t),
                          void *closure);
void *objc2_block_id_id_stop(int32_t (*invoke)(void *, void *, void *),
                             void *closure);
void *objc2_block_i64_id(void (*invoke)(void *, int64_t, void *),
                         void *closure);

/*
 * Homogeneous struct layouts shared between send.m and runtime.m super sends.
 */
typedef struct {
  double f0;
  double f1;
} objc2_d2;

typedef struct {
  double f0;
  double f1;
  double f2;
  double f3;
} objc2_d4;

typedef struct {
  int64_t f0;
  int64_t f1;
} objc2_q2;

/* Protocol lookup / conformance and `objc_msgSendSuper` helpers. */
void *objc2_protocol_get(void *name);
int32_t objc2_class_add_protocol(void *cls, void *proto);
int32_t objc2_class_conforms_to_protocol(void *cls, void *proto);
void objc2_msg_send_super_void(void *obj, void *superclass, void *sel);
void objc2_msg_send_super_void_id(void *obj, void *superclass, void *sel,
                                  void *arg);
void objc2_msg_send_super_void_id_id(void *obj, void *superclass, void *sel,
                                     void *a, void *b);
void objc2_msg_send_super_void_bool(void *obj, void *superclass, void *sel,
                                    int32_t v);
void objc2_msg_send_super_void_i64(void *obj, void *superclass, void *sel,
                                   int64_t x);
void objc2_msg_send_super_void_f64(void *obj, void *superclass, void *sel,
                                   double x);
void objc2_msg_send_super_void_d2(void *obj, void *superclass, void *sel,
                                  double d0, double d1);
void objc2_msg_send_super_void_d4(void *obj, void *superclass, void *sel,
                                  double d0, double d1, double d2, double d3);
void objc2_msg_send_super_void_id_bool(void *obj, void *superclass, void *sel,
                                       void *arg, int32_t v);
void objc2_msg_send_super_void_d4_id(void *obj, void *superclass, void *sel,
                                     double d0, double d1, double d2, double d3,
                                     void *arg);
void *objc2_msg_send_super_id(void *obj, void *superclass, void *sel,
                              int32_t family);
void *objc2_msg_send_super_id_id(void *obj, void *superclass, void *sel,
                                 void *arg, int32_t family);
void *objc2_msg_send_super_id_id_id(void *obj, void *superclass, void *sel,
                                    void *a, void *b, int32_t family);
void *objc2_msg_send_super_id_d2(void *obj, void *superclass, void *sel,
                                 double d0, double d1, int32_t family);
void *objc2_msg_send_super_id_d4(void *obj, void *superclass, void *sel,
                                 double d0, double d1, double d2, double d3,
                                 int32_t family);
void *objc2_msg_send_super_id_d2_id(void *obj, void *superclass, void *sel,
                                    double d0, double d1, void *arg,
                                    int32_t family);
void *objc2_msg_send_super_id_i64(void *obj, void *superclass, void *sel,
                                  int64_t x, int32_t family);
void *objc2_msg_send_super_id_id_sel(void *obj, void *superclass, void *sel,
                                     void *arg, void *sel_arg, int32_t family);
int32_t objc2_msg_send_super_bool(void *obj, void *superclass, void *sel);
int32_t objc2_msg_send_super_bool_id(void *obj, void *superclass, void *sel,
                                     void *arg);
int32_t objc2_msg_send_super_bool_sel(void *obj, void *superclass, void *sel,
                                      void *sel_arg);
int32_t objc2_msg_send_super_bool_sel_id(void *obj, void *superclass, void *sel,
                                         void *sel_arg, void *arg);
int32_t objc2_msg_send_super_bool_d2_id(void *obj, void *superclass, void *sel,
                                        double d0, double d1, void *arg);
int32_t objc2_msg_send_super_bool_id_id(void *obj, void *superclass, void *sel,
                                        void *a, void *b);
int32_t objc2_msg_send_super_bool_i64(void *obj, void *superclass, void *sel,
                                      int64_t x);
int64_t objc2_msg_send_super_i64(void *obj, void *superclass, void *sel);
int64_t objc2_msg_send_super_i64_id(void *obj, void *superclass, void *sel,
                                    void *arg);
double objc2_msg_send_super_f64(void *obj, void *superclass, void *sel);
double objc2_msg_send_super_f64_id(void *obj, void *superclass, void *sel,
                                   void *arg);
double objc2_msg_send_super_d2_pack(void *obj, void *superclass, void *sel);
double objc2_msg_send_super_d2_id_pack(void *obj, void *superclass, void *sel,
                                       void *arg);
double objc2_msg_send_super_d4_pack(void *obj, void *superclass, void *sel);
double objc2_msg_send_super_d4_id_pack(void *obj, void *superclass, void *sel,
                                       void *arg);
double objc2_msg_send_super_d4_d4_pack(void *obj, void *superclass, void *sel,
                                       double d0, double d1, double d2,
                                       double d3);
int64_t objc2_msg_send_super_q2_pack(void *obj, void *superclass, void *sel);
int64_t objc2_msg_send_super_q2_id_pack(void *obj, void *superclass, void *sel,
                                        void *arg);

/* Universal NSObject traits (`isEqual:`, `hash`, `description`, `isKindOfClass:`, `respondsToSelector:`, `class`). */
int32_t objc2_object_is_equal(void *a, void *b);
int32_t objc2_object_hash(void *a);
void *objc2_object_description_str(void *a);
int32_t objc2_object_is_kind_of(void *a, void *cls);
int32_t objc2_object_responds_to(void *a, void *sel);
void *objc2_object_class(void *a);
int32_t objc2_is_cfboolean(void *a);

/* Zero-transcode UTF-16 MoonBit `String` (`uint16_t *`) ↔ `NSString` / `CFString`. */
void *objc2_nsstring_from_mbt_string(void *s);
void *objc2_nsstring_from_mbt_string_slice(void *s, int32_t offset,
                                           int32_t len);
void *objc2_nsstring_to_mbt_string(void *obj);
void *objc2_nsstring_copy_utf16(void *ns);
void *objc2_nsstring_copy_utf16_held(void *ns);
void objc2_release_obj(void *obj);
void *objc2_cfstring_from_mbt_string(void *s);
void *objc2_cfstring_to_mbt_string(void *cf);

/* CoreFoundation GC box (`CFRetained[T]`) with idempotent early `release_now`. */
void *objc2_cf_box_adopt(void *cf);
void *objc2_cf_box_retain(void *cf);
void *objc2_cf_box_raw(void *box);
void *objc2_cf_retained_raw(void *outer, void *box);
void *objc2_cf_box_peek(void *box);
void objc2_cf_box_release_now(void *box);
void objc2_keep_alive(void *p);
int64_t objc2_autorelease_pool_push(void);
void objc2_autorelease_pool_pop(int64_t token);
int32_t objc2_cf_equal(void *a, void *b);
uint64_t objc2_cf_hash(void *cf);
void *objc2_cf_description(void *cf);
void objc2_cf_raw_release(void *cf);

/* Dynamic extern constant lookup (`NSString * const`, `CFStringRef`, `double`). */
void *objc2_symbol_id(void *name);
void *objc2_symbol_cf(void *name);
double objc2_symbol_f64(void *name);
void *objc2_weak_symbol(void **cache, const char *name, void *fallback);
/* Fallback of a C function whose framework this platform lacks
 * (Objc2Tools `absent_fns`): calling it is a programming error. */
__attribute__((noreturn)) void objc2_symbol_missing(const char *name);
int32_t objc2_symbol_available(void *name);

/* TLS slots (0..3) for ObjC `out` / `inout` `id *` (`^@`) parameters. */
void objc2_stash_out_id(int32_t idx, void *obj);
void *objc2_take_out_id(int32_t idx);

/* TLS scalar lanes (0..15) for single-call struct tuple returns. */
void objc2_set_lane_f64(int32_t idx, double v);
double objc2_lane_f64(int32_t idx);
void objc2_set_lane_i64(int32_t idx, int64_t v);
int64_t objc2_lane_i64(int32_t idx);
/* Raw pointer parked in an i64 lane (multi out-param C functions). */
void *objc2_lane_ptr(int32_t idx);

/*
 * Main-queue hopping Blocks (`block_main_*`).
 * When invoked on a background pthread (`pthread_main_np() == 0`), retains raw
 * ObjC `id` arguments in pure C and dispatches onto `dispatch_get_main_queue()`
 * before wrapping MoonBit `Object`s or touching MoonBit RC.
 */
void *objc2_block_main_void(void (*invoke)(void *), void *closure);
void *objc2_block_main_bool(void (*invoke)(void *, int32_t), void *closure);
void *objc2_block_main_i64(void (*invoke)(void *, int64_t), void *closure);
void *objc2_block_main_id(void (*invoke)(void *, void *), void *closure);
void *objc2_block_main_id_id(void (*invoke)(void *, void *, void *),
                             void *closure);
void *objc2_block_main_id_id_id(void (*invoke)(void *, void *, void *, void *),
                                void *closure);
void *objc2_block_main_bool_id(void (*invoke)(void *, int32_t, void *),
                               void *closure);
void *objc2_block_main_id_bool(void (*invoke)(void *, void *, int32_t),
                               void *closure);
void *objc2_block_main_i64_id(void (*invoke)(void *, int64_t, void *),
                              void *closure);

/*
 * Main-queue hop of translator-generated completion Blocks
 * (`objc2_<pkg>_blk_main_*`, Objc2Tools/emit_block_gen.mbt). Their invoke,
 * called off the main thread, copies its arguments into a packet in pure C
 * (`objc2_hop_alloc`; ids retained, CF refs CFRetained, C strings
 * duplicated) and hands it here: the Block is copied and `run(block, pkt)`
 * runs on the main queue, where it invokes the closure (taking the MoonBit
 * lock), releases what it retained and frees `pkt`. `run(NULL, pkt)` only
 * releases (allocation failure).
 */
void objc2_block_main_hop(void *block, void *pkt,
                          void (*run)(void *block, void *pkt));
void *objc2_hop_alloc(int64_t size);
void objc2_hop_free(void *p);
void *objc2_hop_retain(void *obj);
void objc2_hop_release(void *obj);
void *objc2_hop_cf_retain(void *cf);
void objc2_hop_cf_release(void *cf);
void *objc2_hop_strdup(const char *s);

/*
 * Thread-safe one-shot completion slot (`AsyncBox`) for bridging Apple
 * completion handlers and background GCD work into MoonBit `async` coroutines
 * with zero MoonBit RC / heap operations on worker threads.
 */
void *objc2_async_box_new(void);
int32_t objc2_async_box_is_ready(void *box);
int32_t objc2_async_box_arm_fd(void *box, int32_t fd);
void objc2_async_box_disarm_fd(void *box);
int64_t objc2_async_box_get_i0(void *box);
int64_t objc2_async_box_get_i1(void *box);
void *objc2_async_box_take_id0(void *box);
void *objc2_async_box_take_id1(void *box);
void *objc2_async_box_take_error(void *box);
void *objc2_async_box_take_cf0(void *box);

void *objc2_async_box_block_void(void *box);
void *objc2_async_box_block_bool(void *box);
void *objc2_async_box_block_i32(void *box);
void *objc2_async_box_block_i64(void *box);
void *objc2_async_box_block_id(void *box);
void *objc2_async_box_block_id_bool(void *box);
void *objc2_async_box_block_id_id(void *box);
void *objc2_async_box_block_error(void *box);
void *objc2_async_box_block_bool_error(void *box);
void *objc2_async_box_block_i64_error(void *box);
void *objc2_async_box_block_id_error(void *box);
void *objc2_async_box_block_id_id_error(void *box);
void *objc2_async_box_block_av_cgimage(void *box);

/* Offload `-[target sel:arg error:&err]` onto a GCD global queue, completing `box`. */
void objc2_dispatch_bg_bool_id_error(void *target, void *sel, void *arg,
                                     void *box);

/* CFRunLoop driver & main-thread pump helpers for `@async` integration. */
int32_t objc2_is_main_thread(void);
int32_t objc2_cfrunloop_driver_init(void);
void objc2_cfrunloop_driver_destroy(void);
void objc2_cfrunloop_driver_wakeup(void);
void objc2_cfrunloop_driver_poll(int32_t timeout_ms);

/* Raw handle C hooks on `AsyncBox` for framework C stubs (e.g., Network.framework). */
void *objc2_async_box_retain_handle(void *box);
void objc2_async_box_release_handle(void *raw_handle);
void objc2_async_box_complete_handle(void *raw_handle, int64_t i0, int64_t i1,
                                     void *obj0, void *obj1, void *err);

/*
 * Thread-safe multi-event MPSC `AsyncStream` for bridging continuous Apple
 * callbacks (notifications, Network connections, progress/location streams)
 * into MoonBit `async` coroutines with zero worker-thread MoonBit RC.
 */
void *objc2_async_stream_new(void);
void objc2_async_stream_close(void *stream);
int32_t objc2_async_stream_is_closed(void *stream);
int32_t objc2_async_stream_arm_fd(void *stream, int32_t fd);
void objc2_async_stream_disarm_fd(void *stream);
/* Returns 1 if popped into TLS consumer slots, 0 if empty+open, -1 if empty+closed. */
int32_t objc2_async_stream_try_pop(void *stream);
int64_t objc2_async_stream_popped_i0(void);
int64_t objc2_async_stream_popped_i1(void);
void *objc2_async_stream_take_popped_id0(void);
void *objc2_async_stream_take_popped_id1(void);
void *objc2_async_stream_take_popped_error(void);

void *objc2_async_stream_block_void(void *stream);
void *objc2_async_stream_block_i64(void *stream);
void *objc2_async_stream_block_id(void *stream);
void *objc2_async_stream_block_id_id(void *stream);

void *objc2_async_stream_retain_handle(void *stream);
void objc2_async_stream_release_handle(void *raw_handle);
void objc2_async_stream_push_handle(void *raw_handle, int64_t i0, int64_t i1,
                                     void *obj0, void *obj1, void *err);
void objc2_async_stream_close_handle(void *raw_handle);

/*
 * NSFastEnumeration cursor (`FastEnumerator`). advance: 1 item, 0 done,
 * -1 mutation detected, -2 itemsPtr NULL, -3 ObjC exception (TLS).
 */
void *objc2_fast_enum_new(void *collection);
int32_t objc2_fast_enum_advance(void *e);
void *objc2_fast_enum_current(void *e);

/* Root classes (no superclass) with stock C IMPs (`RootImp`). */
void *objc2_root_class_allocate(void *name);
int32_t objc2_root_class_add_stock(void *cls, void *sel, int32_t which);
void *objc2_class_create_instance(void *cls);

/* Typed Ptr accessors, bulk ops, WeakRef, associated objects, dlopen/dlsym. */
int32_t objc2_ptr_read_u8(void *p, int64_t offset);
int32_t objc2_ptr_read_i8(void *p, int64_t offset);
int32_t objc2_ptr_read_u16(void *p, int64_t offset);
int32_t objc2_ptr_read_i16(void *p, int64_t offset);
int32_t objc2_ptr_read_u32(void *p, int64_t offset);
int32_t objc2_ptr_read_i32(void *p, int64_t offset);
int64_t objc2_ptr_read_u64(void *p, int64_t offset);
int64_t objc2_ptr_read_i64(void *p, int64_t offset);
double objc2_ptr_read_f32(void *p, int64_t offset);
double objc2_ptr_read_f64(void *p, int64_t offset);
void objc2_ptr_write_u8(void *p, int64_t offset, int32_t v);
void objc2_ptr_write_i8(void *p, int64_t offset, int32_t v);
void objc2_ptr_write_u16(void *p, int64_t offset, int32_t v);
void objc2_ptr_write_i16(void *p, int64_t offset, int32_t v);
void objc2_ptr_write_u32(void *p, int64_t offset, int32_t v);
void objc2_ptr_write_i32(void *p, int64_t offset, int32_t v);
void objc2_ptr_write_u64(void *p, int64_t offset, int64_t v);
void objc2_ptr_write_i64(void *p, int64_t offset, int64_t v);
void objc2_ptr_write_f32(void *p, int64_t offset, double v);
void objc2_ptr_write_f64(void *p, int64_t offset, double v);
void objc2_ptr_copy_from(void *dst, void *src, int32_t len);
void objc2_ptr_fill(void *dst, int32_t byte_val, int32_t len);
double objc2_ptr_read_f16(void *p, int64_t offset);
void objc2_ptr_write_f16(void *p, int64_t offset, double val);
void objc2_ptr_copy_bytes_from(void *dst, int64_t offset, void *src, int32_t len);

/* Native C-callback closure lifetime + Scoped GIL source helpers. */
void objc2_release_mbt_ptr(void *p);
void objc2_drain_deferred_releases(void);
void objc2_callback_box_acquire(void *box);
void objc2_callback_box_release(void *box);
void *objc2_nsdata_to_bytes(void *data_obj);

void *objc2_weak_new(void *wrapped);
void *objc2_weak_load(void *wp);

void objc2_set_associated_object(void *obj, void *key, void *value,
                                 int32_t policy);
void *objc2_get_associated_object(void *obj, void *key);
void objc2_remove_associated_objects(void *obj);
void *objc2_object_set_class(void *obj, void *cls);
void *objc2_on_dealloc(void *obj, void *box, void (*invoke)(void *));
void objc2_dealloc_observer_disarm(void *obs_wrapper);

int32_t objc2_load_framework(void *name);
void *objc2_dlopen(void *path);
void *objc2_dlsym(void *handle, void *name);
int32_t objc2_dlclose(void *handle);

void *objc2_c_argv_alloc(void *bytes_arr, int32_t count);
void objc2_c_argv_free(void *argv, int32_t count);

/* Class-level default ClassHost and per-instance lazy factory. */
void objc2_class_register_default(void *cls, void *host, int32_t overwrite);
void objc2_class_set_factory(void *cls, void *factory);
void objc2_class_bind_factory_ext(void *(*invoke_factory)(void *, void *));

/* Main-runloop CFRunLoopTimer & MainLoopWaker support, plus per-image ID. */
uint64_t objc2_image_id(void);
void *objc2_on_timeout(int32_t ms, int32_t once, void *box,
                       void (*invoke)(void *));
void objc2_timer_cancel(void *wrap_ptr);
int32_t objc2_timer_is_active(void *wrap_ptr);
void *objc2_main_loop_waker_new(void *box, void (*invoke)(void *));
void *objc2_main_loop_waker_raw_handle(void *wrap_ptr);
void *objc2_main_loop_waker_retain(void *raw_waker);
void objc2_main_loop_waker_release(void *raw_waker);
void objc2_main_loop_waker_wake_raw(void *raw_waker);
uint64_t objc2_main_loop_waker_wake_raw_addr(void);
uint64_t objc2_main_loop_waker_retain_u64(void *wrap_ptr);
void objc2_main_loop_waker_release_u64(uint64_t raw_waker_u64);
int64_t objc2_foreign_entry_count(void);
void objc2_foreign_entry_reset(void);
int64_t objc2_affinity_violation_count(void);
void objc2_affinity_violation_reset(void);
int64_t objc2_main_hop_count(void);
void objc2_main_hop_reset(void);
int32_t objc2_block_set_next_any_thread(int32_t enabled);
int32_t objc2_blk_is_any_thread(const void *blk);
void objc2_block_record_main_hop(void);
void objc2_block_record_main_hop_tag(const char *tag);
void *objc2_main_hop_report_utf8(void);
void objc2_block_record_affinity_violation(const char *tag);
int32_t objc2_set_affinity_abort(int32_t enabled);
void objc2_restore_affinity_abort(int32_t prev_raw);
int64_t objc2_any_thread_registry_len(void);
int64_t objc2_any_thread_registry_cap(void);
int32_t objc2_class_set_any_thread(void *cls);
int32_t objc2_class_is_any_thread_ext(void *cls);
int64_t objc2_deferred_release_pending(void);
uint64_t objc2_release_cf_batch_prepare(const uint64_t *ptrs, int32_t count);
uint64_t objc2_release_objc_batch_prepare(const uint64_t *ptrs, int32_t count);
void objc2_release_batch_submit(uint64_t batch_handle);
void objc2_main_loop_waker_wake(void *wrap_ptr);
int32_t objc2_main_loop_waker_is_active(void *wrap_ptr);
void objc2_main_loop_waker_close(void *wrap_ptr);
void *objc2_pty_fd_wrap(int32_t fd);
int32_t objc2_pty_fd_get(void *handle);
void objc2_pty_fd_close(void *handle);

/* Invocation pointer and packed-struct extensions. */
void *objc2_inv_arg_ptr(void *w, int32_t i);
void objc2_inv_arg_u64s(void *w, int32_t i, int64_t *out, int32_t n);
void objc2_inv_ret_doubles(void *w, double *vals, int32_t n);
void objc2_inv_ret_u64s(void *w, int64_t *vals, int32_t n);
void objc2_inv_ret_ptr(void *w, void *p);

/* Safe environment-flag and monotonic uptime helpers (avoids libc prototype
 * collisions with `<stdlib.h>` / `<time.h>` across Apple SDKs). */
int32_t objc2_env_nonempty(void *name);
uint64_t objc2_uptime_ns(void);
void *objc2_posix_nserror(int32_t errnum, void *ctx_bytes);
int32_t objc2_test_realtime_thread_probe(void);

/* Main-thread MPSC event queue public C ABI (callable from any thread without
 * holding the MoonBit GIL). External workers that outlive a call must retain
 * the raw handle with `objc2_mtq_retain` and release it with
 * `objc2_mtq_release` when done. */
void *objc2_mtq_retain(void *raw_q);
void objc2_mtq_release(void *raw_q);
int32_t objc2_mtq_push(void *raw_q, int32_t kind, int32_t arg1, int32_t arg2,
                       const char *utf8_or_null);

/* Heap fallback helpers for generated `const id *` array stubs (> 64 elems). */
void *objc2_id_array_alloc(int64_t n);
void objc2_id_array_free_ptr(void ***p);

#endif

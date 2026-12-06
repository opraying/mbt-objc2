/*
 * Shared objc_msgSend trampolines. One C function per ABI, not per
 * selector. Generated MoonBit calls these; long-tail signatures still
 * get a per-method stub from the translator.
 *
 * Instance helpers unwrap Object. Class-receiver helpers take id.
 * `id` returns go through objc2_wrap_returned. MoonBit never calls
 * objc_msgSend.
 *
 * Adding an ABI (port loop): implement objc2_msg_send_* here, wrap it in
 * send.mbt, then register the encode key in Objc2Tools/trampoline.mbt
 * send_name. Document the key in TRANSLATOR.md if it is a new *class*
 * of ABI (not just another 0-arg scalar).
 */

#include "runtime.h"

#include <stdlib.h>
#include <string.h>

#include <moonbit.h>
#import <objc/message.h>
#import <objc/runtime.h>

#if defined(__x86_64__)
#define OBJC2_SEND_STRET(RetTy, SendFnTy, r, op)                               \
  ((sizeof(RetTy) > 16) ? ((SendFnTy)objc_msgSend_stret)((r), (op))            \
                        : ((SendFnTy)objc_msgSend)((r), (op)))
#else
#define OBJC2_SEND_STRET(RetTy, SendFnTy, r, op)                               \
  ((SendFnTy)objc_msgSend)((r), (op))
#endif

#define OBJC2_SEND_ID_ERROR_FAMILY(family, slot, call_expr)                    \
  do {                                                                         \
    if ((family) == OBJC2_FAMILY_OTHER) {                                      \
      void *_got = (void *)OBJC2_CLAIM_ARV(call_expr);                         \
      objc2_stash_nserror_failed(_got == 0 ? (slot) : 0, _got == 0 ? 1 : 0);   \
      return objc2_wrap_claimed(_got);                                         \
    }                                                                          \
    void *_got = (void *)(call_expr);                                          \
    objc2_stash_nserror_failed(_got == 0 ? (slot) : 0, _got == 0 ? 1 : 0);     \
    return objc2_wrap_returned(_got, (family));                                \
  } while (0)

static inline int recv_obj(void *obj, void *sel, id *r, SEL *op) {
  *r = objc2_unwrap(obj);
  *op = (SEL)sel;
  return *r != nil && *op != NULL;
}

static inline int recv_obj_family(void *obj, void *sel, int32_t family, id *r,
                                  SEL *op) {
  /* No send without a selector: do not take the init retain (it would leak). */
  *r = (__builtin_expect(family == OBJC2_FAMILY_INIT, 0) && sel != NULL)
           ? (id)objc2_unwrap_init(obj)
           : (id)objc2_unwrap(obj);
  *op = (SEL)sel;
  return *r != nil && *op != NULL;
}

static inline int recv_cls(void *cls, void *sel, id *r, SEL *op) {
  *r = (id)cls;
  *op = (SEL)sel;
  return *r != nil && *op != NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_block(void *obj, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return NULL;
  }
  void *got = ((id(*)(id, SEL))objc_msgSend)(r, op);
  return objc2_wrap_block_returned(got);
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_block_class(void *cls, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  void *got = ((id(*)(id, SEL))objc_msgSend)(r, op);
  return objc2_wrap_block_returned(got);
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id(void *obj, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id))objc_msgSend)(r, op, objc2_unwrap(arg));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id(void *obj, void *sel, void *a, void *b) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, id))objc_msgSend)(r, op, objc2_unwrap(a),
                                           objc2_unwrap(b));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_id(void *obj, void *sel, void *a, void *b,
                                 void *c) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, id, id))objc_msgSend)(
      r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i64(void *obj, void *sel, int64_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, uint64_t))objc_msgSend)(r, op, (uint64_t)x);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i32(void *obj, void *sel, int32_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, int32_t))objc_msgSend)(r, op, x);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_bool(void *obj, void *sel, int32_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, BOOL))objc_msgSend)(r, op, x ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_i32_i32(void *obj, void *sel, int32_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  return ((int32_t (*)(id, SEL, int32_t))objc_msgSend)(r, op, x);
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_i32_id(void *obj, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  return ((int32_t (*)(id, SEL, id))objc_msgSend)(r, op, objc2_unwrap(arg));
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_i64_id(void *obj, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  return ((int64_t (*)(id, SEL, id))objc_msgSend)(r, op, objc2_unwrap(arg));
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_cls(void *obj, void *sel, void *cls) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL (*)(id, SEL, Class))objc_msgSend)(r, op, (Class)cls);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_sel(void *obj, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL (*)(id, SEL, SEL))objc_msgSend)(r, op, (SEL)arg);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_class(void *obj, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return NULL;
  }
  return ((id(*)(id, SEL))objc_msgSend)(r, op);
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_id_id(void *obj, void *sel, void *a, void *b,
                             int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id))objc_msgSend)(r, op, objc2_unwrap(a),
                                            objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_id_id_class(void *cls, void *sel, void *a, void *b,
                                   int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id))objc_msgSend)(r, op, objc2_unwrap(a),
                                            objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_i64_class(void *cls, void *sel, int64_t x,
                                 int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t))objc_msgSend)(r, op, x));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_i32_class(void *cls, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  return ((int32_t (*)(id, SEL))objc_msgSend)(r, op);
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_class(void *cls, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL))objc_msgSend)(r, op);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_f64_id(void *obj, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0.0;
  }
  return ((double (*)(id, SEL, id))objc_msgSend)(r, op,
                                                        objc2_unwrap(arg));
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_i64(void *obj, void *sel, int64_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL (*)(id, SEL, uint64_t))objc_msgSend)(r, op, (uint64_t)x);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_f64(void *obj, void *sel, double x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, double))objc_msgSend)(r, op, x);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_f32(void *obj, void *sel, double x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, float))objc_msgSend)(r, op, (float)x);
  }
  OBJC2_CATCH_VOID
}

/*
 * Class-receiver copies of the NSObject cluster. Every Apple class inherits
 * `+hash`, `+isSubclassOfClass:`, `+instancesRespondToSelector:`,
 * `+cancelPreviousPerformRequestsWithTarget:selector:object:`, … — without
 * these keys the translator emits one C stub per class.
 */

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_class(void *cls, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL (*)(id, SEL))objc_msgSend)(r, op);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_i64_class(void *cls, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  return ((int64_t (*)(id, SEL))objc_msgSend)(r, op);
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_cls_class(void *cls, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return ((Class(*)(id, SEL))objc_msgSend)(r, op);
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_sel_class(void *cls, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL (*)(id, SEL, SEL))objc_msgSend)(r, op, (SEL)arg);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_class(void *cls, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  BOOL result =
      ((BOOL (*)(id, SEL, id))objc_msgSend)(r, op, objc2_unwrap(arg));
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_cls_class(void *cls, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL (*)(id, SEL, Class))objc_msgSend)(r, op, (Class)arg);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_class(void *cls, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id))objc_msgSend)(r, op, objc2_unwrap(arg));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i64_class(void *cls, void *sel, int64_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, int64_t))objc_msgSend)(r, op, x);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_cls_class(void *cls, void *sel, void *arg) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, Class))objc_msgSend)(r, op, (Class)arg);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_class(void *cls, void *sel, void *a, void *b) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, id))objc_msgSend)(r, op, objc2_unwrap(a),
                                           objc2_unwrap(b));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_id_class(void *cls, void *sel, void *a, void *b,
                                       void *c) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, id, id))objc_msgSend)(
      r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_sel_id_class(void *cls, void *sel, void *a,
                                        void *b, void *c) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, SEL, id))objc_msgSend)(
      r, op, objc2_unwrap(a), (SEL)b, objc2_unwrap(c));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_sel_class(void *cls, void *sel, void *arg,
                                 int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, SEL))objc_msgSend)(r, op, (SEL)arg));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_id_i64_id_class(void *cls, void *sel, void *a,
                                       int64_t x, void *b, int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int64_t, id))objc_msgSend)(
                                 r, op, objc2_unwrap(a), x, objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_id_i64_id(void *obj, void *sel, void *a, int64_t x,
                                 void *b, int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int64_t, id))objc_msgSend)(
                                 r, op, objc2_unwrap(a), x, objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_i64(void *obj, void *sel, void *arg, int64_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(arg), x);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_i64_i64(void *obj, void *sel, void *arg, int64_t a,
                                   int64_t b) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, int64_t, int64_t))objc_msgSend)(
      r, op, objc2_unwrap(arg), a, b);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id(void *obj, void *sel, void *a, void *b) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL (*)(id, SEL, id, id))objc_msgSend)(
      r, op, objc2_unwrap(a), objc2_unwrap(b));
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_i64_i64(void *obj, void *sel, int64_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  return ((int64_t (*)(id, SEL, int64_t))objc_msgSend)(r, op, x);
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i64_i64(void *obj, void *sel, int64_t a, int64_t b) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, int64_t, int64_t))objc_msgSend)(r, op, a, b);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i64_i64_i64(void *obj, void *sel, int64_t a, int64_t b,
                                    int64_t c) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, int64_t, int64_t, int64_t))objc_msgSend)(r, op, a, b, c);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_bool(void *obj, void *sel, void *arg, int32_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, BOOL))objc_msgSend)(r, op, objc2_unwrap(arg),
                                             x ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_ptr(void *obj, void *sel, void *p) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, void *))objc_msgSend)(r, op, p);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_bool_class(void *cls, void *sel, int32_t x) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, BOOL))objc_msgSend)(r, op, x ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_f64_class(void *cls, void *sel, double x,
                                 int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, double))objc_msgSend)(r, op, x));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_f32_class(void *cls, void *sel, double x,
                                 int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, float))objc_msgSend)(r, op, (float)x));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_bool_class(void *cls, void *sel, int32_t x,
                                  int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, BOOL))objc_msgSend)(r, op, x ? YES : NO));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_f64_class(void *cls, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0.0;
  }
  return ((double (*)(id, SEL))objc_msgSend)(r, op);
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_f32_class(void *cls, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0.0;
  }
  return (double)((float (*)(id, SEL))objc_msgSend)(r, op);
  }
  OBJC2_CATCH_RET(0.0)
}

static void objc2_send_free_heap_cstr(char **p) {
  if (*p != NULL) {
    free(*p);
  }
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_bytes_class(void *cls, void *sel, void *bytes) {
  char stack_buf[128];
  char *heap_buf __attribute__((cleanup(objc2_send_free_heap_cstr))) = NULL;
  const char *cstr = NULL;
  if (bytes != NULL) {
    int32_t n = (int32_t)Moonbit_array_length((moonbit_bytes_t)bytes);
    if (n < (int32_t)sizeof(stack_buf)) {
      if (n > 0) {
        memcpy(stack_buf, bytes, (size_t)n);
      }
      stack_buf[n] = '\0';
      cstr = stack_buf;
    } else {
      heap_buf = (char *)malloc((size_t)n + 1);
      if (heap_buf == NULL) {
        return 0;
      }
      memcpy(heap_buf, bytes, (size_t)n);
      heap_buf[n] = '\0';
      cstr = heap_buf;
    }
  }
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  BOOL result =
      ((BOOL (*)(id, SEL, const char *))objc_msgSend)(r, op, cstr);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

/*
 * Homogeneous struct returns/args. MoonBit cannot carry a C struct, so
 * getters pick one field by index and setters / mixed methods take
 * flattened scalars that pack into objc2_d2 / objc2_q2 / … here.
 * d2/d4 are ARM64 HFAs (CGPoint/CGRect); d3/d6 use the larger-struct ABI.
 */

typedef struct {
  double f0;
  double f1;
  double f2;
} objc2_d3;

typedef struct {
  double f0;
  double f1;
  double f2;
  double f3;
  double f4;
  double f5;
} objc2_d6;

typedef struct {
  int64_t f0;
  int64_t f1;
  int64_t f2;
} objc2_q3;

MOONBIT_FFI_EXPORT
double objc2_msg_send_d2_field(void *obj, void *sel, int32_t i) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op) || i < 0 || i > 1) {
    return 0.0;
  }
  objc2_d2 s = ((objc2_d2(*)(id, SEL))objc_msgSend)(r, op);
  return i == 0 ? s.f0 : s.f1;
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_d3_field(void *obj, void *sel, int32_t i) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op) || i < 0 || i > 2) {
    return 0.0;
  }
  objc2_d3 s = OBJC2_SEND_STRET(objc2_d3, objc2_d3(*)(id, SEL), r, op);
  if (i == 0) {
    return s.f0;
  }
  if (i == 1) {
    return s.f1;
  }
  return s.f2;
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_d4_field(void *obj, void *sel, int32_t i) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op) || i < 0 || i > 3) {
    return 0.0;
  }
  objc2_d4 s = OBJC2_SEND_STRET(objc2_d4, objc2_d4(*)(id, SEL), r, op);
  if (i == 0) {
    return s.f0;
  }
  if (i == 1) {
    return s.f1;
  }
  if (i == 2) {
    return s.f2;
  }
  return s.f3;
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_d6_field(void *obj, void *sel, int32_t i) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op) || i < 0 || i > 5) {
    return 0.0;
  }
  objc2_d6 s = OBJC2_SEND_STRET(objc2_d6, objc2_d6(*)(id, SEL), r, op);
  if (i == 0) {
    return s.f0;
  }
  if (i == 1) {
    return s.f1;
  }
  if (i == 2) {
    return s.f2;
  }
  if (i == 3) {
    return s.f3;
  }
  if (i == 4) {
    return s.f4;
  }
  return s.f5;
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_q2_field(void *obj, void *sel, int32_t i) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op) || i < 0 || i > 1) {
    return 0;
  }
  objc2_q2 s = ((objc2_q2(*)(id, SEL))objc_msgSend)(r, op);
  return i == 0 ? s.f0 : s.f1;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_q3_field(void *obj, void *sel, int32_t i) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op) || i < 0 || i > 2) {
    return 0;
  }
  objc2_q3 s = OBJC2_SEND_STRET(objc2_q3, objc2_q3(*)(id, SEL), r, op);
  if (i == 0) {
    return s.f0;
  }
  if (i == 1) {
    return s.f1;
  }
  return s.f2;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_d2_pack(void *obj, void *sel) {
  objc2_set_lane_f64(1, 0.0);
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0.0;
  }
  objc2_d2 s = ((objc2_d2(*)(id, SEL))objc_msgSend)(r, op);
  objc2_set_lane_f64(1, s.f1);
  return s.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_d3_pack(void *obj, void *sel) {
  objc2_set_lane_f64(1, 0.0);
  objc2_set_lane_f64(2, 0.0);
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0.0;
  }
  objc2_d3 s = OBJC2_SEND_STRET(objc2_d3, objc2_d3(*)(id, SEL), r, op);
  objc2_set_lane_f64(1, s.f1);
  objc2_set_lane_f64(2, s.f2);
  return s.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_d4_pack(void *obj, void *sel) {
  objc2_set_lane_f64(1, 0.0);
  objc2_set_lane_f64(2, 0.0);
  objc2_set_lane_f64(3, 0.0);
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0.0;
  }
  objc2_d4 s = OBJC2_SEND_STRET(objc2_d4, objc2_d4(*)(id, SEL), r, op);
  objc2_set_lane_f64(1, s.f1);
  objc2_set_lane_f64(2, s.f2);
  objc2_set_lane_f64(3, s.f3);
  return s.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_d6_pack(void *obj, void *sel) {
  objc2_set_lane_f64(1, 0.0);
  objc2_set_lane_f64(2, 0.0);
  objc2_set_lane_f64(3, 0.0);
  objc2_set_lane_f64(4, 0.0);
  objc2_set_lane_f64(5, 0.0);
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0.0;
  }
  objc2_d6 s = OBJC2_SEND_STRET(objc2_d6, objc2_d6(*)(id, SEL), r, op);
  objc2_set_lane_f64(1, s.f1);
  objc2_set_lane_f64(2, s.f2);
  objc2_set_lane_f64(3, s.f3);
  objc2_set_lane_f64(4, s.f4);
  objc2_set_lane_f64(5, s.f5);
  return s.f0;
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_q2_pack(void *obj, void *sel) {
  objc2_set_lane_i64(1, 0);
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  objc2_q2 s = ((objc2_q2(*)(id, SEL))objc_msgSend)(r, op);
  objc2_set_lane_i64(1, s.f1);
  return s.f0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_q3_pack(void *obj, void *sel) {
  objc2_set_lane_i64(1, 0);
  objc2_set_lane_i64(2, 0);
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  objc2_q3 s = OBJC2_SEND_STRET(objc2_q3, objc2_q3(*)(id, SEL), r, op);
  objc2_set_lane_i64(1, s.f1);
  objc2_set_lane_i64(2, s.f2);
  return s.f0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_d2(void *obj, void *sel, double a, double b) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_d2 s;
  s.f0 = a;
  s.f1 = b;
  ((void (*)(id, SEL, objc2_d2))objc_msgSend)(r, op, s);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_d3(void *obj, void *sel, double a, double b, double c) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_d3 s;
  s.f0 = a;
  s.f1 = b;
  s.f2 = c;
  ((void (*)(id, SEL, objc2_d3))objc_msgSend)(r, op, s);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_d4(void *obj, void *sel, double a, double b, double c,
                           double d) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_d4 s;
  s.f0 = a;
  s.f1 = b;
  s.f2 = c;
  s.f3 = d;
  ((void (*)(id, SEL, objc2_d4))objc_msgSend)(r, op, s);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_d6(void *obj, void *sel, double a, double b, double c,
                           double d, double e, double f) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_d6 s;
  s.f0 = a;
  s.f1 = b;
  s.f2 = c;
  s.f3 = d;
  s.f4 = e;
  s.f5 = f;
  ((void (*)(id, SEL, objc2_d6))objc_msgSend)(r, op, s);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_q2(void *obj, void *sel, int64_t a, int64_t b) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_q2 s;
  s.f0 = a;
  s.f1 = b;
  ((void (*)(id, SEL, objc2_q2))objc_msgSend)(r, op, s);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_q3(void *obj, void *sel, int64_t a, int64_t b,
                           int64_t c) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_q3 s;
  s.f0 = a;
  s.f1 = b;
  s.f2 = c;
  ((void (*)(id, SEL, objc2_q3))objc_msgSend)(r, op, s);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_id_id_class(
    void *cls,
    void *sel,
    int64_t a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, id, id))objc_msgSend)(r, op, a, objc2_unwrap(b), objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64_class(
    void *cls,
    void *sel,
    void * a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_id_class(
    void *cls,
    void *sel,
    int64_t a,
    void * b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, id))objc_msgSend)(r, op, a, objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_id(
    void *obj,
    void *sel,
    int64_t a,
    void * b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, id))objc_msgSend)(r, op, a, objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i32(void *obj, void *sel, int32_t a, int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int32_t))objc_msgSend)(r, op, a));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i32_class(
    void *cls,
    void *sel,
    int32_t a,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int32_t))objc_msgSend)(r, op, a));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_i64_class(
    void *cls,
    void *sel,
    int64_t a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, int64_t))objc_msgSend)(r, op, a, b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_i64(
    void *obj,
    void *sel,
    int64_t a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, int64_t))objc_msgSend)(r, op, a, b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_i64_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    int64_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_f64_f64_class(
    void *cls,
    void *sel,
    double a,
    double b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, double, double))objc_msgSend)(r, op, a, b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_bool(
    void *obj,
    void *sel,
    void * a,
    int32_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, BOOL))objc_msgSend)(r, op, objc2_unwrap(a), b ? YES : NO));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_f64_f64(
    void *obj,
    void *sel,
    double a,
    double b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, double, double))objc_msgSend)(r, op, a, b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_f64(void *obj, void *sel, double a, int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, double))objc_msgSend)(r, op, a));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_id_f32(void *obj, void *sel, double a, int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, float))objc_msgSend)(r, op, (float)a));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_sel(void *obj, void *sel, void * a, int32_t family) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, SEL))objc_msgSend)(r, op, (SEL)a));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_sel_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, SEL, id))objc_msgSend)(r, op, (SEL)a, objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_sel_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, SEL, id, id))objc_msgSend)(r, op, (SEL)a, objc2_unwrap(b), objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_sel(void *obj, void *sel, void * a) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, SEL))objc_msgSend)(r, op, (SEL)a);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL (*)(id, SEL, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c));
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64_i64(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    int64_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int64_t, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), b, c));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void (*)(id, SEL, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    void * e,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d), objc2_unwrap(e)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    void * e)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d), objc2_unwrap(e));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_f64_class(
    void *cls,
    void *sel,
    int64_t a,
    double b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, double))objc_msgSend)(r, op, a, b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_cls_id_class(void *cls, void *sel, void * a) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return ((Class(*)(id, SEL, id))objc_msgSend)(r, op, objc2_unwrap(a));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_i64(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int64_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_i64(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int64_t c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_i32_id_class(
    void *cls,
    void *sel,
    int32_t a,
    void * b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL(*)(id, SEL, int32_t, id))objc_msgSend)(r, op, a, objc2_unwrap(b));
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i32_class(
    void *cls,
    void *sel,
    void * a,
    int32_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int32_t))objc_msgSend)(r, op, objc2_unwrap(a), b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_i64_id_class(void *cls, void *sel, void * a) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0;
  }
  return ((int64_t(*)(id, SEL, id))objc_msgSend)(r, op, objc2_unwrap(a));
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i64_id(
    void *obj,
    void *sel,
    int64_t a,
    void * b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, int64_t, id))objc_msgSend)(r, op, a, objc2_unwrap(b));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_i64_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  return ((int64_t(*)(id, SEL, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b));
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_sel(void *obj, void *sel) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return NULL;
  }
  return ((SEL(*)(id, SEL))objc_msgSend)(r, op);
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_f64_class(
    void *cls,
    void *sel,
    void * a,
    double b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, double))objc_msgSend)(r, op, objc2_unwrap(a), b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_id_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_sel_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, SEL))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), (SEL)c));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_i32(
    void *obj,
    void *sel,
    void * a,
    int32_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, int32_t))objc_msgSend)(r, op, objc2_unwrap(a), b);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_f64_id_class(void *cls, void *sel, void * a) {
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0.0;
  }
  return ((double(*)(id, SEL, id))objc_msgSend)(r, op, objc2_unwrap(a));
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_f64(
    void *obj,
    void *sel,
    void * a,
    double b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, double))objc_msgSend)(r, op, objc2_unwrap(a), b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_bool(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int32_t c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, id, BOOL))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_i64(
    void *obj,
    void *sel,
    void * a,
    int64_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL(*)(id, SEL, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), b);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_bool_class(
    void *cls,
    void *sel,
    void * a,
    int32_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, BOOL))objc_msgSend)(r, op, objc2_unwrap(a), b ? YES : NO));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i32_id_class(
    void *cls,
    void *sel,
    int32_t a,
    void * b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int32_t, id))objc_msgSend)(r, op, a, objc2_unwrap(b)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_f64(
    void *obj,
    void *sel,
    void * a,
    double b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, double))objc_msgSend)(r, op, objc2_unwrap(a), b);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_f64_i64_class(
    void *cls,
    void *sel,
    double a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, double, int64_t))objc_msgSend)(r, op, a, b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    void * e,
    void * f,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d), objc2_unwrap(e), objc2_unwrap(f)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_f64_id(
    void *obj,
    void *sel,
    double a,
    void * b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, double, id))objc_msgSend)(r, op, a, objc2_unwrap(b));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_f64_i64(
    void *obj,
    void *sel,
    int64_t a)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0.0;
  }
  return ((double(*)(id, SEL, int64_t))objc_msgSend)(r, op, a);
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_f64_id_i64_class(
    void *cls,
    void *sel,
    void * a,
    int64_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return 0.0;
  }
  return ((double(*)(id, SEL, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), b);
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_i64_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int64_t c,
    void * d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, int64_t, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c, objc2_unwrap(d)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_bool(
    void *obj,
    void *sel,
    int32_t a,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, BOOL))objc_msgSend)(r, op, a ? YES : NO));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_bool(
    void *obj,
    void *sel,
    void * a,
    int32_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL(*)(id, SEL, id, BOOL))objc_msgSend)(r, op, objc2_unwrap(a), b ? YES : NO);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_i64(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    int64_t d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), d));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_i64_id(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, int64_t, id))objc_msgSend)(r, op, objc2_unwrap(a), b, objc2_unwrap(c));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_f64_f64_f64_f64_class(
    void *cls,
    void *sel,
    double a,
    double b,
    double c,
    double d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, double, double, double, double))objc_msgSend)(r, op, a, b, c, d));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_id_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    void * e,
    void * f)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, id, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d), objc2_unwrap(e), objc2_unwrap(f));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_bool(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int32_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, BOOL))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c ? YES : NO));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i32_id(
    void *obj,
    void *sel,
    void * a,
    int32_t b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int32_t, id))objc_msgSend)(r, op, objc2_unwrap(a), b, objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64_i64_i64_i64(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    int64_t c,
    int64_t d,
    int64_t e,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int64_t, int64_t, int64_t, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), b, c, d, e));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id_i64(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int64_t c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL(*)(id, SEL, id, id, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_bool_id(
    void *obj,
    void *sel,
    int32_t a,
    void * b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, BOOL, id))objc_msgSend)(r, op, a ? YES : NO, objc2_unwrap(b));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_cstr_i64_class(
    void *cls,
    void *sel,
    void * a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  int32_t n = a ? (int32_t)Moonbit_array_length(a) : 0;
  char *cstr = (char *)malloc((size_t)n + 1);
  if (cstr == NULL) {
    return NULL;
  }
  if (n > 0) {
    memcpy(cstr, a, (size_t)n);
  }
  cstr[n] = '\0';
  if (family == OBJC2_FAMILY_OTHER) {
    id result = OBJC2_CLAIM_ARV(
        ((id(*)(id, SEL, const char *, int64_t))objc_msgSend)(r, op, cstr, b));
    free(cstr);
    return objc2_wrap_claimed(result);
  }
  id result = ((id(*)(id, SEL, const char *, int64_t))objc_msgSend)(r, op, cstr, b);
  free(cstr);
  return objc2_wrap_returned(result, family);
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i32_id(
    void *obj,
    void *sel,
    int32_t a,
    void * b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, int32_t, id))objc_msgSend)(r, op, a, objc2_unwrap(b));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_f64_f64_f64_class(
    void *cls,
    void *sel,
    double a,
    double b,
    double c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, double, double, double))objc_msgSend)(r, op, a, b, c));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
double objc2_msg_send_f64_f64(
    void *obj,
    void *sel,
    double a)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0.0;
  }
  return ((double(*)(id, SEL, double))objc_msgSend)(r, op, a);
  }
  OBJC2_CATCH_RET(0.0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64_i64_class(
    void *cls,
    void *sel,
    void * a,
    int64_t b,
    int64_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int64_t, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), b, c));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_id_id_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    void * e,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d), objc2_unwrap(e)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_f64_i64(
    void *obj,
    void *sel,
    double a,
    int64_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, double, int64_t))objc_msgSend)(r, op, a, b);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_cls(
    void *obj,
    void *sel,
    void * a)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, Class))objc_msgSend)(r, op, (Class)a);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_id_i64_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    int64_t e,
    void * f,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, id, int64_t, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d), e, objc2_unwrap(f)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_id_sel_ptr(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    void * e)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, id, id, SEL, void *))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), (SEL)d, e);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_i64_i64(
    void *obj,
    void *sel,
    int64_t a,
    int64_t b,
    int64_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, int64_t, int64_t))objc_msgSend)(r, op, a, b, c));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_id_id(
    void *obj,
    void *sel,
    int64_t a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, id, id))objc_msgSend)(r, op, a, objc2_unwrap(b), objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_i64_i64_i64_class(
    void *cls,
    void *sel,
    int64_t a,
    int64_t b,
    int64_t c,
    int64_t d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, int64_t, int64_t, int64_t))objc_msgSend)(r, op, a, b, c, d));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_bool_i64(
    void *obj,
    void *sel,
    int32_t a,
    int64_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, BOOL, int64_t))objc_msgSend)(r, op, a ? YES : NO, b);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_id_sel_ptr(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, id, SEL, void *))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), (SEL)c, d);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_i32_i64(
    void *obj,
    void *sel,
    int64_t a)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  return ((int32_t(*)(id, SEL, int64_t))objc_msgSend)(r, op, a);
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_f64_f64(
    void *obj,
    void *sel,
    double a,
    double b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, double, double))objc_msgSend)(r, op, a, b);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_sel_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, SEL))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), (SEL)d));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_i64_i64_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    int64_t d,
    int64_t e,
    void * f,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, id, int64_t, int64_t, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), d, e, objc2_unwrap(f)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_ptr_i64_i64(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    int64_t c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, void *, int64_t, int64_t))objc_msgSend)(r, op, a, b, c);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_ptr_i64(
    void *obj,
    void *sel,
    void * a,
    int64_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, void *, int64_t))objc_msgSend)(r, op, a, b);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i64_bool(
    void *obj,
    void *sel,
    int64_t a,
    int32_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, int64_t, BOOL))objc_msgSend)(r, op, a, b ? YES : NO);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_sel_ptr(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, id, SEL, void *))objc_msgSend)(r, op, objc2_unwrap(a), (SEL)b, c);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_i64_id_id(
    void *obj,
    void *sel,
    int64_t a,
    void * b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  ((void(*)(id, SEL, int64_t, id, id))objc_msgSend)(r, op, a, objc2_unwrap(b), objc2_unwrap(c));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i32_i32(
    void *obj,
    void *sel,
    int32_t a,
    int32_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int32_t, int32_t))objc_msgSend)(r, op, a, b));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_cls(
    void *obj,
    void *sel,
    void * a,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, Class))objc_msgSend)(r, op, (Class)a));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64_i64_i64(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    int64_t c,
    int64_t d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, int64_t, int64_t, int64_t))objc_msgSend)(r, op, objc2_unwrap(a), b, c, d));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_i64_i64_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int64_t c,
    int64_t d,
    void * e,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, id, id, int64_t, int64_t, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c, d, objc2_unwrap(e)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_i64_id_class(
    void *cls,
    void *sel,
    int64_t a,
    int64_t b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, int64_t, int64_t, id))objc_msgSend)(r, op, a, b, objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id_id_id(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    void * d)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  BOOL result = ((BOOL(*)(id, SEL, id, id, id, id))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), objc2_unwrap(d));
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_d2(
    void *obj,
    void *sel,
    double a,
    double b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  objc2_d2 s0;
  s0.f0 = a;
  s0.f1 = b;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_d2))objc_msgSend)(r, op, s0));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_q2(
    void *obj,
    void *sel,
    int64_t a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  objc2_q2 s0;
  s0.f0 = a;
  s0.f1 = b;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_q2))objc_msgSend)(r, op, s0));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_d4(
    void *obj,
    void *sel,
    double a,
    double b,
    double c,
    double d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  objc2_d4 s0;
  s0.f0 = a;
  s0.f1 = b;
  s0.f2 = c;
  s0.f3 = d;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_d4))objc_msgSend)(r, op, s0));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_d4_id(
    void *obj,
    void *sel,
    double a,
    double b,
    double c,
    double d,
    void * e,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  objc2_d4 s0;
  s0.f0 = a;
  s0.f1 = b;
  s0.f2 = c;
  s0.f3 = d;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_d4, id))objc_msgSend)(r, op, s0, objc2_unwrap(e)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_d4_f64(
    void *obj,
    void *sel,
    double a,
    double b,
    double c,
    double d,
    double e,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  objc2_d4 s0;
  s0.f0 = a;
  s0.f1 = b;
  s0.f2 = c;
  s0.f3 = d;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_d4, double))objc_msgSend)(r, op, s0, e));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_q2(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    int64_t c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_q2 s0;
  s0.f0 = b;
  s0.f1 = c;
  ((void(*)(id, SEL, id, objc2_q2))objc_msgSend)(r, op, objc2_unwrap(a), s0);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_d4(
    void *obj,
    void *sel,
    void * a,
    double b,
    double c,
    double d,
    double e)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_d4 s0;
  s0.f0 = b;
  s0.f1 = c;
  s0.f2 = d;
  s0.f3 = e;
  ((void(*)(id, SEL, id, objc2_d4))objc_msgSend)(r, op, objc2_unwrap(a), s0);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_id_d2(
    void *obj,
    void *sel,
    void * a,
    double b,
    double c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_d2 s0;
  s0.f0 = b;
  s0.f1 = c;
  ((void(*)(id, SEL, id, objc2_d2))objc_msgSend)(r, op, objc2_unwrap(a), s0);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_f64_d2(
    void *obj,
    void *sel,
    double a,
    double b,
    double c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_d2 s0;
  s0.f0 = b;
  s0.f1 = c;
  ((void(*)(id, SEL, double, objc2_d2))objc_msgSend)(r, op, a, s0);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_d2_id(
    void *obj,
    void *sel,
    double a,
    double b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_d2 s0;
  s0.f0 = a;
  s0.f1 = b;
  ((void(*)(id, SEL, objc2_d2, id))objc_msgSend)(r, op, s0, objc2_unwrap(c));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_q2_id(
    void *obj,
    void *sel,
    int64_t a,
    int64_t b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return;
  }
  objc2_q2 s0;
  s0.f0 = a;
  s0.f1 = b;
  ((void(*)(id, SEL, objc2_q2, id))objc_msgSend)(r, op, s0, objc2_unwrap(c));
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_d2_class(
    void *cls,
    void *sel,
    double a,
    double b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  objc2_d2 s0;
  s0.f0 = a;
  s0.f1 = b;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_d2))objc_msgSend)(r, op, s0));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_d4_class(
    void *cls,
    void *sel,
    double a,
    double b,
    double c,
    double d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  objc2_d4 s0;
  s0.f0 = a;
  s0.f1 = b;
  s0.f2 = c;
  s0.f3 = d;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_d4))objc_msgSend)(r, op, s0));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_q2_class(
    void *cls,
    void *sel,
    int64_t a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  objc2_q2 s0;
  s0.f0 = a;
  s0.f1 = b;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_q2))objc_msgSend)(r, op, s0));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_d2_id_class(
    void *cls,
    void *sel,
    double a,
    double b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  objc2_d2 s0;
  s0.f0 = a;
  s0.f1 = b;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_d2, id))objc_msgSend)(r, op, s0, objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_d4_id_class(
    void *cls,
    void *sel,
    double a,
    double b,
    double c,
    double d,
    void * e,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  objc2_d4 s0;
  s0.f0 = a;
  s0.f1 = b;
  s0.f2 = c;
  s0.f3 = d;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_d4, id))objc_msgSend)(r, op, s0, objc2_unwrap(e)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_q2_id_class(
    void *cls,
    void *sel,
    int64_t a,
    int64_t b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return NULL;
  }
  objc2_q2 s0;
  s0.f0 = a;
  s0.f1 = b;
  return OBJC2_SEND_ID_FAMILY(family, ((id(*)(id, SEL, objc2_q2, id))objc_msgSend)(r, op, s0, objc2_unwrap(c)));
  }
  OBJC2_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
int64_t objc2_msg_send_i64_d2(
    void *obj,
    void *sel,
    double a,
    double b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  objc2_d2 s0;
  s0.f0 = a;
  s0.f1 = b;
  return ((int64_t(*)(id, SEL, objc2_d2))objc_msgSend)(r, op, s0);
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_i32_d2(
    void *obj,
    void *sel,
    double a,
    double b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  objc2_d2 s0;
  s0.f0 = a;
  s0.f1 = b;
  return ((int32_t(*)(id, SEL, objc2_d2))objc_msgSend)(r, op, s0);
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_d2(
    void *obj,
    void *sel,
    double a,
    double b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  objc2_d2 s0;
  s0.f0 = a;
  s0.f1 = b;
  BOOL result = ((BOOL(*)(id, SEL, objc2_d2))objc_msgSend)(r, op, s0);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_d4(
    void *obj,
    void *sel,
    double a,
    double b,
    double c,
    double d)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    return 0;
  }
  objc2_d4 s0;
  s0.f0 = a;
  s0.f1 = b;
  s0.f2 = c;
  s0.f3 = d;
  BOOL result = ((BOOL(*)(id, SEL, objc2_d4))objc_msgSend)(r, op, s0);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_RET(0)
}

MOONBIT_FFI_EXPORT
void objc2_msg_send_void_d4_class(
    void *cls,
    void *sel,
    double a,
    double b,
    double c,
    double d)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    return;
  }
  objc2_d4 s0;
  s0.f0 = a;
  s0.f1 = b;
  s0.f2 = c;
  s0.f3 = d;
  ((void(*)(id, SEL, objc2_d4))objc_msgSend)(r, op, s0);
  }
  OBJC2_CATCH_VOID
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_error(
    void *obj,
    void *sel)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, void **))objc_msgSend)(r, op, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_error(
    void *obj,
    void *sel,
    void * a)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id_error(
    void *obj,
    void *sel,
    void * a,
    void * b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id_id_error(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, id, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_i64_error(
    void *obj,
    void *sel,
    void * a,
    int64_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, int64_t, void **))objc_msgSend)(r, op, objc2_unwrap(a), b, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_bool_error(
    void *obj,
    void *sel,
    void * a,
    int32_t b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, BOOL, void **))objc_msgSend)(r, op, objc2_unwrap(a), b ? YES : NO, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_i64_error(
    void *obj,
    void *sel,
    int64_t a)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, int64_t, void **))objc_msgSend)(r, op, a, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_bool_error(
    void *obj,
    void *sel,
    int32_t a)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, BOOL, void **))objc_msgSend)(r, op, a ? YES : NO, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_bool_id_error(
    void *obj,
    void *sel,
    void * a,
    int32_t b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, BOOL, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), b ? YES : NO, objc2_unwrap(c), &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id_i64_error(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int64_t c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, id, int64_t, void **))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_bool_i64_error(
    void *obj,
    void *sel,
    void * a,
    int32_t b,
    int64_t c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, BOOL, int64_t, void **))objc_msgSend)(r, op, objc2_unwrap(a), b ? YES : NO, c, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_error_class(
    void *cls,
    void *sel)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, void **))objc_msgSend)(r, op, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_error_class(
    void *cls,
    void *sel,
    void * a)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id_error_class(
    void *cls,
    void *sel,
    void * a,
    void * b)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_object_error(
    void *obj,
    void *sel,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, void **))objc_msgSend)(r, op, &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_error(
    void *obj,
    void *sel,
    void * a,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_error(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, id, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_error(
    void *obj,
    void *sel,
    void * a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, id, id, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64_error(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, id, int64_t, void **))objc_msgSend)(r, op, objc2_unwrap(a), b, &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_error(
    void *obj,
    void *sel,
    int64_t a,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, int64_t, void **))objc_msgSend)(r, op, a, &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_cls_id_error(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, Class, id, void **))objc_msgSend)(r, op, (Class)a, objc2_unwrap(b), &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_i64_error(
    void *obj,
    void *sel,
    void * a,
    void * b,
    int64_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, id, id, int64_t, void **))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), c, &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_object_error_class(
    void *cls,
    void *sel,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, void **))objc_msgSend)(r, op, &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_error_class(
    void *cls,
    void *sel,
    void * a,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_error_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, id, id, void **))objc_msgSend)(r, op, objc2_unwrap(a), objc2_unwrap(b), &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64_error_class(
    void *cls,
    void *sel,
    void * a,
    int64_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, id, int64_t, void **))objc_msgSend)(r, op, objc2_unwrap(a), b, &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_id_id_error(
    void *obj,
    void *sel,
    int64_t a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, int64_t, id, id, void **))objc_msgSend)(
      r, op, a, objc2_unwrap(b), objc2_unwrap(c), &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_i64_id_bool_error(
    void *obj,
    void *sel,
    int64_t a,
    int64_t b,
    void * c,
    int32_t d,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, int64_t, int64_t, id, BOOL, void **))objc_msgSend)(
      r, op, a, b, objc2_unwrap(c), d ? YES : NO, &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_f64_error(
    void *obj,
    void *sel,
    int64_t a,
    double b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, int64_t, double, void **))objc_msgSend)(
      r, op, a, b, &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_bool_id_id_error(
    void *obj,
    void *sel,
    int32_t a,
    void * b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, BOOL, id, id, void **))objc_msgSend)(
      r, op, a ? YES : NO, objc2_unwrap(b), objc2_unwrap(c), &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_i64_id_error(
    void *obj,
    void *sel,
    void * a,
    int64_t b,
    void * c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_obj(obj, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, int64_t, id, void **))objc_msgSend)(
      r, op, objc2_unwrap(a), b, objc2_unwrap(c), &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
int32_t objc2_msg_send_bool_id_id_i64_error_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    int64_t c)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return 0;
  }
  void *slot = 0;
  BOOL result = ((BOOL(*)(id, SEL, id, id, int64_t, void **))objc_msgSend)(
      r, op, objc2_unwrap(a), objc2_unwrap(b), c, &slot);
  objc2_stash_nserror_failed(result ? 0 : slot, result ? 0 : 1);
  return result ? 1 : 0;
  }
  OBJC2_CATCH_ERR_RET(0)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_i64_i64_error_class(
    void *cls,
    void *sel,
    void * a,
    int64_t b,
    int64_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, id, int64_t, int64_t, void **))objc_msgSend)(
      r, op, objc2_unwrap(a), b, c, &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_bool_error_class(
    void *cls,
    void *sel,
    void * a,
    int32_t b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, id, BOOL, void **))objc_msgSend)(
      r, op, objc2_unwrap(a), b ? YES : NO, &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_cls_id_error_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, Class, id, void **))objc_msgSend)(
      r, op, (Class)a, objc2_unwrap(b), &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_cls_cls_id_error_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, Class, Class, id, void **))objc_msgSend)(
      r, op, (Class)a, (Class)b, objc2_unwrap(c), &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_id_error_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    void * c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, id, id, id, void **))objc_msgSend)(
      r, op, objc2_unwrap(a), objc2_unwrap(b), objc2_unwrap(c), &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_i64_error_class(
    void *cls,
    void *sel,
    int64_t a,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  OBJC2_SEND_ID_ERROR_FAMILY(family, slot, ((id(*)(id, SEL, int64_t, void **))objc_msgSend)(r, op, a, &slot));
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void * objc2_msg_send_id_id_id_i64_error_class(
    void *cls,
    void *sel,
    void * a,
    void * b,
    int64_t c,
    int32_t family)
{
  OBJC2_GIL_RELEASE_SCOPE; @try {
  id r;
  SEL op;
  if (!recv_cls(cls, sel, &r, &op)) {
    objc2_stash_nserror_failed(0, 1);
    return NULL;
  }
  void *slot = 0;
  void *got = ((id(*)(id, SEL, id, id, int64_t, void **))objc_msgSend)(
      r, op, objc2_unwrap(a), objc2_unwrap(b), c, &slot);
  objc2_stash_nserror_failed(got == 0 ? slot : 0, got == 0 ? 1 : 0);
  return objc2_wrap_returned(got, family);
  }
  OBJC2_CATCH_ERR_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_msg_send_str(void *obj, void *sel, int32_t family) {
  id r;
  SEL op;
  if (!recv_obj_family(obj, sel, family, &r, &op)) {
    return NULL;
  }
  id ns = nil;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      ns = ((id(*)(id, SEL))objc_msgSend)(r, op);
    }
    OBJC2_CATCH_RET(NULL)
  }
  if (ns == nil) {
    return NULL;
  }
  void *out = NULL;
  {
    /* Caller from MoonBit already restored the GIL above; HOLD_SCOPE is a
     * 2-instruction TLS depth bump when held and acquires only if called from
     * an unheld foreign context. */
    OBJC2_GIL_HOLD_SCOPE;
    @try {
      out = objc2_nsstring_copy_utf16_held((void *)ns);
    }
    @catch (id objc2_caught) {
      objc2_catch_store(objc2_caught);
      out = NULL;
    }
  }
  if (__builtin_expect((uint32_t)family < (uint32_t)OBJC2_FAMILY_OTHER, 0)) {
    OBJC2_GIL_LEAF_SCOPE;
    objc2_release_obj((void *)ns);
  }
  return out;
}

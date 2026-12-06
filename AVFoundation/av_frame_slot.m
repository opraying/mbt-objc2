/* Zero-GIL atomic latest-frame CVPixelBuffer / IOSurface slot for AVFoundation
 * (non-ARC).
 *
 * `AVCaptureVideoDataOutputSampleBufferDelegate`'s
 * `-captureOutput:didOutputSampleBuffer:fromConnection:` and
 * `-captureOutput:didDropSampleBuffer:fromConnection:` callbacks run on a
 * dedicated serial GCD video queue in pure C/ObjC without ever acquiring
 * `objc2_gil` or touching the MoonBit heap.
 *
 * The delegate class (`Objc2AVFrameSlotOutput_<image_id>`) is registered
 * dynamically via `dispatch_once` + `objc_allocateClassPair` for full
 * multi-image safety. Consumers poll `serial()` lock-free or attach an
 * optional `MainLoopWaker` via `bind_waker` to wake the main loop on each new
 * frame, then take a retained `+1` `CVPixelBuffer` or zero-copy backing
 * `IOSurface`.
 */

#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <TargetConditionals.h>
#include <dispatch/dispatch.h>
#include <moonbit.h>
#include <os/lock.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if !TARGET_OS_WATCH && __has_include(<CoreVideo/CoreVideo.h>) && \
    __has_include(<CoreFoundation/CoreFoundation.h>)
#define OBJC2_AV_HAS_CV 1
#import <CoreFoundation/CoreFoundation.h>
#import <CoreVideo/CoreVideo.h>
#else
#define OBJC2_AV_HAS_CV 0
#endif

#if OBJC2_AV_HAS_CV && __has_include(<IOSurface/IOSurfaceRef.h>)
#define OBJC2_AV_HAS_IOSURFACE 1
#import <IOSurface/IOSurfaceRef.h>
#else
#define OBJC2_AV_HAS_IOSURFACE 0
#endif

#if OBJC2_AV_HAS_CV && __has_include(<CoreMedia/CoreMedia.h>)
#define OBJC2_AV_HAS_CM 1
#import <CoreMedia/CoreMedia.h>
#else
#define OBJC2_AV_HAS_CM 0
#endif

typedef struct {
  _Atomic int32_t refs;
  _Atomic int32_t active;
  _Atomic uint64_t serial;
  _Atomic uint64_t dropped_frames;
  os_unfair_lock lock;
#if OBJC2_AV_HAS_CV
  CVPixelBufferRef latest;
#endif
  double pts_sec;
  void *waker_raw;
} objc2_av_frame_slot_inner_t;

typedef struct {
  objc2_av_frame_slot_inner_t *inner;
  uint64_t taken_serial;
  double taken_pts;
} objc2_av_frame_slot_handle_t;

static inline objc2_av_frame_slot_inner_t *objc2_av_slot_get(void *handle) {
  objc2_av_frame_slot_handle_t *h = (objc2_av_frame_slot_handle_t *)handle;
  return h != NULL ? h->inner : NULL;
}

static void objc2_av_slot_inner_retain(objc2_av_frame_slot_inner_t *inner) {
  if (inner != NULL) {
    atomic_fetch_add_explicit(&inner->refs, 1, memory_order_relaxed);
  }
}

static void objc2_av_slot_inner_release(objc2_av_frame_slot_inner_t *inner) {
  if (inner == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&inner->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
#if OBJC2_AV_HAS_CV
  if (inner->latest != NULL) {
    CVPixelBufferRelease(inner->latest);
    inner->latest = NULL;
  }
#endif
  if (inner->waker_raw != NULL) {
    objc2_main_loop_waker_release(inner->waker_raw);
    inner->waker_raw = NULL;
  }
  free(inner);
}

static void objc2_av_slot_clear_inner(objc2_av_frame_slot_inner_t *inner,
                                      int clear_waker) {
  if (inner == NULL) {
    return;
  }
#if OBJC2_AV_HAS_CV
  CVPixelBufferRef old_pb = NULL;
#endif
  void *old_waker = NULL;
  os_unfair_lock_lock(&inner->lock);
#if OBJC2_AV_HAS_CV
  old_pb = inner->latest;
  inner->latest = NULL;
#endif
  if (clear_waker) {
    old_waker = inner->waker_raw;
    inner->waker_raw = NULL;
  }
  os_unfair_lock_unlock(&inner->lock);
#if OBJC2_AV_HAS_CV
  if (old_pb != NULL) {
    CVPixelBufferRelease(old_pb);
  }
#endif
  if (old_waker != NULL) {
    objc2_main_loop_waker_release(old_waker);
  }
}

#if OBJC2_AV_HAS_CV
static uint64_t objc2_av_slot_store_pixel_buffer(
    objc2_av_frame_slot_inner_t *inner, CVPixelBufferRef pb, double pts_sec) {
  if (inner == NULL || pb == NULL) {
    return 0u;
  }
  if (atomic_load_explicit(&inner->active, memory_order_acquire) == 0) {
    return 0u;
  }
  CVPixelBufferRetain(pb);
  void *waker_to_ping = NULL;
  os_unfair_lock_lock(&inner->lock);
  if (atomic_load_explicit(&inner->active, memory_order_acquire) == 0) {
    os_unfair_lock_unlock(&inner->lock);
    CVPixelBufferRelease(pb);
    return 0u;
  }
  CVPixelBufferRef old = inner->latest;
  inner->latest = pb;
  inner->pts_sec = pts_sec;
  uint64_t next =
      atomic_load_explicit(&inner->serial, memory_order_relaxed) + 1u;
  atomic_store_explicit(&inner->serial, next, memory_order_release);
  if (inner->waker_raw != NULL) {
    waker_to_ping = objc2_main_loop_waker_retain(inner->waker_raw);
  }
  os_unfair_lock_unlock(&inner->lock);
  if (old != NULL) {
    CVPixelBufferRelease(old);
  }
  if (waker_to_ping != NULL) {
    objc2_main_loop_waker_wake_raw(waker_to_ping);
    objc2_main_loop_waker_release(waker_to_ping);
  }
  return next;
}
#endif

static void objc2_av_frame_slot_finalize(void *p) {
  objc2_av_frame_slot_handle_t *h = (objc2_av_frame_slot_handle_t *)p;
  if (h == NULL || h->inner == NULL) {
    return;
  }
  objc2_av_frame_slot_inner_t *inner = h->inner;
  h->inner = NULL;
  /* Never release MoonBit GIL inside a GC finalizer. */
  atomic_store_explicit(&inner->active, 0, memory_order_release);
  objc2_av_slot_clear_inner(inner, 1);
  objc2_av_slot_inner_release(inner);
}

#if OBJC2_AV_HAS_CM
static Class objc2_av_output_cls = Nil;
static ptrdiff_t objc2_av_output_slot_off = 0;

static void objc2_av_output_did_output(id self, SEL _cmd, id output,
                                       CMSampleBufferRef sampleBuffer,
                                       id connection) {
  (void)_cmd;
  (void)output;
  (void)connection;
  if (sampleBuffer == NULL || !CMSampleBufferIsValid(sampleBuffer)) {
    return;
  }
  objc2_av_frame_slot_inner_t *inner = *(objc2_av_frame_slot_inner_t **)(
      (char *)(void *)self + objc2_av_output_slot_off);
  if (inner == NULL ||
      atomic_load_explicit(&inner->active, memory_order_acquire) == 0) {
    return;
  }
  CVImageBufferRef img = CMSampleBufferGetImageBuffer(sampleBuffer);
  if (img == NULL) {
    return;
  }
  CMTime pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
  double pts_sec = CMTIME_IS_NUMERIC(pts) ? CMTimeGetSeconds(pts) : 0.0;
  (void)objc2_av_slot_store_pixel_buffer(inner, img, pts_sec);
}

static void objc2_av_output_did_drop(id self, SEL _cmd, id output,
                                     CMSampleBufferRef sampleBuffer,
                                     id connection) {
  (void)_cmd;
  (void)output;
  (void)sampleBuffer;
  (void)connection;
  objc2_av_frame_slot_inner_t *inner = *(objc2_av_frame_slot_inner_t **)(
      (char *)(void *)self + objc2_av_output_slot_off);
  if (inner != NULL &&
      atomic_load_explicit(&inner->active, memory_order_acquire) != 0) {
    atomic_fetch_add_explicit(&inner->dropped_frames, 1u, memory_order_relaxed);
  }
}

static void objc2_av_output_dealloc(id self, SEL _cmd) {
  (void)_cmd;
  objc2_av_frame_slot_inner_t **slot_ptr = (objc2_av_frame_slot_inner_t **)(
      (char *)(void *)self + objc2_av_output_slot_off);
  objc2_av_frame_slot_inner_t *inner = *slot_ptr;
  *slot_ptr = NULL;
  objc2_av_slot_inner_release(inner);
  struct objc_super sup = {self, [NSObject class]};
  ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(
      &sup, sel_registerName("dealloc"));
}

static Class objc2_av_ensure_output_class(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    char name[96];
    snprintf(name, sizeof(name), "Objc2AVFrameSlotOutput_%llx",
             (unsigned long long)objc2_image_id());
    Class cls = objc_getClass(name);
    if (cls == Nil) {
      cls = objc_allocateClassPair([NSObject class], name, 0);
      if (cls != Nil) {
        class_addIvar(cls, "_slot", sizeof(void *),
                      (uint8_t)__builtin_ctzl(sizeof(void *)), "^v");
        Protocol *proto =
            objc_getProtocol("AVCaptureVideoDataOutputSampleBufferDelegate");
        if (proto != NULL) {
          class_addProtocol(cls, proto);
        }
        class_addMethod(
            cls,
            sel_registerName(
                "captureOutput:didOutputSampleBuffer:fromConnection:"),
            (IMP)objc2_av_output_did_output, "v@:@@@");
        class_addMethod(
            cls,
            sel_registerName(
                "captureOutput:didDropSampleBuffer:fromConnection:"),
            (IMP)objc2_av_output_did_drop, "v@:@@@");
        class_addMethod(cls, sel_registerName("dealloc"),
                        (IMP)objc2_av_output_dealloc, "v@:");
        objc_registerClassPair(cls);
      }
    }
    if (cls != Nil) {
      Ivar iv = class_getInstanceVariable(cls, "_slot");
      if (iv != NULL) {
        objc2_av_output_slot_off = ivar_getOffset(iv);
        objc2_av_output_cls = cls;
      }
    }
  });
  return objc2_av_output_cls;
}
#endif

MOONBIT_FFI_EXPORT
void *objc2_av_frame_slot_create(void) {
  objc2_av_frame_slot_handle_t *h =
      (objc2_av_frame_slot_handle_t *)moonbit_make_external_object(
          objc2_av_frame_slot_finalize, sizeof(objc2_av_frame_slot_handle_t));
  if (h == NULL) {
    return NULL;
  }
  h->inner = NULL;
  h->taken_serial = 0u;
  h->taken_pts = 0.0;

  objc2_av_frame_slot_inner_t *inner = (objc2_av_frame_slot_inner_t *)calloc(
      1, sizeof(objc2_av_frame_slot_inner_t));
  if (inner == NULL) {
    moonbit_decref(h);
    return NULL;
  }
  atomic_init(&inner->refs, 1);
  atomic_init(&inner->active, 1);
  atomic_init(&inner->serial, 0u);
  atomic_init(&inner->dropped_frames, 0u);
  inner->lock = OS_UNFAIR_LOCK_INIT;
#if OBJC2_AV_HAS_CV
  inner->latest = NULL;
#endif
  inner->pts_sec = 0.0;
  inner->waker_raw = NULL;
  h->inner = inner;
  return (void *)h;
}

MOONBIT_FFI_EXPORT
uint64_t objc2_av_frame_slot_serial(void *handle) {
  objc2_av_frame_slot_inner_t *inner = objc2_av_slot_get(handle);
  if (inner == NULL) {
    return 0u;
  }
  return atomic_load_explicit(&inner->serial, memory_order_acquire);
}

MOONBIT_FFI_EXPORT
uint64_t objc2_av_frame_slot_dropped_frames(void *handle) {
  objc2_av_frame_slot_inner_t *inner = objc2_av_slot_get(handle);
  if (inner == NULL) {
    return 0u;
  }
  return atomic_load_explicit(&inner->dropped_frames, memory_order_acquire);
}

MOONBIT_FFI_EXPORT
double objc2_av_frame_slot_last_pts_sec(void *handle) {
  objc2_av_frame_slot_inner_t *inner = objc2_av_slot_get(handle);
  if (inner == NULL) {
    return 0.0;
  }
  os_unfair_lock_lock(&inner->lock);
  double pts = inner->pts_sec;
  os_unfair_lock_unlock(&inner->lock);
  return pts;
}

MOONBIT_FFI_EXPORT
uint64_t objc2_av_frame_slot_taken_serial(void *handle) {
  objc2_av_frame_slot_handle_t *h = (objc2_av_frame_slot_handle_t *)handle;
  return h != NULL ? h->taken_serial : 0u;
}

MOONBIT_FFI_EXPORT
double objc2_av_frame_slot_taken_pts(void *handle) {
  objc2_av_frame_slot_handle_t *h = (objc2_av_frame_slot_handle_t *)handle;
  return h != NULL ? h->taken_pts : 0.0;
}

MOONBIT_FFI_EXPORT
void objc2_av_frame_slot_clear(void *handle) {
  objc2_av_slot_clear_inner(objc2_av_slot_get(handle), 0);
}

MOONBIT_FFI_EXPORT
void objc2_av_frame_slot_invalidate(void *handle) {
  objc2_av_frame_slot_inner_t *inner = objc2_av_slot_get(handle);
  if (inner == NULL) {
    return;
  }
  atomic_store_explicit(&inner->active, 0, memory_order_release);
  objc2_av_slot_clear_inner(inner, 1);
}

MOONBIT_FFI_EXPORT
void objc2_av_frame_slot_bind_waker(void *handle, void *raw_waker) {
  objc2_av_frame_slot_inner_t *inner = objc2_av_slot_get(handle);
  if (inner == NULL) {
    return;
  }
  void *next_raw = NULL;
  if (raw_waker != NULL &&
      atomic_load_explicit(&inner->active, memory_order_acquire) != 0) {
    next_raw = objc2_main_loop_waker_retain(raw_waker);
  }
  os_unfair_lock_lock(&inner->lock);
  void *old_raw = inner->waker_raw;
  if (atomic_load_explicit(&inner->active, memory_order_acquire) != 0) {
    inner->waker_raw = next_raw;
    next_raw = NULL;
  } else {
    inner->waker_raw = NULL;
  }
  os_unfair_lock_unlock(&inner->lock);
  if (old_raw != NULL) {
    objc2_main_loop_waker_release(old_raw);
  }
  if (next_raw != NULL) {
    objc2_main_loop_waker_release(next_raw);
  }
}

MOONBIT_FFI_EXPORT
uint64_t objc2_av_frame_slot_push_pixel_buffer(void *handle, void *pb_ptr,
                                               double pts_sec) {
#if OBJC2_AV_HAS_CV
  return objc2_av_slot_store_pixel_buffer(objc2_av_slot_get(handle),
                                          (CVPixelBufferRef)pb_ptr, pts_sec);
#else
  (void)handle;
  (void)pb_ptr;
  (void)pts_sec;
  return 0u;
#endif
}

MOONBIT_FFI_EXPORT
void *objc2_av_frame_slot_take_pixel_buffer(void *handle, uint64_t last_serial,
                                            int32_t only_if_newer) {
  objc2_av_frame_slot_handle_t *h = (objc2_av_frame_slot_handle_t *)handle;
  if (h == NULL || h->inner == NULL) {
    return NULL;
  }
#if OBJC2_AV_HAS_CV
  objc2_av_frame_slot_inner_t *inner = h->inner;
  if (only_if_newer != 0) {
    uint64_t cur = atomic_load_explicit(&inner->serial, memory_order_acquire);
    if (cur == 0u || cur == last_serial) {
      return NULL;
    }
  }
  CVPixelBufferRef out = NULL;
  uint64_t ser = 0u;
  double pts = 0.0;
  os_unfair_lock_lock(&inner->lock);
  ser = atomic_load_explicit(&inner->serial, memory_order_relaxed);
  if (inner->latest != NULL &&
      (only_if_newer == 0 || (ser != 0u && ser != last_serial))) {
    out = inner->latest;
    CVPixelBufferRetain(out);
    pts = inner->pts_sec;
  }
  os_unfair_lock_unlock(&inner->lock);
  if (out != NULL) {
    h->taken_serial = ser;
    h->taken_pts = pts;
  }
  return (void *)out;
#else
  (void)last_serial;
  (void)only_if_newer;
  return NULL;
#endif
}

MOONBIT_FFI_EXPORT
void *objc2_av_frame_slot_take_iosurface(void *handle, uint64_t last_serial,
                                         int32_t only_if_newer) {
  objc2_av_frame_slot_handle_t *h = (objc2_av_frame_slot_handle_t *)handle;
  if (h == NULL || h->inner == NULL) {
    return NULL;
  }
#if OBJC2_AV_HAS_IOSURFACE
  objc2_av_frame_slot_inner_t *inner = h->inner;
  if (only_if_newer != 0) {
    uint64_t cur = atomic_load_explicit(&inner->serial, memory_order_acquire);
    if (cur == 0u || cur == last_serial) {
      return NULL;
    }
  }
  IOSurfaceRef out = NULL;
  uint64_t ser = 0u;
  double pts = 0.0;
  os_unfair_lock_lock(&inner->lock);
  ser = atomic_load_explicit(&inner->serial, memory_order_relaxed);
  if (inner->latest != NULL &&
      (only_if_newer == 0 || (ser != 0u && ser != last_serial))) {
    IOSurfaceRef surf = CVPixelBufferGetIOSurface(inner->latest);
    if (surf != NULL) {
      CFRetain(surf);
      out = surf;
      pts = inner->pts_sec;
    }
  }
  os_unfair_lock_unlock(&inner->lock);
  if (out != NULL) {
    h->taken_serial = ser;
    h->taken_pts = pts;
  }
  return (void *)out;
#else
  (void)last_serial;
  (void)only_if_newer;
  return NULL;
#endif
}

MOONBIT_FFI_EXPORT
void *objc2_av_frame_slot_make_delegate(void *handle) {
  objc2_av_frame_slot_inner_t *inner = objc2_av_slot_get(handle);
  if (inner == NULL ||
      atomic_load_explicit(&inner->active, memory_order_acquire) == 0) {
    return NULL;
  }
#if OBJC2_AV_HAS_CM
  Class cls = objc2_av_ensure_output_class();
  if (cls == Nil) {
    return NULL;
  }
  id obj = nil;
  @autoreleasepool {
    obj = [[cls alloc] init];
    if (obj != nil) {
      objc2_av_slot_inner_retain(inner);
      *(objc2_av_frame_slot_inner_t **)((char *)(void *)obj +
                                        objc2_av_output_slot_off) = inner;
    }
  }
  if (obj == nil) {
    return NULL;
  }
  return objc2_wrap_returned((void *)obj, OBJC2_FAMILY_ALLOC);
#else
  return NULL;
#endif
}

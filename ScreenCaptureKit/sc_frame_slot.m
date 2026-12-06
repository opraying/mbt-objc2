/* Zero-GIL atomic latest-frame IOSurface slot for ScreenCaptureKit (non-ARC).
 *
 * `SCStreamOutput`'s `-stream:didOutputSampleBuffer:ofType:` callback runs on a
 * dedicated serial GCD queue in pure C/ObjC without ever acquiring `objc2_gil`
 * or touching the MoonBit heap. It extracts the backing `IOSurfaceRef` from the
 * `CVPixelBufferRef` inside `CMSampleBufferRef`, retains it into an atomic
 * latest-frame slot guarded by `os_unfair_lock`, and releases the superseded
 * surface outside the lock.
 *
 * The consumer (typically main thread / CADisplayLink VSync) checks `serial`
 * lock-free and calls `take_latest` / `take_if_newer` to obtain a `+1`
 * `IOSurfaceRef` adopted into `CFRetained[IOSurface]` with zero pixel copies.
 */

#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <TargetConditionals.h>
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

#if __has_include(<IOSurface/IOSurfaceRef.h>) && __has_include(<CoreFoundation/CoreFoundation.h>)
#define OBJC2_SC_HAS_IOSURFACE 1
#import <CoreFoundation/CoreFoundation.h>
#import <IOSurface/IOSurfaceRef.h>
#else
#define OBJC2_SC_HAS_IOSURFACE 0
#endif

#if TARGET_OS_OSX && OBJC2_SC_HAS_IOSURFACE && \
    __has_include(<ScreenCaptureKit/ScreenCaptureKit.h>) && \
    __has_include(<CoreMedia/CoreMedia.h>) && \
    __has_include(<CoreVideo/CoreVideo.h>)
#define OBJC2_SC_HAS_KIT 1
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#else
#define OBJC2_SC_HAS_KIT 0
#endif

typedef struct {
  _Atomic int32_t refs;
  _Atomic int32_t active;
  _Atomic uint64_t serial;
  _Atomic int32_t stopped;
  _Atomic int64_t stop_error_code;
  os_unfair_lock lock;
#if OBJC2_SC_HAS_IOSURFACE
  IOSurfaceRef latest;
#endif
  double pts_sec;
} objc2_sc_frame_slot_inner_t;

typedef struct {
  objc2_sc_frame_slot_inner_t *inner;
  uint64_t taken_serial;
  double taken_pts;
} objc2_sc_frame_slot_handle_t;

static inline objc2_sc_frame_slot_inner_t *objc2_sc_slot_get(void *handle) {
  objc2_sc_frame_slot_handle_t *h = (objc2_sc_frame_slot_handle_t *)handle;
  return h != NULL ? h->inner : NULL;
}

#if OBJC2_SC_HAS_KIT
static void objc2_sc_slot_inner_retain(objc2_sc_frame_slot_inner_t *inner) {
  if (inner != NULL) {
    atomic_fetch_add_explicit(&inner->refs, 1, memory_order_relaxed);
  }
}
#endif

static void objc2_sc_slot_inner_release(objc2_sc_frame_slot_inner_t *inner) {
  if (inner == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&inner->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
#if OBJC2_SC_HAS_IOSURFACE
  if (inner->latest != NULL) {
    CFRelease(inner->latest);
    inner->latest = NULL;
  }
#endif
  free(inner);
}

static void objc2_sc_slot_clear_inner(objc2_sc_frame_slot_inner_t *inner) {
  if (inner == NULL) {
    return;
  }
#if OBJC2_SC_HAS_IOSURFACE
  os_unfair_lock_lock(&inner->lock);
  IOSurfaceRef old = inner->latest;
  inner->latest = NULL;
  os_unfair_lock_unlock(&inner->lock);
  if (old != NULL) {
    CFRelease(old);
  }
#endif
}

#if OBJC2_SC_HAS_IOSURFACE
static uint64_t objc2_sc_slot_store_iosurface(
    objc2_sc_frame_slot_inner_t *inner, IOSurfaceRef surf, double pts_sec) {
  if (inner == NULL || surf == NULL) {
    return 0u;
  }
  if (atomic_load_explicit(&inner->active, memory_order_acquire) == 0) {
    return 0u;
  }
  CFRetain(surf);
  os_unfair_lock_lock(&inner->lock);
  if (atomic_load_explicit(&inner->active, memory_order_acquire) == 0) {
    os_unfair_lock_unlock(&inner->lock);
    CFRelease(surf);
    return 0u;
  }
  IOSurfaceRef old = inner->latest;
  inner->latest = surf;
  inner->pts_sec = pts_sec;
  uint64_t next =
      atomic_load_explicit(&inner->serial, memory_order_relaxed) + 1u;
  atomic_store_explicit(&inner->serial, next, memory_order_release);
  os_unfair_lock_unlock(&inner->lock);
  if (old != NULL) {
    CFRelease(old);
  }
  return next;
}
#endif

static void objc2_sc_frame_slot_finalize(void *p) {
  objc2_sc_frame_slot_handle_t *h = (objc2_sc_frame_slot_handle_t *)p;
  if (h == NULL || h->inner == NULL) {
    return;
  }
  objc2_sc_frame_slot_inner_t *inner = h->inner;
  h->inner = NULL;
  /* Never release MoonBit GIL inside a GC finalizer. */
  atomic_store_explicit(&inner->active, 0, memory_order_release);
  objc2_sc_slot_clear_inner(inner);
  objc2_sc_slot_inner_release(inner);
}

#if OBJC2_SC_HAS_KIT
static Class objc2_sc_output_cls = Nil;
static ptrdiff_t objc2_sc_output_slot_off = 0;

static void objc2_sc_output_did_output(id self, SEL _cmd, id stream,
                                       CMSampleBufferRef sampleBuffer,
                                       NSInteger type) {
  (void)_cmd;
  (void)stream;
  if (type != (NSInteger)SCStreamOutputTypeScreen || sampleBuffer == NULL ||
      !CMSampleBufferIsValid(sampleBuffer)) {
    return;
  }
  objc2_sc_frame_slot_inner_t *inner = *(objc2_sc_frame_slot_inner_t **)(
      (char *)(void *)self + objc2_sc_output_slot_off);
  if (inner == NULL ||
      atomic_load_explicit(&inner->active, memory_order_acquire) == 0) {
    return;
  }
  CFArrayRef attachments =
      CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, false);
  if (attachments != NULL && CFArrayGetCount(attachments) > 0) {
    CFDictionaryRef dict =
        (CFDictionaryRef)CFArrayGetValueAtIndex(attachments, 0);
    if (dict != NULL && SCStreamFrameInfoStatus != nil) {
      CFTypeRef statusVal =
          CFDictionaryGetValue(dict, (const void *)SCStreamFrameInfoStatus);
      if (statusVal != NULL && CFGetTypeID(statusVal) == CFNumberGetTypeID()) {
        NSInteger status = 0;
        if (CFNumberGetValue((CFNumberRef)statusVal, kCFNumberNSIntegerType,
                             &status) &&
            status != (NSInteger)SCFrameStatusComplete) {
          return;
        }
      }
    }
  }
  CVImageBufferRef img = CMSampleBufferGetImageBuffer(sampleBuffer);
  if (img == NULL) {
    return;
  }
  IOSurfaceRef surf = CVPixelBufferGetIOSurface(img);
  if (surf == NULL) {
    return;
  }
  CMTime pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
  double pts_sec = CMTIME_IS_NUMERIC(pts) ? CMTimeGetSeconds(pts) : 0.0;
  (void)objc2_sc_slot_store_iosurface(inner, surf, pts_sec);
}

static void objc2_sc_output_did_stop(id self, SEL _cmd, id stream,
                                     NSError *error) {
  (void)_cmd;
  (void)stream;
  objc2_sc_frame_slot_inner_t *inner = *(objc2_sc_frame_slot_inner_t **)(
      (char *)(void *)self + objc2_sc_output_slot_off);
  if (inner == NULL) {
    return;
  }
  int64_t code = (error != nil) ? (int64_t)[error code] : 0;
  atomic_store_explicit(&inner->stop_error_code, code, memory_order_release);
  atomic_store_explicit(&inner->stopped, 1, memory_order_release);
}

static void objc2_sc_output_dealloc(id self, SEL _cmd) {
  (void)_cmd;
  objc2_sc_frame_slot_inner_t **slot_ptr = (objc2_sc_frame_slot_inner_t **)(
      (char *)(void *)self + objc2_sc_output_slot_off);
  objc2_sc_frame_slot_inner_t *inner = *slot_ptr;
  *slot_ptr = NULL;
  objc2_sc_slot_inner_release(inner);
  struct objc_super sup = {self, [NSObject class]};
  ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(
      &sup, sel_registerName("dealloc"));
}

static Class objc2_sc_ensure_output_class(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    char name[96];
    snprintf(name, sizeof(name), "Objc2SCFrameSlotOutput_%llx",
             (unsigned long long)objc2_image_id());
    Class cls = objc_getClass(name);
    if (cls == Nil) {
      cls = objc_allocateClassPair([NSObject class], name, 0);
      if (cls != Nil) {
        class_addIvar(cls, "_slot", sizeof(void *),
                      (uint8_t)__builtin_ctzl(sizeof(void *)), "^v");
        Protocol *outProto = objc_getProtocol("SCStreamOutput");
        if (outProto != NULL) {
          class_addProtocol(cls, outProto);
        }
        Protocol *delProto = objc_getProtocol("SCStreamDelegate");
        if (delProto != NULL) {
          class_addProtocol(cls, delProto);
        }
        class_addMethod(
            cls, sel_registerName("stream:didOutputSampleBuffer:ofType:"),
            (IMP)objc2_sc_output_did_output, "v@:@@q");
        class_addMethod(cls, sel_registerName("stream:didStopWithError:"),
                        (IMP)objc2_sc_output_did_stop, "v@:@@");
        class_addMethod(cls, sel_registerName("dealloc"),
                        (IMP)objc2_sc_output_dealloc, "v@:");
        objc_registerClassPair(cls);
      }
    }
    if (cls != Nil) {
      Ivar iv = class_getInstanceVariable(cls, "_slot");
      if (iv != NULL) {
        objc2_sc_output_slot_off = ivar_getOffset(iv);
        objc2_sc_output_cls = cls;
      }
    }
  });
  return objc2_sc_output_cls;
}
#endif

MOONBIT_FFI_EXPORT
void *objc2_sc_frame_slot_create(void) {
  objc2_sc_frame_slot_handle_t *h =
      (objc2_sc_frame_slot_handle_t *)moonbit_make_external_object(
          objc2_sc_frame_slot_finalize, sizeof(objc2_sc_frame_slot_handle_t));
  if (h == NULL) {
    return NULL;
  }
  h->inner = NULL;
  h->taken_serial = 0u;
  h->taken_pts = 0.0;

  objc2_sc_frame_slot_inner_t *inner = (objc2_sc_frame_slot_inner_t *)calloc(
      1, sizeof(objc2_sc_frame_slot_inner_t));
  if (inner == NULL) {
    moonbit_decref(h);
    return NULL;
  }
  atomic_init(&inner->refs, 1);
  atomic_init(&inner->active, 1);
  atomic_init(&inner->serial, 0u);
  atomic_init(&inner->stopped, 0);
  atomic_init(&inner->stop_error_code, 0);
  inner->lock = OS_UNFAIR_LOCK_INIT;
#if OBJC2_SC_HAS_IOSURFACE
  inner->latest = NULL;
#endif
  inner->pts_sec = 0.0;
  h->inner = inner;
  return (void *)h;
}

MOONBIT_FFI_EXPORT
uint64_t objc2_sc_frame_slot_serial(void *handle) {
  objc2_sc_frame_slot_inner_t *inner = objc2_sc_slot_get(handle);
  if (inner == NULL) {
    return 0u;
  }
  return atomic_load_explicit(&inner->serial, memory_order_acquire);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sc_frame_slot_stopped(void *handle) {
  objc2_sc_frame_slot_inner_t *inner = objc2_sc_slot_get(handle);
  if (inner == NULL) {
    return 1;
  }
  return atomic_load_explicit(&inner->stopped, memory_order_acquire) != 0 ? 1
                                                                          : 0;
}

MOONBIT_FFI_EXPORT
int64_t objc2_sc_frame_slot_stop_error_code(void *handle) {
  objc2_sc_frame_slot_inner_t *inner = objc2_sc_slot_get(handle);
  if (inner == NULL) {
    return 0;
  }
  return atomic_load_explicit(&inner->stop_error_code, memory_order_acquire);
}

MOONBIT_FFI_EXPORT
uint64_t objc2_sc_frame_slot_taken_serial(void *handle) {
  objc2_sc_frame_slot_handle_t *h = (objc2_sc_frame_slot_handle_t *)handle;
  return h != NULL ? h->taken_serial : 0u;
}

MOONBIT_FFI_EXPORT
double objc2_sc_frame_slot_taken_pts(void *handle) {
  objc2_sc_frame_slot_handle_t *h = (objc2_sc_frame_slot_handle_t *)handle;
  return h != NULL ? h->taken_pts : 0.0;
}

MOONBIT_FFI_EXPORT
void objc2_sc_frame_slot_clear(void *handle) {
  objc2_sc_slot_clear_inner(objc2_sc_slot_get(handle));
}

MOONBIT_FFI_EXPORT
void objc2_sc_frame_slot_invalidate(void *handle) {
  objc2_sc_frame_slot_inner_t *inner = objc2_sc_slot_get(handle);
  if (inner == NULL) {
    return;
  }
  atomic_store_explicit(&inner->active, 0, memory_order_release);
  objc2_sc_slot_clear_inner(inner);
}

MOONBIT_FFI_EXPORT
uint64_t objc2_sc_frame_slot_push_iosurface(void *handle, void *surf_ptr,
                                            double pts_sec) {
#if OBJC2_SC_HAS_IOSURFACE
  return objc2_sc_slot_store_iosurface(objc2_sc_slot_get(handle),
                                       (IOSurfaceRef)surf_ptr, pts_sec);
#else
  (void)handle;
  (void)surf_ptr;
  (void)pts_sec;
  return 0u;
#endif
}

MOONBIT_FFI_EXPORT
void *objc2_sc_frame_slot_take_latest(void *handle) {
#if OBJC2_SC_HAS_IOSURFACE
  objc2_sc_frame_slot_handle_t *h = (objc2_sc_frame_slot_handle_t *)handle;
  if (h == NULL || h->inner == NULL) {
    return NULL;
  }
  objc2_sc_frame_slot_inner_t *inner = h->inner;
  os_unfair_lock_lock(&inner->lock);
  IOSurfaceRef surf = inner->latest;
  uint64_t ser = 0u;
  double pts = 0.0;
  if (surf != NULL) {
    CFRetain(surf);
    ser = atomic_load_explicit(&inner->serial, memory_order_relaxed);
    pts = inner->pts_sec;
  }
  os_unfair_lock_unlock(&inner->lock);
  if (surf == NULL) {
    return NULL;
  }
  h->taken_serial = ser;
  h->taken_pts = pts;
  return (void *)surf;
#else
  (void)handle;
  return NULL;
#endif
}

MOONBIT_FFI_EXPORT
void *objc2_sc_frame_slot_take_if_newer(void *handle, uint64_t last_serial) {
#if OBJC2_SC_HAS_IOSURFACE
  objc2_sc_frame_slot_handle_t *h = (objc2_sc_frame_slot_handle_t *)handle;
  if (h == NULL || h->inner == NULL) {
    return NULL;
  }
  objc2_sc_frame_slot_inner_t *inner = h->inner;
  if (atomic_load_explicit(&inner->serial, memory_order_acquire) <=
      last_serial) {
    return NULL;
  }
  os_unfair_lock_lock(&inner->lock);
  uint64_t ser = atomic_load_explicit(&inner->serial, memory_order_relaxed);
  IOSurfaceRef surf = inner->latest;
  double pts = 0.0;
  if (surf != NULL && ser > last_serial) {
    CFRetain(surf);
    pts = inner->pts_sec;
  } else {
    surf = NULL;
  }
  os_unfair_lock_unlock(&inner->lock);
  if (surf == NULL) {
    return NULL;
  }
  h->taken_serial = ser;
  h->taken_pts = pts;
  return (void *)surf;
#else
  (void)handle;
  (void)last_serial;
  return NULL;
#endif
}

MOONBIT_FFI_EXPORT
void *objc2_sc_frame_slot_make_output(void *handle) {
#if OBJC2_SC_HAS_KIT
  objc2_sc_frame_slot_inner_t *inner = objc2_sc_slot_get(handle);
  if (inner == NULL) {
    return NULL;
  }
  Class cls = objc2_sc_ensure_output_class();
  if (cls == Nil) {
    return NULL;
  }
  id obj = [[cls alloc] init];
  if (obj == nil) {
    return NULL;
  }
  objc2_sc_slot_inner_retain(inner);
  *(objc2_sc_frame_slot_inner_t **)((char *)(void *)obj +
                                    objc2_sc_output_slot_off) = inner;
  return objc2_wrap_returned(obj, OBJC2_FAMILY_ALLOC);
#else
  (void)handle;
  return NULL;
#endif
}

MOONBIT_FFI_EXPORT
void *objc2_sc_sample_buffer_retain_iosurface(void *sample_buffer) {
#if OBJC2_SC_HAS_KIT
  if (sample_buffer == NULL) {
    return NULL;
  }
  CMSampleBufferRef sbuf = (CMSampleBufferRef)sample_buffer;
  if (!CMSampleBufferIsValid(sbuf)) {
    return NULL;
  }
  CVImageBufferRef img = CMSampleBufferGetImageBuffer(sbuf);
  if (img == NULL) {
    return NULL;
  }
  IOSurfaceRef surf = CVPixelBufferGetIOSurface(img);
  if (surf == NULL) {
    return NULL;
  }
  CFRetain(surf);
  return (void *)surf;
#else
  (void)sample_buffer;
  return NULL;
#endif
}

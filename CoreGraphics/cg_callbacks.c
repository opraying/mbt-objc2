#include <TargetConditionals.h>
#if defined(__ARM_NEON)
#include <arm_neon.h>
#endif
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

MOONBIT_FFI_EXPORT
void objc2_cg_copy_fixed_bytes(void *dst, void *src, int32_t len) {
  if (dst != NULL && src != NULL && len > 0) {
    memcpy(dst, src, (size_t)len);
  }
}

typedef struct {
  void *box;
  int64_t (*get_bytes)(void *box, void *dst, int64_t count);
  int64_t (*skip_forward)(void *box, int64_t count);
  void (*rewind)(void *box);
} objc2_cg_seq_info_t;

static size_t objc2_cg_seq_get_bytes(void *raw_info, void *buffer,
                                     size_t count) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_cg_seq_info_t *info = (objc2_cg_seq_info_t *)raw_info;
  if (info == NULL || info->box == NULL || info->get_bytes == NULL ||
      buffer == NULL || count == 0) {
    return 0;
  }
  void *box = info->box;
  moonbit_incref(box);
  int64_t got = info->get_bytes(box, buffer, (int64_t)count);
  moonbit_decref(box);
  if (got <= 0) {
    return 0;
  }
  if ((uint64_t)got > (uint64_t)count) {
    return count;
  }
  return (size_t)got;
}

static off_t objc2_cg_seq_skip_forward(void *raw_info, off_t count) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_cg_seq_info_t *info = (objc2_cg_seq_info_t *)raw_info;
  if (info == NULL || info->box == NULL || info->skip_forward == NULL) {
    return 0;
  }
  void *box = info->box;
  moonbit_incref(box);
  int64_t skipped = info->skip_forward(box, (int64_t)count);
  moonbit_decref(box);
  return (off_t)skipped;
}

static void objc2_cg_seq_rewind(void *raw_info) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_cg_seq_info_t *info = (objc2_cg_seq_info_t *)raw_info;
  if (info == NULL || info->box == NULL || info->rewind == NULL) {
    return;
  }
  void *box = info->box;
  moonbit_incref(box);
  info->rewind(box);
  moonbit_decref(box);
}

static void objc2_cg_seq_release_info(void *raw_info) {
  objc2_cg_seq_info_t *info = (objc2_cg_seq_info_t *)raw_info;
  if (info != NULL) {
    void *box = info->box;
    info->box = NULL;
    free(info);
    objc2_callback_box_release(box);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_cg_data_provider_sequential(
    void *box, int64_t (*get_bytes_fn)(void *, void *, int64_t),
    int64_t (*skip_forward_fn)(void *, int64_t), void (*rewind_fn)(void *),
    int32_t has_skip, int32_t has_rewind) {
  if (box == NULL || get_bytes_fn == NULL) {
    return NULL;
  }
  objc2_cg_seq_info_t *info =
      (objc2_cg_seq_info_t *)malloc(sizeof(objc2_cg_seq_info_t));
  if (info == NULL) {
    return NULL;
  }
  info->box = box;
  info->get_bytes = get_bytes_fn;
  info->skip_forward = has_skip ? skip_forward_fn : NULL;
  info->rewind = has_rewind ? rewind_fn : NULL;
  objc2_callback_box_acquire(box);

  CGDataProviderSequentialCallbacks cbs = {
      0,
      objc2_cg_seq_get_bytes,
      has_skip ? objc2_cg_seq_skip_forward : NULL,
      has_rewind ? objc2_cg_seq_rewind : NULL,
      objc2_cg_seq_release_info,
  };
  CGDataProviderRef dp = CGDataProviderCreateSequential(info, &cbs);
  if (dp == NULL) {
    objc2_cg_seq_release_info(info);
    return NULL;
  }
  return (void *)dp;
}

#if TARGET_OS_OSX
#include <dispatch/dispatch.h>
#include <pthread.h>

typedef struct {
  _Atomic int32_t refs;
  _Atomic int32_t active;
  pthread_mutex_t port_mu;
  CFMachPortRef port;
  CFMachPortRef teardown_port;
  void *teardown_box;
  _Atomic(void *) box;
  void *(*invoke)(void *box, void *proxy, uint32_t type, void *event);
} objc2_cg_event_tap_inner_t;

typedef struct {
  objc2_cg_event_tap_inner_t *inner;
} objc2_cg_event_tap_handle_t;

static int objc2_cg_event_tap_inner_try_retain(
    objc2_cg_event_tap_inner_t *inner) {
  if (inner == NULL) {
    return 0;
  }
  int32_t cur = atomic_load_explicit(&inner->refs, memory_order_acquire);
  while (cur > 0) {
    if (atomic_compare_exchange_weak_explicit(
            &inner->refs, &cur, cur + 1, memory_order_acq_rel,
            memory_order_acquire)) {
      return 1;
    }
  }
  return 0;
}

static void objc2_cg_event_tap_inner_release(
    objc2_cg_event_tap_inner_t *inner) {
  if (inner == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&inner->refs, 1, memory_order_acq_rel) == 1) {
    pthread_mutex_destroy(&inner->port_mu);
    free(inner);
  }
}

static void objc2_cg_event_tap_async_teardown(void *raw) {
  objc2_cg_event_tap_inner_t *inner = (objc2_cg_event_tap_inner_t *)raw;
  if (inner == NULL) {
    return;
  }
  CFMachPortRef port = inner->teardown_port;
  inner->teardown_port = NULL;
  void *box = inner->teardown_box;
  inner->teardown_box = NULL;
  if (port != NULL) {
    CGEventTapEnable(port, false);
    CFMachPortInvalidate(port);
    CFRelease(port);
  }
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
  objc2_cg_event_tap_inner_release(inner);
}

static void objc2_cg_event_tap_cleanup(objc2_cg_event_tap_inner_t *inner,
                                       int from_finalizer) {
  if (inner == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&inner->active, 0, memory_order_acq_rel) == 0) {
    return;
  }
  pthread_mutex_lock(&inner->port_mu);
  CFMachPortRef port = inner->port;
  inner->port = NULL;
  pthread_mutex_unlock(&inner->port_mu);
  void *box = atomic_exchange_explicit(&inner->box, NULL, memory_order_acq_rel);
  if (from_finalizer) {
    inner->teardown_port = port;
    inner->teardown_box = box;
    dispatch_async_f(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), inner,
                     objc2_cg_event_tap_async_teardown);
    return;
  }
  if (port != NULL) {
    OBJC2_GIL_RELEASE_SCOPE;
    CGEventTapEnable(port, false);
    CFMachPortInvalidate(port);
    CFRelease(port);
  }
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
  objc2_cg_event_tap_inner_release(inner);
}

static void objc2_cg_event_tap_finalize(void *p) {
  objc2_cg_event_tap_handle_t *h = (objc2_cg_event_tap_handle_t *)p;
  if (h != NULL && h->inner != NULL) {
    objc2_cg_event_tap_inner_t *inner = h->inner;
    h->inner = NULL;
    objc2_cg_event_tap_cleanup(inner, 1);
    objc2_cg_event_tap_inner_release(inner);
  }
}

static CGEventRef objc2_cg_event_tap_cb(CGEventTapProxy proxy,
                                        CGEventType type, CGEventRef event,
                                        void *userInfo) {
  objc2_cg_event_tap_inner_t *inner = (objc2_cg_event_tap_inner_t *)userInfo;
  if (!objc2_cg_event_tap_inner_try_retain(inner)) {
    return event;
  }
  CGEventRef ret = event;
  if (atomic_load_explicit(&inner->active, memory_order_acquire) != 0) {
    OBJC2_GIL_HOLD_SCOPE;
    if (atomic_load_explicit(&inner->active, memory_order_acquire) != 0) {
      void *box = atomic_load_explicit(&inner->box, memory_order_acquire);
      if (box != NULL && inner->invoke != NULL) {
        moonbit_incref(box);
        ret = (CGEventRef)inner->invoke(box, (void *)proxy, (uint32_t)type,
                                        (void *)event);
        moonbit_decref(box);
      }
    }
  }
  objc2_cg_event_tap_inner_release(inner);
  return ret;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_event_tap_create_with_handler(
    int32_t tap, int32_t place, int32_t options, int64_t events_of_interest,
    void *box, void *(*invoke)(void *, void *, uint32_t, void *)) {
  if (box == NULL || invoke == NULL) {
    return NULL;
  }
  objc2_cg_event_tap_handle_t *h =
      (objc2_cg_event_tap_handle_t *)moonbit_make_external_object(
          objc2_cg_event_tap_finalize, sizeof(objc2_cg_event_tap_handle_t));
  if (h == NULL) {
    return NULL;
  }
  h->inner = NULL;

  objc2_cg_event_tap_inner_t *inner = (objc2_cg_event_tap_inner_t *)calloc(
      1, sizeof(objc2_cg_event_tap_inner_t));
  if (inner == NULL) {
    moonbit_decref(h);
    return NULL;
  }
  pthread_mutex_init(&inner->port_mu, NULL);
  /* 1 ref for GC handle + 1 ref for active tap registration. */
  atomic_init(&inner->refs, 2);
  atomic_init(&inner->active, 1);
  atomic_init(&inner->box, box);
  inner->invoke = invoke;
  objc2_callback_box_acquire(box);

  CFMachPortRef port = NULL;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    port = CGEventTapCreate((CGEventTapLocation)tap,
                            (CGEventTapPlacement)place,
                            (CGEventTapOptions)options,
                            (CGEventMask)events_of_interest,
                            objc2_cg_event_tap_cb, inner);
  }
  if (port == NULL) {
    atomic_store_explicit(&inner->active, 0, memory_order_release);
    void *b = atomic_exchange_explicit(&inner->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    objc2_cg_event_tap_inner_release(inner);
    objc2_cg_event_tap_inner_release(inner);
    moonbit_decref(h);
    return NULL;
  }
  pthread_mutex_lock(&inner->port_mu);
  inner->port = port;
  pthread_mutex_unlock(&inner->port_mu);
  h->inner = inner;
  return (void *)h;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_event_tap_port(void *handle) {
  objc2_cg_event_tap_handle_t *h = (objc2_cg_event_tap_handle_t *)handle;
  if (h == NULL || h->inner == NULL) {
    return NULL;
  }
  objc2_cg_event_tap_inner_t *inner = h->inner;
  pthread_mutex_lock(&inner->port_mu);
  void *ret = inner->port != NULL ? (void *)CFRetain(inner->port) : NULL;
  pthread_mutex_unlock(&inner->port_mu);
  return ret;
}

MOONBIT_FFI_EXPORT
void objc2_cg_event_tap_cancel(void *handle) {
  objc2_cg_event_tap_handle_t *h = (objc2_cg_event_tap_handle_t *)handle;
  if (h != NULL && h->inner != NULL) {
    objc2_cg_event_tap_cleanup(h->inner, 0);
  }
}
#else
MOONBIT_FFI_EXPORT
void *objc2_cg_event_tap_create_with_handler(
    int32_t tap, int32_t place, int32_t options, int64_t events_of_interest,
    void *box, void *(*invoke)(void *, void *, uint32_t, void *)) {
  (void)tap;
  (void)place;
  (void)options;
  (void)events_of_interest;
  (void)box;
  (void)invoke;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_event_tap_port(void *handle) {
  (void)handle;
  return NULL;
}

MOONBIT_FFI_EXPORT
void objc2_cg_event_tap_cancel(void *handle) { (void)handle; }
#endif

static int objc2_cg_copy_rgba8_fast(CGImageRef image, size_t width,
                                    size_t height, int32_t premultiplied,
                                    int32_t use_srgb, uint8_t *dst) {
  if (CGImageGetBitsPerComponent(image) != 8 || CGImageGetDecode(image) != NULL) {
    return 0;
  }
  CGColorSpaceRef space = CGImageGetColorSpace(image);
  if (space == NULL) {
    return 0;
  }
  if (use_srgb) {
    CFStringRef name = CGColorSpaceGetName(space);
    if (name == NULL || CFStringCompare(name, kCGColorSpaceSRGB, 0) != kCFCompareEqualTo) {
      return 0;
    }
  }
  CGBitmapInfo info = CGImageGetBitmapInfo(image);
  if (info & kCGBitmapFloatComponents) {
    return 0;
  }
  CGBitmapInfo order = info & kCGBitmapByteOrderMask;
  if (order != kCGBitmapByteOrderDefault &&
      order != kCGBitmapByteOrder32Big &&
      order != kCGBitmapByteOrder32Little) {
    return 0;
  }
  CGImageAlphaInfo alpha = CGImageGetAlphaInfo(image);
  size_t bpp = CGImageGetBitsPerPixel(image);
  enum {
    FAST_NONE = 0,
    FAST_RGBA,
    FAST_RGBX,
    FAST_BGRA,
    FAST_BGRX,
    FAST_RGB,
    FAST_GRAY,
    FAST_GRAY_ALPHA
  } layout = FAST_NONE;
  switch (CGColorSpaceGetModel(space)) {
  case kCGColorSpaceModelRGB:
    if (order == kCGBitmapByteOrder32Little) {
      if (bpp == 32 &&
          ((!premultiplied && alpha == kCGImageAlphaFirst) ||
           (premultiplied && alpha == kCGImageAlphaPremultipliedFirst))) {
        layout = FAST_BGRA;
      } else if (bpp == 32 && alpha == kCGImageAlphaNoneSkipFirst) {
        layout = FAST_BGRX;
      }
    } else if (bpp == 32 &&
               ((!premultiplied && alpha == kCGImageAlphaLast) ||
                (premultiplied && alpha == kCGImageAlphaPremultipliedLast))) {
      layout = FAST_RGBA;
    } else if (bpp == 32 && alpha == kCGImageAlphaNoneSkipLast) {
      layout = FAST_RGBX;
    } else if (bpp == 24 && alpha == kCGImageAlphaNone) {
      layout = FAST_RGB;
    }
    break;
  case kCGColorSpaceModelMonochrome:
    if (order == kCGBitmapByteOrder32Little) {
      break;
    }
    if (bpp == 8 && alpha == kCGImageAlphaNone) {
      layout = FAST_GRAY;
    } else if (bpp == 16 && !premultiplied && alpha == kCGImageAlphaLast) {
      layout = FAST_GRAY_ALPHA;
    }
    break;
  default:
    break;
  }
  if (layout == FAST_NONE) {
    return 0;
  }
  CGDataProviderRef provider = CGImageGetDataProvider(image);
  CFDataRef data = provider != NULL ? CGDataProviderCopyData(provider) : NULL;
  if (data == NULL) {
    return 0;
  }
  size_t stride = CGImageGetBytesPerRow(image);
  size_t row_bytes = width * (bpp / 8);
  if (stride < row_bytes ||
      (size_t)CFDataGetLength(data) < stride * (height - 1) + row_bytes) {
    CFRelease(data);
    return 0;
  }
  const uint8_t *base = CFDataGetBytePtr(data);
  if (base == NULL) {
    CFRelease(data);
    return 0;
  }
  for (size_t y = 0; y < height; y++) {
    const uint8_t *s = base + y * stride;
    uint8_t *d = dst + y * width * 4;
    switch (layout) {
    case FAST_RGBA:
      memcpy(d, s, width * 4);
      break;
    case FAST_BGRA: {
      size_t x = 0;
#if defined(__ARM_NEON)
      for (; x + 16 <= width; x += 16) {
        uint8x16x4_t v = vld4q_u8(s + x * 4);
        uint8x16_t tmp = v.val[0];
        v.val[0] = v.val[2];
        v.val[2] = tmp;
        vst4q_u8(d + x * 4, v);
      }
#endif
      for (; x < width; x++) {
        const uint8_t *sp = s + x * 4;
        uint8_t *dp = d + x * 4;
        dp[0] = sp[2];
        dp[1] = sp[1];
        dp[2] = sp[0];
        dp[3] = sp[3];
      }
      break;
    }
    case FAST_BGRX:
      for (size_t x = 0; x < width; x++, s += 4, d += 4) {
        d[0] = s[2];
        d[1] = s[1];
        d[2] = s[0];
        d[3] = 255;
      }
      break;
    case FAST_RGBX:
      for (size_t x = 0; x < width; x++, s += 4, d += 4) {
        d[0] = s[0];
        d[1] = s[1];
        d[2] = s[2];
        d[3] = 255;
      }
      break;
    case FAST_RGB:
      for (size_t x = 0; x < width; x++, s += 3, d += 4) {
        d[0] = s[0];
        d[1] = s[1];
        d[2] = s[2];
        d[3] = 255;
      }
      break;
    case FAST_GRAY:
      for (size_t x = 0; x < width; x++, s += 1, d += 4) {
        d[0] = d[1] = d[2] = s[0];
        d[3] = 255;
      }
      break;
    case FAST_GRAY_ALPHA:
      for (size_t x = 0; x < width; x++, s += 2, d += 4) {
        d[0] = d[1] = d[2] = s[0];
        d[3] = s[1];
      }
      break;
    default:
      break;
    }
  }
  CFRelease(data);
  return 1;
}

static void objc2_cg_unpremultiply_rgba8(uint8_t *pixels, size_t count) {
  for (size_t i = 0; i < count; i++) {
    uint8_t *p = pixels + i * 4;
    uint8_t a = p[3];
    if (a == 0) {
      p[0] = 0;
      p[1] = 0;
      p[2] = 0;
    } else if (a < 255) {
      uint32_t r = ((uint32_t)p[0] * 255u + (uint32_t)(a / 2u)) / (uint32_t)a;
      uint32_t g = ((uint32_t)p[1] * 255u + (uint32_t)(a / 2u)) / (uint32_t)a;
      uint32_t b = ((uint32_t)p[2] * 255u + (uint32_t)(a / 2u)) / (uint32_t)a;
      p[0] = (uint8_t)(r > 255u ? 255u : r);
      p[1] = (uint8_t)(g > 255u ? 255u : g);
      p[2] = (uint8_t)(b > 255u ? 255u : b);
    }
  }
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_cg_image_to_rgba_bytes(CGImageRef image,
                                             int32_t target_w,
                                             int32_t target_h,
                                             int32_t premultiplied,
                                             int32_t use_srgb) {
  if (image == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  size_t src_w = CGImageGetWidth(image);
  size_t src_h = CGImageGetHeight(image);
  size_t w = target_w > 0 ? (size_t)target_w : src_w;
  size_t h = target_h > 0 ? (size_t)target_h : src_h;
  if (src_w == 0 || src_h == 0 || w == 0 || h == 0 || w > SIZE_MAX / 4u / h) {
    return moonbit_make_bytes(0, 0);
  }
  size_t total = w * h * 4u;
  if (total > (size_t)INT32_MAX) {
    return moonbit_make_bytes(0, 0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)total);
  if (out == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  uint8_t *out_ptr = (uint8_t *)out;
  int ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (w == src_w && h == src_h &&
        objc2_cg_copy_rgba8_fast(image, w, h, premultiplied, use_srgb,
                                 out_ptr)) {
      ok = 1;
    } else {
      CGColorSpaceRef space =
          use_srgb ? CGColorSpaceCreateWithName(kCGColorSpaceSRGB) : NULL;
      if (space == NULL) {
        space = CGColorSpaceCreateDeviceRGB();
      }
      if (space != NULL) {
        CGBitmapInfo info = (CGBitmapInfo)(kCGImageAlphaPremultipliedLast |
                                           kCGBitmapByteOrder32Big);
        CGContextRef ctx =
            CGBitmapContextCreate(out_ptr, w, h, 8, w * 4u, space, info);
        CGColorSpaceRelease(space);
        if (ctx != NULL) {
          CGContextSetBlendMode(ctx, kCGBlendModeCopy);
          CGContextSetInterpolationQuality(
              ctx, (w == src_w && h == src_h) ? kCGInterpolationNone
                                              : kCGInterpolationHigh);
          CGContextDrawImage(ctx, CGRectMake(0, 0, (CGFloat)w, (CGFloat)h),
                             image);
          CGContextRelease(ctx);
          if (!premultiplied) {
            objc2_cg_unpremultiply_rgba8(out_ptr, w * h);
          }
          ok = 1;
        }
      }
    }
  }
  if (!ok) {
    moonbit_decref(out);
    return moonbit_make_bytes(0, 0);
  }
  return out;
}

#include <TargetConditionals.h>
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
typedef struct {
  _Atomic int32_t active;
  CFMachPortRef port;
  void *box;
  void *(*invoke)(void *box, void *proxy, uint32_t type, void *event);
} objc2_cg_event_tap_t;

static void objc2_cg_event_tap_cleanup(objc2_cg_event_tap_t *t) {
  if (t == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&t->active, 0, memory_order_acq_rel) == 0) {
    return;
  }
  CFMachPortRef port = t->port;
  t->port = NULL;
  if (port != NULL) {
    OBJC2_GIL_RELEASE_SCOPE;
    CGEventTapEnable(port, false);
    CFMachPortInvalidate(port);
    CFRelease(port);
  }
  void *box = __atomic_exchange_n(&t->box, NULL, __ATOMIC_ACQ_REL);
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
}

static void objc2_cg_event_tap_finalize(void *p) {
  objc2_cg_event_tap_cleanup((objc2_cg_event_tap_t *)p);
}

static CGEventRef objc2_cg_event_tap_cb(CGEventTapProxy proxy,
                                        CGEventType type, CGEventRef event,
                                        void *userInfo) {
  objc2_cg_event_tap_t *t = (objc2_cg_event_tap_t *)userInfo;
  if (t == NULL ||
      atomic_load_explicit(&t->active, memory_order_acquire) == 0) {
    return event;
  }
  OBJC2_GIL_HOLD_SCOPE;
  if (atomic_load_explicit(&t->active, memory_order_acquire) == 0) {
    return event;
  }
  void *box = __atomic_load_n(&t->box, __ATOMIC_ACQUIRE);
  if (box == NULL || t->invoke == NULL) {
    return event;
  }
  moonbit_incref(box);
  void *ret = t->invoke(box, (void *)proxy, (uint32_t)type, (void *)event);
  moonbit_decref(box);
  return (CGEventRef)ret;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_event_tap_create_with_handler(
    int32_t tap, int32_t place, int32_t options, int64_t events_of_interest,
    void *box, void *(*invoke)(void *, void *, uint32_t, void *)) {
  if (box == NULL || invoke == NULL) {
    return NULL;
  }
  objc2_cg_event_tap_t *t = (objc2_cg_event_tap_t *)moonbit_make_external_object(
      objc2_cg_event_tap_finalize, sizeof(objc2_cg_event_tap_t));
  if (t == NULL) {
    return NULL;
  }
  atomic_init(&t->active, 1);
  t->port = NULL;
  t->box = box;
  t->invoke = invoke;
  objc2_callback_box_acquire(box);

  CFMachPortRef port = NULL;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    port = CGEventTapCreate((CGEventTapLocation)tap,
                            (CGEventTapPlacement)place,
                            (CGEventTapOptions)options,
                            (CGEventMask)events_of_interest,
                            objc2_cg_event_tap_cb, t);
  }
  if (port == NULL) {
    atomic_store_explicit(&t->active, 0, memory_order_release);
    void *b = __atomic_exchange_n(&t->box, NULL, __ATOMIC_ACQ_REL);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    moonbit_decref(t);
    return NULL;
  }
  CFRetain(port);
  t->port = port;
  return (void *)t;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_event_tap_port(void *handle) {
  objc2_cg_event_tap_t *t = (objc2_cg_event_tap_t *)handle;
  if (t == NULL || t->port == NULL) {
    return NULL;
  }
  return (void *)CFRetain(t->port);
}

MOONBIT_FFI_EXPORT
void objc2_cg_event_tap_cancel(void *handle) {
  objc2_cg_event_tap_cleanup((objc2_cg_event_tap_t *)handle);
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
  if (order != kCGBitmapByteOrderDefault && order != kCGBitmapByteOrder32Big) {
    return 0;
  }
  CGImageAlphaInfo alpha = CGImageGetAlphaInfo(image);
  size_t bpp = CGImageGetBitsPerPixel(image);
  enum {
    FAST_NONE = 0,
    FAST_RGBA,
    FAST_RGBX,
    FAST_RGB,
    FAST_GRAY,
    FAST_GRAY_ALPHA
  } layout = FAST_NONE;
  switch (CGColorSpaceGetModel(space)) {
  case kCGColorSpaceModelRGB:
    if (bpp == 32 &&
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
  for (size_t y = 0; y < height; y++) {
    const uint8_t *s = base + y * stride;
    uint8_t *d = dst + y * width * 4;
    switch (layout) {
    case FAST_RGBA:
      memcpy(d, s, width * 4);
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
      p[0] = (uint8_t)((p[0] * 255 + a / 2) / a);
      p[1] = (uint8_t)((p[1] * 255 + a / 2) / a);
      p[2] = (uint8_t)((p[2] * 255 + a / 2) / a);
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
  if (w == src_w && h == src_h &&
      objc2_cg_copy_rgba8_fast(image, w, h, premultiplied, use_srgb,
                               (uint8_t *)out)) {
    return out;
  }
  CGColorSpaceRef space = use_srgb ? CGColorSpaceCreateWithName(kCGColorSpaceSRGB) : NULL;
  if (space == NULL) {
    space = CGColorSpaceCreateDeviceRGB();
  }
  if (space == NULL) {
    moonbit_decref(out);
    return moonbit_make_bytes(0, 0);
  }
  CGBitmapInfo info =
      (CGBitmapInfo)(kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
  CGContextRef ctx = CGBitmapContextCreate(out, w, h, 8, w * 4u, space, info);
  CGColorSpaceRelease(space);
  if (ctx == NULL) {
    moonbit_decref(out);
    return moonbit_make_bytes(0, 0);
  }
  CGContextSetBlendMode(ctx, kCGBlendModeCopy);
  CGContextSetInterpolationQuality(
      ctx, (w == src_w && h == src_h) ? kCGInterpolationNone : kCGInterpolationHigh);
  CGContextDrawImage(ctx, CGRectMake(0, 0, (CGFloat)w, (CGFloat)h), image);
  CGContextRelease(ctx);
  if (!premultiplied) {
    objc2_cg_unpremultiply_rgba8((uint8_t *)out, w * h);
  }
  return out;
}

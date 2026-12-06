/*
 * Hand-written CoreVideo helpers. Generated Create stubs already keep
 * cacheOut / textureOut on the C stack. These helpers add defaults
 * (allocator, 32BGRA + IOSurface attrs, plane 0) and unwrap a Metal
 * Object receiver.
 *
 * Create/Copy CFTypeRefs are raw +1 pointers; do not wrap.
 * CVMetalTextureGetTexture is Cocoa +0; wrap OTHER.
 */

#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

/* watchOS has neither Metal nor IOSurface: same symbols, inert results. */
#if __has_include(<IOSurface/IOSurfaceRef.h>) && __has_include(<Metal/Metal.h>)

#import <CoreFoundation/CoreFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreVideo/CVMetalTextureCache.h>
#import <IOSurface/IOSurfaceRef.h> /* IOSurface.h is macOS-only */
#import <Metal/Metal.h>

MOONBIT_FFI_EXPORT
void *objc2_cv_default_metal_device(void) {
  id device = MTLCreateSystemDefaultDevice();
  return objc2_wrap_returned(device, OBJC2_FAMILY_COPY);
}

MOONBIT_FFI_EXPORT
void *objc2_cv_cache_create(void *metalDeviceObject) {
  id device = objc2_unwrap(metalDeviceObject);
  if (device == nil) {
    return NULL;
  }
  CVMetalTextureCacheRef cache = NULL;
  CVReturn status =
      CVMetalTextureCacheCreate(kCFAllocatorDefault, NULL, device, NULL, &cache);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)cache;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_create(int64_t width, int64_t height) {
  CFDictionaryRef empty = CFDictionaryCreate(
      kCFAllocatorDefault, NULL, NULL, 0, &kCFTypeDictionaryKeyCallBacks,
      &kCFTypeDictionaryValueCallBacks);
  if (empty == NULL) {
    return NULL;
  }
  const void *keys[] = {kCVPixelBufferIOSurfacePropertiesKey};
  const void *vals[] = {empty};
  CFDictionaryRef attrs = CFDictionaryCreate(
      kCFAllocatorDefault, keys, vals, 1, &kCFTypeDictionaryKeyCallBacks,
      &kCFTypeDictionaryValueCallBacks);
  CFRelease(empty);
  if (attrs == NULL) {
    return NULL;
  }
  CVPixelBufferRef pb = NULL;
  CVReturn status =
      CVPixelBufferCreate(kCFAllocatorDefault, (size_t)width, (size_t)height,
                          kCVPixelFormatType_32BGRA, attrs, &pb);
  CFRelease(attrs);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)pb;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_texture_from_image(void *cache, void *image, int64_t pixelFormat,
                                  int64_t width, int64_t height) {
  if (cache == NULL || image == NULL) {
    return NULL;
  }
  CVMetalTextureRef tex = NULL;
  CVReturn status = CVMetalTextureCacheCreateTextureFromImage(
      kCFAllocatorDefault, (CVMetalTextureCacheRef)cache,
      (CVImageBufferRef)image, NULL, (MTLPixelFormat)pixelFormat,
      (size_t)width, (size_t)height, 0, &tex);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)tex;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_texture_from_image_plane(void *cache, void *image,
                                        int64_t pixelFormat, int32_t width,
                                        int32_t height, int32_t planeIndex) {
  if (cache == NULL || image == NULL || width <= 0 || height <= 0 ||
      planeIndex < 0) {
    return NULL;
  }
  CVMetalTextureRef tex = NULL;
  CVReturn status = CVMetalTextureCacheCreateTextureFromImage(
      kCFAllocatorDefault, (CVMetalTextureCacheRef)cache,
      (CVImageBufferRef)image, NULL, (MTLPixelFormat)pixelFormat,
      (size_t)width, (size_t)height, (size_t)planeIndex, &tex);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)tex;
}

MOONBIT_FFI_EXPORT
void objc2_cv_cache_flush(void *cache) {
  if (cache != NULL) {
    CVMetalTextureCacheFlush((CVMetalTextureCacheRef)cache, 0);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_cv_metal_texture_get_texture(void *cvTex) {
  if (cvTex == NULL) {
    return NULL;
  }
  id tex = CVMetalTextureGetTexture((CVMetalTextureRef)cvTex);
  return objc2_wrap_returned(tex, OBJC2_FAMILY_OTHER);
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_get_iosurface(void *pb) {
  if (pb == NULL) {
    return NULL;
  }
  return (void *)CVPixelBufferGetIOSurface((CVPixelBufferRef)pb);
}

MOONBIT_FFI_EXPORT
int64_t objc2_cv_iosurface_width_of_plane(void *buffer, int64_t planeIndex) {
  if (buffer == NULL) {
    return 0;
  }
  return (int64_t)IOSurfaceGetWidthOfPlane((IOSurfaceRef)buffer,
                                           (size_t)planeIndex);
}

MOONBIT_FFI_EXPORT
int64_t objc2_cv_iosurface_height_of_plane(void *buffer, int64_t planeIndex) {
  if (buffer == NULL) {
    return 0;
  }
  return (int64_t)IOSurfaceGetHeightOfPlane((IOSurfaceRef)buffer,
                                            (size_t)planeIndex);
}

#else /* no Metal / IOSurface (watchOS) */

#import <CoreFoundation/CoreFoundation.h>
#import <CoreVideo/CoreVideo.h>

MOONBIT_FFI_EXPORT
void *objc2_cv_default_metal_device(void) {
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_cache_create(void *metalDeviceObject) {
  (void)metalDeviceObject;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_create(int64_t width, int64_t height) {
  CVPixelBufferRef pb = NULL;
  CVReturn status = CVPixelBufferCreate(kCFAllocatorDefault, (size_t)width,
                                        (size_t)height,
                                        kCVPixelFormatType_32BGRA, NULL, &pb);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)pb;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_texture_from_image(void *cache, void *image, int64_t pixelFormat,
                                  int64_t width, int64_t height) {
  (void)cache;
  (void)image;
  (void)pixelFormat;
  (void)width;
  (void)height;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_texture_from_image_plane(void *cache, void *image,
                                        int64_t pixelFormat, int32_t width,
                                        int32_t height, int32_t planeIndex) {
  (void)cache;
  (void)image;
  (void)pixelFormat;
  (void)width;
  (void)height;
  (void)planeIndex;
  return NULL;
}

MOONBIT_FFI_EXPORT
void objc2_cv_cache_flush(void *cache) {
  (void)cache;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_metal_texture_get_texture(void *cvTex) {
  (void)cvTex;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_get_iosurface(void *pb) {
  (void)pb;
  return NULL;
}

MOONBIT_FFI_EXPORT
int64_t objc2_cv_iosurface_width_of_plane(void *buffer, int64_t planeIndex) {
  (void)buffer;
  (void)planeIndex;
  return 0;
}

MOONBIT_FFI_EXPORT
int64_t objc2_cv_iosurface_height_of_plane(void *buffer, int64_t planeIndex) {
  (void)buffer;
  (void)planeIndex;
  return 0;
}

#endif

#import <CoreGraphics/CoreGraphics.h>
#include <stdint.h>
#include <string.h>

static void objc2_cv_release_mbt_bytes(void *releaseRefCon,
                                       const void *baseAddress) {
  (void)baseAddress;
  if (releaseRefCon != NULL) {
    objc2_release_mbt_ptr(releaseRefCon);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_create_fmt(int32_t width, int32_t height,
                                       uint32_t pixel_format) {
  if (width <= 0 || height <= 0) {
    return NULL;
  }
  CVPixelBufferRef pb = NULL;
#if __has_include(<IOSurface/IOSurfaceRef.h>) && __has_include(<Metal/Metal.h>)
  CFDictionaryRef empty = CFDictionaryCreate(
      kCFAllocatorDefault, NULL, NULL, 0, &kCFTypeDictionaryKeyCallBacks,
      &kCFTypeDictionaryValueCallBacks);
  if (empty == NULL) {
    return NULL;
  }
  const void *keys[2] = {
      kCVPixelBufferIOSurfacePropertiesKey,
      kCVPixelBufferMetalCompatibilityKey,
  };
  const void *vals[2] = {empty, kCFBooleanTrue};
  CFDictionaryRef attrs = CFDictionaryCreate(
      kCFAllocatorDefault, keys, vals, 2, &kCFTypeDictionaryKeyCallBacks,
      &kCFTypeDictionaryValueCallBacks);
  CFRelease(empty);
  if (attrs == NULL) {
    return NULL;
  }
  CVReturn status =
      CVPixelBufferCreate(kCFAllocatorDefault, (size_t)width, (size_t)height,
                          (OSType)pixel_format, attrs, &pb);
  CFRelease(attrs);
#else
  CVReturn status =
      CVPixelBufferCreate(kCFAllocatorDefault, (size_t)width, (size_t)height,
                          (OSType)pixel_format, NULL, &pb);
#endif
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)pb;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_create_from_bytes_zero_copy(
    int32_t width, int32_t height, moonbit_bytes_t bytes, uint32_t pixel_format,
    int32_t offset, int32_t bytes_per_row) {
  if (bytes == NULL || width <= 0 || height <= 0 || offset < 0) {
    return NULL;
  }
  int64_t bpr = bytes_per_row > 0 ? (int64_t)bytes_per_row : (int64_t)width * 4;
  if (bpr < (int64_t)width * 4) {
    return NULL;
  }
  int64_t total_len = (int64_t)Moonbit_array_length(bytes);
  int64_t needed = bpr * (int64_t)(height - 1) + (int64_t)width * 4;
  if ((int64_t)offset > total_len || needed > total_len - (int64_t)offset) {
    return NULL;
  }
  int32_t rc = Moonbit_rc_count(Moonbit_object_header(bytes));
  if (rc < 0 || rc > 1) {
    /*
     * Static `.rodata` (`rc < 0`, e.g., `b"..."` literals) is read-only and
     * would SIGBUS if locked for mutable pixel access; shared `Bytes` (`rc > 1`)
     * must not be aliased mutably. Fall back to a fresh owned CVPixelBuffer copy.
     */
    CVPixelBufferRef pb = NULL;
    CVReturn status = CVPixelBufferCreate(
        kCFAllocatorDefault, (size_t)width, (size_t)height,
        (OSType)pixel_format, NULL, &pb);
    if (status != kCVReturnSuccess || pb == NULL) {
      return NULL;
    }
    if (CVPixelBufferLockBaseAddress(pb, 0) != kCVReturnSuccess) {
      CVPixelBufferRelease(pb);
      return NULL;
    }
    uint8_t *dst = (uint8_t *)CVPixelBufferGetBaseAddress(pb);
    size_t dst_bpr = CVPixelBufferGetBytesPerRow(pb);
    size_t row_bytes = (size_t)width * 4u;
    if (dst == NULL || dst_bpr < row_bytes) {
      CVPixelBufferUnlockBaseAddress(pb, 0);
      CVPixelBufferRelease(pb);
      return NULL;
    }
    const uint8_t *src = (const uint8_t *)bytes + offset;
    if (dst_bpr == (size_t)bpr && (size_t)bpr == row_bytes) {
      memcpy(dst, src, (size_t)height * row_bytes);
    } else {
      for (int32_t y = 0; y < height; y++) {
        memcpy(dst + (size_t)y * dst_bpr, src + (size_t)y * (size_t)bpr,
               row_bytes);
      }
    }
    CVPixelBufferUnlockBaseAddress(pb, 0);
    return (void *)pb;
  }
  moonbit_incref((void *)bytes);
  CVPixelBufferRef pb = NULL;
  CVReturn status = CVPixelBufferCreateWithBytes(
      kCFAllocatorDefault, (size_t)width, (size_t)height, (OSType)pixel_format,
      (uint8_t *)bytes + offset, (size_t)bpr, objc2_cv_release_mbt_bytes,
      (void *)bytes, NULL, &pb);
  if (status != kCVReturnSuccess || pb == NULL) {
    objc2_release_mbt_ptr((void *)bytes);
    return NULL;
  }
  return (void *)pb;
}

MOONBIT_FFI_EXPORT
int32_t objc2_cv_pixel_buffer_upload_rgba8(CVPixelBufferRef pb, int32_t width,
                                           int32_t height,
                                           moonbit_bytes_t bytes,
                                           int32_t offset,
                                           int32_t bytes_per_row, int32_t dst_x,
                                           int32_t dst_y) {
  if (pb == NULL || bytes == NULL || width <= 0 || height <= 0 || offset < 0 ||
      dst_x < 0 || dst_y < 0 || CVPixelBufferIsPlanar(pb)) {
    return 0;
  }
  size_t pb_w = CVPixelBufferGetWidth(pb);
  size_t pb_h = CVPixelBufferGetHeight(pb);
  if ((size_t)dst_x + (size_t)width > pb_w ||
      (size_t)dst_y + (size_t)height > pb_h) {
    return 0;
  }
  OSType fmt = CVPixelBufferGetPixelFormatType(pb);
  if (fmt != kCVPixelFormatType_32BGRA && fmt != kCVPixelFormatType_32RGBA) {
    return 0;
  }
  int64_t src_bpr =
      bytes_per_row > 0 ? (int64_t)bytes_per_row : (int64_t)width * 4;
  if (src_bpr < (int64_t)width * 4) {
    return 0;
  }
  int64_t total_len = (int64_t)Moonbit_array_length(bytes);
  int64_t needed = src_bpr * (int64_t)(height - 1) + (int64_t)width * 4;
  if ((int64_t)offset > total_len || needed > total_len - (int64_t)offset) {
    return 0;
  }
  if (CVPixelBufferLockBaseAddress(pb, 0) != kCVReturnSuccess) {
    return 0;
  }
  uint8_t *dst_base = (uint8_t *)CVPixelBufferGetBaseAddress(pb);
  size_t dst_bpr = CVPixelBufferGetBytesPerRow(pb);
  if (dst_base == NULL || dst_bpr < pb_w * 4u) {
    CVPixelBufferUnlockBaseAddress(pb, 0);
    return 0;
  }
  const uint8_t *src = (const uint8_t *)bytes + offset;
  int swizzle = (fmt == kCVPixelFormatType_32BGRA) ? 1 : 0;
  size_t row_bytes = (size_t)width * 4u;
  if (!swizzle) {
    if (dst_x == 0 && (size_t)width == pb_w && (size_t)src_bpr == dst_bpr) {
      memcpy(dst_base + (size_t)dst_y * dst_bpr, src, (size_t)needed);
    } else {
      for (int32_t y = 0; y < height; y++) {
        memcpy(dst_base + ((size_t)dst_y + (size_t)y) * dst_bpr +
                   (size_t)dst_x * 4u,
               src + (size_t)y * (size_t)src_bpr, row_bytes);
      }
    }
  } else {
    for (int32_t y = 0; y < height; y++) {
      uint8_t *d = dst_base + ((size_t)dst_y + (size_t)y) * dst_bpr +
                   (size_t)dst_x * 4u;
      const uint8_t *s = src + (size_t)y * (size_t)src_bpr;
      for (int32_t x = 0; x < width; x++, d += 4, s += 4) {
        d[0] = s[2];
        d[1] = s[1];
        d[2] = s[0];
        d[3] = s[3];
      }
    }
  }
  CVPixelBufferUnlockBaseAddress(pb, 0);
  return 1;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_cv_pixel_buffer_read_rgba8(CVPixelBufferRef pb) {
  if (pb == NULL || CVPixelBufferIsPlanar(pb)) {
    return moonbit_make_bytes(0, 0);
  }
  OSType fmt = CVPixelBufferGetPixelFormatType(pb);
  if (fmt != kCVPixelFormatType_32BGRA && fmt != kCVPixelFormatType_32RGBA) {
    return moonbit_make_bytes(0, 0);
  }
  size_t w = CVPixelBufferGetWidth(pb);
  size_t h = CVPixelBufferGetHeight(pb);
  if (w == 0u || h == 0u || w > SIZE_MAX / 4u / h) {
    return moonbit_make_bytes(0, 0);
  }
  size_t total = w * h * 4u;
  if (total > (size_t)INT32_MAX) {
    return moonbit_make_bytes(0, 0);
  }
  if (CVPixelBufferLockBaseAddress(pb, kCVPixelBufferLock_ReadOnly) !=
      kCVReturnSuccess) {
    return moonbit_make_bytes(0, 0);
  }
  const uint8_t *src_base = (const uint8_t *)CVPixelBufferGetBaseAddress(pb);
  size_t src_bpr = CVPixelBufferGetBytesPerRow(pb);
  if (src_base == NULL || src_bpr < w * 4u) {
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    return moonbit_make_bytes(0, 0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)total);
  if (out == NULL) {
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    return moonbit_make_bytes(0, 0);
  }
  size_t row_bytes = w * 4u;
  int swizzle = (fmt == kCVPixelFormatType_32BGRA) ? 1 : 0;
  if (!swizzle) {
    if (src_bpr == row_bytes) {
      memcpy(out, src_base, total);
    } else {
      for (size_t y = 0; y < h; y++) {
        memcpy((uint8_t *)out + y * row_bytes, src_base + y * src_bpr,
               row_bytes);
      }
    }
  } else {
    for (size_t y = 0; y < h; y++) {
      uint8_t *d = (uint8_t *)out + y * row_bytes;
      const uint8_t *s = src_base + y * src_bpr;
      for (size_t x = 0; x < w; x++, d += 4, s += 4) {
        d[0] = s[2];
        d[1] = s[1];
        d[2] = s[0];
        d[3] = s[3];
      }
    }
  }
  CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
  return out;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_to_cgimage(CVPixelBufferRef pb, int32_t use_srgb) {
  if (pb == NULL || CVPixelBufferIsPlanar(pb)) {
    return NULL;
  }
  OSType fmt = CVPixelBufferGetPixelFormatType(pb);
  if (fmt != kCVPixelFormatType_32BGRA && fmt != kCVPixelFormatType_32RGBA) {
    return NULL;
  }
  size_t w = CVPixelBufferGetWidth(pb);
  size_t h = CVPixelBufferGetHeight(pb);
  if (w == 0u || h == 0u || w > SIZE_MAX / 4u / h) {
    return NULL;
  }
  size_t tight_bpr = w * 4u;
  size_t total = tight_bpr * h;
  if (total > (size_t)INT32_MAX) {
    return NULL;
  }
  if (CVPixelBufferLockBaseAddress(pb, kCVPixelBufferLock_ReadOnly) !=
      kCVReturnSuccess) {
    return NULL;
  }
  const uint8_t *src = (const uint8_t *)CVPixelBufferGetBaseAddress(pb);
  size_t src_bpr = CVPixelBufferGetBytesPerRow(pb);
  if (src == NULL || src_bpr < tight_bpr) {
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    return NULL;
  }
  CFMutableDataRef data =
      CFDataCreateMutable(kCFAllocatorDefault, (CFIndex)total);
  if (data == NULL) {
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    return NULL;
  }
  CFDataSetLength(data, (CFIndex)total);
  uint8_t *dst = CFDataGetMutableBytePtr(data);
  if (dst == NULL || CFDataGetLength(data) < (CFIndex)total) {
    CFRelease(data);
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    return NULL;
  }
  if (src_bpr == tight_bpr) {
    memcpy(dst, src, total);
  } else {
    for (size_t y = 0; y < h; y++) {
      memcpy(dst + y * tight_bpr, src + y * src_bpr, tight_bpr);
    }
  }
  CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);

  CGColorSpaceRef space =
      use_srgb ? CGColorSpaceCreateWithName(kCGColorSpaceSRGB) : NULL;
  if (space == NULL) {
    space = CGColorSpaceCreateDeviceRGB();
  }
  CGDataProviderRef dp = CGDataProviderCreateWithCFData(data);
  CFRelease(data);
  if (space == NULL || dp == NULL) {
    if (space != NULL) CGColorSpaceRelease(space);
    if (dp != NULL) CGDataProviderRelease(dp);
    return NULL;
  }
  CGBitmapInfo info =
      (fmt == kCVPixelFormatType_32RGBA)
          ? (CGBitmapInfo)(kCGImageAlphaPremultipliedLast |
                           kCGBitmapByteOrder32Big)
          : (CGBitmapInfo)(kCGImageAlphaPremultipliedFirst |
                           kCGBitmapByteOrder32Little);
  CGImageRef img = CGImageCreate(w, h, 8, 32, tight_bpr, space, info, dp, NULL,
                                 false, kCGRenderingIntentDefault);
  CGDataProviderRelease(dp);
  CGColorSpaceRelease(space);
  return (void *)img;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_from_iosurface(void *surf) {
#if __has_include(<IOSurface/IOSurfaceRef.h>)
  if (surf == NULL) {
    return NULL;
  }
  CVPixelBufferRef pb = NULL;
  CVReturn status = CVPixelBufferCreateWithIOSurface(
      kCFAllocatorDefault, (IOSurfaceRef)surf, NULL, &pb);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)pb;
#else
  (void)surf;
  return NULL;
#endif
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_create_nv12(int32_t width, int32_t height,
                                        int32_t full_range) {
  if (width <= 0 || height <= 0 || (width & 1) != 0 || (height & 1) != 0) {
    return NULL;
  }
  OSType fmt = full_range ? kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
                          : kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange;
  return objc2_cv_pixel_buffer_create_fmt(width, height, (uint32_t)fmt);
}

#include <Block.h>
#include <TargetConditionals.h>

#if TARGET_OS_OSX
extern void *_NSConcreteStackBlock[];

struct objc2_cv_waker_block_desc {
  unsigned long reserved;
  unsigned long size;
  void (*copy)(void *dst, void *src);
  void (*dispose)(void *src);
};

struct objc2_cv_waker_block {
  void *isa;
  int flags;
  int reserved;
  CVReturn (*invoke)(void *blk, CVDisplayLinkRef dl, const CVTimeStamp *now,
                     const CVTimeStamp *out_time, CVOptionFlags flags_in,
                     CVOptionFlags *flags_out);
  struct objc2_cv_waker_block_desc *descriptor;
  void *raw_waker;
};

static void objc2_cv_waker_block_copy(void *dst, void *src) {
  struct objc2_cv_waker_block *d = (struct objc2_cv_waker_block *)dst;
  struct objc2_cv_waker_block *s = (struct objc2_cv_waker_block *)src;
  d->raw_waker = objc2_main_loop_waker_retain(s->raw_waker);
}

static void objc2_cv_waker_block_dispose(void *src) {
  struct objc2_cv_waker_block *s = (struct objc2_cv_waker_block *)src;
  if (s->raw_waker != NULL) {
    objc2_main_loop_waker_release(s->raw_waker);
    s->raw_waker = NULL;
  }
}

static CVReturn objc2_cv_waker_block_invoke(
    void *blk, CVDisplayLinkRef dl, const CVTimeStamp *now,
    const CVTimeStamp *out_time, CVOptionFlags flags_in,
    CVOptionFlags *flags_out) {
  (void)dl;
  (void)now;
  (void)out_time;
  (void)flags_in;
  (void)flags_out;
  struct objc2_cv_waker_block *b = (struct objc2_cv_waker_block *)blk;
  if (b != NULL && b->raw_waker != NULL) {
    objc2_main_loop_waker_wake_raw(b->raw_waker);
  }
  return kCVReturnSuccess;
}

static struct objc2_cv_waker_block_desc objc2_cv_waker_block_descriptor = {
    0, sizeof(struct objc2_cv_waker_block), objc2_cv_waker_block_copy,
    objc2_cv_waker_block_dispose};

MOONBIT_FFI_EXPORT
int32_t objc2_cv_display_link_bind_waker(void *link_ptr, void *waker_ptr) {
  CVDisplayLinkRef link = (CVDisplayLinkRef)link_ptr;
  if (link == NULL || waker_ptr == NULL) {
    return (int32_t)kCVReturnInvalidArgument;
  }
  void *raw = objc2_main_loop_waker_retain(
      objc2_main_loop_waker_raw_handle(waker_ptr));
  if (raw == NULL) {
    return (int32_t)kCVReturnInvalidArgument;
  }
  struct objc2_cv_waker_block stack_blk = {
      _NSConcreteStackBlock,
      (1 << 25), /* BLOCK_HAS_COPY_DISPOSE */
      0,
      objc2_cv_waker_block_invoke,
      &objc2_cv_waker_block_descriptor,
      raw,
  };
  CVDisplayLinkOutputHandler heap_blk =
      (CVDisplayLinkOutputHandler)_Block_copy(&stack_blk);
  objc2_main_loop_waker_release(raw);
  if (heap_blk == NULL) {
    return (int32_t)kCVReturnAllocationFailed;
  }
  CVReturn st;
  {
    OBJC2_GIL_RELEASE_SCOPE;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    st = CVDisplayLinkSetOutputHandler(link, heap_blk);
#pragma clang diagnostic pop
  }
  _Block_release(heap_blk);
  return (int32_t)st;
}
#else
MOONBIT_FFI_EXPORT
int32_t objc2_cv_display_link_bind_waker(void *link_ptr, void *waker_ptr) {
  (void)link_ptr;
  (void)waker_ptr;
  return -6663; /* kCVReturnUnsupported */
}
#endif

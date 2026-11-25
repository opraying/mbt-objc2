#include <CoreFoundation/CoreFoundation.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdint.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if __has_include(<IOSurface/IOSurfaceRef.h>)
#include <IOSurface/IOSurfaceRef.h>

MOONBIT_FFI_EXPORT
void *objc2_iosurface_create_pixel(int32_t width, int32_t height,
                                   uint32_t pixel_format) {
  if (width <= 0 || height <= 0) {
    return NULL;
  }
  int64_t bpr_raw = (int64_t)width * 4;
  size_t aligned_bpr =
      IOSurfaceAlignProperty(kIOSurfaceBytesPerRow, (size_t)bpr_raw);
  if (aligned_bpr < (size_t)bpr_raw) {
    aligned_bpr = (size_t)bpr_raw;
  }
  if (aligned_bpr > SIZE_MAX / (size_t)height) {
    return NULL;
  }
  int64_t alloc_size = (int64_t)(aligned_bpr * (size_t)height);
  int64_t bpr_val = (int64_t)aligned_bpr;
  int64_t w_val = (int64_t)width;
  int64_t h_val = (int64_t)height;
  int64_t bpe_val = 4;
  int64_t fmt_val = (int64_t)pixel_format;

  CFNumberRef n_w = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &w_val);
  CFNumberRef n_h = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &h_val);
  CFNumberRef n_bpe =
      CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &bpe_val);
  CFNumberRef n_bpr =
      CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &bpr_val);
  CFNumberRef n_sz =
      CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &alloc_size);
  CFNumberRef n_fmt =
      CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &fmt_val);

  IOSurfaceRef surf = NULL;
  if (n_w && n_h && n_bpe && n_bpr && n_sz && n_fmt) {
    const void *keys[6] = {
        kIOSurfaceWidth,       kIOSurfaceHeight,
        kIOSurfaceBytesPerElement, kIOSurfaceBytesPerRow,
        kIOSurfaceAllocSize,   kIOSurfacePixelFormat,
    };
    const void *vals[6] = {n_w, n_h, n_bpe, n_bpr, n_sz, n_fmt};
    CFDictionaryRef props = CFDictionaryCreate(
        kCFAllocatorDefault, keys, vals, 6, &kCFTypeDictionaryKeyCallBacks,
        &kCFTypeDictionaryValueCallBacks);
    if (props != NULL) {
      surf = IOSurfaceCreate(props);
      CFRelease(props);
    }
  }
  if (n_w) CFRelease(n_w);
  if (n_h) CFRelease(n_h);
  if (n_bpe) CFRelease(n_bpe);
  if (n_bpr) CFRelease(n_bpr);
  if (n_sz) CFRelease(n_sz);
  if (n_fmt) CFRelease(n_fmt);
  return (void *)surf;
}

MOONBIT_FFI_EXPORT
int32_t objc2_iosurface_upload_pixels(IOSurfaceRef surf, int32_t width,
                                      int32_t height, moonbit_bytes_t bytes,
                                      int32_t offset, int32_t bytes_per_row,
                                      int32_t dst_x, int32_t dst_y,
                                      int32_t swizzle_rb) {
  if (surf == NULL || bytes == NULL || width <= 0 || height <= 0 ||
      offset < 0 || dst_x < 0 || dst_y < 0) {
    return 0;
  }
  size_t surf_w = IOSurfaceGetWidth(surf);
  size_t surf_h = IOSurfaceGetHeight(surf);
  size_t bpe = IOSurfaceGetBytesPerElement(surf);
  if (bpe != 4u || (size_t)dst_x + (size_t)width > surf_w ||
      (size_t)dst_y + (size_t)height > surf_h) {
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
  if (IOSurfaceLock(surf, 0, NULL) != 0) {
    return 0;
  }
  uint8_t *dst_base = (uint8_t *)IOSurfaceGetBaseAddress(surf);
  size_t dst_bpr = IOSurfaceGetBytesPerRow(surf);
  if (dst_base == NULL || dst_bpr < surf_w * 4u) {
    IOSurfaceUnlock(surf, 0, NULL);
    return 0;
  }
  const uint8_t *src = (const uint8_t *)bytes + offset;
  size_t row_bytes = (size_t)width * 4u;
  if (!swizzle_rb) {
    if (dst_x == 0 && (size_t)width == surf_w && (size_t)src_bpr == dst_bpr) {
      memcpy(dst_base + (size_t)dst_y * dst_bpr, src,
             (size_t)height * dst_bpr);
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
  IOSurfaceUnlock(surf, 0, NULL);
  return 1;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_iosurface_read_pixels(IOSurfaceRef surf,
                                            int32_t swizzle_rb) {
  if (surf == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  size_t w = IOSurfaceGetWidth(surf);
  size_t h = IOSurfaceGetHeight(surf);
  size_t bpe = IOSurfaceGetBytesPerElement(surf);
  if (w == 0u || h == 0u || bpe != 4u || w > SIZE_MAX / 4u / h) {
    return moonbit_make_bytes(0, 0);
  }
  size_t total = w * h * 4u;
  if (total > (size_t)INT32_MAX) {
    return moonbit_make_bytes(0, 0);
  }
  if (IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL) != 0) {
    return moonbit_make_bytes(0, 0);
  }
  const uint8_t *src_base = (const uint8_t *)IOSurfaceGetBaseAddress(surf);
  size_t src_bpr = IOSurfaceGetBytesPerRow(surf);
  if (src_base == NULL || src_bpr < w * 4u) {
    IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
    return moonbit_make_bytes(0, 0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)total);
  if (out == NULL) {
    IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
    return moonbit_make_bytes(0, 0);
  }
  size_t row_bytes = w * 4u;
  if (!swizzle_rb) {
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
  IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
  return out;
}

#else

MOONBIT_FFI_EXPORT
void *objc2_iosurface_create_pixel(int32_t width, int32_t height,
                                   uint32_t pixel_format) {
  (void)width;
  (void)height;
  (void)pixel_format;
  return NULL;
}

MOONBIT_FFI_EXPORT
int32_t objc2_iosurface_upload_pixels(void *surf, int32_t width, int32_t height,
                                      moonbit_bytes_t bytes, int32_t offset,
                                      int32_t bytes_per_row, int32_t dst_x,
                                      int32_t dst_y, int32_t swizzle_rb) {
  (void)surf;
  (void)width;
  (void)height;
  (void)bytes;
  (void)offset;
  (void)bytes_per_row;
  (void)dst_x;
  (void)dst_y;
  (void)swizzle_rb;
  return 0;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_iosurface_read_pixels(void *surf, int32_t swizzle_rb) {
  (void)surf;
  (void)swizzle_rb;
  return moonbit_make_bytes(0, 0);
}

#endif

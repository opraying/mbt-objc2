#include <TargetConditionals.h>
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <dispatch/dispatch.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#if __has_include(<IOSurface/IOSurfaceRef.h>)
#include <IOSurface/IOSurfaceRef.h>
#define OBJC2_CG_HAS_IOSURFACE 1
#else
#define OBJC2_CG_HAS_IOSURFACE 0
#endif

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

static CGColorSpaceRef objc2_cg_color_space(int32_t use_srgb) {
  static dispatch_once_t once_srgb;
  static dispatch_once_t once_dev;
  static CGColorSpaceRef srgb_space = NULL;
  static CGColorSpaceRef dev_space = NULL;
  if (use_srgb) {
    dispatch_once(&once_srgb, ^{
      srgb_space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
      if (srgb_space == NULL) {
        srgb_space = CGColorSpaceCreateDeviceRGB();
      }
    });
    return srgb_space;
  }
  dispatch_once(&once_dev, ^{
    dev_space = CGColorSpaceCreateDeviceRGB();
  });
  return dev_space;
}

static void objc2_cg_release_mbt_bytes(void *info, const void *data,
                                       size_t size) {
  (void)data;
  (void)size;
  if (info != NULL) {
    objc2_release_mbt_ptr(info);
  }
}

static inline uint32_t objc2_cg_read_u32(const uint8_t *p) {
  uint32_t v;
  memcpy(&v, p, sizeof(v));
  return v;
}

static inline float objc2_cg_read_f32(const uint8_t *p) {
  float v;
  memcpy(&v, p, sizeof(v));
  return v;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_image_create_rgba8_zero_copy(int32_t width, int32_t height,
                                            moonbit_bytes_t bytes,
                                            int32_t offset,
                                            int32_t bytes_per_row,
                                            int32_t premultiplied,
                                            int32_t use_srgb) {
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
  CGColorSpaceRef space = objc2_cg_color_space(use_srgb);
  if (space == NULL) {
    return NULL;
  }
  moonbit_incref((void *)bytes);
  CGDataProviderRef dp = CGDataProviderCreateWithData(
      (void *)bytes, (const uint8_t *)bytes + offset, (size_t)needed,
      objc2_cg_release_mbt_bytes);
  if (dp == NULL) {
    objc2_release_mbt_ptr((void *)bytes);
    return NULL;
  }
  CGBitmapInfo info = (CGBitmapInfo)(
      (premultiplied ? kCGImageAlphaPremultipliedLast : kCGImageAlphaLast) |
      kCGBitmapByteOrder32Big);
  CGImageRef img = CGImageCreate(
      (size_t)width, (size_t)height, 8, 32, (size_t)bpr, space, info, dp, NULL,
      false, kCGRenderingIntentDefault);
  CGDataProviderRelease(dp);
  return (void *)img;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_bitmap_context_rgba8_srgb(int32_t width, int32_t height,
                                         int32_t premultiplied) {
  if (width <= 0 || height <= 0) {
    return NULL;
  }
  if ((uint64_t)width * 4u > SIZE_MAX / (uint64_t)height) {
    return NULL;
  }
  CGColorSpaceRef space = objc2_cg_color_space(1);
  if (space == NULL) {
    return NULL;
  }
  CGBitmapInfo info = (CGBitmapInfo)(
      (premultiplied ? kCGImageAlphaPremultipliedLast : kCGImageAlphaNoneSkipLast) |
      kCGBitmapByteOrder32Big);
  CGContextRef ctx = CGBitmapContextCreate(
      NULL, (size_t)width, (size_t)height, 8, (size_t)width * 4u, space, info);
  return (void *)ctx;
}

MOONBIT_FFI_EXPORT
int32_t objc2_cg_bitmap_context_upload_rgba8(
    CGContextRef ctx, int32_t width, int32_t height, moonbit_bytes_t bytes,
    int32_t offset, int32_t bytes_per_row, int32_t dst_x, int32_t dst_y) {
  if (ctx == NULL || bytes == NULL || width <= 0 || height <= 0 || offset < 0 ||
      dst_x < 0 || dst_y < 0) {
    return 0;
  }
  uint8_t *dst_base = (uint8_t *)CGBitmapContextGetData(ctx);
  if (dst_base == NULL || CGBitmapContextGetBitsPerPixel(ctx) != 32) {
    return 0;
  }
  size_t ctx_w = CGBitmapContextGetWidth(ctx);
  size_t ctx_h = CGBitmapContextGetHeight(ctx);
  size_t ctx_bpr = CGBitmapContextGetBytesPerRow(ctx);
  if ((size_t)dst_x + (size_t)width > ctx_w ||
      (size_t)dst_y + (size_t)height > ctx_h) {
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
  const uint8_t *src = (const uint8_t *)bytes + offset;
  if (dst_x == 0 && (size_t)width == ctx_w && (size_t)src_bpr == ctx_bpr) {
    memcpy(dst_base + (size_t)dst_y * ctx_bpr, src, (size_t)needed);
    return 1;
  }
  size_t row_bytes = (size_t)width * 4u;
  for (int32_t y = 0; y < height; y++) {
    uint8_t *d =
        dst_base + ((size_t)dst_y + (size_t)y) * ctx_bpr + (size_t)dst_x * 4u;
    const uint8_t *s = src + (size_t)y * (size_t)src_bpr;
    memcpy(d, s, row_bytes);
  }
  return 1;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_cg_bitmap_context_read_rgba8(CGContextRef ctx) {
  if (ctx == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  const uint8_t *src = (const uint8_t *)CGBitmapContextGetData(ctx);
  if (src == NULL || CGBitmapContextGetBitsPerPixel(ctx) != 32) {
    return moonbit_make_bytes(0, 0);
  }
  size_t w = CGBitmapContextGetWidth(ctx);
  size_t h = CGBitmapContextGetHeight(ctx);
  size_t src_bpr = CGBitmapContextGetBytesPerRow(ctx);
  if (w == 0 || h == 0 || w > SIZE_MAX / 4u / h) {
    return moonbit_make_bytes(0, 0);
  }
  size_t total = w * h * 4u;
  if (total > (size_t)INT32_MAX || src_bpr < w * 4u) {
    return moonbit_make_bytes(0, 0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)total);
  if (out == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  size_t row_bytes = w * 4u;
  if (src_bpr == row_bytes) {
    memcpy(out, src, total);
  } else {
    for (size_t y = 0; y < h; y++) {
      memcpy((uint8_t *)out + y * row_bytes, src + y * src_bpr, row_bytes);
    }
  }
  return out;
}

enum {
  OBJC2_CG_OP_SAVE = 1,
  OBJC2_CG_OP_RESTORE = 2,
  OBJC2_CG_OP_CLIP_RECT = 3,
  OBJC2_CG_OP_CLIP_ROUNDED_RECT = 4,
  OBJC2_CG_OP_SET_ALPHA = 5,
  OBJC2_CG_OP_TRANSLATE = 6,
  OBJC2_CG_OP_SCALE = 7,
  OBJC2_CG_OP_ROTATE = 8,
  OBJC2_CG_OP_FILL_RECT = 9,
  OBJC2_CG_OP_STROKE_RECT = 10,
  OBJC2_CG_OP_FILL_ROUNDED_RECT = 11,
  OBJC2_CG_OP_STROKE_ROUNDED_RECT = 12,
  OBJC2_CG_OP_DRAW_LINE = 13,
  OBJC2_CG_OP_FILL_ELLIPSE = 14,
  OBJC2_CG_OP_STROKE_ELLIPSE = 15,
  OBJC2_CG_OP_LINEAR_GRADIENT = 16,
  OBJC2_CG_OP_BLIT_RGBA8 = 17,
  OBJC2_CG_OP_DRAW_IMAGE = 18,
  OBJC2_CG_OP_CLEAR_RECT = 19,
};

static CGPathRef objc2_cg_rounded_rect_path(double x, double y, double w,
                                            double h, double rx, double ry) {
  if (w <= 0.0 || h <= 0.0) {
    return NULL;
  }
  double max_rx = w * 0.5;
  double max_ry = h * 0.5;
  double crx = rx < 0.0 ? 0.0 : (rx > max_rx ? max_rx : rx);
  double cry = ry < 0.0 ? 0.0 : (ry > max_ry ? max_ry : ry);
  return CGPathCreateWithRoundedRect(
      CGRectMake((CGFloat)x, (CGFloat)y, (CGFloat)w, (CGFloat)h),
      (CGFloat)crx, (CGFloat)cry, NULL);
}

MOONBIT_FFI_EXPORT
int32_t objc2_cg_replay_batch(CGContextRef ctx, moonbit_bytes_t commands,
                              void **images, int32_t image_count) {
  if (ctx == NULL || commands == NULL) {
    return -1;
  }
  const uint8_t *buf = (const uint8_t *)commands;
  size_t len = (size_t)Moonbit_array_length(commands);
  size_t pos = 0;
  int32_t executed = 0;
  int32_t save_depth = 0;
  int32_t status = 0;

  while (pos < len) {
    uint8_t op = buf[pos++];
    switch (op) {
    case OBJC2_CG_OP_SAVE:
      CGContextSaveGState(ctx);
      save_depth++;
      break;
    case OBJC2_CG_OP_RESTORE:
      if (save_depth > 0) {
        CGContextRestoreGState(ctx);
        save_depth--;
      }
      break;
    case OBJC2_CG_OP_CLIP_RECT: {
      if (len - pos < 16u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      pos += 16u;
      CGContextClipToRect(ctx, CGRectMake(x, y, w, h));
      break;
    }
    case OBJC2_CG_OP_CLIP_ROUNDED_RECT: {
      if (len - pos < 24u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      float rx = objc2_cg_read_f32(buf + pos + 16);
      float ry = objc2_cg_read_f32(buf + pos + 20);
      pos += 24u;
      if (rx <= 0.0f || ry <= 0.0f || w <= 0.0f || h <= 0.0f) {
        CGContextClipToRect(ctx, CGRectMake(x, y, w, h));
      } else {
        CGPathRef path = objc2_cg_rounded_rect_path(x, y, w, h, rx, ry);
        if (path != NULL) {
          CGContextBeginPath(ctx);
          CGContextAddPath(ctx, path);
          CGContextClip(ctx);
          CGPathRelease(path);
        }
      }
      break;
    }
    case OBJC2_CG_OP_SET_ALPHA: {
      if (len - pos < 4u) {
        status = -1;
        goto done;
      }
      float a = objc2_cg_read_f32(buf + pos);
      pos += 4u;
      CGContextSetAlpha(ctx, (CGFloat)a);
      break;
    }
    case OBJC2_CG_OP_TRANSLATE: {
      if (len - pos < 8u) {
        status = -1;
        goto done;
      }
      float tx = objc2_cg_read_f32(buf + pos);
      float ty = objc2_cg_read_f32(buf + pos + 4);
      pos += 8u;
      CGContextTranslateCTM(ctx, (CGFloat)tx, (CGFloat)ty);
      break;
    }
    case OBJC2_CG_OP_SCALE: {
      if (len - pos < 8u) {
        status = -1;
        goto done;
      }
      float sx = objc2_cg_read_f32(buf + pos);
      float sy = objc2_cg_read_f32(buf + pos + 4);
      pos += 8u;
      CGContextScaleCTM(ctx, (CGFloat)sx, (CGFloat)sy);
      break;
    }
    case OBJC2_CG_OP_ROTATE: {
      if (len - pos < 4u) {
        status = -1;
        goto done;
      }
      float rad = objc2_cg_read_f32(buf + pos);
      pos += 4u;
      CGContextRotateCTM(ctx, (CGFloat)rad);
      break;
    }
    case OBJC2_CG_OP_FILL_RECT: {
      if (len - pos < 32u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      float r = objc2_cg_read_f32(buf + pos + 16);
      float g = objc2_cg_read_f32(buf + pos + 20);
      float b = objc2_cg_read_f32(buf + pos + 24);
      float a = objc2_cg_read_f32(buf + pos + 28);
      pos += 32u;
      CGContextSetRGBFillColor(ctx, r, g, b, a);
      CGContextFillRect(ctx, CGRectMake(x, y, w, h));
      break;
    }
    case OBJC2_CG_OP_STROKE_RECT: {
      if (len - pos < 36u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      float lw = objc2_cg_read_f32(buf + pos + 16);
      float r = objc2_cg_read_f32(buf + pos + 20);
      float g = objc2_cg_read_f32(buf + pos + 24);
      float b = objc2_cg_read_f32(buf + pos + 28);
      float a = objc2_cg_read_f32(buf + pos + 32);
      pos += 36u;
      CGContextSetRGBStrokeColor(ctx, r, g, b, a);
      CGContextSetLineWidth(ctx, (CGFloat)lw);
      CGContextStrokeRect(ctx, CGRectMake(x, y, w, h));
      break;
    }
    case OBJC2_CG_OP_FILL_ROUNDED_RECT: {
      if (len - pos < 40u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      float rx = objc2_cg_read_f32(buf + pos + 16);
      float ry = objc2_cg_read_f32(buf + pos + 20);
      float r = objc2_cg_read_f32(buf + pos + 24);
      float g = objc2_cg_read_f32(buf + pos + 28);
      float b = objc2_cg_read_f32(buf + pos + 32);
      float a = objc2_cg_read_f32(buf + pos + 36);
      pos += 40u;
      if (w > 0.0f && h > 0.0f) {
        CGContextSetRGBFillColor(ctx, r, g, b, a);
        if (rx <= 0.0f || ry <= 0.0f) {
          CGContextFillRect(ctx, CGRectMake(x, y, w, h));
        } else {
          CGPathRef path = objc2_cg_rounded_rect_path(x, y, w, h, rx, ry);
          if (path != NULL) {
            CGContextBeginPath(ctx);
            CGContextAddPath(ctx, path);
            CGContextFillPath(ctx);
            CGPathRelease(path);
          }
        }
      }
      break;
    }
    case OBJC2_CG_OP_STROKE_ROUNDED_RECT: {
      if (len - pos < 44u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      float rx = objc2_cg_read_f32(buf + pos + 16);
      float ry = objc2_cg_read_f32(buf + pos + 20);
      float lw = objc2_cg_read_f32(buf + pos + 24);
      float r = objc2_cg_read_f32(buf + pos + 28);
      float g = objc2_cg_read_f32(buf + pos + 32);
      float b = objc2_cg_read_f32(buf + pos + 36);
      float a = objc2_cg_read_f32(buf + pos + 40);
      pos += 44u;
      if (w > 0.0f && h > 0.0f) {
        CGContextSetRGBStrokeColor(ctx, r, g, b, a);
        CGContextSetLineWidth(ctx, (CGFloat)lw);
        if (rx <= 0.0f || ry <= 0.0f) {
          CGContextStrokeRect(ctx, CGRectMake(x, y, w, h));
        } else {
          CGPathRef path = objc2_cg_rounded_rect_path(x, y, w, h, rx, ry);
          if (path != NULL) {
            CGContextBeginPath(ctx);
            CGContextAddPath(ctx, path);
            CGContextStrokePath(ctx);
            CGPathRelease(path);
          }
        }
      }
      break;
    }
    case OBJC2_CG_OP_DRAW_LINE: {
      if (len - pos < 36u) {
        status = -1;
        goto done;
      }
      float x1 = objc2_cg_read_f32(buf + pos);
      float y1 = objc2_cg_read_f32(buf + pos + 4);
      float x2 = objc2_cg_read_f32(buf + pos + 8);
      float y2 = objc2_cg_read_f32(buf + pos + 12);
      float lw = objc2_cg_read_f32(buf + pos + 16);
      float r = objc2_cg_read_f32(buf + pos + 20);
      float g = objc2_cg_read_f32(buf + pos + 24);
      float b = objc2_cg_read_f32(buf + pos + 28);
      float a = objc2_cg_read_f32(buf + pos + 32);
      pos += 36u;
      CGContextSetRGBStrokeColor(ctx, r, g, b, a);
      CGContextSetLineWidth(ctx, (CGFloat)lw);
      CGContextBeginPath(ctx);
      CGContextMoveToPoint(ctx, x1, y1);
      CGContextAddLineToPoint(ctx, x2, y2);
      CGContextStrokePath(ctx);
      break;
    }
    case OBJC2_CG_OP_FILL_ELLIPSE: {
      if (len - pos < 32u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      float r = objc2_cg_read_f32(buf + pos + 16);
      float g = objc2_cg_read_f32(buf + pos + 20);
      float b = objc2_cg_read_f32(buf + pos + 24);
      float a = objc2_cg_read_f32(buf + pos + 28);
      pos += 32u;
      CGContextSetRGBFillColor(ctx, r, g, b, a);
      CGContextFillEllipseInRect(ctx, CGRectMake(x, y, w, h));
      break;
    }
    case OBJC2_CG_OP_STROKE_ELLIPSE: {
      if (len - pos < 36u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      float lw = objc2_cg_read_f32(buf + pos + 16);
      float r = objc2_cg_read_f32(buf + pos + 20);
      float g = objc2_cg_read_f32(buf + pos + 24);
      float b = objc2_cg_read_f32(buf + pos + 28);
      float a = objc2_cg_read_f32(buf + pos + 32);
      pos += 36u;
      CGContextSetRGBStrokeColor(ctx, r, g, b, a);
      CGContextSetLineWidth(ctx, (CGFloat)lw);
      CGContextStrokeEllipseInRect(ctx, CGRectMake(x, y, w, h));
      break;
    }
    case OBJC2_CG_OP_LINEAR_GRADIENT: {
      if (len - pos < 40u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      float x0 = objc2_cg_read_f32(buf + pos + 16);
      float y0 = objc2_cg_read_f32(buf + pos + 20);
      float x1 = objc2_cg_read_f32(buf + pos + 24);
      float y1 = objc2_cg_read_f32(buf + pos + 28);
      uint32_t stop_count = objc2_cg_read_u32(buf + pos + 32);
      uint32_t flags = objc2_cg_read_u32(buf + pos + 36);
      pos += 40u;
      if (stop_count < 2u || stop_count > 256u) {
        status = -1;
        goto done;
      }
      size_t stops_bytes = (size_t)stop_count * 20u;
      if (len - pos < stops_bytes) {
        status = -1;
        goto done;
      }
      CGFloat stack_locs[16];
      CGFloat stack_comps[64];
      CGFloat *locs = stack_locs;
      CGFloat *comps = stack_comps;
      if (stop_count > 16u) {
        locs = (CGFloat *)malloc((size_t)stop_count * sizeof(CGFloat));
        comps = (CGFloat *)malloc((size_t)stop_count * 4u * sizeof(CGFloat));
        if (locs == NULL || comps == NULL) {
          free(locs);
          free(comps);
          status = -1;
          goto done;
        }
      }
      for (uint32_t i = 0; i < stop_count; i++) {
        const uint8_t *sp = buf + pos + (size_t)i * 20u;
        locs[i] = (CGFloat)objc2_cg_read_f32(sp);
        comps[i * 4u + 0u] = (CGFloat)objc2_cg_read_f32(sp + 4);
        comps[i * 4u + 1u] = (CGFloat)objc2_cg_read_f32(sp + 8);
        comps[i * 4u + 2u] = (CGFloat)objc2_cg_read_f32(sp + 12);
        comps[i * 4u + 3u] = (CGFloat)objc2_cg_read_f32(sp + 16);
      }
      pos += stops_bytes;
      CGColorSpaceRef space = objc2_cg_color_space(1);
      CGGradientRef grad =
          space != NULL ? CGGradientCreateWithColorComponents(
                              space, comps, locs, (size_t)stop_count)
                        : NULL;
      if (stop_count > 16u) {
        free(locs);
        free(comps);
      }
      if (grad != NULL) {
        CGGradientDrawingOptions opts = 0;
        if (flags & 1u) {
          opts |= kCGGradientDrawsBeforeStartLocation;
        }
        if (flags & 2u) {
          opts |= kCGGradientDrawsAfterEndLocation;
        }
        CGContextSaveGState(ctx);
        CGContextClipToRect(ctx, CGRectMake(x, y, w, h));
        CGContextDrawLinearGradient(ctx, grad, CGPointMake(x0, y0),
                                    CGPointMake(x1, y1), opts);
        CGContextRestoreGState(ctx);
        CGGradientRelease(grad);
      }
      break;
    }
    case OBJC2_CG_OP_BLIT_RGBA8: {
      if (len - pos < 36u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      uint32_t img_w = objc2_cg_read_u32(buf + pos + 16);
      uint32_t img_h = objc2_cg_read_u32(buf + pos + 20);
      uint32_t bpr = objc2_cg_read_u32(buf + pos + 24);
      uint32_t flags = objc2_cg_read_u32(buf + pos + 28);
      uint32_t byte_len = objc2_cg_read_u32(buf + pos + 32);
      pos += 36u;
      if (img_w == 0u || img_h == 0u ||
          (uint64_t)bpr < (uint64_t)img_w * 4u ||
          (size_t)byte_len > len - pos) {
        status = -1;
        goto done;
      }
      uint64_t needed = (uint64_t)bpr * (uint64_t)(img_h - 1u) +
                        (uint64_t)img_w * 4u;
      if (needed > (uint64_t)byte_len) {
        status = -1;
        goto done;
      }
      CGColorSpaceRef space = objc2_cg_color_space((flags & 2u) != 0u);
      if (space != NULL) {
        moonbit_incref((void *)commands);
        CGDataProviderRef dp = CGDataProviderCreateWithData(
            (void *)commands, buf + pos, (size_t)byte_len,
            objc2_cg_release_mbt_bytes);
        if (dp == NULL) {
          objc2_release_mbt_ptr((void *)commands);
        } else {
          CGBitmapInfo info = (CGBitmapInfo)(
              ((flags & 1u) ? kCGImageAlphaPremultipliedLast
                            : kCGImageAlphaLast) |
              kCGBitmapByteOrder32Big);
          CGImageRef img = CGImageCreate(
              (size_t)img_w, (size_t)img_h, 8, 32, (size_t)bpr, space, info, dp,
              NULL, false, kCGRenderingIntentDefault);
          CGDataProviderRelease(dp);
          if (img != NULL) {
            CGContextDrawImage(ctx, CGRectMake(x, y, w, h), img);
            CGImageRelease(img);
          }
        }
      }
      pos += (size_t)byte_len;
      break;
    }
    case OBJC2_CG_OP_DRAW_IMAGE: {
      if (len - pos < 20u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      uint32_t img_idx = objc2_cg_read_u32(buf + pos + 16);
      pos += 20u;
      if (images == NULL || (int32_t)img_idx < 0 ||
          img_idx >= (uint32_t)image_count || images[img_idx] == NULL) {
        status = -1;
        goto done;
      }
      CGContextDrawImage(ctx, CGRectMake(x, y, w, h),
                         (CGImageRef)images[img_idx]);
      break;
    }
    case OBJC2_CG_OP_CLEAR_RECT: {
      if (len - pos < 16u) {
        status = -1;
        goto done;
      }
      float x = objc2_cg_read_f32(buf + pos);
      float y = objc2_cg_read_f32(buf + pos + 4);
      float w = objc2_cg_read_f32(buf + pos + 8);
      float h = objc2_cg_read_f32(buf + pos + 12);
      pos += 16u;
      CGContextClearRect(ctx, CGRectMake(x, y, w, h));
      break;
    }
    default:
      status = -2;
      goto done;
    }
    executed++;
  }

done:
  while (save_depth > 0) {
    CGContextRestoreGState(ctx);
    save_depth--;
  }
  return status < 0 ? status : executed;
}

#if OBJC2_CG_HAS_IOSURFACE
MOONBIT_FFI_EXPORT
void *objc2_cg_image_from_iosurface(void *surf_ptr, int32_t premultiplied,
                                    int32_t use_srgb) {
  IOSurfaceRef surf = (IOSurfaceRef)surf_ptr;
  if (surf == NULL) {
    return NULL;
  }
  size_t w = IOSurfaceGetWidth(surf);
  size_t h = IOSurfaceGetHeight(surf);
  size_t bpe = IOSurfaceGetBytesPerElement(surf);
  if (w == 0u || h == 0u || bpe != 4u || w > SIZE_MAX / 4u / h) {
    return NULL;
  }
  OSType fmt = IOSurfaceGetPixelFormat(surf);
  if (IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL) != 0) {
    return NULL;
  }
  const uint8_t *src = (const uint8_t *)IOSurfaceGetBaseAddress(surf);
  size_t src_bpr = IOSurfaceGetBytesPerRow(surf);
  size_t tight_bpr = w * 4u;
  size_t total = tight_bpr * h;
  if (src == NULL || src_bpr < tight_bpr || total > (size_t)INT32_MAX) {
    IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
    return NULL;
  }
  CFMutableDataRef data = CFDataCreateMutable(kCFAllocatorDefault, (CFIndex)total);
  if (data == NULL) {
    IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
    return NULL;
  }
  CFDataSetLength(data, (CFIndex)total);
  uint8_t *dst = CFDataGetMutableBytePtr(data);
  if (dst == NULL || CFDataGetLength(data) < (CFIndex)total) {
    CFRelease(data);
    IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
    return NULL;
  }
  if (src_bpr == tight_bpr) {
    memcpy(dst, src, total);
  } else {
    for (size_t y = 0; y < h; y++) {
      memcpy(dst + y * tight_bpr, src + y * src_bpr, tight_bpr);
    }
  }
  IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);

  CGColorSpaceRef space = objc2_cg_color_space(use_srgb);
  CGDataProviderRef dp = CGDataProviderCreateWithCFData(data);
  CFRelease(data);
  if (space == NULL || dp == NULL) {
    if (dp != NULL) {
      CGDataProviderRelease(dp);
    }
    return NULL;
  }
  CGBitmapInfo info;
  if (fmt == 0x52474241u) { /* 'RGBA' */
    info = (CGBitmapInfo)(
        (premultiplied ? kCGImageAlphaPremultipliedLast : kCGImageAlphaLast) |
        kCGBitmapByteOrder32Big);
  } else { /* 'BGRA' or default 32-bit surface */
    info = (CGBitmapInfo)(
        (premultiplied ? kCGImageAlphaPremultipliedFirst : kCGImageAlphaFirst) |
        kCGBitmapByteOrder32Little);
  }
  CGImageRef img = CGImageCreate(w, h, 8, 32, tight_bpr, space, info, dp, NULL,
                                 false, kCGRenderingIntentDefault);
  CGDataProviderRelease(dp);
  return (void *)img;
}

MOONBIT_FFI_EXPORT
int32_t objc2_cg_context_copy_to_iosurface(CGContextRef ctx, void *surf_ptr) {
  IOSurfaceRef surf = (IOSurfaceRef)surf_ptr;
  if (ctx == NULL || surf == NULL) {
    return 0;
  }
  const uint8_t *src = (const uint8_t *)CGBitmapContextGetData(ctx);
  if (src == NULL || CGBitmapContextGetBitsPerPixel(ctx) != 32u) {
    return 0;
  }
  size_t ctx_w = CGBitmapContextGetWidth(ctx);
  size_t ctx_h = CGBitmapContextGetHeight(ctx);
  size_t ctx_bpr = CGBitmapContextGetBytesPerRow(ctx);
  size_t surf_w = IOSurfaceGetWidth(surf);
  size_t surf_h = IOSurfaceGetHeight(surf);
  size_t surf_bpe = IOSurfaceGetBytesPerElement(surf);
  if (ctx_w == 0u || ctx_h == 0u || surf_bpe != 4u || ctx_w != surf_w ||
      ctx_h != surf_h) {
    return 0;
  }
  CGBitmapInfo ctx_info = CGBitmapContextGetBitmapInfo(ctx);
  uint32_t order = (uint32_t)(ctx_info & kCGBitmapByteOrderMask);
  uint32_t alpha = (uint32_t)(ctx_info & kCGBitmapAlphaInfoMask);
  int alpha_last = (alpha == kCGImageAlphaPremultipliedLast ||
                    alpha == kCGImageAlphaLast ||
                    alpha == kCGImageAlphaNoneSkipLast);
  int alpha_first = (alpha == kCGImageAlphaPremultipliedFirst ||
                     alpha == kCGImageAlphaFirst ||
                     alpha == kCGImageAlphaNoneSkipFirst);
  int ctx_is_rgba = ((order == kCGBitmapByteOrderDefault ||
                      order == kCGBitmapByteOrder32Big) &&
                     alpha_last)
                        ? 1
                        : 0;
  int ctx_is_bgra =
      (order == kCGBitmapByteOrder32Little && alpha_first) ? 1 : 0;
  OSType surf_fmt = IOSurfaceGetPixelFormat(surf);
  int surf_is_rgba = (surf_fmt == 0x52474241u) ? 1 : 0; /* 'RGBA' */
  int swizzle_rb =
      ((ctx_is_rgba && !surf_is_rgba) || (ctx_is_bgra && surf_is_rgba)) ? 1 : 0;

  if (IOSurfaceLock(surf, 0, NULL) != 0) {
    return 0;
  }
  uint8_t *dst = (uint8_t *)IOSurfaceGetBaseAddress(surf);
  size_t dst_bpr = IOSurfaceGetBytesPerRow(surf);
  if (dst == NULL || dst_bpr < surf_w * 4u || ctx_bpr < ctx_w * 4u) {
    IOSurfaceUnlock(surf, 0, NULL);
    return 0;
  }
  size_t row_bytes = ctx_w * 4u;
  if (!swizzle_rb) {
    if (ctx_bpr == dst_bpr) {
      memcpy(dst, src, ctx_h * dst_bpr);
    } else {
      for (size_t y = 0; y < ctx_h; y++) {
        memcpy(dst + y * dst_bpr, src + y * ctx_bpr, row_bytes);
      }
    }
  } else {
    for (size_t y = 0; y < ctx_h; y++) {
      uint8_t *d = dst + y * dst_bpr;
      const uint8_t *s = src + y * ctx_bpr;
      for (size_t x = 0; x < ctx_w; x++, d += 4, s += 4) {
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
#else
MOONBIT_FFI_EXPORT
void *objc2_cg_image_from_iosurface(void *surf_ptr, int32_t premultiplied,
                                    int32_t use_srgb) {
  (void)surf_ptr;
  (void)premultiplied;
  (void)use_srgb;
  return NULL;
}

MOONBIT_FFI_EXPORT
int32_t objc2_cg_context_copy_to_iosurface(CGContextRef ctx, void *surf_ptr) {
  (void)ctx;
  (void)surf_ptr;
  return 0;
}
#endif

#include <limits.h>
#if defined(__ARM_NEON)
#include <arm_neon.h>
#endif
#include <TargetConditionals.h>
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <dispatch/dispatch.h>
#include <moonbit.h>
#include <pthread.h>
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
  OBJC2_CG_OP_BEGIN_PATH = 20,
  OBJC2_CG_OP_MOVE_TO = 21,
  OBJC2_CG_OP_LINE_TO = 22,
  OBJC2_CG_OP_QUAD_TO = 23,
  OBJC2_CG_OP_CURVE_TO = 24,
  OBJC2_CG_OP_CLOSE_PATH = 25,
  OBJC2_CG_OP_FILL_PATH = 26,
  OBJC2_CG_OP_STROKE_PATH = 27,
  OBJC2_CG_OP_FILL_BAND = 28,
};

/* Paint payload: u8 kind; 0 = solid (f32 r, g, b, a); 1 = linear gradient
 * (f32 x0, y0, x1, y1, u32 n, n x f32 offset, r, g, b, a). Returns bytes
 * consumed, or 0 when the buffer is short / malformed. On success
 * *grad is a retained gradient (kind 1) or NULL (kind 0). */
static size_t objc2_cg_read_paint(const uint8_t *p, size_t avail, float rgba[4],
                                  float line[4], CGGradientRef *grad) {
  *grad = NULL;
  if (avail < 1u) {
    return 0;
  }
  uint8_t kind = p[0];
  if (kind == 0u) {
    if (avail < 17u) {
      return 0;
    }
    for (int i = 0; i < 4; i++) {
      rgba[i] = objc2_cg_read_f32(p + 1 + i * 4);
    }
    return 17u;
  }
  if (kind != 1u || avail < 21u) {
    return 0;
  }
  for (int i = 0; i < 4; i++) {
    line[i] = objc2_cg_read_f32(p + 1 + i * 4);
  }
  uint32_t n = objc2_cg_read_u32(p + 17);
  if (n < 1u || n > 256u || avail - 21u < (size_t)n * 20u) {
    return 0;
  }
  CGFloat locs[256];
  CGFloat comps[1024];
  for (uint32_t i = 0; i < n; i++) {
    const uint8_t *sp = p + 21 + (size_t)i * 20u;
    locs[i] = (CGFloat)objc2_cg_read_f32(sp);
    comps[i * 4u + 0u] = (CGFloat)objc2_cg_read_f32(sp + 4);
    comps[i * 4u + 1u] = (CGFloat)objc2_cg_read_f32(sp + 8);
    comps[i * 4u + 2u] = (CGFloat)objc2_cg_read_f32(sp + 12);
    comps[i * 4u + 3u] = (CGFloat)objc2_cg_read_f32(sp + 16);
  }
  if (n == 1u) {
    locs[1] = 1.0;
    for (int k = 0; k < 4; k++) {
      comps[4 + k] = comps[k];
    }
    n = 2u;
  }
  CGColorSpaceRef space = objc2_cg_color_space(1);
  if (space != NULL) {
    *grad = CGGradientCreateWithColorComponents(space, comps, locs, (size_t)n);
  }
  return 21u + (size_t)objc2_cg_read_u32(p + 17) * 20u;
}

/* Fill or stroke the current path with a gradient: clip to it, then paint
 * the gradient padded past both ends. */
static void objc2_cg_paint_gradient_clip(CGContextRef ctx, CGGradientRef grad,
                                         const float line[4], int even_odd) {
  if (even_odd) {
    CGContextEOClip(ctx);
  } else {
    CGContextClip(ctx);
  }
  CGContextDrawLinearGradient(
      ctx, grad, CGPointMake(line[0], line[1]), CGPointMake(line[2], line[3]),
      kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
}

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

/* ---- FILL_BAND: the region between two piecewise-linear curves ------ *
 * Payload: f32 x0, f32 dx, u32 n, n x f32 tops, n x f32 bots, paint.
 * Sample i sits at user x0 + i * dx; NaN in either curve breaks the band.
 * Under an axis-aligned transform the band is rasterized here, column by
 * device column (vertical coverage from four sub-columns, exact
 * horizontal coverage at run ends), into small premultiplied tiles that
 * CoreGraphics composites as images (clip, alpha and blend still apply).
 * Otherwise it becomes one path per run and fills like FILL_PATH. */

/* The replay's own rasterizers (FILL_BAND, round-joined strokes); off routes
 * everything through CoreGraphics (A/B comparisons, tests). */
static int objc2_cg_fast_paths = 1;

MOONBIT_FFI_EXPORT
void objc2_cg_set_fast_paths(int32_t enabled) { objc2_cg_fast_paths = enabled != 0; }

/* ---- Direct compositing ---------------------------------------------- *
 * A context made by objc2_cg_bitmap_context_rgba8_detachable starts in the
 * default graphics state, and the replay sees every state change it makes
 * (alpha, rect clips, transforms; it never sets a blend mode). While the
 * state stays within what it can model (alpha, a device-space rect clip),
 * the band and stroke rasterizers blend their tiles straight into the
 * pixels instead of wrapping them in a CGImage for CGContextDrawImage. */

static _Thread_local CGContextRef objc2_cg_pristine = NULL;

#define OBJC2_DIRECT_DEPTH 32

typedef struct {
  int on;                 /* this replay may write pixels directly */
  int bgra;               /* 1 for BGRA8 (Little PremultipliedFirst), 0 for RGBA8 */
  uint8_t *data;
  size_t bpr;
  long w, h;
  int depth;              /* save depth, mirrors the replay's */
  int ok[OBJC2_DIRECT_DEPTH];      /* state at this depth is modelled */
  float alpha[OBJC2_DIRECT_DEPTH];
  double cx0[OBJC2_DIRECT_DEPTH], cy0[OBJC2_DIRECT_DEPTH];
  double cx1[OBJC2_DIRECT_DEPTH], cy1[OBJC2_DIRECT_DEPTH];
  uint8_t dash_active[OBJC2_DIRECT_DEPTH];
  uint8_t line_cap[OBJC2_DIRECT_DEPTH];
  uint8_t line_join[OBJC2_DIRECT_DEPTH];
  int dirty0;             /* depth-0 state changed: the context is no longer pristine */
} objc2_direct;

/* A replay session: consecutive replays onto one context that share the
 * save depth and modelled state, so a caller can draw on the context between
 * them (text) inside the batch's saves and clips. */
typedef struct {
  CGContextRef ctx;
  int active;
  int32_t depth;
  objc2_direct dir;
} objc2_replay_session;

static _Thread_local objc2_replay_session objc2_cg_session;

static void objc2_direct_init(objc2_direct *d, CGContextRef ctx) {
  memset(d, 0, sizeof(*d));
  if (ctx == NULL || ctx != objc2_cg_pristine || !objc2_cg_fast_paths) {
    return;
  }
  uint8_t *data = (uint8_t *)CGBitmapContextGetData(ctx);
  if (data == NULL || CGBitmapContextGetBitsPerComponent(ctx) != 8u ||
      CGBitmapContextGetBitsPerPixel(ctx) != 32u) {
    return;
  }
  CGBitmapInfo info = CGBitmapContextGetBitmapInfo(ctx);
  int bgra = 0;
  if (info == (CGBitmapInfo)(kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)) {
    bgra = 0;
  } else if (info == (CGBitmapInfo)(kCGImageAlphaPremultipliedFirst |
                                    kCGBitmapByteOrder32Little)) {
    bgra = 1;
  } else {
    return;
  }
  d->on = 1;
  d->bgra = bgra;
  d->data = data;
  d->bpr = CGBitmapContextGetBytesPerRow(ctx);
  d->w = (long)CGBitmapContextGetWidth(ctx);
  d->h = (long)CGBitmapContextGetHeight(ctx);
  d->ok[0] = 1;
  d->alpha[0] = 1.0f;
  d->cx1[0] = (double)d->w;
  d->cy1[0] = (double)d->h;
}

static void objc2_direct_save(objc2_direct *d) {
  if (!d->on) {
    return;
  }
  if (d->depth + 1 >= OBJC2_DIRECT_DEPTH) {
    d->on = 0;
    return;
  }
  int k = d->depth;
  d->ok[k + 1] = d->ok[k];
  d->alpha[k + 1] = d->alpha[k];
  d->cx0[k + 1] = d->cx0[k];
  d->cy0[k + 1] = d->cy0[k];
  d->cx1[k + 1] = d->cx1[k];
  d->cy1[k + 1] = d->cy1[k];
  d->dash_active[k + 1] = d->dash_active[k];
  d->line_cap[k + 1] = d->line_cap[k];
  d->line_join[k + 1] = d->line_join[k];
  d->depth++;
}

static void objc2_direct_restore(objc2_direct *d) {
  if (d->on && d->depth > 0) {
    d->depth--;
  }
}

static void objc2_direct_unmodelled(objc2_direct *d) {
  if (d->on) {
    d->ok[d->depth] = 0;
  }
  if (d->depth == 0) {
    d->dirty0 = 1;
  }
}

static void objc2_direct_alpha(objc2_direct *d, float a) {
  if (d->on) {
    d->alpha[d->depth] = a < 0.0f ? 0.0f : (a > 1.0f ? 1.0f : a);
  }
  if (d->depth == 0) {
    d->dirty0 = 1;
  }
}

static void objc2_direct_clip(objc2_direct *d, CGContextRef ctx, CGRect r) {
  if (d->depth == 0) {
    d->dirty0 = 1;
  }
  if (!d->on) {
    return;
  }
  CGAffineTransform m = CGContextGetCTM(ctx);
  if (fabs(m.b) > 1.0e-9 || fabs(m.c) > 1.0e-9) {
    d->ok[d->depth] = 0;
    return;
  }
  CGRect dr = CGRectStandardize(CGRectApplyAffineTransform(CGRectStandardize(r), m));
  int k = d->depth;
  double x0 = CGRectGetMinX(dr), y0 = CGRectGetMinY(dr);
  double x1 = CGRectGetMaxX(dr), y1 = CGRectGetMaxY(dr);
  d->cx0[k] = x0 > d->cx0[k] ? x0 : d->cx0[k];
  d->cy0[k] = y0 > d->cy0[k] ? y0 : d->cy0[k];
  d->cx1[k] = x1 < d->cx1[k] ? x1 : d->cx1[k];
  d->cy1[k] = y1 < d->cy1[k] ? y1 : d->cy1[k];
}

static inline double objc2_span_cover(double a0, double a1, double c0, double c1) {
  double lo = a0 > c0 ? a0 : c0, hi = a1 < c1 ? a1 : c1;
  return hi > lo ? hi - lo : 0.0;
}

/* Source-over of n premultiplied pixels, unscaled: o = s + o * (1 - sa). */
static void objc2_blend_over(uint8_t *restrict o, const uint8_t *restrict s, long n) {
  long i = 0;
#if defined(__ARM_NEON)
  /* 16 pixels at a time; o * inv / 255 rounded as (v + ((v + 128) >> 8) +
   * 128) >> 8, the same as the scalar tail. */
  for (; i + 16 <= n; i += 16) {
    uint8x16x4_t sv = vld4q_u8(s + i * 4);
    if (vmaxvq_u8(sv.val[3]) == 0u) {
      continue;
    }
    uint8x16x4_t ov = vld4q_u8(o + i * 4);
    uint8x16_t inv = vmvnq_u8(sv.val[3]);
    uint8x8_t inv_lo = vget_low_u8(inv), inv_hi = vget_high_u8(inv);
    for (int c = 0; c < 4; c++) {
      uint16x8_t lo = vmull_u8(vget_low_u8(ov.val[c]), inv_lo);
      uint16x8_t hi = vmull_u8(vget_high_u8(ov.val[c]), inv_hi);
      uint8x8_t rl = vraddhn_u16(lo, vrshrq_n_u16(lo, 8));
      uint8x8_t rh = vraddhn_u16(hi, vrshrq_n_u16(hi, 8));
      ov.val[c] = vqaddq_u8(sv.val[c], vcombine_u8(rl, rh));
    }
    vst4q_u8(o + i * 4, ov);
  }
#endif
  for (; i < n; i++) {
    uint32_t inv = 255u - s[i * 4 + 3];
    for (int c = 0; c < 4; c++) {
      uint32_t v = (uint32_t)o[i * 4 + c] * inv + 128u;
      o[i * 4 + c] = (uint8_t)(s[i * 4 + c] + ((v + (v >> 8)) >> 8));
    }
  }
}

/* Source-over with the source scaled by k in [0, 1]. */
static void objc2_blend_over_k(uint8_t *restrict o, const uint8_t *restrict s, long n,
                               float k) {
  for (long i = 0; i < n; i++) {
    float sa = s[i * 4 + 3] * k;
    float inv = 1.0f - sa * (1.0f / 255.0f);
    for (int c = 0; c < 4; c++) {
      float v = s[i * 4 + c] * k + o[i * 4 + c] * inv + 0.5f;
      o[i * 4 + c] = (uint8_t)(v > 255.0f ? 255.0f : v);
    }
  }
}

/* Device-space pixel box [xa, xb) x [ya, yb) of the modelled clip, with the
 * clip's coverage of its edge pixels. Returns 0 when nothing is visible. */
static int objc2_direct_box(const objc2_direct *d, long *xa, long *xb, long *ya,
                            long *yb) {
  int k = d->depth;
  long a = (long)floor(d->cx0[k]), b = (long)ceil(d->cx1[k]);
  long c = (long)floor(d->cy0[k]), e = (long)ceil(d->cy1[k]);
  *xa = a > *xa ? a : *xa;
  *xb = b < *xb ? b : *xb;
  *ya = c > *ya ? c : *ya;
  *yb = e < *yb ? e : *yb;
  if (*xa < 0) {
    *xa = 0;
  }
  if (*ya < 0) {
    *ya = 0;
  }
  if (*xb > d->w) {
    *xb = d->w;
  }
  if (*yb > d->h) {
    *yb = d->h;
  }
  return *xb > *xa && *yb > *ya;
}

/* Whether tiles can be blended straight into the pixels right now. */
static inline int objc2_direct_ok(const objc2_direct *d) {
  return d->on && d->ok[d->depth];
}

/* Blend n premultiplied pixels at device row y from column x (left to
 * right) into the bitmap under the modelled alpha and clip. */
static void objc2_direct_blend_row(const objc2_direct *d, const uint8_t *s, long x,
                                   long n, long y) {
  int k = d->depth;
  float ga = d->alpha[k];
  long xa = x, xb = x + n, ya = y, yb = y + 1;
  if (ga <= 0.0f || !objc2_direct_box(d, &xa, &xb, &ya, &yb)) {
    return;
  }
  double c0x = d->cx0[k], c1x = d->cx1[k];
  float fl = (float)objc2_span_cover((double)xa, (double)xa + 1.0, c0x, c1x);
  float fr = (float)objc2_span_cover((double)(xb - 1), (double)xb, c0x, c1x);
  long ia = fl < 0.999f ? xa + 1 : xa;
  long ib = fr < 0.999f && xb - 1 >= ia ? xb - 1 : xb;
  float ky = ga * (float)objc2_span_cover((double)y, (double)y + 1.0, d->cy0[k],
                                          d->cy1[k]);
  uint8_t *drow = d->data + (size_t)(d->h - 1 - y) * d->bpr;
  if (ia > xa) {
    objc2_blend_over_k(drow + (size_t)xa * 4u, s + (size_t)(xa - x) * 4u, 1, ky * fl);
  }
  if (ib > ia) {
    if (ky >= 0.999f) {
      objc2_blend_over(drow + (size_t)ia * 4u, s + (size_t)(ia - x) * 4u, ib - ia);
    } else {
      objc2_blend_over_k(drow + (size_t)ia * 4u, s + (size_t)(ia - x) * 4u, ib - ia,
                         ky);
    }
  }
  if (ib < xb) {
    objc2_blend_over_k(drow + (size_t)ib * 4u, s + (size_t)(ib - x) * 4u, 1, ky * fr);
  }
}

/* Blend a premultiplied RGBA tile (row 0 on top) whose bottom-left device
 * pixel is (x0, y0) into the bitmap. Returns 0 when the state is not
 * modelled (the caller composites). */
static int objc2_direct_blend(const objc2_direct *d, const uint8_t *px, long x0,
                              long y0, long tw, long th) {
  if (!objc2_direct_ok(d)) {
    return 0;
  }
  for (long r = 0; r < th; r++) {
    long y = y0 + th - 1 - r;
    if (y < 0 || y >= d->h) {
      continue;
    }
    objc2_direct_blend_row(d, px + (size_t)r * (size_t)tw * 4u, x0, tw, y);
  }
  return 1;
}

#define OBJC2_BAND_SUB 4
#define OBJC2_BAND_TILE 64
#define OBJC2_BAND_LUT 256

static inline double objc2_band_at(const uint8_t *arr, uint32_t i) {
  return (double)objc2_cg_read_f32(arr + (size_t)i * 4u);
}

/* Size of a paint payload (see objc2_cg_read_paint), 0 when malformed. */
static size_t objc2_cg_paint_size(const uint8_t *p, size_t avail) {
  if (avail < 1u) {
    return 0;
  }
  if (p[0] == 0u) {
    return avail >= 17u ? 17u : 0u;
  }
  if (p[0] != 1u || avail < 21u) {
    return 0;
  }
  uint32_t n = objc2_cg_read_u32(p + 17);
  if (n < 1u || n > 256u || avail - 21u < (size_t)n * 20u) {
    return 0;
  }
  return 21u + (size_t)n * 20u;
}

/* Premultiplied 0..255 color table over gradient t in [0, 1] (or one
 * entry for a solid paint). Returns 1 for a gradient. */
static int objc2_band_paint_lut(const uint8_t *p, float lut[][4],
                                double g[4], int swap_rb) {
  int ir = swap_rb ? 2 : 0;
  int ib = swap_rb ? 0 : 2;
  if (p[0] == 0u) {
    float a = objc2_cg_read_f32(p + 13);
    a = a < 0.0f ? 0.0f : (a > 1.0f ? 1.0f : a);
    float r = objc2_cg_read_f32(p + 1) * a * 255.0f;
    float gr = objc2_cg_read_f32(p + 5) * a * 255.0f;
    float b = objc2_cg_read_f32(p + 9) * a * 255.0f;
    lut[0][ir] = r;
    lut[0][1] = gr;
    lut[0][ib] = b;
    lut[0][3] = a * 255.0f;
    return 0;
  }
  for (int k = 0; k < 4; k++) {
    g[k] = (double)objc2_cg_read_f32(p + 1 + k * 4);
  }
  uint32_t n = objc2_cg_read_u32(p + 17);
  const uint8_t *sp = p + 21;
  for (int i = 0; i < OBJC2_BAND_LUT; i++) {
    float t = (float)i / (float)(OBJC2_BAND_LUT - 1);
    float c[4];
    uint32_t j = 0;
    while (j < n && objc2_cg_read_f32(sp + (size_t)j * 20u) < t) {
      j++;
    }
    if (j == 0u || j == n) {
      const uint8_t *s = sp + (size_t)(j == 0u ? 0u : n - 1u) * 20u;
      for (int k = 0; k < 4; k++) {
        c[k] = objc2_cg_read_f32(s + 4 + k * 4);
      }
    } else {
      const uint8_t *s0 = sp + (size_t)(j - 1u) * 20u;
      const uint8_t *s1 = sp + (size_t)j * 20u;
      float o0 = objc2_cg_read_f32(s0);
      float o1 = objc2_cg_read_f32(s1);
      float u = o1 - o0 > 1.0e-6f ? (t - o0) / (o1 - o0) : 1.0f;
      for (int k = 0; k < 4; k++) {
        float a0 = objc2_cg_read_f32(s0 + 4 + k * 4);
        float a1 = objc2_cg_read_f32(s1 + 4 + k * 4);
        c[k] = a0 + (a1 - a0) * u;
      }
    }
    float a = c[3] < 0.0f ? 0.0f : (c[3] > 1.0f ? 1.0f : c[3]);
    lut[i][ir] = c[0] * a * 255.0f;
    lut[i][1] = c[1] * a * 255.0f;
    lut[i][ib] = c[2] * a * 255.0f;
    lut[i][3] = a * 255.0f;
  }
  return 1;
}

static void objc2_band_release_tile(void *info, const void *data,
                                    size_t size) {
  (void)data;
  (void)size;
  free(info);
}

/* Device interval [lo, hi] the band covers at device x (run [s, e]). */
static inline void objc2_band_eval(const uint8_t *tops, const uint8_t *bots,
                                   uint32_t s, uint32_t e, double X0,
                                   double DX, double ya, double yb, double x,
                                   double *lo, double *hi) {
  double f = (x - X0) / DX;
  if (f < (double)s) {
    f = (double)s;
  }
  if (f > (double)e) {
    f = (double)e;
  }
  uint32_t i = (uint32_t)f;
  if (i >= e) {
    i = e - 1u;
  }
  double t = f - (double)i;
  double t0 = objc2_band_at(tops, i), t1 = objc2_band_at(tops, i + 1u);
  double b0 = objc2_band_at(bots, i), b1 = objc2_band_at(bots, i + 1u);
  double y1 = ya * (t0 + (t1 - t0) * t) + yb;
  double y2 = ya * (b0 + (b1 - b0) * t) + yb;
  *lo = y1 < y2 ? y1 : y2;
  *hi = y1 < y2 ? y2 : y1;
}

/* Rasterize one NaN-free run [s, e] (e > s). */
/* Source-over of one constant premultiplied color over n pixels. */
static void objc2_fill_over(uint8_t *restrict o, const uint8_t q[4], long n) {
  long i = 0;
  uint32_t inv = 255u - q[3];
#if defined(__ARM_NEON)
  if (n >= 16) {
    uint8x8_t invv = vdup_n_u8((uint8_t)inv);
    uint8x16_t qv[4];
    for (int c = 0; c < 4; c++) {
      qv[c] = vdupq_n_u8(q[c]);
    }
    for (; i + 16 <= n; i += 16) {
      uint8x16x4_t ov = vld4q_u8(o + i * 4);
      for (int c = 0; c < 4; c++) {
        uint16x8_t lo = vmull_u8(vget_low_u8(ov.val[c]), invv);
        uint16x8_t hi = vmull_u8(vget_high_u8(ov.val[c]), invv);
        uint8x8_t rl = vraddhn_u16(lo, vrshrq_n_u16(lo, 8));
        uint8x8_t rh = vraddhn_u16(hi, vrshrq_n_u16(hi, 8));
        ov.val[c] = vqaddq_u8(qv[c], vcombine_u8(rl, rh));
      }
      vst4q_u8(o + i * 4, ov);
    }
  }
#endif
  for (; i < n; i++) {
    for (int c = 0; c < 4; c++) {
      uint32_t v = (uint32_t)o[i * 4 + c] * inv + 128u;
      o[i * 4 + c] = (uint8_t)(q[c] + ((v + (v >> 8)) >> 8));
    }
  }
}

#define OBJC2_BAND_GROUP 8

/* The modelled clip and alpha resolved for a run of direct writes. */
typedef struct {
  long xa, xb, ya, yb;  /* visible device pixels */
  long fxa, fxb;        /* the partly covered edge columns (or -1) */
  long fya, fyb;
  float kxa, kxb, kya, kyb, ga;
} objc2_dclip;

static int objc2_direct_clip_resolve(const objc2_direct *d, objc2_dclip *c) {
  int k = d->depth;
  c->ga = d->alpha[k];
  c->xa = 0;
  c->ya = 0;
  c->xb = d->w;
  c->yb = d->h;
  if (c->ga <= 0.0f || !objc2_direct_box(d, &c->xa, &c->xb, &c->ya, &c->yb)) {
    return 0;
  }
  c->kxa = (float)objc2_span_cover((double)c->xa, (double)c->xa + 1.0, d->cx0[k], d->cx1[k]);
  c->kxb = (float)objc2_span_cover((double)(c->xb - 1), (double)c->xb, d->cx0[k], d->cx1[k]);
  c->kya = (float)objc2_span_cover((double)c->ya, (double)c->ya + 1.0, d->cy0[k], d->cy1[k]);
  c->kyb = (float)objc2_span_cover((double)(c->yb - 1), (double)c->yb, d->cy0[k], d->cy1[k]);
  c->fxa = c->kxa < 0.999f ? c->xa : -1;
  c->fxb = (c->xb - 1 > c->xa && c->kxb < 0.999f) ? c->xb - 1 : -1;
  c->fya = c->kya < 0.999f ? c->ya : -1;
  c->fyb = (c->yb - 1 > c->ya && c->kyb < 0.999f) ? c->yb - 1 : -1;
  return 1;
}

static inline float objc2_direct_clip_k(const objc2_dclip *c, long x, long y) {
  float k = c->ga;
  if (x == c->fxa) {
    k *= c->kxa;
  }
  if (x == c->fxb) {
    k *= c->kxb;
  }
  if (y == c->fya) {
    k *= c->kya;
  }
  if (y == c->fyb) {
    k *= c->kyb;
  }
  return k;
}

/* One premultiplied pixel over device pixel (x, y). */
static inline void objc2_direct_px(const objc2_direct *d, const objc2_dclip *c,
                                   long x, long y, const uint8_t s[4]) {
  if (x < c->xa || x >= c->xb || y < c->ya || y >= c->yb) {
    return;
  }
  uint8_t *o = d->data + (size_t)(d->h - 1 - y) * d->bpr + (size_t)x * 4u;
  float k = objc2_direct_clip_k(c, x, y);
  if (k >= 0.999f) {
    uint32_t inv = 255u - s[3];
    for (int ch = 0; ch < 4; ch++) {
      uint32_t v = (uint32_t)o[ch] * inv + 128u;
      o[ch] = (uint8_t)(s[ch] + ((v + (v >> 8)) >> 8));
    }
  } else {
    objc2_blend_over_k(o, s, 1, k);
  }
}

/* A constant color over device row y, columns [x, x + n). */
static void objc2_direct_run(const objc2_direct *d, const objc2_dclip *c,
                             long x, long n, long y, const uint8_t q[4]) {
  if (y < c->ya || y >= c->yb) {
    return;
  }
  long a = x < c->xa ? c->xa : x, b = x + n > c->xb ? c->xb : x + n;
  if (b <= a) {
    return;
  }
  if (a == c->fxa) {
    objc2_direct_px(d, c, a, y, q);
    a++;
  }
  if (b - 1 == c->fxb && b > a) {
    objc2_direct_px(d, c, b - 1, y, q);
    b--;
  }
  if (b <= a) {
    return;
  }
  float k = c->ga;
  if (y == c->fya) {
    k *= c->kya;
  }
  if (y == c->fyb) {
    k *= c->kyb;
  }
  uint8_t *o = d->data + (size_t)(d->h - 1 - y) * d->bpr + (size_t)a * 4u;
  if (k >= 0.999f) {
    objc2_fill_over(o, q, b - a);
  } else {
    for (long i = 0; i < b - a; i++) {
      objc2_blend_over_k(o + i * 4, q, 1, k);
    }
  }
}

/* A band tile without x-varying paint blended straight into the bitmap:
 * rows fully covered across a group of OBJC2_BAND_GROUP columns go out as
 * constant-color runs, the rest of each column (its edges) pixel by pixel. */
static void objc2_band_direct(const objc2_direct *dir, double lo[][OBJC2_BAND_SUB],
                              double hi[][OBJC2_BAND_SUB], const double *hcov,
                              long t0, long tw, long y_base, long th,
                              float lut[][4], int is_grad, const double gd[4]) {
  enum { NG = OBJC2_BAND_TILE / OBJC2_BAND_GROUP };
  objc2_dclip clip;
  if (!objc2_direct_clip_resolve(dir, &clip)) {
    return;
  }
  long j0[OBJC2_BAND_TILE], j1[OBJC2_BAND_TILE], f0[OBJC2_BAND_TILE],
      f1[OBJC2_BAND_TILE];
  long g0[NG], g1[NG];
  long ng = (tw + OBJC2_BAND_GROUP - 1) / OBJC2_BAND_GROUP;
  for (long ci = 0; ci < tw; ci++) {
    j0[ci] = j1[ci] = f0[ci] = f1[ci] = 0;
    if (hcov[ci] <= 0.0) {
      continue;
    }
    double in_lo = -INFINITY, in_hi = INFINITY, out_lo = INFINITY, out_hi = -INFINITY;
    for (int k = 0; k < OBJC2_BAND_SUB; k++) {
      in_lo = lo[ci][k] > in_lo ? lo[ci][k] : in_lo;
      in_hi = hi[ci][k] < in_hi ? hi[ci][k] : in_hi;
      out_lo = lo[ci][k] < out_lo ? lo[ci][k] : out_lo;
      out_hi = hi[ci][k] > out_hi ? hi[ci][k] : out_hi;
    }
    long a = (long)floor(out_lo), b = (long)ceil(out_hi);
    a = a < y_base ? y_base : a;
    b = b > y_base + th ? y_base + th : b;
    if (b <= a) {
      continue;
    }
    j0[ci] = a;
    j1[ci] = b;
    if (hcov[ci] >= 1.0) {
      long fa = (long)ceil(in_lo), fb = (long)floor(in_hi);
      fa = fa < a ? a : fa;
      fb = fb > b ? b : fb;
      if (fb > fa) {
        f0[ci] = fa;
        f1[ci] = fb;
      }
    }
  }
  /* Rows full across each whole group. */
  for (long g = 0; g < ng; g++) {
    long a = g * OBJC2_BAND_GROUP, b = a + OBJC2_BAND_GROUP;
    g0[g] = LONG_MIN;
    g1[g] = LONG_MAX;
    if (b > tw) {
      g0[g] = g1[g] = 0;
      continue;
    }
    for (long ci = a; ci < b; ci++) {
      if (f1[ci] <= f0[ci]) {
        g0[g] = g1[g] = 0;
        break;
      }
      g0[g] = f0[ci] > g0[g] ? f0[ci] : g0[g];
      g1[g] = f1[ci] < g1[g] ? f1[ci] : g1[g];
    }
    if (g1[g] < g0[g]) {
      g1[g] = g0[g];
    }
  }
  uint8_t stack_rowq[1024][4];
  float stack_rowf[1024][4];
  uint8_t (*rowq)[4] = stack_rowq;
  float (*rowf)[4] = stack_rowf;
  if (th > 1024) {
    rowq = (uint8_t (*)[4])malloc((size_t)th * 4u);
    rowf = (float (*)[4])malloc((size_t)th * sizeof(float[4]));
    if (rowq == NULL || rowf == NULL) {
      free(rowq);
      free(rowf);
      return;
    }
  }
  for (long r = 0; r < th; r++) {
    const float *c = lut[0];
    if (is_grad) {
      double t = ((double)(y_base + r) + 0.5 - gd[1]) * gd[3];
      int li = t <= 0.0   ? 0
               : t >= 1.0 ? OBJC2_BAND_LUT - 1
                          : (int)(t * (double)(OBJC2_BAND_LUT - 1) + 0.5);
      c = lut[li];
    }
    for (int k = 0; k < 4; k++) {
      rowf[r][k] = c[k];
      rowq[r][k] = (uint8_t)(c[k] + 0.5f);
    }
  }
  /* Group runs, a row at a time. */
  long ylo = y_base > clip.ya ? y_base : clip.ya;
  long yhi = y_base + th < clip.yb ? y_base + th : clip.yb;
  for (long j = ylo; j < yhi; j++) {
    long g = 0;
    while (g < ng) {
      if (!(j >= g0[g] && j < g1[g])) {
        g++;
        continue;
      }
      long s = g;
      while (g < ng && j >= g0[g] && j < g1[g]) {
        g++;
      }
      objc2_direct_run(dir, &clip, t0 + s * OBJC2_BAND_GROUP,
                       (g - s) * OBJC2_BAND_GROUP, j, rowq[j - y_base]);
    }
  }
  /* Everything else, per column. */
  for (long ci = 0; ci < tw; ci++) {
    if (j1[ci] <= j0[ci]) {
      continue;
    }
    long g = ci / OBJC2_BAND_GROUP;
    long ga0 = g0[g], ga1 = g1[g];
    long x = t0 + ci;
    if (x < clip.xa || x >= clip.xb) {
      continue;
    }
    for (long j = j0[ci]; j < j1[ci]; j++) {
      if (j >= ga0 && j < ga1) {
        j = ga1 - 1;
        continue;
      }
      long r = j - y_base;
      if (j >= f0[ci] && j < f1[ci]) {
        objc2_direct_px(dir, &clip, x, j, rowq[r]);
        continue;
      }
      double r0 = (double)j, r1 = r0 + 1.0, acc = 0.0;
      for (int k = 0; k < OBJC2_BAND_SUB; k++) {
        double a = lo[ci][k] > r0 ? lo[ci][k] : r0;
        double b = hi[ci][k] < r1 ? hi[ci][k] : r1;
        if (b > a) {
          acc += b - a;
        }
      }
      float fc = (float)(acc / (double)OBJC2_BAND_SUB * hcov[ci]);
      if (fc <= 0.0f) {
        continue;
      }
      uint8_t p[4];
      for (int k = 0; k < 4; k++) {
        p[k] = (uint8_t)(rowf[r][k] * fc + 0.5f);
      }
      objc2_direct_px(dir, &clip, x, j, p);
    }
  }
  if (th > 1024) {
    free(rowq);
    free(rowf);
  }
}

static void objc2_band_run(CGContextRef ctx, const objc2_direct *dir,
                           CGColorSpaceRef space,
                           const uint8_t *tops, const uint8_t *bots,
                           uint32_t s, uint32_t e, double X0, double DX,
                           double ya, double yb, CGRect clip,
                           float lut[][4], int is_grad, const double gd[4]) {
  double xs = X0 + DX * (double)s;
  double xe = X0 + DX * (double)e;
  double cx0 = xs > CGRectGetMinX(clip) ? xs : CGRectGetMinX(clip);
  double cx1 = xe < CGRectGetMaxX(clip) ? xe : CGRectGetMaxX(clip);
  double cy0 = CGRectGetMinY(clip);
  double cy1 = CGRectGetMaxY(clip);
  if (cx1 <= cx0 || cy1 <= cy0) {
    return;
  }
  long c_first = (long)floor(cx0);
  long c_end = (long)ceil(cx1);
  double lo[OBJC2_BAND_TILE][OBJC2_BAND_SUB];
  double hi[OBJC2_BAND_TILE][OBJC2_BAND_SUB];
  double hcov[OBJC2_BAND_TILE];
  for (long t0 = c_first; t0 < c_end; t0 += OBJC2_BAND_TILE) {
    long tw = c_end - t0 < OBJC2_BAND_TILE ? c_end - t0 : OBJC2_BAND_TILE;
    double ymin = INFINITY, ymax = -INFINITY;
    for (long ci = 0; ci < tw; ci++) {
      double a = (double)(t0 + ci), b = a + 1.0;
      if (a < xs) {
        a = xs;
      }
      if (b > xe) {
        b = xe;
      }
      hcov[ci] = b > a ? b - a : 0.0;
      if (hcov[ci] <= 0.0) {
        continue;
      }
      for (int k = 0; k < OBJC2_BAND_SUB; k++) {
        double x = a + (b - a) * ((double)k + 0.5) / (double)OBJC2_BAND_SUB;
        objc2_band_eval(tops, bots, s, e, X0, DX, ya, yb, x, &lo[ci][k],
                        &hi[ci][k]);
        if (lo[ci][k] < ymin) {
          ymin = lo[ci][k];
        }
        if (hi[ci][k] > ymax) {
          ymax = hi[ci][k];
        }
      }
    }
    if (ymin < cy0) {
      ymin = cy0;
    }
    if (ymax > cy1) {
      ymax = cy1;
    }
    if (!(ymax > ymin)) {
      continue;
    }
    long y_base = (long)floor(ymin);
    long th = (long)ceil(ymax) - y_base;
    if (th <= 0 || th > 32768) {
      continue;
    }
    if (objc2_direct_ok(dir) && !(is_grad && fabs(gd[2]) > 1.0e-12)) {
      objc2_band_direct(dir, lo, hi, hcov, t0, tw, y_base, th, lut, is_grad, gd);
      continue;
    }
    size_t bpr = (size_t)tw * 4u;
    uint8_t *px = (uint8_t *)calloc((size_t)th, bpr);
    /* Per-row colors: premultiplied floats and the packed fully covered
     * pixel (a solid paint or a gradient that only varies with y). */
    float (*rowf)[4] = (float (*)[4])malloc((size_t)th * sizeof(float[4]));
    uint32_t *rowp = (uint32_t *)malloc((size_t)th * sizeof(uint32_t));
    if (px == NULL || rowf == NULL || rowp == NULL) {
      free(px);
      free(rowf);
      free(rowp);
      return;
    }
    int per_pixel = is_grad && fabs(gd[2]) > 1.0e-12;
    for (long r = 0; r < th; r++) {
      const float *c = lut[0];
      if (is_grad && !per_pixel) {
        double t = ((double)(y_base + r) + 0.5 - gd[1]) * gd[3];
        int li = t <= 0.0   ? 0
                 : t >= 1.0 ? OBJC2_BAND_LUT - 1
                            : (int)(t * (double)(OBJC2_BAND_LUT - 1) + 0.5);
        c = lut[li];
      }
      for (int k = 0; k < 4; k++) {
        rowf[r][k] = c[k];
      }
      uint8_t q[4];
      for (int k = 0; k < 4; k++) {
        q[k] = (uint8_t)(c[k] + 0.5f);
      }
      memcpy(&rowp[r], q, 4);
    }
    for (long ci = 0; ci < tw; ci++) {
      double hc = hcov[ci];
      if (hc <= 0.0) {
        continue;
      }
      double in_lo = -INFINITY, in_hi = INFINITY;
      double out_lo = INFINITY, out_hi = -INFINITY;
      for (int k = 0; k < OBJC2_BAND_SUB; k++) {
        if (lo[ci][k] > in_lo) {
          in_lo = lo[ci][k];
        }
        if (hi[ci][k] < in_hi) {
          in_hi = hi[ci][k];
        }
        if (lo[ci][k] < out_lo) {
          out_lo = lo[ci][k];
        }
        if (hi[ci][k] > out_hi) {
          out_hi = hi[ci][k];
        }
      }
      long j0 = (long)floor(out_lo);
      long j1 = (long)ceil(out_hi);
      if (j0 < y_base) {
        j0 = y_base;
      }
      if (j1 > y_base + th) {
        j1 = y_base + th;
      }
      /* Rows inside every sub-column's interval are fully covered. */
      long f0 = (long)ceil(in_lo);
      long f1 = (long)floor(in_hi);
      if (f0 < j0) {
        f0 = j0;
      }
      if (f1 > j1) {
        f1 = j1;
      }
      if (f1 < f0) {
        f0 = f1 = j0;
      }
      double xc = (double)(t0 + ci) + 0.5;
      uint8_t *col = px + (size_t)ci * 4u;
      for (long j = j0; j < j1; j++) {
        uint8_t *dst = col + (size_t)(y_base + th - 1 - j) * bpr;
        long r = j - y_base;
        int full = j >= f0 && j < f1;
        if (full && hc >= 1.0 && !per_pixel) {
          memcpy(dst, &rowp[r], 4);
          continue;
        }
        double cov;
        if (full) {
          cov = 1.0;
        } else {
          double r0 = (double)j, r1 = r0 + 1.0;
          double acc = 0.0;
          for (int k = 0; k < OBJC2_BAND_SUB; k++) {
            double a = lo[ci][k] > r0 ? lo[ci][k] : r0;
            double b = hi[ci][k] < r1 ? hi[ci][k] : r1;
            if (b > a) {
              acc += b - a;
            }
          }
          cov = acc / (double)OBJC2_BAND_SUB;
        }
        cov *= hc;
        if (cov <= 0.0) {
          continue;
        }
        const float *c = rowf[r];
        if (per_pixel) {
          double t = (xc - gd[0]) * gd[2] + ((double)j + 0.5 - gd[1]) * gd[3];
          int li = t <= 0.0   ? 0
                   : t >= 1.0 ? OBJC2_BAND_LUT - 1
                              : (int)(t * (double)(OBJC2_BAND_LUT - 1) + 0.5);
          c = lut[li];
        }
        float fc = (float)cov;
        dst[0] = (uint8_t)(c[0] * fc + 0.5f);
        dst[1] = (uint8_t)(c[1] * fc + 0.5f);
        dst[2] = (uint8_t)(c[2] * fc + 0.5f);
        dst[3] = (uint8_t)(c[3] * fc + 0.5f);
      }
    }
    free(rowf);
    free(rowp);
    if (objc2_direct_blend(dir, px, t0, y_base, tw, th)) {
      free(px);
      continue;
    }
    CGDataProviderRef dp = CGDataProviderCreateWithData(
        px, px, (size_t)th * bpr, objc2_band_release_tile);
    if (dp == NULL) {
      free(px);
      return;
    }
    CGImageRef img = CGImageCreate(
        (size_t)tw, (size_t)th, 8, 32, bpr, space,
        (CGBitmapInfo)(kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big),
        dp, NULL, false, kCGRenderingIntentDefault);
    CGDataProviderRelease(dp);
    if (img != NULL) {
      CGContextDrawImage(
          ctx, CGRectMake((CGFloat)t0, (CGFloat)y_base, (CGFloat)tw, (CGFloat)th),
          img);
      CGImageRelease(img);
    }
  }
}

/* Band as paths (one closed polygon per run) for the fallback. */
static void objc2_band_add_paths(CGContextRef ctx, const uint8_t *tops,
                                 const uint8_t *bots, uint32_t n, double x0,
                                 double dx) {
  CGContextBeginPath(ctx);
  uint32_t i = 0;
  while (i < n) {
    while (i < n && (isnan(objc2_band_at(tops, i)) || isnan(objc2_band_at(bots, i)))) {
      i++;
    }
    uint32_t s = i;
    while (i < n && !(isnan(objc2_band_at(tops, i)) || isnan(objc2_band_at(bots, i)))) {
      i++;
    }
    if (i - s < 2u) {
      continue;
    }
    CGContextMoveToPoint(ctx, x0 + dx * s, objc2_band_at(tops, s));
    for (uint32_t k = s + 1u; k < i; k++) {
      CGContextAddLineToPoint(ctx, x0 + dx * k, objc2_band_at(tops, k));
    }
    for (uint32_t k = i; k-- > s;) {
      CGContextAddLineToPoint(ctx, x0 + dx * k, objc2_band_at(bots, k));
    }
    CGContextClosePath(ctx);
  }
}

static int objc2_cg_fill_band(CGContextRef ctx, const objc2_direct *dir,
                              const uint8_t *tops,
                              const uint8_t *bots, uint32_t n, double x0,
                              double dx, const uint8_t *paint,
                              size_t paint_len) {
  CGAffineTransform m = CGContextGetCTM(ctx);
  double DX = m.a * dx;
  int fast = objc2_cg_fast_paths && fabs(m.b) < 1.0e-9 && fabs(m.c) < 1.0e-9 && DX > 1.0e-9 &&
             fabs(m.d) > 1.0e-9;
  CGColorSpaceRef space = objc2_cg_color_space(1);
  if (fast && space != NULL) {
    float lut[OBJC2_BAND_LUT][4];
    double g[4] = {0, 0, 0, 0};
    int swap_rb = (objc2_direct_ok(dir) && dir->bgra) ? 1 : 0;
    int is_grad = objc2_band_paint_lut(paint, lut, g, swap_rb);
    double gd[4] = {0, 0, 0, 0};
    if (is_grad) {
      /* Gradient line in device space: t = (p - P0) . (P1 - P0) / |P1 - P0|^2. */
      double p0x = m.a * g[0] + m.tx, p0y = m.d * g[1] + m.ty;
      double p1x = m.a * g[2] + m.tx, p1y = m.d * g[3] + m.ty;
      double vx = p1x - p0x, vy = p1y - p0y;
      double len2 = vx * vx + vy * vy;
      gd[0] = p0x;
      gd[1] = p0y;
      gd[2] = len2 > 1.0e-12 ? vx / len2 : 0.0;
      gd[3] = len2 > 1.0e-12 ? vy / len2 : 0.0;
    }
    CGRect clip = CGRectApplyAffineTransform(CGContextGetClipBoundingBox(ctx), m);
    double X0 = m.a * x0 + m.tx;
    CGContextSaveGState(ctx);
    CGContextConcatCTM(ctx, CGAffineTransformInvert(m));
    CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
    uint32_t i = 0;
    while (i < n) {
      while (i < n && (isnan(objc2_band_at(tops, i)) || isnan(objc2_band_at(bots, i)))) {
        i++;
      }
      uint32_t s = i;
      while (i < n && !(isnan(objc2_band_at(tops, i)) || isnan(objc2_band_at(bots, i)))) {
        i++;
      }
      if (i - s >= 2u) {
        objc2_band_run(ctx, dir, space, tops, bots, s, i - 1u, X0, DX, m.d, m.ty,
                       clip, lut, is_grad, gd);
      }
    }
    CGContextRestoreGState(ctx);
    return 1;
  }
  float rgba[4] = {0, 0, 0, 0};
  float line[4] = {0, 0, 0, 0};
  CGGradientRef grad = NULL;
  if (objc2_cg_read_paint(paint, paint_len, rgba, line, &grad) == 0u) {
    return 0;
  }
  objc2_band_add_paths(ctx, tops, bots, n, x0, dx);
  if (grad != NULL) {
    CGContextSaveGState(ctx);
    objc2_cg_paint_gradient_clip(ctx, grad, line, 0);
    CGContextRestoreGState(ctx);
    CGGradientRelease(grad);
  } else {
    CGContextSetRGBFillColor(ctx, rgba[0], rgba[1], rgba[2], rgba[3]);
    CGContextFillPath(ctx);
  }
  return 1;
}


/* Bitmap context helper over a malloc/calloc'd buffer that outlives it: draw,
 * then objc2_cg_bitmap_context_detach_image turns the pixels into a CGImage
 * that owns them. */
static void *objc2_cg_bitmap_context_detachable_impl(int32_t width,
                                                     int32_t height,
                                                     int32_t premultiplied,
                                                     int bgra, CGImageRef base) {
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
  int copy_base = (base != NULL && CGImageGetWidth(base) == (size_t)width &&
                   CGImageGetHeight(base) == (size_t)height);
  size_t byte_len = (size_t)height * ((size_t)width * 4u);
  void *data = copy_base ? malloc(byte_len) : calloc((size_t)height, (size_t)width * 4u);
  if (data == NULL) {
    return NULL;
  }
  CGBitmapInfo info =
      bgra ? (CGBitmapInfo)((premultiplied ? kCGImageAlphaPremultipliedFirst
                                          : kCGImageAlphaNoneSkipFirst) |
                            kCGBitmapByteOrder32Little)
           : (CGBitmapInfo)((premultiplied ? kCGImageAlphaPremultipliedLast
                                          : kCGImageAlphaNoneSkipLast) |
                            kCGBitmapByteOrder32Big);
  CGContextRef ctx = CGBitmapContextCreate(data, (size_t)width, (size_t)height,
                                           8, (size_t)width * 4u, space, info);
  if (ctx == NULL) {
    free(data);
    return NULL;
  }
  if (copy_base) {
    CGContextSaveGState(ctx);
    CGContextSetBlendMode(ctx, kCGBlendModeCopy);
    CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
    CGContextDrawImage(ctx, CGRectMake(0, 0, (CGFloat)width, (CGFloat)height),
                       base);
    CGContextRestoreGState(ctx);
  }
  objc2_cg_pristine = ctx;
  return (void *)ctx;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_bitmap_context_rgba8_detachable(int32_t width, int32_t height,
                                               int32_t premultiplied) {
  return objc2_cg_bitmap_context_detachable_impl(width, height, premultiplied, 0,
                                                   NULL);
}

MOONBIT_FFI_EXPORT
void *objc2_cg_bitmap_context_rgba8_detachable_from(int32_t width, int32_t height,
                                                    int32_t premultiplied,
                                                    CGImageRef base) {
  return objc2_cg_bitmap_context_detachable_impl(width, height, premultiplied, 0,
                                                   base);
}

MOONBIT_FFI_EXPORT
void *objc2_cg_bitmap_context_bgra8_detachable(int32_t width, int32_t height,
                                               int32_t premultiplied) {
  return objc2_cg_bitmap_context_detachable_impl(width, height, premultiplied, 1,
                                                   NULL);
}

MOONBIT_FFI_EXPORT
void *objc2_cg_bitmap_context_bgra8_detachable_from(int32_t width, int32_t height,
                                                    int32_t premultiplied,
                                                    CGImageRef base) {
  return objc2_cg_bitmap_context_detachable_impl(width, height, premultiplied, 1,
                                                   base);
}

/* Consumes ctx (from objc2_cg_bitmap_context_rgba8_detachable): returns a +1
 * CGImage over its pixels, or NULL (pixels freed). */
MOONBIT_FFI_EXPORT
void *objc2_cg_bitmap_context_detach_image(CGContextRef ctx) {
  if (ctx == NULL) {
    return NULL;
  }
  void *data = CGBitmapContextGetData(ctx);
  size_t w = CGBitmapContextGetWidth(ctx);
  size_t h = CGBitmapContextGetHeight(ctx);
  size_t bpr = CGBitmapContextGetBytesPerRow(ctx);
  CGBitmapInfo info = CGBitmapContextGetBitmapInfo(ctx);
  CGColorSpaceRef space = CGColorSpaceRetain(CGBitmapContextGetColorSpace(ctx));
  if (objc2_cg_pristine == ctx) {
    objc2_cg_pristine = NULL;
  }
  if (objc2_cg_session.ctx == ctx) {
    objc2_cg_session.active = 0;
    objc2_cg_session.ctx = NULL;
  }
  CGContextFlush(ctx);
  CGContextRelease(ctx);
  CGImageRef img = NULL;
  if (data != NULL) {
    CGDataProviderRef dp =
        CGDataProviderCreateWithData(data, data, bpr * h, objc2_band_release_tile);
    if (dp != NULL) {
      img = CGImageCreate(w, h, 8, 32, bpr, space, info, dp, NULL, false,
                          kCGRenderingIntentDefault);
      CGDataProviderRelease(dp);
    } else {
      free(data);
    }
  }
  CGColorSpaceRelease(space);
  return (void *)img;
}

/* ---- Round-joined solid strokes -------------------------------------- *
 * The replay records the current path's points (user space, curves
 * flattened) next to CoreGraphics. A solid, undashed, round-capped and
 * round-joined stroke under an axis-aligned uniform-scale transform is then
 * rasterized here as the union of its segment capsules (coverage = the
 * best segment's distance ramp, so joins and overlaps never double up) into
 * small premultiplied tiles composited as images, like FILL_BAND. Other
 * strokes keep CGContextStrokePath. */

typedef struct {
  float *xy;     /* interleaved x, y */
  uint8_t *move; /* 1 where a sub-path starts */
  uint8_t *closed_at; /* 1 on the last point of a closed sub-path */
  size_t n, cap;
  int ok;
  float cx, cy; /* current point */
  size_t sub;   /* index of the current sub-path's first point */
} objc2_path_rec;

static void objc2_rec_reset(objc2_path_rec *r) {
  r->n = 0;
  r->ok = 1;
  r->sub = 0;
}

static void objc2_rec_push(objc2_path_rec *r, float x, float y, int move) {
  if (!r->ok) {
    return;
  }
  if (r->n == r->cap) {
    size_t nc = r->cap ? r->cap * 2u : 256u;
    if (nc > 8000000u) {
      r->ok = 0;
      return;
    }
    float *xy = (float *)realloc(r->xy, nc * 2u * sizeof(float));
    if (xy == NULL) {
      r->ok = 0;
      return;
    }
    r->xy = xy;
    uint8_t *mv = (uint8_t *)realloc(r->move, nc);
    if (mv == NULL) {
      r->ok = 0;
      return;
    }
    r->move = mv;
    uint8_t *cl = (uint8_t *)realloc(r->closed_at, nc);
    if (cl == NULL) {
      r->ok = 0;
      return;
    }
    r->closed_at = cl;
    r->cap = nc;
  }
  if (move) {
    r->sub = r->n;
  }
  r->xy[r->n * 2u] = x;
  r->xy[r->n * 2u + 1u] = y;
  r->move[r->n] = (uint8_t)(move || r->n == 0u);
  r->closed_at[r->n] = 0;
  r->n++;
  r->cx = x;
  r->cy = y;
}

/* Flatten a cubic (quads are raised to cubics) into about one point per
 * device pixel of control-polygon length. */
static void objc2_rec_cubic(objc2_path_rec *r, CGContextRef ctx, float c1x,
                            float c1y, float c2x, float c2y, float x, float y) {
  if (!r->ok) {
    return;
  }
  CGAffineTransform m = CGContextGetCTM(ctx);
  double s = sqrt(fabs(m.a * m.d - m.b * m.c));
  double len = hypot(c1x - r->cx, c1y - r->cy) + hypot(c2x - c1x, c2y - c1y) +
               hypot(x - c2x, y - c2y);
  int steps = (int)ceil(len * s / 1.5);
  steps = steps < 2 ? 2 : (steps > 256 ? 256 : steps);
  float x0 = r->cx, y0 = r->cy;
  for (int i = 1; i <= steps; i++) {
    float t = (float)i / (float)steps, u = 1.0f - t;
    float a = u * u * u, b = 3.0f * u * u * t, c = 3.0f * u * t * t, d = t * t * t;
    objc2_rec_push(r, a * x0 + b * c1x + c * c2x + d * x,
                   a * y0 + b * c1y + c * c2y + d * y, 0);
  }
}

static void objc2_rec_close(objc2_path_rec *r) {
  if (!r->ok || r->n == 0u) {
    return;
  }
  r->closed_at[r->n - 1u] = 1;
  /* A following segment starts from the sub-path start. */
  r->cx = r->xy[r->sub * 2u];
  r->cy = r->xy[r->sub * 2u + 1u];
}

#define OBJC2_STROKE_TOUCH 6u

typedef struct objc2_seg_s {
  float x0, y0, x1, y1;
  /* Connected segments share a chain id. Neighbours within a chain (a
   * join) are not supersampled together: each one's coverage already
   * includes the round join, and their union differs from the larger
   * only inside the turn. */
  int32_t chain;
} objc2_seg;

/* CDF of the offset, along a unit direction (a, b) = (|nx|, |ny|), of a
 * uniform point in a unit pixel from the pixel centre: the convolution of
 * boxes of widths a and b. */
static inline double objc2_px_cdf(double u, double p, double q) {
  /* p <= q */
  double h = 0.5 * (p + q);
  if (u <= -h) {
    return 0.0;
  }
  if (u >= h) {
    return 1.0;
  }
  double k = 0.5 * (q - p);
  if (p < 1.0e-6) {
    return 0.5 + u / q;
  }
  if (u < -k) {
    double v = u + h;
    return v * v / (2.0 * p * q);
  }
  if (u > k) {
    double v = h - u;
    return 1.0 - v * v / (2.0 * p * q);
  }
  return 0.5 + u / q;
}

/* Supersampled coverage of the pixel at (px0, py0) by the union of
 * capsules segs[idx[0..n)] (or the one capsule s when idx is NULL). */
static inline double objc2_capsule_ss(const struct objc2_seg_s *s,
                                      const struct objc2_seg_s *segs,
                                      const int32_t *idx, int n, double px0,
                                      double py0, double hw);

static inline double objc2_seg_dist(const objc2_seg *s, double px, double py) {
  double dx = s->x1 - s->x0, dy = s->y1 - s->y0;
  double l2 = dx * dx + dy * dy;
  double t = l2 > 1.0e-12 ? ((px - s->x0) * dx + (py - s->y0) * dy) / l2 : 0.0;
  t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
  double ex = s->x0 + dx * t - px, ey = s->y0 + dy * t - py;
  return sqrt(ex * ex + ey * ey);
}

static inline double objc2_capsule_ss(const struct objc2_seg_s *s,
                                      const struct objc2_seg_s *segs,
                                      const int32_t *idx, int n, double px0,
                                      double py0, double hw) {
  /* Thin strokes cover few samples of a coarse grid. */
  int g = hw < 1.0 ? 8 : 4;
  double st = 1.0 / g;
  int hits = 0;
  for (int sy = 0; sy < g; sy++) {
    for (int sx = 0; sx < g; sx++) {
      double qx = px0 + st * (sx + 0.5), qy = py0 + st * (sy + 0.5);
      if (idx == NULL) {
        hits += objc2_seg_dist(s, qx, qy) <= hw;
        continue;
      }
      for (int k = 0; k < n; k++) {
        if (objc2_seg_dist(&segs[idx[k]], qx, qy) <= hw) {
          hits++;
          break;
        }
      }
    }
  }
  return (double)hits / (double)(g * g);
}

typedef struct {
  double dx, dy, len, inv_l2, tx, ty, p, q, e, lx, hx, ly, hy;
} objc2_segg;

/* One pixel of a stroke tile against segment k (inside the tile loop of
 * objc2_cg_fast_stroke, at row rr; `continue` skips the pixel). */
#define OBJC2_STROKE_PIXEL(C_) \
  do { \
    double pxc = (double)(C_) + 0.5; \
    double rx = pxc - s->x0; \
    size_t col_at = (size_t)((C_) - t0); \
    double pyc = (double)rr + 0.5; \
    double ry = pyc - s->y0; \
    double along_n = rx * g->dx + ry * g->dy; /* t * l2 */ \
    double t = along_n * g->inv_l2; \
    t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t); \
    double ex = rx - g->dx * t, ey = ry - g->dy * t; \
    double d2 = ex * ex + ey * ey; \
    if (d2 >= r_out2) { \
      continue; \
    } \
    long trow = y_top - 1 - rr; \
    size_t at = col_at + (size_t)trow * (size_t)tw; \
    if (rmin[trow] > (int32_t)col_at) { \
      rmin[trow] = (int32_t)col_at; \
    } \
    if (rmax[trow] < (int32_t)col_at) { \
      rmax[trow] = (int32_t)col_at; \
    } \
    if (d2 <= r_in2) { \
      cov[at] = 1.0f; \
      continue; \
    } \
    if (cov[at] >= 1.0f) { \
      continue; \
    } \
    double v; \
    double along = g->len > 1.0e-6 ? along_n / g->len : -1.0; \
    if (along >= g->e && along <= g->len - g->e) { \
      double sd = rx * -g->ty + ry * g->tx; \
      v = objc2_px_cdf(hw - sd, g->p, g->q) - objc2_px_cdf(-hw - sd, g->p, g->q); \
    } else if (hw >= 1.0) { \
      /* Near an end: the cap edge, locally straight across the \
       * direction to the nearest point. */ \
      double dd = sqrt(d2); \
      double nx = dd > 1.0e-9 ? fabs(ex / dd) : 1.0, ny = dd > 1.0e-9 ? fabs(ey / dd) : 0.0; \
      double np = nx < ny ? nx : ny, nq = nx < ny ? ny : nx; \
      v = objc2_px_cdf(hw - dd, np, nq) - objc2_px_cdf(-hw - dd, np, nq); \
    } else { \
      v = objc2_capsule_ss(s, NULL, NULL, 0, pxc - 0.5, pyc - 0.5, hw); \
    } \
    if (v <= 0.0) { \
      continue; \
    } \
    float fv = v >= 1.0 ? 1.0f : (float)v; \
    if (fv > cov[at]) { \
      cov[at] = fv; \
    } \
    if (fv < 1.0f && nt[at] < OBJC2_STROKE_TOUCH) { \
      int32_t *tl = touch + at * OBJC2_STROKE_TOUCH; \
      float *tv = touchv + at * OBJC2_STROKE_TOUCH; \
      int same = 0; \
      for (uint8_t qn = 0; qn < nt[at]; qn++) { \
        if (segs[tl[qn]].chain == s->chain && labs((long)tl[qn] - (long)k) <= 2) { \
          /* Keep the chain's best-covering member. */ \
          if (fv > tv[qn]) { \
            tl[qn] = (int32_t)k; \
            tv[qn] = fv; \
          } \
          same = 1; \
          break; \
        } \
      } \
      if (!same) { \
        tl[nt[at]] = (int32_t)k; \
        tv[nt[at]] = fv; \
        nt[at]++; \
      } \
    } \
  } while (0)

typedef struct {
  objc2_seg *segs;
  size_t segs_cap;
  objc2_segg *geo;
  size_t geo_cap;
  float *cov;
  uint8_t *nt;
  int32_t *touch;
  float *touchv;
  size_t tmax_cap;
  int32_t *rmin;
  int32_t *rmax;
  size_t r_cap;
  uint8_t rowpx[OBJC2_BAND_TILE * 4u];
} objc2_stroke_scratch;

typedef struct {
  objc2_stroke_scratch stroke;
  objc2_path_rec rec;
  int key_bound;
} objc2_tl_state;

static _Thread_local objc2_tl_state objc2_tl;
static dispatch_once_t objc2_tl_key_once;
static pthread_key_t objc2_tl_key;

static void objc2_stroke_scratch_free(objc2_stroke_scratch *sc) {
  free(sc->segs);
  free(sc->geo);
  free(sc->cov);
  free(sc->nt);
  free(sc->touch);
  free(sc->touchv);
  free(sc->rmin);
  free(sc->rmax);
  memset(sc, 0, sizeof(*sc));
}

static void objc2_path_rec_free(objc2_path_rec *r) {
  free(r->xy);
  free(r->move);
  free(r->closed_at);
  memset(r, 0, sizeof(*r));
}

static void objc2_tl_state_dtor(void *ptr) {
  objc2_tl_state *st = (objc2_tl_state *)ptr;
  if (st != NULL) {
    objc2_stroke_scratch_free(&st->stroke);
    objc2_path_rec_free(&st->rec);
    st->key_bound = 0;
  }
}

static void objc2_tl_ensure_cleanup(objc2_tl_state *st) {
  if (st->key_bound) {
    return;
  }
  dispatch_once(&objc2_tl_key_once, ^{
    pthread_key_create(&objc2_tl_key, objc2_tl_state_dtor);
  });
  pthread_setspecific(objc2_tl_key, st);
  st->key_bound = 1;
}

static void objc2_stroke_scratch_trim(objc2_stroke_scratch *sc) {
  size_t bytes =
      sc->segs_cap * sizeof(objc2_seg) + sc->geo_cap * sizeof(objc2_segg) +
      sc->tmax_cap *
          (sizeof(float) + 1u +
           OBJC2_STROKE_TOUCH * (sizeof(int32_t) + sizeof(float))) +
      sc->r_cap * 2u * sizeof(int32_t);
  if (bytes > 4u * 1024u * 1024u) {
    objc2_stroke_scratch_free(sc);
  }
}

/* Returns 1 when the stroke was drawn here. */
static int objc2_cg_fast_stroke(CGContextRef ctx, const objc2_direct *dir,
                                const objc2_path_rec *r, double lw,
                                const float rgba[4]) {
  if (!objc2_cg_fast_paths || !r->ok || r->n == 0u || !(lw > 0.0)) {
    return 0;
  }
  CGAffineTransform m = CGContextGetCTM(ctx);
  if (fabs(m.b) > 1.0e-9 || fabs(m.c) > 1.0e-9 ||
      fabs(fabs(m.a) - fabs(m.d)) > 1.0e-6 * fabs(m.a) || fabs(m.a) < 1.0e-9) {
    return 0;
  }
  CGColorSpaceRef space = objc2_cg_color_space(1);
  if (space == NULL) {
    return 0;
  }
  objc2_tl_ensure_cleanup(&objc2_tl);
  objc2_stroke_scratch *sc = &objc2_tl.stroke;
  double hw = lw * fabs(m.a) * 0.5;
  double reach = hw + 0.75; /* a pixel's corner reaches 0.71 px out */
  /* Device-space segments; a lone point becomes a dot (round caps). */
  size_t need_segs = r->n + 8u;
  if (need_segs > sc->segs_cap) {
    size_t nc = sc->segs_cap ? sc->segs_cap * 2u : 256u;
    if (nc < need_segs) {
      nc = need_segs;
    }
    objc2_seg *g = (objc2_seg *)realloc(sc->segs, nc * sizeof(objc2_seg));
    if (g == NULL) {
      return 0;
    }
    sc->segs = g;
    sc->segs_cap = nc;
  }
  objc2_seg *segs = sc->segs;
  size_t ns = 0;
  double bx0 = INFINITY, by0 = INFINITY, bx1 = -INFINITY, by1 = -INFINITY;
  size_t i = 0;
  while (i < r->n) {
    size_t s = i;
    i++;
    while (i < r->n && !r->move[i]) {
      i++;
    }
    /* Sub-path [s, i). */
    size_t last = i - 1u;
    int closed = r->closed_at[last];
    size_t count = i - s;
    for (size_t k = s; k < i; k++) {
      size_t nk = k + 1u;
      if (nk == i) {
        if (!closed && count > 1u) {
          break;
        }
        nk = s;
      }
      if (ns == sc->segs_cap) {
        size_t nc = sc->segs_cap * 2u;
        objc2_seg *g = (objc2_seg *)realloc(sc->segs, nc * sizeof(objc2_seg));
        if (g == NULL) {
          return 0;
        }
        sc->segs = g;
        sc->segs_cap = nc;
        segs = g;
      }
      objc2_seg sg;
      sg.x0 = (float)(m.a * r->xy[k * 2u] + m.tx);
      sg.y0 = (float)(m.d * r->xy[k * 2u + 1u] + m.ty);
      sg.x1 = (float)(m.a * r->xy[nk * 2u] + m.tx);
      sg.y1 = (float)(m.d * r->xy[nk * 2u + 1u] + m.ty);
      if (isnan(sg.x0) || isnan(sg.y0) || isnan(sg.x1) || isnan(sg.y1)) {
        continue;
      }
      sg.chain = (int32_t)ns;
      if (ns > 0u && segs[ns - 1u].x1 == sg.x0 && segs[ns - 1u].y1 == sg.y0) {
        sg.chain = segs[ns - 1u].chain;
      }
      segs[ns++] = sg;
      double lx = sg.x0 < sg.x1 ? sg.x0 : sg.x1, hx = sg.x0 < sg.x1 ? sg.x1 : sg.x0;
      double ly = sg.y0 < sg.y1 ? sg.y0 : sg.y1, hy = sg.y0 < sg.y1 ? sg.y1 : sg.y0;
      bx0 = lx < bx0 ? lx : bx0;
      bx1 = hx > bx1 ? hx : bx1;
      by0 = ly < by0 ? ly : by0;
      by1 = hy > by1 ? hy : by1;
      if (count == 1u) {
        break;
      }
    }
  }
  if (ns == 0u) {
    return 1;
  }
  CGRect clip = CGRectApplyAffineTransform(CGContextGetClipBoundingBox(ctx), m);
  double cx0 = bx0 - reach > CGRectGetMinX(clip) ? bx0 - reach : CGRectGetMinX(clip);
  double cx1 = bx1 + reach < CGRectGetMaxX(clip) ? bx1 + reach : CGRectGetMaxX(clip);
  double cy0 = by0 - reach > CGRectGetMinY(clip) ? by0 - reach : CGRectGetMinY(clip);
  double cy1 = by1 + reach < CGRectGetMaxY(clip) ? by1 + reach : CGRectGetMaxY(clip);
  if (cx1 <= cx0 || cy1 <= cy0) {
    return 1;
  }
  int direct = objc2_direct_ok(dir);
  int swap_rb = (direct && dir->bgra) ? 1 : 0;
  float a = rgba[3] < 0.0f ? 0.0f : (rgba[3] > 1.0f ? 1.0f : rgba[3]);
  float r_col = rgba[swap_rb ? 2 : 0] * a * 255.0f;
  float g_col = rgba[1] * a * 255.0f;
  float b_col = rgba[swap_rb ? 0 : 2] * a * 255.0f;
  float col[4] = {r_col, g_col, b_col, a * 255.0f};
  long c_first = (long)floor(cx0), c_end = (long)ceil(cx1);
  long r_first = (long)floor(cy0), r_end = (long)ceil(cy1);
  long th_max = r_end - r_first;
  if (th_max <= 0 || th_max > 32768) {
    return 0;
  }
  if (ns > sc->geo_cap) {
    size_t nc = sc->geo_cap ? sc->geo_cap * 2u : 256u;
    if (nc < ns) {
      nc = ns;
    }
    objc2_segg *g = (objc2_segg *)realloc(sc->geo, nc * sizeof(objc2_segg));
    if (g == NULL) {
      return 0;
    }
    sc->geo = g;
    sc->geo_cap = nc;
  }
  objc2_segg *geo = sc->geo;
  size_t tmax = (size_t)th_max * OBJC2_BAND_TILE;
  if (tmax > sc->tmax_cap) {
    size_t prev = sc->tmax_cap;
    float *ncov = (float *)realloc(sc->cov, tmax * sizeof(float));
    if (ncov == NULL) {
      objc2_stroke_scratch_free(sc);
      return 0;
    }
    sc->cov = ncov;
    uint8_t *nnt = (uint8_t *)realloc(sc->nt, tmax);
    if (nnt == NULL) {
      objc2_stroke_scratch_free(sc);
      return 0;
    }
    sc->nt = nnt;
    int32_t *ntouch = (int32_t *)realloc(
        sc->touch, tmax * OBJC2_STROKE_TOUCH * sizeof(int32_t));
    if (ntouch == NULL) {
      objc2_stroke_scratch_free(sc);
      return 0;
    }
    sc->touch = ntouch;
    float *ntouchv = (float *)realloc(
        sc->touchv, tmax * OBJC2_STROKE_TOUCH * sizeof(float));
    if (ntouchv == NULL) {
      objc2_stroke_scratch_free(sc);
      return 0;
    }
    sc->touchv = ntouchv;
    memset(sc->cov + prev, 0, (tmax - prev) * sizeof(float));
    memset(sc->nt + prev, 0, tmax - prev);
    sc->tmax_cap = tmax;
  }
  float *cov = sc->cov;
  uint8_t *nt = sc->nt;
  int32_t *touch = sc->touch;
  float *touchv = sc->touchv;
  if ((size_t)th_max > sc->r_cap) {
    size_t nc = sc->r_cap ? sc->r_cap * 2u : 256u;
    if (nc < (size_t)th_max) {
      nc = (size_t)th_max;
    }
    int32_t *nrmin = (int32_t *)realloc(sc->rmin, nc * sizeof(int32_t));
    if (nrmin == NULL) {
      objc2_stroke_scratch_free(sc);
      return 0;
    }
    sc->rmin = nrmin;
    int32_t *nrmax = (int32_t *)realloc(sc->rmax, nc * sizeof(int32_t));
    if (nrmax == NULL) {
      objc2_stroke_scratch_free(sc);
      return 0;
    }
    sc->rmax = nrmax;
    sc->r_cap = nc;
  }
  int32_t *rmin = sc->rmin;
  int32_t *rmax = sc->rmax;
  uint8_t *rowpx = sc->rowpx;
  for (size_t k = 0; k < ns; k++) {
    const objc2_seg *s = &segs[k];
    objc2_segg *g = &geo[k];
    g->dx = (double)s->x1 - s->x0;
    g->dy = (double)s->y1 - s->y0;
    double l2 = g->dx * g->dx + g->dy * g->dy;
    g->len = sqrt(l2);
    g->inv_l2 = l2 > 1.0e-12 ? 1.0 / l2 : 0.0;
    g->tx = g->len > 1.0e-6 ? g->dx / g->len : 1.0;
    g->ty = g->len > 1.0e-6 ? g->dy / g->len : 0.0;
    double p = fabs(g->tx), q = fabs(g->ty);
    g->p = p < q ? p : q;
    g->q = p < q ? q : p;
    g->e = 0.5 * (p + q);
    g->lx = s->x0 < s->x1 ? s->x0 : s->x1;
    g->hx = s->x0 < s->x1 ? s->x1 : s->x0;
    g->ly = s->y0 < s->y1 ? s->y0 : s->y1;
    g->hy = s->y0 < s->y1 ? s->y1 : s->y0;
  }
  double r_out = hw + 0.7072, r_out2 = r_out * r_out;
  double r_in = hw - 0.7072, r_in2 = r_in > 0.0 ? r_in * r_in : -1.0;
  CGContextSaveGState(ctx);
  CGContextConcatCTM(ctx, CGAffineTransformInvert(m));
  CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
  for (long t0 = c_first; t0 < c_end; t0 += OBJC2_BAND_TILE) {
    long tw = c_end - t0 < OBJC2_BAND_TILE ? c_end - t0 : OBJC2_BAND_TILE;
    double tx0 = (double)t0 - reach, tx1 = (double)(t0 + tw) + reach;
    /* Vertical extent of the segments touching this tile. */
    double ty0 = INFINITY, ty1 = -INFINITY;
    for (size_t k = 0; k < ns; k++) {
      const objc2_segg *g = &geo[k];
      if (g->hx < tx0 || g->lx > tx1) {
        continue;
      }
      ty0 = g->ly < ty0 ? g->ly : ty0;
      ty1 = g->hy > ty1 ? g->hy : ty1;
    }
    if (!(ty1 >= ty0)) {
      continue;
    }
    long y_base = (long)floor(ty0 - reach);
    long y_top = (long)ceil(ty1 + reach);
    if (y_base < r_first) {
      y_base = r_first;
    }
    if (y_top > r_end) {
      y_top = r_end;
    }
    long th = y_top - y_base;
    if (th <= 0) {
      continue;
    }
    size_t npx = (size_t)th * (size_t)tw;
    /* Best coverage per pixel, plus up to OBJC2_STROKE_TOUCH segment
     * chains that partly cover it: where several do (joins, crossings)
     * their union is supersampled. */
    for (long rr = 0; rr < th; rr++) {
      rmin[rr] = (int32_t)tw;
      rmax[rr] = -1;
    }
    for (size_t k = 0; k < ns; k++) {
      const objc2_seg *s = &segs[k];
      const objc2_segg *g = &geo[k];
      if (g->hx + reach < (double)t0 || g->lx - reach > (double)(t0 + tw)) {
        continue;
      }
      long ca = (long)floor(g->lx - reach), cb = (long)ceil(g->hx + reach);
      if (ca < t0) {
        ca = t0;
      }
      if (cb > t0 + tw) {
        cb = t0 + tw;
      }
      if (fabs(g->dy) <= fabs(g->dx)) {
        /* Shallow: columns, then the rows the segment's band crosses. */
        for (long c = ca; c < cb; c++) {
          double xa = (double)c - reach, xb = (double)c + 1.0 + reach;
          double ua = (xa - s->x0) / g->dx, ub = (xb - s->x0) / g->dx;
          ua = ua < 0.0 ? 0.0 : (ua > 1.0 ? 1.0 : ua);
          ub = ub < 0.0 ? 0.0 : (ub > 1.0 ? 1.0 : ub);
          double ya = s->y0 + g->dy * ua, yb = s->y0 + g->dy * ub;
          double lo = (ya < yb ? ya : yb) - reach, hi = (ya < yb ? yb : ya) + reach;
          long ra = (long)floor(lo), rb = (long)ceil(hi);
          ra = ra < y_base ? y_base : ra;
          rb = rb > y_top ? y_top : rb;
          for (long rr = ra; rr < rb; rr++) {
            OBJC2_STROKE_PIXEL(c);
          }
        }
      } else {
        /* Steep: rows, then the columns the segment's band crosses. */
        long ra = (long)floor(g->ly - reach), rb = (long)ceil(g->hy + reach);
        ra = ra < y_base ? y_base : ra;
        rb = rb > y_top ? y_top : rb;
        for (long rr = ra; rr < rb; rr++) {
          double ya = (double)rr - reach, yb = (double)rr + 1.0 + reach;
          double ua = (ya - s->y0) / g->dy, ub = (yb - s->y0) / g->dy;
          ua = ua < 0.0 ? 0.0 : (ua > 1.0 ? 1.0 : ua);
          ub = ub < 0.0 ? 0.0 : (ub > 1.0 ? 1.0 : ub);
          double xa = s->x0 + g->dx * ua, xb = s->x0 + g->dx * ub;
          double lo = (xa < xb ? xa : xb) - reach, hi = (xa < xb ? xb : xa) + reach;
          long c0 = (long)floor(lo), c1 = (long)ceil(hi);
          c0 = c0 < ca ? ca : c0;
          c1 = c1 > cb ? cb : c1;
          for (long c = c0; c < c1; c++) {
            OBJC2_STROKE_PIXEL(c);
          }
        }
      }
    }
    size_t bpr = (size_t)tw * 4u;
    uint8_t *px = direct ? NULL : (uint8_t *)calloc((size_t)th, bpr);
    for (long rr = 0; rr < th; rr++) {
      if (rmax[rr] < rmin[rr]) {
        continue;
      }
      long ca = rmin[rr], cb = rmax[rr] + 1;
      /* Without a tile (allocation failed) the row is still cleared. */
      uint8_t *out =
          direct || px == NULL ? rowpx : px + (size_t)rr * bpr + (size_t)ca * 4u;
      for (long cc = ca; cc < cb; cc++) {
        size_t p = (size_t)rr * (size_t)tw + (size_t)cc;
        float v = cov[p];
        if (v > 0.0f && v < 1.0f && nt[p] > 1u) {
          double px0 = (double)(t0 + cc);
          double py0 = (double)(y_top - 1 - rr);
          float ss = (float)objc2_capsule_ss(NULL, segs, touch + p * OBJC2_STROKE_TOUCH,
                                             nt[p], px0, py0, hw);
          if (ss > v) {
            v = ss;
          }
        }
        cov[p] = 0.0f;
        nt[p] = 0u;
        uint8_t *d = out + (size_t)(cc - ca) * 4u;
        d[0] = (uint8_t)(col[0] * v + 0.5f);
        d[1] = (uint8_t)(col[1] * v + 0.5f);
        d[2] = (uint8_t)(col[2] * v + 0.5f);
        d[3] = (uint8_t)(col[3] * v + 0.5f);
      }
      if (direct) {
        objc2_direct_blend_row(dir, rowpx, t0 + ca, cb - ca, y_top - 1 - rr);
      }
    }
    if (direct || px == NULL) {
      continue;
    }
    CGDataProviderRef dp = CGDataProviderCreateWithData(
        px, px, (size_t)th * bpr, objc2_band_release_tile);
    if (dp == NULL) {
      free(px);
      continue;
    }
    CGImageRef img = CGImageCreate(
        (size_t)tw, (size_t)th, 8, 32, bpr, space,
        (CGBitmapInfo)(kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big),
        dp, NULL, false, kCGRenderingIntentDefault);
    CGDataProviderRelease(dp);
    if (img != NULL) {
      CGContextDrawImage(
          ctx, CGRectMake((CGFloat)t0, (CGFloat)y_base, (CGFloat)tw, (CGFloat)th),
          img);
      CGImageRelease(img);
    }
  }
  CGContextRestoreGState(ctx);
  objc2_stroke_scratch_trim(sc);
  CGContextBeginPath(ctx);
  return 1;
}

static int objc2_direct_fill_rect(const objc2_direct *dir, CGContextRef ctx,
                                  float x, float y, float w, float h,
                                  float r, float g, float b, float a) {
  if (!objc2_direct_ok(dir)) {
    return 0;
  }
  if (!isfinite(x) || !isfinite(y) || !isfinite(w) || !isfinite(h) ||
      !isfinite(r) || !isfinite(g) || !isfinite(b) || !isfinite(a)) {
    return 0;
  }
  CGAffineTransform m = CGContextGetCTM(ctx);
  if (fabs(m.b) > 1.0e-9 || fabs(m.c) > 1.0e-9) {
    return 0;
  }
  if (w == 0.0f || h == 0.0f) {
    return 1;
  }
  int k = dir->depth;
  float ga = dir->alpha[k];
  if (ga <= 0.0f) {
    return 1;
  }
  double cx0 = dir->cx0[k] > 0.0 ? dir->cx0[k] : 0.0;
  double cx1 = dir->cx1[k] < (double)dir->w ? dir->cx1[k] : (double)dir->w;
  double cy0 = dir->cy0[k] > 0.0 ? dir->cy0[k] : 0.0;
  double cy1 = dir->cy1[k] < (double)dir->h ? dir->cy1[k] : (double)dir->h;
  if (cx1 <= cx0 || cy1 <= cy0) {
    return 1;
  }
  float ca = a < 0.0f ? 0.0f : (a > 1.0f ? 1.0f : a);
  if (ca <= 0.0f) {
    return 1;
  }
  float cr = r < 0.0f ? 0.0f : (r > 1.0f ? 1.0f : r);
  float cg = g < 0.0f ? 0.0f : (g > 1.0f ? 1.0f : g);
  float cb = b < 0.0f ? 0.0f : (b > 1.0f ? 1.0f : b);
  CGRect dr = CGRectStandardize(
      CGRectApplyAffineTransform(CGRectStandardize(CGRectMake(x, y, w, h)), m));
  double rx0 = CGRectGetMinX(dr), rx1 = CGRectGetMaxX(dr);
  double ry0 = CGRectGetMinY(dr), ry1 = CGRectGetMaxY(dr);
  if (!isfinite(rx0) || !isfinite(rx1) || !isfinite(ry0) || !isfinite(ry1)) {
    return 0;
  }
  if (rx1 <= cx0 || rx0 >= cx1 || ry1 <= cy0 || ry0 >= cy1) {
    return 1;
  }
  if (rx0 < cx0) rx0 = cx0;
  if (rx1 > cx1) rx1 = cx1;
  if (ry0 < cy0) ry0 = cy0;
  if (ry1 > cy1) ry1 = cy1;
  if (rx1 <= rx0 || ry1 <= ry0) {
    return 1;
  }
  long x0 = (long)floor(rx0), x1 = (long)ceil(rx1);
  long y0 = (long)floor(ry0), y1 = (long)ceil(ry1);
  if (x0 < 0) x0 = 0;
  if (x1 > dir->w) x1 = dir->w;
  if (y0 < 0) y0 = 0;
  if (y1 > dir->h) y1 = dir->h;
  if (x1 <= x0 || y1 <= y0) {
    return 1;
  }
  objc2_dclip noclip = {x0, x1, y0, y1, -1, -1, -1, -1, 1.0f, 1.0f, 1.0f, 1.0f, ga};
  float cf[4] = {
      (dir->bgra ? cb : cr) * ca * 255.0f,
      cg * ca * 255.0f,
      (dir->bgra ? cr : cb) * ca * 255.0f,
      ca * 255.0f,
  };
  uint8_t q[4];
  for (int ch = 0; ch < 4; ch++) {
    q[ch] = (uint8_t)(cf[ch] + 0.5f);
  }
  uint32_t q32 = 0;
  memcpy(&q32, q, 4);
  float fl = (float)objc2_span_cover((double)x0, (double)(x0 + 1), rx0, rx1);
  long ix0 = fl < 0.999f ? x0 + 1 : x0;
  float fr = (x1 - 1 >= ix0)
                 ? (float)objc2_span_cover((double)(x1 - 1), (double)x1, rx0, rx1)
                 : 1.0f;
  long ix1 = (x1 - 1 >= ix0 && fr < 0.999f) ? x1 - 1 : x1;
  uint8_t ql[4], qr[4];
  for (int ch = 0; ch < 4; ch++) {
    ql[ch] = (uint8_t)(cf[ch] * fl + 0.5f);
    qr[ch] = (uint8_t)(cf[ch] * fr + 0.5f);
  }
  int can_store = (q[3] == 255u && ga >= 0.999f);
  for (long py = y0; py < y1; py++) {
    float fy = (float)objc2_span_cover((double)py, (double)(py + 1), ry0, ry1);
    if (fy <= 0.0f) {
      continue;
    }
    if (fy >= 0.999f) {
      if (ix0 > x0) {
        objc2_direct_px(dir, &noclip, x0, py, ql);
      }
      if (ix1 > ix0) {
        long run = ix1 - ix0;
        if (can_store) {
          uint32_t *p32 =
              (uint32_t *)(dir->data + (size_t)(dir->h - 1 - py) * dir->bpr) +
              ix0;
#if defined(__APPLE__)
          if (run >= 32) {
            memset_pattern4(p32, &q32, (size_t)run * 4u);
          } else
#endif
          {
            for (long ci = 0; ci < run; ci++) {
              p32[ci] = q32;
            }
          }
        } else {
          objc2_direct_run(dir, &noclip, ix0, run, py, q);
        }
      }
      if (ix1 < x1) {
        objc2_direct_px(dir, &noclip, ix1, py, qr);
      }
    } else {
      if (ix0 > x0) {
        uint8_t qly[4];
        float fk = fy * fl;
        for (int ch = 0; ch < 4; ch++) {
          qly[ch] = (uint8_t)(cf[ch] * fk + 0.5f);
        }
        objc2_direct_px(dir, &noclip, x0, py, qly);
      }
      if (ix1 > ix0) {
        uint8_t qy[4];
        for (int ch = 0; ch < 4; ch++) {
          qy[ch] = (uint8_t)(cf[ch] * fy + 0.5f);
        }
        objc2_direct_run(dir, &noclip, ix0, ix1 - ix0, py, qy);
      }
      if (ix1 < x1) {
        uint8_t qry[4];
        float fk = fy * fr;
        for (int ch = 0; ch < 4; ch++) {
          qry[ch] = (uint8_t)(cf[ch] * fk + 0.5f);
        }
        objc2_direct_px(dir, &noclip, ix1, py, qry);
      }
    }
  }
  return 1;
}

static inline void objc2_direct_solid_span(const objc2_direct *dir,
                                           const objc2_dclip *noclip, long x,
                                           long run, long py, int can_store,
                                           uint32_t q32, const uint8_t q[4]) {
  if (run <= 0) {
    return;
  }
  if (can_store) {
    uint32_t *p32 =
        (uint32_t *)(dir->data + (size_t)(dir->h - 1 - py) * dir->bpr) + x;
#if defined(__APPLE__)
    if (run >= 32) {
      memset_pattern4(p32, &q32, (size_t)run * 4u);
      return;
    }
#endif
    for (long ci = 0; ci < run; ci++) {
      p32[ci] = q32;
    }
  } else {
    objc2_direct_run(dir, noclip, x, run, py, q);
  }
}

static int objc2_direct_stroke_rect(const objc2_direct *dir, CGContextRef ctx,
                                    float x, float y, float w, float h, float lw,
                                    float r, float g, float b, float a) {
  if (!objc2_direct_ok(dir)) {
    return 0;
  }
  int k = dir->depth;
  if (dir->dash_active[k] != 0u || dir->line_join[k] != 0u) {
    return 0;
  }
  if (!isfinite(x) || !isfinite(y) || !isfinite(w) || !isfinite(h) ||
      !isfinite(lw) || !isfinite(r) || !isfinite(g) || !isfinite(b) ||
      !isfinite(a)) {
    return 0;
  }
  if (lw <= 0.0f || w == 0.0f || h == 0.0f) {
    return 0;
  }
  if (fabsf(x) > 1.0e6f || fabsf(y) > 1.0e6f || fabsf(w) > 1.0e6f ||
      fabsf(h) > 1.0e6f || lw > 1.0e6f) {
    return 0;
  }
  CGAffineTransform m = CGContextGetCTM(ctx);
  if (fabs(m.b) > 1.0e-9 || fabs(m.c) > 1.0e-9 || fabs(m.a) <= 1.0e-12 ||
      fabs(m.d) <= 1.0e-12 || fabs(fabs(m.a) - fabs(m.d)) > 1.0e-6) {
    return 0;
  }
  float ga = dir->alpha[k];
  float ca = a < 0.0f ? 0.0f : (a > 1.0f ? 1.0f : a);
  if (ga <= 0.0f || ca <= 0.0f) {
    return 1;
  }
  double cx0 = dir->cx0[k] > 0.0 ? dir->cx0[k] : 0.0;
  double cx1 = dir->cx1[k] < (double)dir->w ? dir->cx1[k] : (double)dir->w;
  double cy0 = dir->cy0[k] > 0.0 ? dir->cy0[k] : 0.0;
  double cy1 = dir->cy1[k] < (double)dir->h ? dir->cy1[k] : (double)dir->h;
  if (cx1 <= cx0 || cy1 <= cy0) {
    return 1;
  }
  CGRect dr = CGRectStandardize(
      CGRectApplyAffineTransform(CGRectStandardize(CGRectMake(x, y, w, h)), m));
  double rx0 = CGRectGetMinX(dr), rx1 = CGRectGetMaxX(dr);
  double ry0 = CGRectGetMinY(dr), ry1 = CGRectGetMaxY(dr);
  double hwx = (double)lw * 0.5 * fabs(m.a);
  double hwy = (double)lw * 0.5 * fabs(m.d);
  double ox0 = rx0 - hwx, ox1 = rx1 + hwx;
  double oy0 = ry0 - hwy, oy1 = ry1 + hwy;
  double hx0 = rx0 + hwx, hx1 = rx1 - hwx;
  double hy0 = ry0 + hwy, hy1 = ry1 - hwy;
  if (!isfinite(ox0) || !isfinite(ox1) || !isfinite(oy0) || !isfinite(oy1) ||
      ox1 - ox0 > 1.0e9 || oy1 - oy0 > 1.0e9) {
    return 0;
  }
  if (ox1 <= cx0 || ox0 >= cx1 || oy1 <= cy0 || oy0 >= cy1) {
    return 1;
  }
  if (hx1 <= hx0 || hy1 <= hy0) {
    float ux0 = w >= 0.0f ? x : x + w;
    float uy0 = h >= 0.0f ? y : y + h;
    return objc2_direct_fill_rect(dir, ctx, ux0 - lw * 0.5f, uy0 - lw * 0.5f,
                                  fabsf(w) + lw, fabsf(h) + lw, r, g, b, a);
  }
  double cox0 = ox0 > cx0 ? ox0 : cx0, cox1 = ox1 < cx1 ? ox1 : cx1;
  double coy0 = oy0 > cy0 ? oy0 : cy0, coy1 = oy1 < cy1 ? oy1 : cy1;
  if (cox1 <= cox0 || coy1 <= coy0) {
    return 1;
  }
  double chx0 = hx0 > cx0 ? hx0 : cx0, chx1 = hx1 < cx1 ? hx1 : cx1;
  double chy0 = hy0 > cy0 ? hy0 : cy0, chy1 = hy1 < cy1 ? hy1 : cy1;
  long x0 = (long)floor(cox0), x1 = (long)ceil(cox1);
  long y0 = (long)floor(coy0), y1 = (long)ceil(coy1);
  if (x0 < 0) x0 = 0;
  if (x1 > dir->w) x1 = dir->w;
  if (y0 < 0) y0 = 0;
  if (y1 > dir->h) y1 = dir->h;
  if (x1 <= x0 || y1 <= y0) {
    return 1;
  }
  float cr = r < 0.0f ? 0.0f : (r > 1.0f ? 1.0f : r);
  float cg = g < 0.0f ? 0.0f : (g > 1.0f ? 1.0f : g);
  float cb = b < 0.0f ? 0.0f : (b > 1.0f ? 1.0f : b);
  float cf[4] = {
      (dir->bgra ? cb : cr) * ca * 255.0f,
      cg * ca * 255.0f,
      (dir->bgra ? cr : cb) * ca * 255.0f,
      ca * 255.0f,
  };
  uint8_t q[4];
  for (int ch = 0; ch < 4; ch++) {
    q[ch] = (uint8_t)(cf[ch] + 0.5f);
  }
  uint32_t q32 = 0;
  memcpy(&q32, q, 4);
  int can_store = (q[3] == 255u && ga >= 0.999f);
  objc2_dclip noclip = {x0, x1, y0, y1, -1, -1, -1, -1,
                        1.0f, 1.0f, 1.0f, 1.0f, ga};
  float fl = (float)objc2_span_cover((double)x0, (double)(x0 + 1), cox0, cox1);
  long ix0 = fl < 0.999f ? x0 + 1 : x0;
  float fr = (x1 - 1 >= ix0)
                 ? (float)objc2_span_cover((double)(x1 - 1), (double)x1, cox0,
                                           cox1)
                 : 1.0f;
  long ix1 = (x1 - 1 >= ix0 && fr < 0.999f) ? x1 - 1 : x1;
  uint8_t ql[4], qr[4];
  for (int ch = 0; ch < 4; ch++) {
    ql[ch] = (uint8_t)(cf[ch] * fl + 0.5f);
    qr[ch] = (uint8_t)(cf[ch] * fr + 0.5f);
  }
  int has_hole = (chx1 > chx0 && chy1 > chy0);
  long lx1 = has_hole ? (long)ceil(chx0) : x1;
  if (lx1 < x0) lx1 = x0;
  if (lx1 > x1) lx1 = x1;
  long rx0_i = has_hole ? (long)floor(chx1) : x1;
  if (rx0_i < lx1) rx0_i = lx1;
  if (rx0_i > x1) rx0_i = x1;
  long flx = has_hole ? (long)floor(chx0) : ix1;
  if (flx < ix0) flx = ix0;
  if (flx > lx1) flx = lx1;
  long crx = has_hole ? (long)ceil(chx1) : rx0_i;
  if (crx < rx0_i) crx = rx0_i;
  if (crx > x1) crx = x1;

  for (long py = y0; py < y1; py++) {
    double oy_cov = objc2_span_cover((double)py, (double)(py + 1), coy0, coy1);
    if (oy_cov <= 0.0) {
      continue;
    }
    double iy_cov =
        has_hole ? objc2_span_cover((double)py, (double)(py + 1), chy0, chy1)
                 : 0.0;
    if (iy_cov <= 0.0) {
      /* Band 1: top/bottom horizontal bar row with zero inner-hole coverage. */
      if (oy_cov >= 0.999) {
        if (ix0 > x0) {
          objc2_direct_px(dir, &noclip, x0, py, ql);
        }
        objc2_direct_solid_span(dir, &noclip, ix0, ix1 - ix0, py, can_store,
                                q32, q);
        if (ix1 < x1) {
          objc2_direct_px(dir, &noclip, ix1, py, qr);
        }
      } else {
        float foy = (float)oy_cov;
        if (ix0 > x0) {
          uint8_t qly[4];
          float fk = foy * fl;
          for (int ch = 0; ch < 4; ch++) {
            qly[ch] = (uint8_t)(cf[ch] * fk + 0.5f);
          }
          objc2_direct_px(dir, &noclip, x0, py, qly);
        }
        if (ix1 > ix0) {
          uint8_t qy[4];
          for (int ch = 0; ch < 4; ch++) {
            qy[ch] = (uint8_t)(cf[ch] * foy + 0.5f);
          }
          objc2_direct_run(dir, &noclip, ix0, ix1 - ix0, py, qy);
        }
        if (ix1 < x1) {
          uint8_t qry[4];
          float fk = foy * fr;
          for (int ch = 0; ch < 4; ch++) {
            qry[ch] = (uint8_t)(cf[ch] * fk + 0.5f);
          }
          objc2_direct_px(dir, &noclip, ix1, py, qry);
        }
      }
    } else if (oy_cov >= 0.999999 && iy_cov >= 0.999999) {
      /* Band 3: full vertical side-wall rows, skipping empty interior [lx1, rx0_i). */
      for (long px = x0; px < ix0 && px < lx1; px++) {
        double ox_cov = objc2_span_cover((double)px, (double)(px + 1), cox0, cox1);
        double ix_cov = objc2_span_cover((double)px, (double)(px + 1), chx0, chx1);
        float cov = (float)(ox_cov - ix_cov);
        if (cov > 0.0f) {
          if (cov > 1.0f) cov = 1.0f;
          uint8_t qp[4];
          for (int ch = 0; ch < 4; ch++) qp[ch] = (uint8_t)(cf[ch] * cov + 0.5f);
          objc2_direct_px(dir, &noclip, px, py, qp);
        }
      }
      objc2_direct_solid_span(dir, &noclip, ix0, flx - ix0, py, can_store, q32, q);
      long edge_l0 = flx > ix0 ? flx : ix0;
      for (long px = edge_l0; px < lx1; px++) {
        double ox_cov = objc2_span_cover((double)px, (double)(px + 1), cox0, cox1);
        double ix_cov = objc2_span_cover((double)px, (double)(px + 1), chx0, chx1);
        float cov = (float)(ox_cov - ix_cov);
        if (cov > 0.0f) {
          if (cov > 1.0f) cov = 1.0f;
          uint8_t qp[4];
          for (int ch = 0; ch < 4; ch++) qp[ch] = (uint8_t)(cf[ch] * cov + 0.5f);
          objc2_direct_px(dir, &noclip, px, py, qp);
        }
      }
      long edge_r1 = crx < x1 ? crx : x1;
      for (long px = rx0_i; px < edge_r1; px++) {
        double ox_cov = objc2_span_cover((double)px, (double)(px + 1), cox0, cox1);
        double ix_cov = objc2_span_cover((double)px, (double)(px + 1), chx0, chx1);
        float cov = (float)(ox_cov - ix_cov);
        if (cov > 0.0f) {
          if (cov > 1.0f) cov = 1.0f;
          uint8_t qp[4];
          for (int ch = 0; ch < 4; ch++) qp[ch] = (uint8_t)(cf[ch] * cov + 0.5f);
          objc2_direct_px(dir, &noclip, px, py, qp);
        }
      }
      objc2_direct_solid_span(dir, &noclip, crx, ix1 - crx, py, can_store, q32, q);
      long tail_r0 = ix1 > crx ? ix1 : crx;
      for (long px = tail_r0; px < x1; px++) {
        double ox_cov = objc2_span_cover((double)px, (double)(px + 1), cox0, cox1);
        double ix_cov = objc2_span_cover((double)px, (double)(px + 1), chx0, chx1);
        float cov = (float)(ox_cov - ix_cov);
        if (cov > 0.0f) {
          if (cov > 1.0f) cov = 1.0f;
          uint8_t qp[4];
          for (int ch = 0; ch < 4; ch++) qp[ch] = (uint8_t)(cf[ch] * cov + 0.5f);
          objc2_direct_px(dir, &noclip, px, py, qp);
        }
      }
    } else {
      /* Band 2: transition rows where 0 < iy_cov < 1 (outer edges + middle constant run). */
      for (long px = x0; px < lx1; px++) {
        double ox_cov = objc2_span_cover((double)px, (double)(px + 1), cox0, cox1);
        double ix_cov = objc2_span_cover((double)px, (double)(px + 1), chx0, chx1);
        float cov = (float)(oy_cov * ox_cov - iy_cov * ix_cov);
        if (cov > 0.0f) {
          if (cov > 1.0f) cov = 1.0f;
          uint8_t qp[4];
          for (int ch = 0; ch < 4; ch++) qp[ch] = (uint8_t)(cf[ch] * cov + 0.5f);
          objc2_direct_px(dir, &noclip, px, py, qp);
        }
      }
      if (rx0_i > lx1) {
        float mid_cov = (float)(oy_cov - iy_cov);
        if (mid_cov > 0.0f) {
          if (mid_cov > 1.0f) mid_cov = 1.0f;
          uint8_t qm[4];
          for (int ch = 0; ch < 4; ch++) {
            qm[ch] = (uint8_t)(cf[ch] * mid_cov + 0.5f);
          }
          objc2_direct_run(dir, &noclip, lx1, rx0_i - lx1, py, qm);
        }
      }
      for (long px = rx0_i; px < x1; px++) {
        double ox_cov = objc2_span_cover((double)px, (double)(px + 1), cox0, cox1);
        double ix_cov = objc2_span_cover((double)px, (double)(px + 1), chx0, chx1);
        float cov = (float)(oy_cov * ox_cov - iy_cov * ix_cov);
        if (cov > 0.0f) {
          if (cov > 1.0f) cov = 1.0f;
          uint8_t qp[4];
          for (int ch = 0; ch < 4; ch++) qp[ch] = (uint8_t)(cf[ch] * cov + 0.5f);
          objc2_direct_px(dir, &noclip, px, py, qp);
        }
      }
    }
  }
  return 1;
}

static int objc2_direct_clear_rect(const objc2_direct *dir, CGContextRef ctx,
                                   float x, float y, float w, float h) {
  if (!objc2_direct_ok(dir)) {
    return 0;
  }
  if (!isfinite(x) || !isfinite(y) || !isfinite(w) || !isfinite(h)) {
    return 0;
  }
  CGAffineTransform m = CGContextGetCTM(ctx);
  if (fabs(m.b) > 1.0e-9 || fabs(m.c) > 1.0e-9) {
    return 0;
  }
  if (w == 0.0f || h == 0.0f) {
    return 1;
  }
  int k = dir->depth;
  double cx0 = dir->cx0[k] > 0.0 ? dir->cx0[k] : 0.0;
  double cx1 = dir->cx1[k] < (double)dir->w ? dir->cx1[k] : (double)dir->w;
  double cy0 = dir->cy0[k] > 0.0 ? dir->cy0[k] : 0.0;
  double cy1 = dir->cy1[k] < (double)dir->h ? dir->cy1[k] : (double)dir->h;
  if (cx1 <= cx0 || cy1 <= cy0) {
    return 1;
  }
  CGRect dr = CGRectStandardize(
      CGRectApplyAffineTransform(CGRectStandardize(CGRectMake(x, y, w, h)), m));
  double rx0 = CGRectGetMinX(dr), rx1 = CGRectGetMaxX(dr);
  double ry0 = CGRectGetMinY(dr), ry1 = CGRectGetMaxY(dr);
  if (!isfinite(rx0) || !isfinite(rx1) || !isfinite(ry0) || !isfinite(ry1)) {
    return 0;
  }
  if (rx1 <= cx0 || rx0 >= cx1 || ry1 <= cy0 || ry0 >= cy1) {
    return 1;
  }
  if (rx0 < cx0) rx0 = cx0;
  if (rx1 > cx1) rx1 = cx1;
  if (ry0 < cy0) ry0 = cy0;
  if (ry1 > cy1) ry1 = cy1;
  if (rx1 <= rx0 || ry1 <= ry0) {
    return 1;
  }
  double rr_x0 = round(rx0), rr_x1 = round(rx1);
  double rr_y0 = round(ry0), rr_y1 = round(ry1);
  if (fabs(rx0 - rr_x0) > 1.0e-4 || fabs(rx1 - rr_x1) > 1.0e-4 ||
      fabs(ry0 - rr_y0) > 1.0e-4 || fabs(ry1 - rr_y1) > 1.0e-4) {
    return 0;
  }
  long x0 = (long)rr_x0, x1 = (long)rr_x1;
  long y0 = (long)rr_y0, y1 = (long)rr_y1;
  if (x0 < 0) x0 = 0;
  if (x1 > dir->w) x1 = dir->w;
  if (y0 < 0) y0 = 0;
  if (y1 > dir->h) y1 = dir->h;
  if (x1 <= x0 || y1 <= y0) {
    return 1;
  }
  size_t row_bytes = (size_t)(x1 - x0) * 4u;
  for (long py = y0; py < y1; py++) {
    memset(dir->data + (size_t)(dir->h - 1 - py) * dir->bpr + (size_t)x0 * 4u,
           0, row_bytes);
  }
  return 1;
}

static int32_t objc2_cg_replay_impl(CGContextRef ctx, moonbit_bytes_t commands,
                                    void **images, int32_t image_count,
                                    int session);

MOONBIT_FFI_EXPORT
int32_t objc2_cg_replay_batch(CGContextRef ctx, moonbit_bytes_t commands,
                              void **images, int32_t image_count) {
  return objc2_cg_replay_impl(ctx, commands, images, image_count, 0);
}

/* Replay without restoring the batch's open saves at the end; the next
 * session replay onto ctx continues from them. */
MOONBIT_FFI_EXPORT
int32_t objc2_cg_replay_batch_session(CGContextRef ctx, moonbit_bytes_t commands,
                                      void **images, int32_t image_count) {
  return objc2_cg_replay_impl(ctx, commands, images, image_count, 1);
}

/* End the session on ctx: restore the saves it left open. */
MOONBIT_FFI_EXPORT
void objc2_cg_replay_end(CGContextRef ctx) {
  objc2_replay_session *s = &objc2_cg_session;
  if (ctx == NULL || !s->active || s->ctx != ctx) {
    return;
  }
  while (s->depth > 0) {
    CGContextRestoreGState(ctx);
    s->depth--;
  }
  if (s->dir.dirty0 && objc2_cg_pristine == ctx) {
    objc2_cg_pristine = NULL;
  }
  s->active = 0;
  s->ctx = NULL;
}

static int32_t objc2_cg_replay_impl(CGContextRef ctx, moonbit_bytes_t commands,
                                    void **images, int32_t image_count,
                                    int session) {
  if (ctx == NULL || commands == NULL) {
    return -1;
  }
  const uint8_t *buf = (const uint8_t *)commands;
  size_t len = (size_t)Moonbit_array_length(commands);
  size_t pos = 0;
  int32_t executed = 0;
  int32_t save_depth = 0;
  int32_t status = 0;
  objc2_tl_ensure_cleanup(&objc2_tl);
  objc2_path_rec *rec = &objc2_tl.rec;
  objc2_rec_reset(rec);
  objc2_direct dir;
  objc2_replay_session *sess = &objc2_cg_session;
  if (session) {
    if (!sess->active || sess->ctx != ctx) {
      /* A session left open on another context loses its continuation. */
      sess->active = 1;
      sess->ctx = ctx;
      sess->depth = 0;
      objc2_direct_init(&sess->dir, ctx);
    }
    save_depth = sess->depth;
    dir = sess->dir;
  } else {
    objc2_direct_init(&dir, ctx);
  }

  while (pos < len) {
    uint8_t op = buf[pos++];
    switch (op) {
    case OBJC2_CG_OP_SAVE:
      CGContextSaveGState(ctx);
      save_depth++;
      objc2_direct_save(&dir);
      break;
    case OBJC2_CG_OP_RESTORE:
      if (save_depth > 0) {
        CGContextRestoreGState(ctx);
        save_depth--;
        objc2_direct_restore(&dir);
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
      objc2_direct_clip(&dir, ctx, CGRectMake(x, y, w, h));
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
        objc2_direct_clip(&dir, ctx, CGRectMake(x, y, w, h));
      } else {
        objc2_direct_unmodelled(&dir);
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
      objc2_direct_alpha(&dir, a);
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
      if (!objc2_direct_fill_rect(&dir, ctx, x, y, w, h, r, g, b, a)) {
        CGContextSetRGBFillColor(ctx, r, g, b, a);
        CGContextFillRect(ctx, CGRectMake(x, y, w, h));
      }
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
      if (!objc2_direct_stroke_rect(&dir, ctx, x, y, w, h, lw, r, g, b, a)) {
        CGContextSetRGBStrokeColor(ctx, r, g, b, a);
        CGContextSetLineWidth(ctx, (CGFloat)lw);
        CGContextStrokeRect(ctx, CGRectMake(x, y, w, h));
      }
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
        if (rx <= 0.0f || ry <= 0.0f) {
          if (!objc2_direct_fill_rect(&dir, ctx, x, y, w, h, r, g, b, a)) {
            CGContextSetRGBFillColor(ctx, r, g, b, a);
            CGContextFillRect(ctx, CGRectMake(x, y, w, h));
          }
        } else {
          CGContextSetRGBFillColor(ctx, r, g, b, a);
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
        if (rx <= 0.0f || ry <= 0.0f) {
          if (!objc2_direct_stroke_rect(&dir, ctx, x, y, w, h, lw, r, g, b, a)) {
            CGContextSetRGBStrokeColor(ctx, r, g, b, a);
            CGContextSetLineWidth(ctx, (CGFloat)lw);
            CGContextStrokeRect(ctx, CGRectMake(x, y, w, h));
          }
        } else {
          CGContextSetRGBStrokeColor(ctx, r, g, b, a);
          CGContextSetLineWidth(ctx, (CGFloat)lw);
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
      if (objc2_direct_ok(&dir) && dir.dash_active[dir.depth] == 0u &&
          dir.line_cap[dir.depth] == 0u && isfinite(x1) && isfinite(y1) &&
          isfinite(x2) && isfinite(y2) && isfinite(lw) && lw > 0.0f &&
          fabsf(x1) <= 1.0e6f && fabsf(y1) <= 1.0e6f && fabsf(x2) <= 1.0e6f &&
          fabsf(y2) <= 1.0e6f && lw <= 1.0e6f) {
        if (y1 == y2 && x1 != x2) {
          float lx = x1 < x2 ? x1 : x2;
          if (objc2_direct_fill_rect(&dir, ctx, lx, y1 - lw * 0.5f,
                                     fabsf(x2 - x1), lw, r, g, b, a)) {
            break;
          }
        } else if (x1 == x2 && y1 != y2) {
          float ly = y1 < y2 ? y1 : y2;
          if (objc2_direct_fill_rect(&dir, ctx, x1 - lw * 0.5f, ly, lw,
                                     fabsf(y2 - y1), r, g, b, a)) {
            break;
          }
        }
      }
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
      if (!objc2_direct_clear_rect(&dir, ctx, x, y, w, h)) {
        CGContextClearRect(ctx, CGRectMake(x, y, w, h));
      }
      break;
    }
    case OBJC2_CG_OP_BEGIN_PATH:
      CGContextBeginPath(ctx);
      objc2_rec_reset(rec);
      break;
    case OBJC2_CG_OP_MOVE_TO: {
      if (len - pos < 8u) {
        status = -1;
        goto done;
      }
      CGContextMoveToPoint(ctx, objc2_cg_read_f32(buf + pos),
                           objc2_cg_read_f32(buf + pos + 4));
      objc2_rec_push(rec, objc2_cg_read_f32(buf + pos),
                     objc2_cg_read_f32(buf + pos + 4), 1);
      pos += 8u;
      break;
    }
    case OBJC2_CG_OP_LINE_TO: {
      if (len - pos < 8u) {
        status = -1;
        goto done;
      }
      CGContextAddLineToPoint(ctx, objc2_cg_read_f32(buf + pos),
                              objc2_cg_read_f32(buf + pos + 4));
      objc2_rec_push(rec, objc2_cg_read_f32(buf + pos),
                     objc2_cg_read_f32(buf + pos + 4), 0);
      pos += 8u;
      break;
    }
    case OBJC2_CG_OP_QUAD_TO: {
      if (len - pos < 16u) {
        status = -1;
        goto done;
      }
      CGContextAddQuadCurveToPoint(
          ctx, objc2_cg_read_f32(buf + pos), objc2_cg_read_f32(buf + pos + 4),
          objc2_cg_read_f32(buf + pos + 8), objc2_cg_read_f32(buf + pos + 12));
      {
        /* Raise the quad to a cubic for the recorder. */
        float qx = objc2_cg_read_f32(buf + pos), qy = objc2_cg_read_f32(buf + pos + 4);
        float ex = objc2_cg_read_f32(buf + pos + 8), ey = objc2_cg_read_f32(buf + pos + 12);
        float sx = rec->cx, sy = rec->cy;
        objc2_rec_cubic(rec, ctx, sx + 2.0f / 3.0f * (qx - sx), sy + 2.0f / 3.0f * (qy - sy),
                        ex + 2.0f / 3.0f * (qx - ex), ey + 2.0f / 3.0f * (qy - ey), ex, ey);
      }
      pos += 16u;
      break;
    }
    case OBJC2_CG_OP_CURVE_TO: {
      if (len - pos < 24u) {
        status = -1;
        goto done;
      }
      CGContextAddCurveToPoint(
          ctx, objc2_cg_read_f32(buf + pos), objc2_cg_read_f32(buf + pos + 4),
          objc2_cg_read_f32(buf + pos + 8), objc2_cg_read_f32(buf + pos + 12),
          objc2_cg_read_f32(buf + pos + 16), objc2_cg_read_f32(buf + pos + 20));
      objc2_rec_cubic(rec, ctx, objc2_cg_read_f32(buf + pos),
                      objc2_cg_read_f32(buf + pos + 4), objc2_cg_read_f32(buf + pos + 8),
                      objc2_cg_read_f32(buf + pos + 12), objc2_cg_read_f32(buf + pos + 16),
                      objc2_cg_read_f32(buf + pos + 20));
      pos += 24u;
      break;
    }
    case OBJC2_CG_OP_CLOSE_PATH:
      CGContextClosePath(ctx);
      objc2_rec_close(rec);
      break;
    case OBJC2_CG_OP_FILL_PATH: {
      if (len - pos < 1u) {
        status = -1;
        goto done;
      }
      int even_odd = buf[pos] == 1u;
      pos += 1u;
      objc2_rec_reset(rec);
      float rgba[4] = {0, 0, 0, 0};
      float line[4] = {0, 0, 0, 0};
      CGGradientRef grad = NULL;
      size_t used = objc2_cg_read_paint(buf + pos, len - pos, rgba, line, &grad);
      if (used == 0u) {
        status = -1;
        goto done;
      }
      pos += used;
      if (grad != NULL) {
        CGContextSaveGState(ctx);
        objc2_cg_paint_gradient_clip(ctx, grad, line, even_odd);
        CGContextRestoreGState(ctx);
        CGGradientRelease(grad);
      } else {
        CGContextSetRGBFillColor(ctx, rgba[0], rgba[1], rgba[2], rgba[3]);
        if (even_odd) {
          CGContextEOFillPath(ctx);
        } else {
          CGContextFillPath(ctx);
        }
      }
      break;
    }
    case OBJC2_CG_OP_STROKE_PATH: {
      /* f32 width, u8 cap, u8 join, f32 miter, f32 dash_offset, u32 n,
       * n x f32 dash, paint */
      if (len - pos < 18u) {
        status = -1;
        goto done;
      }
      float lw = objc2_cg_read_f32(buf + pos);
      uint8_t cap = buf[pos + 4];
      uint8_t join = buf[pos + 5];
      float miter = objc2_cg_read_f32(buf + pos + 6);
      float dash_off = objc2_cg_read_f32(buf + pos + 10);
      uint32_t nd = objc2_cg_read_u32(buf + pos + 14);
      pos += 18u;
      if (nd > 64u || len - pos < (size_t)nd * 4u) {
        status = -1;
        goto done;
      }
      CGFloat dash[64];
      for (uint32_t i = 0; i < nd; i++) {
        dash[i] = (CGFloat)objc2_cg_read_f32(buf + pos + (size_t)i * 4u);
      }
      pos += (size_t)nd * 4u;
      float rgba[4] = {0, 0, 0, 0};
      float line[4] = {0, 0, 0, 0};
      CGGradientRef grad = NULL;
      size_t used = objc2_cg_read_paint(buf + pos, len - pos, rgba, line, &grad);
      if (used == 0u) {
        status = -1;
        goto done;
      }
      pos += used;
      if (grad == NULL && nd == 0u && cap == 1u && join == 1u &&
          objc2_cg_fast_stroke(ctx, &dir, rec, (double)lw, rgba)) {
        objc2_rec_reset(rec);
        break;
      }
      objc2_rec_reset(rec);
      CGContextSaveGState(ctx);
      CGContextSetLineWidth(ctx, (CGFloat)lw);
      CGContextSetLineCap(ctx, cap == 1u   ? kCGLineCapRound
                               : cap == 2u ? kCGLineCapSquare
                                           : kCGLineCapButt);
      CGContextSetLineJoin(ctx, join == 1u   ? kCGLineJoinRound
                                : join == 2u ? kCGLineJoinBevel
                                             : kCGLineJoinMiter);
      CGContextSetMiterLimit(ctx, (CGFloat)miter);
      if (nd > 0u) {
        CGContextSetLineDash(ctx, (CGFloat)dash_off, dash, (size_t)nd);
      }
      if (grad != NULL) {
        CGContextReplacePathWithStrokedPath(ctx);
        objc2_cg_paint_gradient_clip(ctx, grad, line, 0);
        CGGradientRelease(grad);
      } else {
        CGContextSetRGBStrokeColor(ctx, rgba[0], rgba[1], rgba[2], rgba[3]);
        CGContextStrokePath(ctx);
      }
      CGContextRestoreGState(ctx);
      break;
    }
    case OBJC2_CG_OP_FILL_BAND: {
      if (len - pos < 12u) {
        status = -1;
        goto done;
      }
      float bx0 = objc2_cg_read_f32(buf + pos);
      float bdx = objc2_cg_read_f32(buf + pos + 4);
      uint32_t bn = objc2_cg_read_u32(buf + pos + 8);
      pos += 12u;
      if (bn > 4000000u || len - pos < (size_t)bn * 8u) {
        status = -1;
        goto done;
      }
      const uint8_t *btops = buf + pos;
      const uint8_t *bbots = buf + pos + (size_t)bn * 4u;
      pos += (size_t)bn * 8u;
      size_t psz = objc2_cg_paint_size(buf + pos, len - pos);
      if (psz == 0u) {
        status = -1;
        goto done;
      }
      if (!objc2_cg_fill_band(ctx, &dir, btops, bbots, bn, (double)bx0, (double)bdx,
                              buf + pos, psz)) {
        status = -1;
        goto done;
      }
      pos += psz;
      break;
    }
    default:
      status = -2;
      goto done;
    }
    executed++;
  }

done:
  if (rec->cap > 131072u) {
    free(rec->xy);
    free(rec->move);
    free(rec->closed_at);
    memset(rec, 0, sizeof(*rec));
  }
  if (session) {
    sess->depth = save_depth;
    sess->dir = dir;
    return status < 0 ? status : executed;
  }
  while (save_depth > 0) {
    CGContextRestoreGState(ctx);
    save_depth--;
  }
  /* The replay restores its own saves; state set outside any save stays on
   * the context, which then is no longer in the default state. */
  if (dir.dirty0 && objc2_cg_pristine == ctx) {
    objc2_cg_pristine = NULL;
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

MOONBIT_FFI_EXPORT
void *objc2_cg_iosurface_create_bgra8_srgb(int32_t width, int32_t height) {
  if (width <= 0 || height <= 0 || (size_t)width > SIZE_MAX / 4u) {
    return NULL;
  }
  size_t min_bpr = (size_t)width * 4u;
  size_t aligned_bpr = IOSurfaceAlignProperty(kIOSurfaceBytesPerRow, min_bpr);
  if (aligned_bpr < min_bpr) {
    aligned_bpr = min_bpr;
  }
  if (aligned_bpr > (size_t)INT64_MAX / (size_t)height) {
    return NULL;
  }
  int64_t alloc_size = (int64_t)(aligned_bpr * (size_t)height);
  int64_t bpr_val = (int64_t)aligned_bpr;
  int64_t w_val = (int64_t)width;
  int64_t h_val = (int64_t)height;
  int64_t bpe_val = 4;
  int64_t fmt_val = (int64_t)0x42475241u; /* 'BGRA' */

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
        kIOSurfaceWidth,           kIOSurfaceHeight,
        kIOSurfaceBytesPerElement, kIOSurfaceBytesPerRow,
        kIOSurfaceAllocSize,       kIOSurfacePixelFormat,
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
  if (surf != NULL) {
    IOSurfaceSetValue(surf, kIOSurfaceColorSpace, kCGColorSpaceSRGB);
  }
  return (void *)surf;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_iosurface_render_begin(void *surf_ptr, int32_t clear,
                                      void *copy_from_ptr) {
  IOSurfaceRef surf = (IOSurfaceRef)surf_ptr;
  IOSurfaceRef copy_from = (IOSurfaceRef)copy_from_ptr;
  if (surf == NULL) {
    return NULL;
  }
  size_t w = IOSurfaceGetWidth(surf);
  size_t h = IOSurfaceGetHeight(surf);
  size_t bpe = IOSurfaceGetBytesPerElement(surf);
  if (bpe != 4u || IOSurfaceGetPixelFormat(surf) != 0x42475241u || w == 0u ||
      h == 0u || w > SIZE_MAX / 4u) {
    return NULL;
  }
  if (IOSurfaceLock(surf, 0, NULL) != 0) {
    return NULL;
  }
  uint8_t *dst = (uint8_t *)IOSurfaceGetBaseAddress(surf);
  size_t dst_bpr = IOSurfaceGetBytesPerRow(surf);
  if (dst == NULL || dst_bpr < w * 4u || dst_bpr > SIZE_MAX / h) {
    IOSurfaceUnlock(surf, 0, NULL);
    return NULL;
  }
  if (copy_from != NULL) {
    if (copy_from != surf) {
      int copied = 0;
      if (IOSurfaceGetWidth(copy_from) == w &&
          IOSurfaceGetHeight(copy_from) == h &&
          IOSurfaceGetBytesPerElement(copy_from) == 4u &&
          IOSurfaceGetPixelFormat(copy_from) == 0x42475241u &&
          IOSurfaceLock(copy_from, kIOSurfaceLockReadOnly, NULL) == 0) {
        const uint8_t *src =
            (const uint8_t *)IOSurfaceGetBaseAddress(copy_from);
        size_t src_bpr = IOSurfaceGetBytesPerRow(copy_from);
        if (src != NULL && src_bpr >= w * 4u) {
          if (src_bpr == dst_bpr) {
            memcpy(dst, src, h * dst_bpr);
          } else {
            size_t row_bytes = w * 4u;
            for (size_t y = 0; y < h; y++) {
              memcpy(dst + y * dst_bpr, src + y * src_bpr, row_bytes);
            }
          }
          copied = 1;
        }
        IOSurfaceUnlock(copy_from, kIOSurfaceLockReadOnly, NULL);
      }
      if (!copied) {
        IOSurfaceUnlock(surf, 0, NULL);
        return NULL;
      }
    }
  } else if (clear != 0) {
    memset(dst, 0, h * dst_bpr);
  }
  CGColorSpaceRef space = objc2_cg_color_space(1);
  if (space == NULL) {
    IOSurfaceUnlock(surf, 0, NULL);
    return NULL;
  }
  CGContextRef ctx = CGBitmapContextCreate(
      dst, w, h, 8, dst_bpr, space,
      (CGBitmapInfo)(kCGImageAlphaPremultipliedFirst |
                     kCGBitmapByteOrder32Little));
  if (ctx == NULL) {
    IOSurfaceUnlock(surf, 0, NULL);
    return NULL;
  }
  objc2_cg_pristine = ctx;
  return (void *)ctx;
}

MOONBIT_FFI_EXPORT
void objc2_cg_iosurface_render_end(CGContextRef ctx, void *surf_ptr) {
  if (ctx != NULL) {
    if (objc2_cg_pristine == ctx) {
      objc2_cg_pristine = NULL;
    }
    if (objc2_cg_session.ctx == ctx) {
      objc2_cg_session.active = 0;
      objc2_cg_session.ctx = NULL;
    }
    CGContextFlush(ctx);
    CGContextRelease(ctx);
  }
  if (surf_ptr != NULL) {
    IOSurfaceUnlock((IOSurfaceRef)surf_ptr, 0, NULL);
  }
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

MOONBIT_FFI_EXPORT
void *objc2_cg_iosurface_create_bgra8_srgb(int32_t width, int32_t height) {
  (void)width;
  (void)height;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cg_iosurface_render_begin(void *surf_ptr, int32_t clear,
                                      void *copy_from_ptr) {
  (void)surf_ptr;
  (void)clear;
  (void)copy_from_ptr;
  return NULL;
}

MOONBIT_FFI_EXPORT
void objc2_cg_iosurface_render_end(CGContextRef ctx, void *surf_ptr) {
  (void)ctx;
  (void)surf_ptr;
}
#endif

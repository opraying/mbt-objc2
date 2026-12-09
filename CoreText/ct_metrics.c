#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <CoreText/CoreText.h>
#include <dispatch/dispatch.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <dirent.h>
#include <math.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>

#include <pthread.h>
#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

static CFDictionaryRef objc2_ct_make_font_attrs(CTFontRef font) {
  if (font == NULL) {
    return NULL;
  }
  const void *keys[1] = {kCTFontAttributeName};
  const void *vals[1] = {font};
  return CFDictionaryCreate(kCFAllocatorDefault, keys, vals, 1,
                            &kCFTypeDictionaryKeyCallBacks,
                            &kCFTypeDictionaryValueCallBacks);
}

/* Main-thread 1-slot cache avoiding CFDictionaryCreate/CFRelease per line;
 * worker threads allocate transiently so exiting GCD threads never leak. */
static CTFontRef g_ct_cached_font = NULL;
static CFDictionaryRef g_ct_cached_attrs = NULL;

static CFDictionaryRef objc2_ct_retain_font_attrs(CTFontRef font) {
  if (font == NULL) {
    return NULL;
  }
  if (pthread_main_np() != 0) {
    if (g_ct_cached_font == font && g_ct_cached_attrs != NULL) {
      return (CFDictionaryRef)CFRetain(g_ct_cached_attrs);
    }
    CFDictionaryRef fresh = objc2_ct_make_font_attrs(font);
    if (fresh != NULL) {
      if (g_ct_cached_attrs != NULL) {
        CFRelease(g_ct_cached_attrs);
      }
      if (g_ct_cached_font != NULL) {
        CFRelease(g_ct_cached_font);
      }
      g_ct_cached_font = (CTFontRef)CFRetain(font);
      g_ct_cached_attrs = (CFDictionaryRef)CFRetain(fresh);
    }
    return fresh;
  }
  return objc2_ct_make_font_attrs(font);
}

static CFStringRef objc2_ct_wrap_mbt_string(moonbit_string_t text) {
  if (text == NULL) {
    return (CFStringRef)CFRetain(CFSTR(""));
  }
  int32_t len = Moonbit_array_length(text);
  if (len <= 0) {
    return (CFStringRef)CFRetain(CFSTR(""));
  }
  CFStringRef s = CFStringCreateWithCharactersNoCopy(
      kCFAllocatorDefault, (const UniChar *)text, (CFIndex)len,
      kCFAllocatorNull);
  if (s != NULL) {
    return s;
  }
  return CFStringCreateWithCharacters(kCFAllocatorDefault,
                                      (const UniChar *)text, (CFIndex)len);
}

MOONBIT_FFI_EXPORT
int32_t objc2_ct_measure_line_single(CTFontRef font, moonbit_string_t text,
                                     double *out5) {
  if (font == NULL || out5 == NULL || Moonbit_array_length(out5) < 5) {
    return 0;
  }
  CFDictionaryRef attrs = objc2_ct_retain_font_attrs(font);
  if (attrs == NULL) {
    return 0;
  }
  CFStringRef cfstr = objc2_ct_wrap_mbt_string(text);
  if (cfstr == NULL) {
    CFRelease(attrs);
    return 0;
  }
  CFAttributedStringRef attr =
      CFAttributedStringCreate(kCFAllocatorDefault, cfstr, attrs);
  CFRelease(cfstr);
  CFRelease(attrs);
  if (attr == NULL) {
    return 0;
  }
  CTLineRef line = CTLineCreateWithAttributedString(attr);
  CFRelease(attr);
  if (line == NULL) {
    return 0;
  }
  CGFloat ascent = 0.0, descent = 0.0, leading = 0.0;
  double width = CTLineGetTypographicBounds(line, &ascent, &descent, &leading);
  double trailing = CTLineGetTrailingWhitespaceWidth(line);
  CFRelease(line);
  out5[0] = width;
  out5[1] = (double)ascent;
  out5[2] = (double)descent;
  out5[3] = (double)leading;
  out5[4] = trailing;
  return 1;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ct_measure_lines_batch(CTFontRef font, moonbit_string_t *texts,
                                     int32_t count, double *out) {
  if (font == NULL || texts == NULL || out == NULL || count <= 0) {
    return 0;
  }
  if (Moonbit_array_length(texts) < count ||
      (int64_t)Moonbit_array_length(out) < (int64_t)count * 5) {
    return 0;
  }
  CFDictionaryRef attrs = objc2_ct_retain_font_attrs(font);
  if (attrs == NULL) {
    return 0;
  }
  int32_t done = 0;
  for (int32_t i = 0; i < count; i++) {
    CFStringRef cfstr = objc2_ct_wrap_mbt_string(texts[i]);
    if (cfstr == NULL) {
      break;
    }
    CFAttributedStringRef attr =
        CFAttributedStringCreate(kCFAllocatorDefault, cfstr, attrs);
    CFRelease(cfstr);
    if (attr == NULL) {
      break;
    }
    CTLineRef line = CTLineCreateWithAttributedString(attr);
    CFRelease(attr);
    if (line == NULL) {
      break;
    }
    CGFloat ascent = 0.0, descent = 0.0, leading = 0.0;
    double width =
        CTLineGetTypographicBounds(line, &ascent, &descent, &leading);
    double trailing = CTLineGetTrailingWhitespaceWidth(line);
    CFRelease(line);
    double *dst = out + (size_t)i * 5u;
    dst[0] = width;
    dst[1] = (double)ascent;
    dst[2] = (double)descent;
    dst[3] = (double)leading;
    dst[4] = trailing;
    done++;
  }
  CFRelease(attrs);
  return done;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ct_measure_frames_batch(CTFontRef font, moonbit_string_t *texts,
                                      double *max_widths, int32_t count,
                                      double max_height, int32_t max_lines,
                                      double *out) {
  if (font == NULL || texts == NULL || max_widths == NULL || out == NULL ||
      count <= 0) {
    return 0;
  }
  if (Moonbit_array_length(texts) < count ||
      Moonbit_array_length(max_widths) < count ||
      (int64_t)Moonbit_array_length(out) < (int64_t)count * 7) {
    return 0;
  }
  CFDictionaryRef attrs = objc2_ct_retain_font_attrs(font);
  if (attrs == NULL) {
    return 0;
  }
  double font_ascent = (double)CTFontGetAscent(font);
  double font_descent = (double)CTFontGetDescent(font);
  double font_leading = (double)CTFontGetLeading(font);
  CGFloat ch = (isfinite(max_height) && max_height > 0.0)
                   ? (CGFloat)max_height
                   : (CGFloat)1.0e7;

  int32_t done = 0;
  for (int32_t i = 0; i < count; i++) {
    CFStringRef cfstr = objc2_ct_wrap_mbt_string(texts[i]);
    if (cfstr == NULL) {
      break;
    }
    CFAttributedStringRef attr =
        CFAttributedStringCreate(kCFAllocatorDefault, cfstr, attrs);
    CFRelease(cfstr);
    if (attr == NULL) {
      break;
    }
    CTFramesetterRef fs = CTFramesetterCreateWithAttributedString(attr);
    CFRelease(attr);
    if (fs == NULL) {
      break;
    }
    double mw = max_widths[i];
    int mw_valid = isfinite(mw) && mw > 0.0;
    CGFloat cw = mw_valid ? (CGFloat)mw : (CGFloat)1.0e7;
    CFRange fit_range = CFRangeMake(0, 0);
    CGSize suggested = CTFramesetterSuggestFrameSizeWithConstraints(
        fs, CFRangeMake(0, 0), NULL, CGSizeMake(cw, ch), &fit_range);

    CGFloat path_w =
        mw_valid ? cw : (CGFloat)ceil((double)suggested.width) + 2.0;
    CGFloat path_h = (CGFloat)ceil((double)suggested.height) + 4.0;
    if (!isfinite((double)path_w) || path_w < 1.0) {
      path_w = 1.0;
    }
    if (!isfinite((double)path_h) || path_h < 1.0) {
      path_h = 1.0;
    }
    CGPathRef path =
        CGPathCreateWithRect(CGRectMake(0.0, 0.0, path_w, path_h), NULL);
    CTFrameRef frame = path != NULL ? CTFramesetterCreateFrame(
                                          fs, CFRangeMake(0, 0), path, NULL)
                                    : NULL;

    double out_w = (double)suggested.width;
    double out_h = (double)suggested.height;
    double out_ascent = font_ascent;
    double out_descent = font_descent;
    double out_leading = font_leading;
    CFIndex used_lines = 0;
    CFIndex fit_len = fit_range.length;

    if (frame != NULL) {
      CFArrayRef lines = CTFrameGetLines(frame);
      CFIndex total_lines = lines != NULL ? CFArrayGetCount(lines) : 0;
      used_lines = (max_lines > 0 && total_lines > (CFIndex)max_lines)
                       ? (CFIndex)max_lines
                       : total_lines;
      if (used_lines > 0) {
        double max_lw = 0.0;
        double sum_h = 0.0;
        for (CFIndex li = 0; li < used_lines; li++) {
          CTLineRef line = (CTLineRef)CFArrayGetValueAtIndex(lines, li);
          CGFloat la = 0.0, ld = 0.0, ll = 0.0;
          double lw = CTLineGetTypographicBounds(line, &la, &ld, &ll);
          if (lw > max_lw) {
            max_lw = lw;
          }
          sum_h += (double)la + (double)ld + (double)ll;
          if (li == 0) {
            out_ascent = (double)la;
            out_leading = (double)ll;
          }
          if (li == used_lines - 1) {
            out_descent = (double)ld;
            CFRange lr = CTLineGetStringRange(line);
            fit_len = lr.location + lr.length;
          }
        }
        out_w = max_lw;
        out_h = sum_h;
      }
      CFRelease(frame);
    }
    if (path != NULL) {
      CGPathRelease(path);
    }
    CFRelease(fs);

    double *dst = out + (size_t)i * 7u;
    dst[0] = out_w;
    dst[1] = out_h;
    dst[2] = out_ascent;
    dst[3] = out_descent;
    dst[4] = out_leading;
    dst[5] = (double)used_lines;
    dst[6] = (double)fit_len;
    done++;
  }
  CFRelease(attrs);
  return done;
}

typedef struct {
  const UniChar *chars;
  CFIndex len;
} objc2_ct_utf16_slice_t;

static int32_t objc2_ct_resolve_chunks(int32_t count, int32_t max_threads) {
  if (count <= 1 || max_threads == 1) {
    return 1;
  }
  int32_t threads = max_threads;
  if (threads <= 0) {
    long ncpu = sysconf(_SC_NPROCESSORS_ONLN);
    threads = ncpu > 0 ? (int32_t)ncpu : 4;
    if (threads > 8) {
      threads = 8;
    }
  } else if (threads > 32) {
    threads = 32;
  }
  if (threads < 1) {
    threads = 1;
  }
  return count < threads ? count : threads;
}

static CFStringRef objc2_ct_wrap_slice(const objc2_ct_utf16_slice_t *sl) {
  if (sl == NULL || sl->chars == NULL || sl->len <= 0) {
    return (CFStringRef)CFRetain(CFSTR(""));
  }
  CFStringRef s = CFStringCreateWithCharactersNoCopy(
      kCFAllocatorDefault, sl->chars, sl->len, kCFAllocatorNull);
  if (s != NULL) {
    return s;
  }
  return CFStringCreateWithCharacters(kCFAllocatorDefault, sl->chars, sl->len);
}

typedef struct {
  CTFontRef font;
  const objc2_ct_utf16_slice_t *slices;
  int32_t count;
  int32_t chunks;
  double *out;
  _Atomic int32_t done;
} objc2_ct_lines_par_ctx_t;

static void objc2_ct_lines_worker(void *raw_ctx, size_t chunk_idx) {
  objc2_ct_lines_par_ctx_t *ctx = (objc2_ct_lines_par_ctx_t *)raw_ctx;
  int32_t count = ctx->count;
  int32_t chunks = ctx->chunks;
  int32_t start = (int32_t)(((int64_t)chunk_idx * count) / chunks);
  int32_t end = (int32_t)(((int64_t)(chunk_idx + 1u) * count) / chunks);
  CFDictionaryRef attrs = objc2_ct_make_font_attrs(ctx->font);
  if (attrs == NULL) {
    return;
  }
  int32_t local_done = 0;
  for (int32_t i = start; i < end; i++) {
    CFStringRef cfstr = objc2_ct_wrap_slice(&ctx->slices[i]);
    if (cfstr == NULL) {
      break;
    }
    CFAttributedStringRef attr =
        CFAttributedStringCreate(kCFAllocatorDefault, cfstr, attrs);
    CFRelease(cfstr);
    if (attr == NULL) {
      break;
    }
    CTLineRef line = CTLineCreateWithAttributedString(attr);
    CFRelease(attr);
    if (line == NULL) {
      break;
    }
    CGFloat ascent = 0.0, descent = 0.0, leading = 0.0;
    double width =
        CTLineGetTypographicBounds(line, &ascent, &descent, &leading);
    double trailing = CTLineGetTrailingWhitespaceWidth(line);
    CFRelease(line);
    double *dst = ctx->out + (size_t)i * 5u;
    dst[0] = width;
    dst[1] = (double)ascent;
    dst[2] = (double)descent;
    dst[3] = (double)leading;
    dst[4] = trailing;
    local_done++;
  }
  CFRelease(attrs);
  atomic_fetch_add_explicit(&ctx->done, local_done, memory_order_relaxed);
}

MOONBIT_FFI_EXPORT
int32_t objc2_ct_measure_lines_parallel(CTFontRef font, moonbit_string_t *texts,
                                        int32_t count, int32_t max_threads,
                                        double *out) {
  if (font == NULL || texts == NULL || out == NULL || count <= 0) {
    return 0;
  }
  if (Moonbit_array_length(texts) < count ||
      (int64_t)Moonbit_array_length(out) < (int64_t)count * 5) {
    return 0;
  }
  objc2_ct_utf16_slice_t stack_slices[64];
  objc2_ct_utf16_slice_t *slices = stack_slices;
  if (count > 64) {
    slices = (objc2_ct_utf16_slice_t *)malloc((size_t)count *
                                              sizeof(objc2_ct_utf16_slice_t));
    if (slices == NULL) {
      return 0;
    }
  }
  for (int32_t i = 0; i < count; i++) {
    moonbit_string_t s = texts[i];
    slices[i].chars = (const UniChar *)s;
    slices[i].len = s != NULL ? (CFIndex)Moonbit_array_length(s) : 0;
  }

  int32_t chunks = objc2_ct_resolve_chunks(count, max_threads);
  CFRetain(font);
  objc2_ct_lines_par_ctx_t ctx = {font, slices, count, chunks, out, 0};
  atomic_init(&ctx.done, 0);
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (chunks == 1) {
      objc2_ct_lines_worker(&ctx, 0);
    } else {
      dispatch_apply_f((size_t)chunks,
                       dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0),
                       &ctx, objc2_ct_lines_worker);
    }
  }
  CFRelease(font);
  if (slices != stack_slices) {
    free(slices);
  }
  return atomic_load_explicit(&ctx.done, memory_order_acquire);
}

typedef struct {
  CTFontRef font;
  const objc2_ct_utf16_slice_t *slices;
  const double *max_widths;
  int32_t count;
  int32_t chunks;
  double max_height;
  int32_t max_lines;
  double font_ascent;
  double font_descent;
  double font_leading;
  double *out;
  _Atomic int32_t done;
} objc2_ct_frames_par_ctx_t;

static void objc2_ct_frames_worker(void *raw_ctx, size_t chunk_idx) {
  objc2_ct_frames_par_ctx_t *ctx = (objc2_ct_frames_par_ctx_t *)raw_ctx;
  int32_t count = ctx->count;
  int32_t chunks = ctx->chunks;
  int32_t start = (int32_t)(((int64_t)chunk_idx * count) / chunks);
  int32_t end = (int32_t)(((int64_t)(chunk_idx + 1u) * count) / chunks);
  CFDictionaryRef attrs = objc2_ct_make_font_attrs(ctx->font);
  if (attrs == NULL) {
    return;
  }
  CGFloat ch = (isfinite(ctx->max_height) && ctx->max_height > 0.0)
                   ? (CGFloat)ctx->max_height
                   : (CGFloat)1.0e7;
  int32_t max_lines = ctx->max_lines;
  int32_t local_done = 0;

  for (int32_t i = start; i < end; i++) {
    CFStringRef cfstr = objc2_ct_wrap_slice(&ctx->slices[i]);
    if (cfstr == NULL) {
      break;
    }
    CFAttributedStringRef attr =
        CFAttributedStringCreate(kCFAllocatorDefault, cfstr, attrs);
    CFRelease(cfstr);
    if (attr == NULL) {
      break;
    }
    CTFramesetterRef fs = CTFramesetterCreateWithAttributedString(attr);
    CFRelease(attr);
    if (fs == NULL) {
      break;
    }
    double mw = ctx->max_widths[i];
    int mw_valid = isfinite(mw) && mw > 0.0;
    CGFloat cw = mw_valid ? (CGFloat)mw : (CGFloat)1.0e7;
    CFRange fit_range = CFRangeMake(0, 0);
    CGSize suggested = CTFramesetterSuggestFrameSizeWithConstraints(
        fs, CFRangeMake(0, 0), NULL, CGSizeMake(cw, ch), &fit_range);

    CGFloat path_w =
        mw_valid ? cw : (CGFloat)ceil((double)suggested.width) + 2.0;
    CGFloat path_h = (CGFloat)ceil((double)suggested.height) + 4.0;
    if (!isfinite((double)path_w) || path_w < 1.0) {
      path_w = 1.0;
    }
    if (!isfinite((double)path_h) || path_h < 1.0) {
      path_h = 1.0;
    }
    CGPathRef path =
        CGPathCreateWithRect(CGRectMake(0.0, 0.0, path_w, path_h), NULL);
    CTFrameRef frame = path != NULL ? CTFramesetterCreateFrame(
                                          fs, CFRangeMake(0, 0), path, NULL)
                                    : NULL;

    double out_w = (double)suggested.width;
    double out_h = (double)suggested.height;
    double out_ascent = ctx->font_ascent;
    double out_descent = ctx->font_descent;
    double out_leading = ctx->font_leading;
    CFIndex used_lines = 0;
    CFIndex fit_len = fit_range.length;

    if (frame != NULL) {
      CFArrayRef lines = CTFrameGetLines(frame);
      CFIndex total_lines = lines != NULL ? CFArrayGetCount(lines) : 0;
      used_lines = (max_lines > 0 && total_lines > (CFIndex)max_lines)
                       ? (CFIndex)max_lines
                       : total_lines;
      if (used_lines > 0) {
        double max_lw = 0.0;
        double sum_h = 0.0;
        for (CFIndex li = 0; li < used_lines; li++) {
          CTLineRef line = (CTLineRef)CFArrayGetValueAtIndex(lines, li);
          CGFloat la = 0.0, ld = 0.0, ll = 0.0;
          double lw = CTLineGetTypographicBounds(line, &la, &ld, &ll);
          if (lw > max_lw) {
            max_lw = lw;
          }
          sum_h += (double)la + (double)ld + (double)ll;
          if (li == 0) {
            out_ascent = (double)la;
            out_leading = (double)ll;
          }
          if (li == used_lines - 1) {
            out_descent = (double)ld;
            CFRange lr = CTLineGetStringRange(line);
            fit_len = lr.location + lr.length;
          }
        }
        out_w = max_lw;
        out_h = sum_h;
      }
      CFRelease(frame);
    }
    if (path != NULL) {
      CGPathRelease(path);
    }
    CFRelease(fs);

    double *dst = ctx->out + (size_t)i * 7u;
    dst[0] = out_w;
    dst[1] = out_h;
    dst[2] = out_ascent;
    dst[3] = out_descent;
    dst[4] = out_leading;
    dst[5] = (double)used_lines;
    dst[6] = (double)fit_len;
    local_done++;
  }
  CFRelease(attrs);
  atomic_fetch_add_explicit(&ctx->done, local_done, memory_order_relaxed);
}

MOONBIT_FFI_EXPORT
int32_t objc2_ct_measure_frames_parallel(CTFontRef font,
                                         moonbit_string_t *texts,
                                         double *max_widths, int32_t count,
                                         double max_height, int32_t max_lines,
                                         int32_t max_threads, double *out) {
  if (font == NULL || texts == NULL || max_widths == NULL || out == NULL ||
      count <= 0) {
    return 0;
  }
  if (Moonbit_array_length(texts) < count ||
      Moonbit_array_length(max_widths) < count ||
      (int64_t)Moonbit_array_length(out) < (int64_t)count * 7) {
    return 0;
  }
  objc2_ct_utf16_slice_t stack_slices[64];
  objc2_ct_utf16_slice_t *slices = stack_slices;
  if (count > 64) {
    slices = (objc2_ct_utf16_slice_t *)malloc((size_t)count *
                                              sizeof(objc2_ct_utf16_slice_t));
    if (slices == NULL) {
      return 0;
    }
  }
  for (int32_t i = 0; i < count; i++) {
    moonbit_string_t s = texts[i];
    slices[i].chars = (const UniChar *)s;
    slices[i].len = s != NULL ? (CFIndex)Moonbit_array_length(s) : 0;
  }

  double font_ascent = (double)CTFontGetAscent(font);
  double font_descent = (double)CTFontGetDescent(font);
  double font_leading = (double)CTFontGetLeading(font);
  int32_t chunks = objc2_ct_resolve_chunks(count, max_threads);
  CFRetain(font);
  objc2_ct_frames_par_ctx_t ctx = {
      font,         slices,       max_widths,   count,       chunks, max_height,
      max_lines,    font_ascent,  font_descent, font_leading, out,   0,
  };
  atomic_init(&ctx.done, 0);
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (chunks == 1) {
      objc2_ct_frames_worker(&ctx, 0);
    } else {
      dispatch_apply_f((size_t)chunks,
                       dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0),
                       &ctx, objc2_ct_frames_worker);
    }
  }
  CFRelease(font);
  if (slices != stack_slices) {
    free(slices);
  }
  return atomic_load_explicit(&ctx.done, memory_order_acquire);
}

static int objc2_ct_has_font_ext(const char *name) {
  const char *dot = strrchr(name, '.');
  if (dot == NULL) {
    return 0;
  }
  return strcasecmp(dot, ".ttf") == 0 || strcasecmp(dot, ".otf") == 0 ||
         strcasecmp(dot, ".ttc") == 0 || strcasecmp(dot, ".woff2") == 0;
}

static int32_t objc2_ct_register_font_utf8(const char *path, uint32_t scope) {
  if (path == NULL || path[0] == '\0') {
    return 0;
  }
  CFURLRef url = CFURLCreateFromFileSystemRepresentation(
      kCFAllocatorDefault, (const UInt8 *)path, (CFIndex)strlen(path), false);
  if (url == NULL) {
    return 0;
  }
  CFErrorRef err = NULL;
  bool ok = CTFontManagerRegisterFontsForURL(url, (CTFontManagerScope)scope,
                                             &err);
  CFRelease(url);
  if (!ok && err != NULL) {
    /* Already-registered font in this process counts as available. */
    if (CFErrorGetCode(err) == kCTFontManagerErrorAlreadyRegistered) {
      ok = true;
    }
    CFRelease(err);
  } else if (err != NULL) {
    CFRelease(err);
  }
  return ok ? 1 : 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ct_register_font_file(moonbit_string_t path, uint32_t scope) {
  CFStringRef cf_path = objc2_ct_wrap_mbt_string(path);
  if (cf_path == NULL) {
    return 0;
  }
  CFIndex len = CFStringGetLength(cf_path);
  if (len <= 0) {
    CFRelease(cf_path);
    return 0;
  }
  CFURLRef url = CFURLCreateWithFileSystemPath(
      kCFAllocatorDefault, cf_path, kCFURLPOSIXPathStyle, false);
  /* Release no-copy CFString before dropping the MoonBit GIL. */
  CFRelease(cf_path);
  if (url == NULL) {
    return 0;
  }
  int32_t res = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    CFErrorRef err = NULL;
    bool ok = CTFontManagerRegisterFontsForURL(
        url, (CTFontManagerScope)scope, &err);
    if (!ok && err != NULL) {
      if (CFErrorGetCode(err) == kCTFontManagerErrorAlreadyRegistered) {
        ok = true;
      }
      CFRelease(err);
    } else if (err != NULL) {
      CFRelease(err);
    }
    res = ok ? 1 : 0;
  }
  CFRelease(url);
  return res;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ct_register_fonts_in_dir(moonbit_string_t dir_path,
                                       uint32_t scope) {
  CFStringRef cf_dir = objc2_ct_wrap_mbt_string(dir_path);
  if (cf_dir == NULL) {
    return 0;
  }
  CFIndex len = CFStringGetLength(cf_dir);
  if (len <= 0) {
    CFRelease(cf_dir);
    return 0;
  }
  CFIndex max_sz =
      CFStringGetMaximumSizeForEncoding(len, kCFStringEncodingUTF8) + 1;
  char *dir_buf = (char *)malloc((size_t)max_sz);
  if (dir_buf == NULL) {
    CFRelease(cf_dir);
    return 0;
  }
  bool got = CFStringGetCString(cf_dir, dir_buf, max_sz, kCFStringEncodingUTF8);
  CFRelease(cf_dir);
  if (!got) {
    free(dir_buf);
    return 0;
  }
  int32_t registered = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    DIR *d = opendir(dir_buf);
    if (d != NULL) {
      size_t dir_len = strlen(dir_buf);
      struct dirent *ent = NULL;
      while ((ent = readdir(d)) != NULL) {
        if (ent->d_name[0] == '.' || !objc2_ct_has_font_ext(ent->d_name)) {
          continue;
        }
        size_t name_len = strlen(ent->d_name);
        size_t full_sz = dir_len + 1 + name_len + 1;
        char *full = (char *)malloc(full_sz);
        if (full == NULL) {
          continue;
        }
        snprintf(full, full_sz, "%s/%s", dir_buf, ent->d_name);
        if (objc2_ct_register_font_utf8(full, scope)) {
          registered++;
        }
        free(full);
      }
      closedir(d);
    }
  }
  free(dir_buf);
  return registered;
}

/* --- P3a Pure-C Async Mixed CoreText Batch Measurement ------------------- */
/* Measures a mixed batch of single-line (CTLine) and wrapped/multi-line
 * (CTFramesetter) items on `QOS_CLASS_USER_INITIATED` with ZERO MoonBit heap
 * access and ZERO `objc2_gil`, then delivers `(w, h)` doubles back on the main
 * GCD queue (`dispatch_get_main_queue()`). */

typedef void (*objc2_ct_mixed_done_fn)(int32_t job_id, double *results);

typedef struct {
  int32_t job_id;
  int32_t count;
  CTFontRef *fonts;
  UniChar **texts;
  int32_t *lens;
  double *max_widths;
  int32_t *single_line;
  double *results;
  objc2_ct_mixed_done_fn on_main_done;
} objc2_ct_mixed_job_t;

static void objc2_ct_mixed_free_job(objc2_ct_mixed_job_t *job) {
  if (job == NULL) return;
  if (job->fonts != NULL) {
    for (int32_t i = 0; i < job->count; i++) {
      if (job->fonts[i] != NULL) CFRelease(job->fonts[i]);
    }
    free(job->fonts);
  }
  if (job->texts != NULL) {
    for (int32_t i = 0; i < job->count; i++) {
      if (job->texts[i] != NULL) free(job->texts[i]);
    }
    free(job->texts);
  }
  free(job->lens);
  free(job->max_widths);
  free(job->single_line);
  free(job->results);
  free(job);
}

static void objc2_ct_mixed_finish_on_main(void *ctx) {
  objc2_ct_mixed_job_t *job = (objc2_ct_mixed_job_t *)ctx;
  if (job == NULL) return;
  objc2_ct_mixed_done_fn cb = job->on_main_done;
  int32_t job_id = job->job_id;
  int32_t count = job->count;
  double *raw_res = job->results;
  if (cb != NULL && raw_res != NULL && count > 0) {
    OBJC2_GIL_HOLD_SCOPE;
    double *mbt_arr = moonbit_make_double_array(count * 2, 0.0);
    memcpy(mbt_arr, raw_res, (size_t)count * 2u * sizeof(double));
    cb(job_id, mbt_arr);
  }
  objc2_ct_mixed_free_job(job);
}

static void objc2_ct_mixed_worker(void *ctx) {
  objc2_ct_mixed_job_t *job = (objc2_ct_mixed_job_t *)ctx;
  if (job == NULL) return;
  CTFontRef cached_font = NULL;
  CFDictionaryRef cached_attrs = NULL;
  for (int32_t i = 0; i < job->count; i++) {
    CTFontRef font = job->fonts[i];
    int32_t len = job->lens[i];
    double *dst = job->results + (size_t)i * 2u;
    dst[0] = 0.0;
    dst[1] = 0.0;
    if (font == NULL || len <= 0 || job->texts[i] == NULL) {
      continue;
    }
    if (font != cached_font || cached_attrs == NULL) {
      if (cached_attrs != NULL) CFRelease(cached_attrs);
      cached_font = font;
      cached_attrs = objc2_ct_make_font_attrs(font);
    }
    if (cached_attrs == NULL) continue;
    CFStringRef cfstr = CFStringCreateWithCharactersNoCopy(
        kCFAllocatorDefault, job->texts[i], (CFIndex)len, kCFAllocatorNull);
    if (cfstr == NULL) continue;
    CFAttributedStringRef attr =
        CFAttributedStringCreate(kCFAllocatorDefault, cfstr, cached_attrs);
    CFRelease(cfstr);
    if (attr == NULL) continue;
    if (job->single_line[i] != 0) {
      CTLineRef line = CTLineCreateWithAttributedString(attr);
      CFRelease(attr);
      if (line != NULL) {
        CGFloat ascent = 0.0, descent = 0.0, leading = 0.0;
        double w = CTLineGetTypographicBounds(line, &ascent, &descent, &leading);
        CFRelease(line);
        dst[0] = w;
        dst[1] = (double)(ascent + descent + leading);
      }
    } else {
      CTFramesetterRef fs = CTFramesetterCreateWithAttributedString(attr);
      CFRelease(attr);
      if (fs != NULL) {
        double mw = job->max_widths[i];
        int mw_valid = isfinite(mw) && mw > 0.0;
        CGFloat cw = mw_valid ? (CGFloat)mw : (CGFloat)1.0e7;
        CFRange fit = CFRangeMake(0, 0);
        CGSize sz = CTFramesetterSuggestFrameSizeWithConstraints(
            fs, CFRangeMake(0, 0), NULL, CGSizeMake(cw, (CGFloat)1.0e7), &fit);
        double out_w = (double)sz.width;
        double out_h = (double)sz.height;
        CGFloat path_w =
            mw_valid ? cw : (CGFloat)ceil((double)sz.width) + 2.0;
        CGFloat path_h = (CGFloat)ceil((double)sz.height) + 4.0;
        if (!isfinite((double)path_w) || path_w < 1.0) path_w = 1.0;
        if (!isfinite((double)path_h) || path_h < 1.0) path_h = 1.0;
        CGPathRef path =
            CGPathCreateWithRect(CGRectMake(0.0, 0.0, path_w, path_h), NULL);
        CTFrameRef frame = path != NULL ? CTFramesetterCreateFrame(
                                              fs, CFRangeMake(0, 0), path, NULL)
                                        : NULL;
        if (frame != NULL) {
          CFArrayRef lines = CTFrameGetLines(frame);
          CFIndex total_lines = lines != NULL ? CFArrayGetCount(lines) : 0;
          if (total_lines > 0) {
            double max_lw = 0.0;
            double sum_h = 0.0;
            for (CFIndex li = 0; li < total_lines; li++) {
              CTLineRef line = (CTLineRef)CFArrayGetValueAtIndex(lines, li);
              CGFloat la = 0.0, ld = 0.0, ll = 0.0;
              double lw = CTLineGetTypographicBounds(line, &la, &ld, &ll);
              if (lw > max_lw) max_lw = lw;
              sum_h += (double)la + (double)ld + (double)ll;
            }
            out_w = max_lw;
            out_h = sum_h;
          }
          CFRelease(frame);
        }
        if (path != NULL) CGPathRelease(path);
        CFRelease(fs);
        dst[0] = out_w;
        dst[1] = out_h;
      }
    }
  }
  if (cached_attrs != NULL) CFRelease(cached_attrs);
  dispatch_async_f(
      dispatch_get_main_queue(), job, objc2_ct_mixed_finish_on_main);
}

MOONBIT_FFI_EXPORT
int32_t objc2_ct_measure_mixed_async(
    int32_t job_id, const uint64_t *fonts_u64, moonbit_string_t *texts,
    const double *max_widths, const int32_t *single_line, int32_t count,
    objc2_ct_mixed_done_fn on_main_done) {
  if (fonts_u64 == NULL || texts == NULL || max_widths == NULL ||
      single_line == NULL || on_main_done == NULL || count <= 0) {
    return 0;
  }
#ifndef NDEBUG
  if (pthread_main_np() == 0) {
    abort();
  }
#endif
  if (Moonbit_array_length(fonts_u64) < count ||
      Moonbit_array_length(texts) < count ||
      Moonbit_array_length(max_widths) < count ||
      Moonbit_array_length(single_line) < count) {
    return 0;
  }
  objc2_ct_mixed_job_t *job =
      (objc2_ct_mixed_job_t *)calloc(1, sizeof(*job));
  if (job == NULL) return 0;
  job->job_id = job_id;
  job->count = count;
  job->on_main_done = on_main_done;
  job->fonts = (CTFontRef *)calloc((size_t)count, sizeof(CTFontRef));
  job->texts = (UniChar **)calloc((size_t)count, sizeof(UniChar *));
  job->lens = (int32_t *)calloc((size_t)count, sizeof(int32_t));
  job->max_widths = (double *)malloc((size_t)count * sizeof(double));
  job->single_line = (int32_t *)malloc((size_t)count * sizeof(int32_t));
  job->results = (double *)calloc((size_t)count * 2u, sizeof(double));
  if (!job->fonts || !job->texts || !job->lens || !job->max_widths ||
      !job->single_line || !job->results) {
    objc2_ct_mixed_free_job(job);
    return 0;
  }
  memcpy(job->max_widths, max_widths, (size_t)count * sizeof(double));
  memcpy(job->single_line, single_line, (size_t)count * sizeof(int32_t));
  for (int32_t i = 0; i < count; i++) {
    CTFontRef f = (CTFontRef)(uintptr_t)fonts_u64[i];
    if (f != NULL) {
      job->fonts[i] = (CTFontRef)CFRetain(f);
    }
    moonbit_string_t s = texts[i];
    int32_t len = (s != NULL) ? Moonbit_array_length(s) : 0;
    job->lens[i] = len;
    if (len > 0) {
      UniChar *copy = (UniChar *)malloc((size_t)len * sizeof(UniChar));
      if (copy == NULL) {
        objc2_ct_mixed_free_job(job);
        return 0;
      }
      memcpy(copy, s, (size_t)len * sizeof(UniChar));
      job->texts[i] = copy;
    }
  }
  dispatch_async_f(
      dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0),
      job,
      objc2_ct_mixed_worker);
  return 1;
}

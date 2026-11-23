#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <CoreText/CoreText.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <math.h>
#include <stdint.h>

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
  CFDictionaryRef attrs = objc2_ct_make_font_attrs(font);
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
  CFDictionaryRef attrs = objc2_ct_make_font_attrs(font);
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
  CFDictionaryRef attrs = objc2_ct_make_font_attrs(font);
  if (attrs == NULL) {
    return 0;
  }
  double font_ascent = (double)CTFontGetAscent(font);
  double font_descent = (double)CTFontGetDescent(font);
  double font_leading = (double)CTFontGetLeading(font);
  CGFloat ch = max_height > 0.0 ? (CGFloat)max_height : (CGFloat)1.0e7;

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
    CGFloat cw = mw > 0.0 ? (CGFloat)mw : (CGFloat)1.0e7;
    CFRange fit_range = CFRangeMake(0, 0);
    CGSize suggested = CTFramesetterSuggestFrameSizeWithConstraints(
        fs, CFRangeMake(0, 0), NULL, CGSizeMake(cw, ch), &fit_range);

    CGFloat path_w =
        mw > 0.0 ? cw : (CGFloat)ceil((double)suggested.width) + 2.0;
    CGFloat path_h = (CGFloat)ceil((double)suggested.height) + 4.0;
    if (path_w < 1.0) {
      path_w = 1.0;
    }
    if (path_h < 1.0) {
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

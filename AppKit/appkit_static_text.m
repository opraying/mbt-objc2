/*
 * Obc2AppKitStaticTextView: a display-only text view.
 *
 * NSTextField labels are expensive since macOS 26: every -addSubview: /
 * -viewDidMoveToWindow re-resolves the cell's visual provider and walks the
 * content-style graph, and -cellSizeForBounds: goes through the same
 * machinery. This view draws one NSAttributedString with the string-drawing
 * engine NSTextFieldCell itself uses for non-editable text, so the line
 * layout is the same, with no cell, no KVO and no MoonBit call per draw.
 *
 * MRC (the package is compiled without ARC, like runtime.m).
 */
#include <TargetConditionals.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include "appkit_view_overlay.h"
#include <stdint.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX
#import <AppKit/AppKit.h>
#import <CoreText/CoreText.h>
#import <QuartzCore/QuartzCore.h>
#include <dispatch/dispatch.h>
#include <math.h>
#include <os/lock.h>

@interface NSView (Obc2AppKitStaticTextLayerDelegate)
- (void)drawLayer:(CALayer *)layer inContext:(CGContextRef)ctx;
@end

enum { OBJC2_FAMILY_NEW_ = 1 };

@interface Obc2AppKitStaticTextView : NSView {
 @private
  NSAttributedString *_staticText;
  NSRect _textRect;
  BOOL _truncatesLastLine;
  CTLineRef _ctLine;
  double _ctWidth;
  double _ctLineHeight;
  double _ctBaselineOffsetFromTop;
  NSTextAlignment _ctAlign;
  BOOL _ctEligible;
  BOOL _ctLineDirty;
  NSAttributedString *_measureAttr;
  double _measureLineHeight;
  double _measureUnwrappedWidth;
  BOOL _measureCtEligible;
  BOOL _measureCtMultilineEligible;
}
@end

static NSLayoutManager *obc2_shared_metrics_lm(void) {
  static dispatch_once_t once;
  static NSLayoutManager *lm = nil;
  dispatch_once(&once, ^{
    lm = [[NSLayoutManager alloc] init];
  });
  return lm;
}

typedef struct {
  NSFont *font;
  double brH;
  double lmBase;
  double descInt;
} Obc2FontMetricsEntry;

enum { OBC2_FONT_METRICS_CAP = 64 };
static os_unfair_lock g_font_metrics_lock = OS_UNFAIR_LOCK_INIT;
static Obc2FontMetricsEntry g_font_metrics[OBC2_FONT_METRICS_CAP];
static int g_font_metrics_count = 0;

static void obc2_font_metrics_lookup(NSFont *font, double *out_br_h,
                                     double *out_lm_base, double *out_desc_int) {
  os_unfair_lock_lock(&g_font_metrics_lock);
  for (int i = 0; i < g_font_metrics_count; i++) {
    if (g_font_metrics[i].font == font) {
      *out_br_h = g_font_metrics[i].brH;
      *out_lm_base = g_font_metrics[i].lmBase;
      *out_desc_int = g_font_metrics[i].descInt;
      os_unfair_lock_unlock(&g_font_metrics_lock);
      return;
    }
  }
  os_unfair_lock_unlock(&g_font_metrics_lock);
  double lmBase =
      (double)[obc2_shared_metrics_lm() defaultBaselineOffsetForFont:font];
  NSDictionary *d =
      [[NSDictionary alloc] initWithObjectsAndKeys:font, NSFontAttributeName, nil];
  NSAttributedString *probe =
      [[NSAttributedString alloc] initWithString:@"x" attributes:d];
  NSRect r = [probe boundingRectWithSize:NSMakeSize(1.0e7, 1.0e7)
                                 options:NSStringDrawingUsesLineFragmentOrigin
                                 context:nil];
  [probe release];
  [d release];
  double brH = (double)r.size.height;
  double descInt = brH - lmBase;
  os_unfair_lock_lock(&g_font_metrics_lock);
  for (int i = 0; i < g_font_metrics_count; i++) {
    if (g_font_metrics[i].font == font) {
      *out_br_h = g_font_metrics[i].brH;
      *out_lm_base = g_font_metrics[i].lmBase;
      *out_desc_int = g_font_metrics[i].descInt;
      os_unfair_lock_unlock(&g_font_metrics_lock);
      return;
    }
  }
  if (g_font_metrics_count >= OBC2_FONT_METRICS_CAP) {
    for (int i = 0; i < g_font_metrics_count; i++) {
      [g_font_metrics[i].font release];
      g_font_metrics[i].font = nil;
    }
    g_font_metrics_count = 0;
  }
  g_font_metrics[g_font_metrics_count++] =
      (Obc2FontMetricsEntry){[font retain], brH, lmBase, descInt};
  os_unfair_lock_unlock(&g_font_metrics_lock);
  *out_br_h = brH;
  *out_lm_base = lmBase;
  *out_desc_int = descInt;
}

static BOOL obc2_attr_is_ct_single_line_eligible(
    NSAttributedString *attr, BOOL for_draw, double *out_lh,
    double *out_base_offset_from_top, NSTextAlignment *out_align) {
  if (attr == nil) {
    return NO;
  }
  NSString *str = [attr string];
  NSUInteger len = [str length];
  if (len == 0) {
    return NO;
  }
  for (NSUInteger i = 0; i < len; i++) {
    unichar ch = [str characterAtIndex:i];
    if (ch == 0x000A || ch == 0x000D || ch == 0x2028 || ch == 0x2029 ||
        (ch >= 0x0590 && ch <= 0x08FF) || (ch >= 0xFB1D && ch <= 0xFEFC) ||
        (ch >= 0xD800 && ch <= 0xDFFF) ||
        ch == 0x200E || ch == 0x200F ||
        (ch >= 0x202A && ch <= 0x202E) || (ch >= 0x2066 && ch <= 0x2069) ||
        (ch >= 0x2E80 && ch <= 0x9FFF) || (ch >= 0xAC00 && ch <= 0xD7FF) ||
        (ch >= 0xF900 && ch <= 0xFAFF) || (ch >= 0xFE30 && ch <= 0xFE4F) ||
        (ch >= 0xFF00 && ch <= 0xFFEF)) {
      return NO;
    }
  }
  NSRange eff = NSMakeRange(0, 0);
  NSDictionary<NSAttributedStringKey, id> *attrs =
      [attr attributesAtIndex:0 effectiveRange:&eff];
  if (eff.location != 0 || eff.length != len || attrs == nil) {
    return NO;
  }
  NSFont *font = attrs[NSFontAttributeName];
  if (font == nil) {
    return NO;
  }
  if (attrs[NSShadowAttributeName] != nil ||
      attrs[NSBackgroundColorAttributeName] != nil ||
      attrs[NSAttachmentAttributeName] != nil ||
      attrs[NSStrokeWidthAttributeName] != nil ||
      attrs[NSObliquenessAttributeName] != nil ||
      attrs[NSExpansionAttributeName] != nil) {
    return NO;
  }
  NSNumber *ul = attrs[NSUnderlineStyleAttributeName];
  if (ul != nil && [ul integerValue] != 0) {
    return NO;
  }
  NSNumber *st = attrs[NSStrikethroughStyleAttributeName];
  if (st != nil && [st integerValue] != 0) {
    return NO;
  }
  NSParagraphStyle *ps = attrs[NSParagraphStyleAttributeName];
  NSTextAlignment align = ps != nil ? ps.alignment : NSTextAlignmentNatural;
  if (align != NSTextAlignmentLeft && align != NSTextAlignmentCenter &&
      align != NSTextAlignmentRight && align != NSTextAlignmentNatural) {
    return NO;
  }
  if (align == NSTextAlignmentNatural &&
      ((ps != nil &&
        ps.baseWritingDirection == NSWritingDirectionRightToLeft) ||
       (NSApp != nil &&
        [NSApp userInterfaceLayoutDirection] ==
            NSUserInterfaceLayoutDirectionRightToLeft))) {
    return NO;
  }
  if (ps != nil) {
    if ((ps.lineHeightMultiple > 0.0 &&
         fabs((double)ps.lineHeightMultiple - 1.0) > 1e-4) ||
        ps.firstLineHeadIndent != 0.0 || ps.headIndent != 0.0 ||
        ps.tailIndent != 0.0) {
      return NO;
    }
  }
  double brH = 0.0;
  double lmBase = 0.0;
  double descInt = 0.0;
  obc2_font_metrics_lookup(font, &brH, &lmBase, &descInt);
  NSNumber *boNum = attrs[NSBaselineOffsetAttributeName];
  double bo = boNum != nil ? [boNum doubleValue] : 0.0;
  double minLH = ps != nil ? (double)ps.minimumLineHeight : 0.0;
  double maxLH = ps != nil ? (double)ps.maximumLineHeight : 0.0;
  double lh;
  double baseOffsetFromTop;
  if (minLH == 0.0 && maxLH == 0.0 && (!for_draw || bo == 0.0)) {
    lh = brH;
    baseOffsetFromTop = lmBase - bo;
  } else if (!for_draw && minLH > 0.0 && maxLH > 0.0 &&
             fabs(minLH - maxLH) < 0.01) {
    lh = minLH;
    baseOffsetFromTop = minLH - descInt - (bo > 0.0 ? 2.0 * bo : bo);
  } else {
    return NO;
  }
  *out_lh = lh;
  *out_base_offset_from_top = baseOffsetFromTop;
  *out_align = align;
  return YES;
}

static BOOL obc2_attr_is_ct_multiline_eligible(NSAttributedString *attr) {
  if (attr == nil) {
    return NO;
  }
  NSString *str = [attr string];
  NSUInteger len = [str length];
  for (NSUInteger i = 0; i < len; i++) {
    unichar ch = [str characterAtIndex:i];
    if (ch == '\t' || ch == 0x00AD) {
      return NO;
    }
  }
  NSParagraphStyle *ps =
      [attr attribute:NSParagraphStyleAttributeName atIndex:0 effectiveRange:NULL];
  if (ps != nil) {
    if (ps.lineBreakMode != NSLineBreakByWordWrapping ||
        ps.lineSpacing != 0.0 ||
        ps.paragraphSpacing != 0.0 ||
        ps.paragraphSpacingBefore != 0.0 ||
        ps.hyphenationFactor != 0.0) {
      return NO;
    }
    if (@available(macOS 11.0, *)) {
      if (ps.lineBreakStrategy != NSLineBreakStrategyNone) {
        return NO;
      }
    }
  }
  return YES;
}

@implementation Obc2AppKitStaticTextView

- (BOOL)isFlipped {
  return YES;
}

- (BOOL)isOpaque {
  return NO;
}

- (BOOL)mouseDownCanMoveWindow {
  return NO;
}

- (void)dealloc {
  if (_ctLine != NULL) {
    CFRelease(_ctLine);
    _ctLine = NULL;
  }
  [_measureAttr release];
  _measureAttr = nil;
  [_staticText release];
  [super dealloc];
}

- (void)objc2SetStaticText:(NSAttributedString *)text
                      rect:(NSRect)rect
                 truncates:(BOOL)truncates {
  BOOL dirty = NO;
  if (text != _staticText) {
    NSAttributedString *old = _staticText;
    _staticText = [text retain];
    [old release];
    if (_ctLine != NULL) {
      CFRelease(_ctLine);
      _ctLine = NULL;
    }
    _ctWidth = 0.0;
    _ctEligible = obc2_attr_is_ct_single_line_eligible(
        _staticText, YES, &_ctLineHeight, &_ctBaselineOffsetFromTop, &_ctAlign);
    _ctLineDirty = _ctEligible;
    dirty = YES;
  }
  if (_measureAttr != nil &&
      (text == nil ||
       (text != _measureAttr &&
        !([text isKindOfClass:[NSMutableAttributedString class]] &&
          [text isEqualToAttributedString:_measureAttr])))) {
    [_measureAttr release];
    _measureAttr = nil;
    _measureLineHeight = 0.0;
    _measureUnwrappedWidth = 0.0;
    _measureCtEligible = NO;
    _measureCtMultilineEligible = NO;
  }
  if (!NSEqualRects(rect, _textRect)) {
    _textRect = rect;
    dirty = YES;
  }
  if (truncates != _truncatesLastLine) {
    _truncatesLastLine = truncates;
    dirty = YES;
  }
  if (dirty) {
    [self setNeedsDisplay:YES];
  }
}

- (void)objc2MeasureAttr:(NSAttributedString *)text
                   width:(double)width
               truncates:(BOOL)truncates
                     out:(double *)out
                outUpper:(double *)outUpper {
  out[0] = 0.0;
  out[1] = 0.0;
  if (outUpper != NULL) {
    *outUpper = width > 0.0 ? width : 0.0;
  }
  if (text == nil) {
    return;
  }
  BOOL isMutable = [text isKindOfClass:[NSMutableAttributedString class]];
  BOOL cacheHit = isMutable
      ? (_measureAttr != nil && [text isEqualToAttributedString:_measureAttr])
      : (text == _measureAttr);
  if (!cacheHit) {
    NSAttributedString *old = _measureAttr;
    _measureAttr = isMutable ? [text copy] : [text retain];
    [old release];
    _measureLineHeight = 0.0;
    _measureUnwrappedWidth = 0.0;
    _measureCtEligible = NO;
    _measureCtMultilineEligible = NO;
    double baseOff = 0.0;
    NSTextAlignment align = NSTextAlignmentNatural;
    if (obc2_attr_is_ct_single_line_eligible(text, NO, &_measureLineHeight,
                                              &baseOff, &align)) {
      _measureCtEligible = YES;
      CTLineRef fullLine =
          CTLineCreateWithAttributedString((CFAttributedStringRef)text);
      if (fullLine != NULL) {
        _measureUnwrappedWidth =
            CTLineGetTypographicBounds(fullLine, NULL, NULL, NULL);
        CFRelease(fullLine);
      }
      _measureCtMultilineEligible = obc2_attr_is_ct_multiline_eligible(text);
    }
  }
  if (_measureCtEligible &&
      (width <= 0.0 || _measureUnwrappedWidth <= width)) {
    out[0] = _measureUnwrappedWidth;
    out[1] = _measureLineHeight;
    if (outUpper != NULL) {
      *outUpper = 1.0e9;
    }
    return;
  }
  if (_measureCtMultilineEligible && width > 0.0 &&
      width < _measureUnwrappedWidth && !truncates) {
    CTTypesetterRef ts =
        CTTypesetterCreateWithAttributedString((CFAttributedStringRef)text);
    if (ts != NULL) {
      NSString *str = [text string];
      CFIndex len = (CFIndex)[str length];
      CFIndex start = 0;
      double maxW = 0.0;
      double maxRaw = 0.0;
      double minMergeW = 1.0e9;
      BOOL canComputeUpper = (outUpper != NULL);
      NSInteger lines = 0;
      BOOL ok = YES;
      while (start < len) {
        CFIndex cnt = CTTypesetterSuggestLineBreak(ts, start, width);
        if (cnt <= 0) {
          ok = NO;
          break;
        }
        CTLineRef ln = CTTypesetterCreateLine(ts, CFRangeMake(start, cnt));
        double raw =
            ln != NULL ? CTLineGetTypographicBounds(ln, NULL, NULL, NULL) : 0.0;
        if (ln != NULL) {
          CFRelease(ln);
        }
        if (raw > maxRaw) {
          maxRaw = raw;
        }
        double lw = raw > width ? width : raw;
        if (lw > maxW) {
          maxW = lw;
        }
        if (canComputeUpper && start + cnt < len) {
          unichar lastCh = [str characterAtIndex:(NSUInteger)(start + cnt - 1)];
          if (lastCh != ' ') {
            canComputeUpper = NO;
          } else {
            CFIndex nextStart = start + cnt;
            while (nextStart < len &&
                   [str characterAtIndex:(NSUInteger)nextStart] == ' ') {
              nextStart++;
            }
            CFIndex nextEnd = nextStart;
            while (nextEnd < len) {
              unichar ch = [str characterAtIndex:(NSUInteger)nextEnd];
              if (ch == ' ') {
                break;
              }
              if (ch == '-') {
                nextEnd++;
                break;
              }
              if (('A' <= ch && ch <= 'Z') ||
                  ('a' <= ch && ch <= 'z') ||
                  ('0' <= ch && ch <= '9') ||
                  ch == '_' ||
                  ch == '\'' ||
                  ch == '.' ||
                  ch == ',' ||
                  ch == ':' ||
                  ch == ';') {
                nextEnd++;
              } else {
                canComputeUpper = NO;
                break;
              }
            }
            if (canComputeUpper && nextEnd > nextStart) {
              CTLineRef merged = CTTypesetterCreateLine(
                  ts, CFRangeMake(start, nextEnd - start));
              if (merged != NULL) {
                double mRaw =
                    CTLineGetTypographicBounds(merged, NULL, NULL, NULL);
                double mTrail = CTLineGetTrailingWhitespaceWidth(merged);
                double mw = mRaw - mTrail;
                if (mw > 0.0 && mw < minMergeW) {
                  minMergeW = mw;
                }
                CFRelease(merged);
              } else {
                canComputeUpper = NO;
              }
            } else {
              canComputeUpper = NO;
            }
          }
        }
        start += cnt;
        lines++;
      }
      CFRelease(ts);
      if (ok && lines > 0) {
        out[0] = maxW;
        out[1] = (double)lines * _measureLineHeight;
        if (outUpper != NULL) {
          *outUpper = (canComputeUpper && maxRaw <= width &&
                       minMergeW > width && minMergeW < 1.0e8)
                          ? minMergeW
                          : width;
        }
        return;
      }
    }
  }
  NSStringDrawingOptions opts = NSStringDrawingUsesLineFragmentOrigin;
  if (truncates) {
    opts |= NSStringDrawingTruncatesLastVisibleLine;
  }
  NSRect r = [text
      boundingRectWithSize:NSMakeSize(width > 0.0 ? width : 1.0e7, 1.0e7)
                   options:opts
                   context:nil];
  out[0] = r.size.width;
  out[1] = r.size.height;
}

- (void)objc2MeasureAttr:(NSAttributedString *)text
                   width:(double)width
               truncates:(BOOL)truncates
                     out:(double *)out {
  [self objc2MeasureAttr:text width:width truncates:truncates out:out outUpper:NULL];
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  if (_ctLine != NULL) {
    CFRelease(_ctLine);
    _ctLine = NULL;
  }
  _ctLineDirty = _ctEligible;
  [self setNeedsDisplay:YES];
}

/* The picture of a drawn view is as large as its visible rect, which follows the
 * frames around it and not the layer transforms. Text outside a clip got an
 * empty picture and stayed blank when a transform brought it into view. It is
 * its own size, then, with room for glyphs that reach out of their line. */
- (NSRect)visibleRect {
  NSRect b = [self bounds];
  if (_staticText == nil || [self window] == nil ||
      [self isHiddenOrHasHiddenAncestor]) {
    return [super visibleRect];
  }
  if ([self clipsToBounds]) {
    return b;
  }
  CGFloat out = ceil(b.size.height * 0.5) + 4.0;
  return NSInsetRect(b, -out, -out);
}

- (void)drawRect:(NSRect)dirtyRect {
  (void)dirtyRect;
  if (_staticText == nil || _textRect.size.width <= 0.0 ||
      _textRect.size.height <= 0.0) {
    return;
  }
  if (_ctEligible) {
    NSGraphicsContext *nsCtx = [NSGraphicsContext currentContext];
    CGContextRef ctx = nsCtx != nil ? [nsCtx CGContext] : NULL;
    if (ctx != NULL) {
      if (_ctLine == NULL && _ctLineDirty) {
        _ctLine =
            CTLineCreateWithAttributedString((CFAttributedStringRef)_staticText);
        _ctWidth = _ctLine != NULL
                       ? CTLineGetTypographicBounds(_ctLine, NULL, NULL, NULL)
                       : 0.0;
        _ctLineDirty = NO;
      }
      if (_ctLine != NULL && _ctWidth <= (double)_textRect.size.width + 0.5 &&
          (!_truncatesLastLine ||
           _ctLineHeight <= (double)_textRect.size.height + 0.5)) {
        double x = (double)_textRect.origin.x;
        if (_ctAlign == NSTextAlignmentCenter) {
          x += ((double)_textRect.size.width - _ctWidth) * 0.5;
        } else if (_ctAlign == NSTextAlignmentRight) {
          x += (double)_textRect.size.width - _ctWidth;
        }
        double y = (double)_textRect.origin.y + _ctBaselineOffsetFromTop;
        CGContextSaveGState(ctx);
        CGContextSetTextMatrix(ctx,
                               CGAffineTransformMake(1.0, 0.0, 0.0, -1.0, 0.0, 0.0));
        CGContextSetTextPosition(ctx, (CGFloat)x, (CGFloat)y);
        CTLineDraw(_ctLine, ctx);
        CGContextRestoreGState(ctx);
        return;
      }
    }
  }
  NSStringDrawingOptions opts = NSStringDrawingUsesLineFragmentOrigin;
  if (_truncatesLastLine) {
    opts |= NSStringDrawingTruncatesLastVisibleLine;
  }
  [_staticText drawWithRect:_textRect options:opts context:nil];
}

- (BOOL)isAccessibilityElement {
  return _staticText != nil && [_staticText length] > 0;
}

- (NSAccessibilityRole)accessibilityRole {
  return NSAccessibilityStaticTextRole;
}

- (id)accessibilityValue {
  return _staticText != nil ? [_staticText string] : @"";
}

- (void)setFrame:(NSRect)frame {
  BOOL guarded = obc2_view_overlay_begin_geometry_update(self);
  [super setFrame:frame];
  if (guarded) {
    obc2_view_overlay_end_geometry_update(self);
  }
}

- (void)setFrameOrigin:(NSPoint)newOrigin {
  BOOL guarded = obc2_view_overlay_begin_geometry_update(self);
  [super setFrameOrigin:newOrigin];
  if (guarded) {
    obc2_view_overlay_end_geometry_update(self);
  }
}

- (void)setFrameSize:(NSSize)newSize {
  BOOL guarded = obc2_view_overlay_begin_geometry_update(self);
  [super setFrameSize:newSize];
  if (guarded) {
    obc2_view_overlay_end_geometry_update(self);
  }
}

- (void)setBounds:(NSRect)bounds {
  BOOL guarded = obc2_view_overlay_begin_geometry_update(self);
  [super setBounds:bounds];
  if (guarded) {
    obc2_view_overlay_end_geometry_update(self);
  }
}

- (void)setLayer:(CALayer *)layer {
  [super setLayer:layer];
  obc2_view_overlay_reapply_transform(self);
}

- (void)layout {
  [super layout];
  obc2_view_overlay_reapply_transform(self);
}

- (void)updateLayer {
  [super updateLayer];
  obc2_view_overlay_reapply_transform(self);
}

- (void)viewWillDraw {
  [super viewWillDraw];
  obc2_view_overlay_reapply_transform(self);
}

- (void)drawLayer:(CALayer *)layer inContext:(CGContextRef)ctx {
  if ([NSView instancesRespondToSelector:@selector(drawLayer:inContext:)]) {
    [super drawLayer:layer inContext:ctx];
  }
  obc2_view_overlay_reapply_transform(self);
}

- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  obc2_view_overlay_on_moved_to_window(self);
}

- (void)viewDidMoveToSuperview {
  [super viewDidMoveToSuperview];
  obc2_view_overlay_reapply_transform(self);
}

- (NSView *)hitTest:(NSPoint)point {
  BOOL handled = NO;
  NSView *res = obc2_view_overlay_hit_test(self, point, &handled);
  if (handled) {
    return res;
  }
  return [super hitTest:point];
}

- (void)resetCursorRects {
  [super resetCursorRects];
  obc2_view_overlay_apply_cursor_rects(self);
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event {
  int32_t ov = obc2_view_overlay_first_mouse_override(self, event, YES);
  if (ov >= 0) {
    return ov != 0;
  }
  return [super acceptsFirstMouse:event];
}

- (BOOL)acceptsFirstResponder {
  int32_t ov = obc2_view_overlay_accepts_first_responder_override(self);
  if (ov >= 0) {
    return ov != 0;
  }
  return [super acceptsFirstResponder];
}

- (BOOL)needsPanelToBecomeKey {
  int32_t ov = obc2_view_overlay_needs_panel_override(self);
  if (ov >= 0) {
    return ov != 0;
  }
  return [super needsPanelToBecomeKey];
}

- (BOOL)canBecomeKeyView {
  int32_t ov = obc2_view_overlay_can_become_key_view_override(self);
  if (ov >= 0) {
    return ov != 0 && ![self isHiddenOrHasHiddenAncestor];
  }
  return [super canBecomeKeyView];
}

- (BOOL)becomeFirstResponder {
  BOOL ok = [super becomeFirstResponder];
  if (ok) {
    obc2_view_overlay_notify_become_first_responder(self);
  }
  return ok;
}

- (BOOL)resignFirstResponder {
  BOOL ok = [super resignFirstResponder];
  if (ok) {
    obc2_view_overlay_notify_resign_first_responder(self);
  }
  return ok;
}

- (NSRect)focusRingMaskBounds {
  NSRect b = NSZeroRect;
  if (obc2_view_overlay_focus_ring_mask_bounds(self, &b)) {
    return b;
  }
  return [super focusRingMaskBounds];
}

- (void)drawFocusRingMask {
  if (obc2_view_overlay_draw_focus_ring_mask(self)) {
    return;
  }
  [super drawFocusRingMask];
}

@end

BOOL obc2_view_overlay_is_static_text_class(Class cls) {
  return cls != Nil && [cls isSubclassOfClass:[Obc2AppKitStaticTextView class]];
}

MOONBIT_FFI_EXPORT void *objc2_appkit_static_text_view_new(void) {
  Obc2AppKitStaticTextView *v =
      [[Obc2AppKitStaticTextView alloc] initWithFrame:NSZeroRect];
  return objc2_wrap_returned((void *)v, OBJC2_FAMILY_NEW_);
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_static_text_view_is(void *view) {
  id v = (id)objc2_unwrap(view);
  return (v != nil && [v isKindOfClass:[Obc2AppKitStaticTextView class]]) ? 1
                                                                          : 0;
}

/* attr may be the NULL NullableObject (clears the text). */
MOONBIT_FFI_EXPORT void objc2_appkit_static_text_view_set(
    void *view, void *attr, double x, double y, double w, double h,
    int32_t truncates) {
  id v = (id)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[Obc2AppKitStaticTextView class]]) {
    return;
  }
  NSAttributedString *text = (NSAttributedString *)objc2_unwrap(attr);
  @try {
    [(Obc2AppKitStaticTextView *)v
        objc2SetStaticText:text
                      rect:NSMakeRect(x, y, w, h)
                 truncates:truncates ? YES : NO];
  } @catch (id e) {
    (void)e;
  }
}

/*
 * Layout size of attr wrapped at width (<= 0: unconstrained, one line per
 * paragraph). out[0] = width, out[1] = height, both unrounded.
 */
MOONBIT_FFI_EXPORT void objc2_appkit_static_text_measure(void *attr,
                                                        double width,
                                                        int32_t truncates,
                                                        double *out) {
  out[0] = 0.0;
  out[1] = 0.0;
  NSAttributedString *text = (NSAttributedString *)objc2_unwrap(attr);
  if (text == nil) {
    return;
  }
  NSStringDrawingOptions opts = NSStringDrawingUsesLineFragmentOrigin;
  if (truncates) {
    opts |= NSStringDrawingTruncatesLastVisibleLine;
  }
  @try {
    double lh = 0.0;
    double baseOff = 0.0;
    NSTextAlignment align = NSTextAlignmentNatural;
    if (obc2_attr_is_ct_single_line_eligible(text, NO, &lh, &baseOff,
                                              &align)) {
      CTLineRef line =
          CTLineCreateWithAttributedString((CFAttributedStringRef)text);
      double cw = 0.0;
      if (line != NULL) {
        cw = CTLineGetTypographicBounds(line, NULL, NULL, NULL);
        CFRelease(line);
      }
      if (width <= 0.0 || cw <= width) {
        out[0] = cw;
        out[1] = lh;
        return;
      }
    }
    NSRect r = [text
        boundingRectWithSize:NSMakeSize(width > 0.0 ? width : 1.0e7, 1.0e7)
                     options:opts
                     context:nil];
    out[0] = r.size.width;
    out[1] = r.size.height;
  } @catch (id e) {
    (void)e;
  }
}

/*
 * Cached text measurement bound to an Obc2AppKitStaticTextView: caches the
 * attributed string's single-line CTLine unwrapped width and line height so
 * unconstrained / single-line-fit probes are O(1), steps multi-line eligible
 * word-wrapping paragraphs via a temporary CTTypesetter (immediately released),
 * and falls back to TextKit boundingRectWithSize: for truncating / complex text.
 */
MOONBIT_FFI_EXPORT void objc2_appkit_static_text_view_measure(
    void *view, void *attr, double width, int32_t truncates, double *out) {
  out[0] = 0.0;
  out[1] = 0.0;
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[Obc2AppKitStaticTextView class]]) {
    objc2_appkit_static_text_measure(attr, width, truncates, out);
    return;
  }
  NSAttributedString *text = (NSAttributedString *)objc2_unwrap(attr);
  if (text == nil) {
    return;
  }
  @try {
    [(Obc2AppKitStaticTextView *)v objc2MeasureAttr:text
                                              width:width
                                          truncates:truncates != 0
                                                out:out
                                           outUpper:NULL];
  } @catch (id e) {
    (void)e;
  }
}

/*
 * Two-sided measurement returning out[0]=width, out[1]=height, out[2]=upper
 * merge threshold width (where [width, upper) produces identical line breaks).
 */
MOONBIT_FFI_EXPORT void objc2_appkit_static_text_view_measure_bracket(
    void *view, void *attr, double width, int32_t truncates, double *out) {
  out[0] = 0.0;
  out[1] = 0.0;
  out[2] = width > 0.0 ? width : 0.0;
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[Obc2AppKitStaticTextView class]]) {
    objc2_appkit_static_text_measure(attr, width, truncates, out);
    return;
  }
  NSAttributedString *text = (NSAttributedString *)objc2_unwrap(attr);
  if (text == nil) {
    return;
  }
  @try {
    double upper = width > 0.0 ? width : 0.0;
    [(Obc2AppKitStaticTextView *)v objc2MeasureAttr:text
                                              width:width
                                          truncates:truncates != 0
                                                out:out
                                           outUpper:&upper];
    out[2] = upper;
  } @catch (id e) {
    (void)e;
  }
}

#else

MOONBIT_FFI_EXPORT void *objc2_appkit_static_text_view_new(void) {
  return (void *)0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_static_text_view_is(void *view) {
  (void)view;
  return 0;
}
MOONBIT_FFI_EXPORT void objc2_appkit_static_text_view_set(
    void *view, void *attr, double x, double y, double w, double h,
    int32_t truncates) {
  (void)view; (void)attr; (void)x; (void)y; (void)w; (void)h; (void)truncates;
}
MOONBIT_FFI_EXPORT void objc2_appkit_static_text_measure(void *attr,
                                                        double width,
                                                        int32_t truncates,
                                                        double *out) {
  (void)attr; (void)width; (void)truncates;
  out[0] = 0.0;
  out[1] = 0.0;
}
MOONBIT_FFI_EXPORT void objc2_appkit_static_text_view_measure(
    void *view, void *attr, double width, int32_t truncates, double *out) {
  (void)view; (void)attr; (void)width; (void)truncates;
  out[0] = 0.0;
  out[1] = 0.0;
}
MOONBIT_FFI_EXPORT void objc2_appkit_static_text_view_measure_bracket(
    void *view, void *attr, double width, int32_t truncates, double *out) {
  (void)view; (void)attr; (void)width; (void)truncates;
  out[0] = 0.0;
  out[1] = 0.0;
  out[2] = 0.0;
}

#endif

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
#include <stdint.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX
#import <AppKit/AppKit.h>

enum { OBJC2_FAMILY_NEW_ = 1 };

@interface Obc2AppKitStaticTextView : NSView {
 @private
  NSAttributedString *_staticText;
  NSRect _textRect;
  BOOL _truncatesLastLine;
}
@end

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
    dirty = YES;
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

- (void)drawRect:(NSRect)dirtyRect {
  (void)dirtyRect;
  if (_staticText == nil || _textRect.size.width <= 0.0 ||
      _textRect.size.height <= 0.0) {
    return;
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

@end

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

#endif

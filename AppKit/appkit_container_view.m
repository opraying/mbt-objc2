/*
 * Obc2AppKitContainerView: lightweight pure-ObjC flipped container NSView.
 *
 * Replaces MoonBit ClassDecl trampolines + objc_setAssociatedObject state +
 * ISA-swizzle for standard container views (VStack / HStack / ZStack / Grid).
 * Direct ivars store firstMouseMode, pointerEvents, overflowHit, and cursor;
 * -hitTest:, -acceptsFirstMouse:, and -resetCursorRects run purely in ObjC
 * with zero FFI transitions.
 *
 * Includes `void *_mbt` initialized to NULL so layout-compatible ivar-free
 * MoonBit ClassDecl subclasses (e.g. interactive / callback views) never add
 * a duplicate `_mbt` ivar or allocate an oversized instance layout.
 *
 * MRC (compiled without ARC, matching runtime.m and appkit_view_overlay.m).
 */
#include <TargetConditionals.h>
#include <math.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include "appkit_view_overlay.h"
#include <stdint.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <dispatch/dispatch.h>

@interface NSView (Obc2AppKitContainerLayerDelegate)
- (void)drawLayer:(CALayer *)layer inContext:(CGContextRef)ctx;
@end

enum { OBJC2_CONTAINER_FAMILY_NEW_ = 1 };

@interface Obc2AppKitContainerView : NSView {
 @public
  void *_mbt;
  int8_t _firstMouseMode;
  int8_t _pointerEvents;
  BOOL _hasOverflowHit;
  BOOL _hasOverlayState;
  NSCursor *_cursor;
}
@end

@implementation Obc2AppKitContainerView

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self != nil) {
    _mbt = NULL;
    _firstMouseMode = OBC2_FIRST_MOUSE_PROPAGATE;
    _pointerEvents = OBC2_POINTER_EVENTS_AUTO;
    _hasOverflowHit = NO;
    _hasOverlayState = NO;
    _cursor = nil;
  }
  return self;
}

- (void)dealloc {
  [_cursor release];
  _cursor = nil;
  [super dealloc];
}

- (BOOL)isFlipped {
  return YES;
}

- (NSView *)hitTest:(NSPoint)point {
  if ([self isHidden]) {
    return nil;
  }
  int32_t mode = (int32_t)_pointerEvents;
  if (mode == OBC2_POINTER_EVENTS_NONE) {
    return nil;
  }

  CALayer *layer = self.layer;
  BOOL hasLayerTransform = NO;
  if (_hasOverlayState) {
    hasLayerTransform = obc2_view_overlay_has_transform(self);
  }
  if (!hasLayerTransform && layer != nil &&
      !CATransform3DIsIdentity(layer.transform)) {
    hasLayerTransform = YES;
  }

  if (hasLayerTransform && layer != nil &&
      obc2_view_overlay_collapses_layer_axis(layer)) {
    return nil;
  }

  NSPoint localPoint;
  NSView *sup = [self superview];
  if (hasLayerTransform && layer != nil) {
    if (sup != nil && layer.superlayer != nil &&
        layer.superlayer == sup.layer) {
      localPoint = [layer convertPoint:point fromLayer:layer.superlayer];
    } else {
      if (!obc2_view_overlay_invert_point(self, point, &localPoint)) {
        return nil;
      }
    }
  } else {
    localPoint = [self convertPoint:point fromView:sup];
  }

  if (!isfinite(localPoint.x) || !isfinite(localPoint.y)) {
    return nil;
  }

  BOOL inBounds = NSPointInRect(localPoint, [self bounds]);

  if (mode == OBC2_POINTER_EVENTS_BOX_ONLY) {
    return inBounds ? self : nil;
  }

  if (!inBounds) {
    if (!_hasOverflowHit) {
      return nil;
    }
    BOOL clips = [self clipsToBounds] || (layer != nil && layer.masksToBounds);
    if (clips) {
      return nil;
    }
  }

  NSArray<NSView *> *subs = [self subviews];
  NSUInteger count = [subs count];
  BOOL hasNonZeroZ = NO;
  for (NSUInteger i = 0; i < count; i++) {
    NSView *sub = [subs objectAtIndex:i];
    CALayer *sl = sub.layer;
    if (sl != nil && sl.zPosition != 0.0) {
      hasNonZeroZ = YES;
      break;
    }
  }
  if (!hasNonZeroZ) {
    for (NSUInteger i = count; i > 0; i--) {
      NSView *sub = [subs objectAtIndex:(i - 1)];
      NSView *hit = [sub hitTest:localPoint];
      if (hit != nil) {
        return hit;
      }
    }
  } else {
    NSUInteger idxStack[32];
    CGFloat zStack[32];
    NSUInteger *indices = idxStack;
    CGFloat *zs = zStack;
    BOOL heapAlloc = count > 32;
    if (heapAlloc) {
      indices = (NSUInteger *)malloc(count * sizeof(NSUInteger));
      zs = (CGFloat *)malloc(count * sizeof(CGFloat));
    }
    if (indices != NULL && zs != NULL) {
      for (NSUInteger i = 0; i < count; i++) {
        indices[i] = i;
        CALayer *sl = [subs objectAtIndex:i].layer;
        zs[i] = sl != nil ? sl.zPosition : (CGFloat)0.0;
      }
      // Insertion sort in visual front-to-back order: higher zPosition first,
      // then higher original subview index (stable for equal zPosition).
      for (NSUInteger i = 1; i < count; i++) {
        NSUInteger keyIdx = indices[i];
        CGFloat keyZ = zs[i];
        NSUInteger j = i;
        while (j > 0) {
          CGFloat prevZ = zs[j - 1];
          NSUInteger prevIdx = indices[j - 1];
          if (keyZ > prevZ || (keyZ == prevZ && keyIdx > prevIdx)) {
            indices[j] = prevIdx;
            zs[j] = prevZ;
            j--;
          } else {
            break;
          }
        }
        indices[j] = keyIdx;
        zs[j] = keyZ;
      }
      NSView *found = nil;
      for (NSUInteger i = 0; i < count; i++) {
        NSView *sub = [subs objectAtIndex:indices[i]];
        NSView *hit = [sub hitTest:localPoint];
        if (hit != nil) {
          found = hit;
          break;
        }
      }
      if (heapAlloc) {
        free(indices);
        free(zs);
      }
      if (found != nil) {
        return found;
      }
    } else {
      if (heapAlloc) {
        free(indices);
        free(zs);
      }
      for (NSUInteger i = count; i > 0; i--) {
        NSView *sub = [subs objectAtIndex:(i - 1)];
        NSView *hit = [sub hitTest:localPoint];
        if (hit != nil) {
          return hit;
        }
      }
    }
  }

  if (!inBounds || mode == OBC2_POINTER_EVENTS_BOX_NONE) {
    return nil;
  }
  return self;
}

- (void)resetCursorRects {
  [super resetCursorRects];
  if (_cursor != nil && ![self isHidden] &&
      _pointerEvents != OBC2_POINTER_EVENTS_NONE) {
    [self discardCursorRects];
    NSRect b = [self bounds];
    if (b.size.width > 0.0 && b.size.height > 0.0) {
      [self addCursorRect:b cursor:_cursor];
    }
    return;
  }
  if (_hasOverlayState) {
    obc2_view_overlay_apply_cursor_rects(self);
  }
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event {
  int32_t mode = (int32_t)_firstMouseMode;
  if (mode == OBC2_FIRST_MOUSE_ACCEPT) {
    return YES;
  }
  if (mode == OBC2_FIRST_MOUSE_REJECT) {
    return NO;
  }
  if (mode == OBC2_FIRST_MOUSE_PROPAGATE) {
    NSView *sup = [self superview];
    return sup != nil && [sup acceptsFirstMouse:event];
  }
  return [super acceptsFirstMouse:event];
}

- (void)setFrame:(NSRect)frame {
  if (!_hasOverlayState) {
    [super setFrame:frame];
    return;
  }
  BOOL guarded = obc2_view_overlay_begin_geometry_update(self);
  [super setFrame:frame];
  if (guarded) {
    obc2_view_overlay_end_geometry_update(self);
  }
}

- (void)setFrameOrigin:(NSPoint)newOrigin {
  if (!_hasOverlayState) {
    [super setFrameOrigin:newOrigin];
    return;
  }
  BOOL guarded = obc2_view_overlay_begin_geometry_update(self);
  [super setFrameOrigin:newOrigin];
  if (guarded) {
    obc2_view_overlay_end_geometry_update(self);
  }
}

- (void)setFrameSize:(NSSize)newSize {
  if (!_hasOverlayState) {
    [super setFrameSize:newSize];
    return;
  }
  BOOL guarded = obc2_view_overlay_begin_geometry_update(self);
  [super setFrameSize:newSize];
  if (guarded) {
    obc2_view_overlay_end_geometry_update(self);
  }
}

- (void)setBounds:(NSRect)bounds {
  if (!_hasOverlayState) {
    [super setBounds:bounds];
    return;
  }
  BOOL guarded = obc2_view_overlay_begin_geometry_update(self);
  [super setBounds:bounds];
  if (guarded) {
    obc2_view_overlay_end_geometry_update(self);
  }
}

- (void)setLayer:(CALayer *)layer {
  [super setLayer:layer];
  if (_hasOverlayState) {
    obc2_view_overlay_reapply_transform(self);
  }
}

- (void)layout {
  [super layout];
  if (_hasOverlayState) {
    obc2_view_overlay_reapply_transform(self);
  }
}

- (void)updateLayer {
  [super updateLayer];
  if (_hasOverlayState) {
    obc2_view_overlay_reapply_transform(self);
  }
}

- (void)viewWillDraw {
  [super viewWillDraw];
  if (_hasOverlayState) {
    obc2_view_overlay_reapply_transform(self);
  }
}

- (void)drawLayer:(CALayer *)layer inContext:(CGContextRef)ctx {
  if ([NSView instancesRespondToSelector:@selector(drawLayer:inContext:)]) {
    [super drawLayer:layer inContext:ctx];
  }
  if (_hasOverlayState) {
    obc2_view_overlay_reapply_transform(self);
  }
}

- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (_hasOverlayState) {
    obc2_view_overlay_on_moved_to_window(self);
  } else if (_cursor != nil && self.window != nil) {
    [self.window invalidateCursorRectsForView:self];
  }
}

- (void)viewDidMoveToSuperview {
  [super viewDidMoveToSuperview];
  if (_hasOverlayState) {
    obc2_view_overlay_reapply_transform(self);
  }
}

- (BOOL)acceptsFirstResponder {
  if (_hasOverlayState) {
    int32_t ov = obc2_view_overlay_accepts_first_responder_override(self);
    if (ov >= 0) {
      return ov != 0;
    }
  }
  return [super acceptsFirstResponder];
}

- (BOOL)needsPanelToBecomeKey {
  if (_hasOverlayState) {
    int32_t ov = obc2_view_overlay_needs_panel_override(self);
    if (ov >= 0) {
      return ov != 0;
    }
  }
  return [super needsPanelToBecomeKey];
}

- (BOOL)canBecomeKeyView {
  if (_hasOverlayState) {
    int32_t ov = obc2_view_overlay_can_become_key_view_override(self);
    if (ov >= 0) {
      return ov != 0 && ![self isHiddenOrHasHiddenAncestor];
    }
  }
  return [super canBecomeKeyView];
}

- (BOOL)becomeFirstResponder {
  BOOL ok = [super becomeFirstResponder];
  if (ok && _hasOverlayState) {
    obc2_view_overlay_notify_become_first_responder(self);
  }
  return ok;
}

- (BOOL)resignFirstResponder {
  BOOL ok = [super resignFirstResponder];
  if (ok && _hasOverlayState) {
    obc2_view_overlay_notify_resign_first_responder(self);
  }
  return ok;
}

- (NSRect)focusRingMaskBounds {
  if (_hasOverlayState) {
    NSRect b = NSZeroRect;
    if (obc2_view_overlay_focus_ring_mask_bounds(self, &b)) {
      return b;
    }
  }
  return [super focusRingMaskBounds];
}

- (void)drawFocusRingMask {
  if (_hasOverlayState && obc2_view_overlay_draw_focus_ring_mask(self)) {
    return;
  }
  [super drawFocusRingMask];
}

@end

BOOL obc2_view_overlay_is_container_class(Class cls) {
  return cls != Nil && [cls isSubclassOfClass:[Obc2AppKitContainerView class]];
}

void obc2_container_mark_has_overlay_state(NSView *v) {
  if (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) {
    ((Obc2AppKitContainerView *)v)->_hasOverlayState = YES;
  }
}

void obc2_container_set_first_mouse(NSView *v, int32_t mode) {
  if (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) {
    ((Obc2AppKitContainerView *)v)->_firstMouseMode = (int8_t)mode;
  }
}

int32_t obc2_container_get_first_mouse(NSView *v) {
  if (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) {
    return (int32_t)((Obc2AppKitContainerView *)v)->_firstMouseMode;
  }
  return OBC2_FIRST_MOUSE_INHERIT;
}

void obc2_container_set_pointer_events(NSView *v, int32_t mode) {
  if (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) {
    ((Obc2AppKitContainerView *)v)->_pointerEvents = (int8_t)mode;
  }
}

int32_t obc2_container_get_pointer_events(NSView *v) {
  if (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) {
    return (int32_t)((Obc2AppKitContainerView *)v)->_pointerEvents;
  }
  return OBC2_POINTER_EVENTS_AUTO;
}

void obc2_container_set_cursor(NSView *v, NSCursor *cursor) {
  if (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) {
    Obc2AppKitContainerView *cv = (Obc2AppKitContainerView *)v;
    if (cv->_cursor != cursor) {
      NSCursor *old = cv->_cursor;
      cv->_cursor = cursor != nil ? [cursor retain] : nil;
      [old release];
    }
    if (cursor == nil) {
      [v discardCursorRects];
    }
    if (v.window != nil) {
      [v.window invalidateCursorRectsForView:v];
    }
  }
}

NSCursor *obc2_container_get_cursor(NSView *v) {
  if (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) {
    return ((Obc2AppKitContainerView *)v)->_cursor;
  }
  return nil;
}

MOONBIT_FFI_EXPORT void *objc2_appkit_container_view_new(void) {
  Obc2AppKitContainerView *v =
      [[Obc2AppKitContainerView alloc] initWithFrame:NSZeroRect];
  return objc2_wrap_returned((void *)v, OBJC2_CONTAINER_FAMILY_NEW_);
}

MOONBIT_FFI_EXPORT void *objc2_appkit_container_view_class(void) {
  return (void *)[Obc2AppKitContainerView class];
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_container_view_is(void *view) {
  id v = (id)objc2_unwrap(view);
  return (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) ? 1
                                                                          : 0;
}

MOONBIT_FFI_EXPORT void objc2_appkit_container_set_overflow_hit(void *view,
                                                                  int32_t has) {
  id v = (id)objc2_unwrap(view);
  if (v != nil && [v isKindOfClass:[Obc2AppKitContainerView class]]) {
    ((Obc2AppKitContainerView *)v)->_hasOverflowHit = has ? YES : NO;
  }
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_container_set_subclass(void *view,
                                                               void *cls_raw) {
  NSView *v = (NSView *)objc2_unwrap(view);
  Class cls = (Class)cls_raw;
  if (v == nil || cls == Nil) {
    return 0;
  }
  Class cur = object_getClass(v);
  if (cur == cls) {
    return 1;
  }
  if (cur == [Obc2AppKitContainerView class] &&
      [cls isSubclassOfClass:[Obc2AppKitContainerView class]]) {
    object_setClass(v, cls);
    return 1;
  }
  return [cur isSubclassOfClass:cls] ? 1 : 0;
}

MOONBIT_FFI_EXPORT void objc2_appkit_apply_frames_batch(
    int32_t count, const uint64_t *view_ptrs, const double *rects,
    const int32_t *flags) {
  if (count <= 0 || view_ptrs == NULL || rects == NULL || flags == NULL) {
    return;
  }
  static Class s_container_cls = Nil;
  static Class s_static_text_cls = Nil;
  static SEL s_sel_set_frame = NULL;
  static SEL s_sel_set_origin = NULL;
  static void (*s_container_set_frame)(id, SEL, NSRect) = NULL;
  static void (*s_container_set_origin)(id, SEL, NSPoint) = NULL;
  static void (*s_static_text_set_frame)(id, SEL, NSRect) = NULL;
  static void (*s_static_text_set_origin)(id, SEL, NSPoint) = NULL;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    s_container_cls = [Obc2AppKitContainerView class];
    s_static_text_cls = objc_lookUpClass("Obc2AppKitStaticTextView");
    s_sel_set_frame = @selector(setFrame:);
    s_sel_set_origin = @selector(setFrameOrigin:);
    s_container_set_frame =
        (void (*)(id, SEL, NSRect))class_getMethodImplementation(
            s_container_cls, s_sel_set_frame);
    s_container_set_origin =
        (void (*)(id, SEL, NSPoint))class_getMethodImplementation(
            s_container_cls, s_sel_set_origin);
    if (s_static_text_cls != Nil) {
      s_static_text_set_frame =
          (void (*)(id, SEL, NSRect))class_getMethodImplementation(
              s_static_text_cls, s_sel_set_frame);
      s_static_text_set_origin =
          (void (*)(id, SEL, NSPoint))class_getMethodImplementation(
              s_static_text_cls, s_sel_set_origin);
    }
  });
  for (int32_t i = 0; i < count; i++) {
    uint64_t raw = view_ptrs[i];
    if (raw == 0) {
      continue;
    }
    id v = (id)(uintptr_t)raw;
    Class cls = object_getClass(v);
    size_t off = (size_t)i * 4U;
    if (flags[i] == 0) {
      double x = rects[off];
      double y = rects[off + 1];
      if (!isfinite(x) || !isfinite(y)) {
        continue;
      }
      NSPoint origin = NSMakePoint(x, y);
      if (cls == s_container_cls && s_container_set_origin != NULL) {
        s_container_set_origin(v, s_sel_set_origin, origin);
      } else if (cls == s_static_text_cls && s_static_text_set_origin != NULL) {
        s_static_text_set_origin(v, s_sel_set_origin, origin);
      } else {
        ((void (*)(id, SEL, NSPoint))objc_msgSend)(v, s_sel_set_origin, origin);
      }
    } else {
      double x = rects[off];
      double y = rects[off + 1];
      double w = rects[off + 2];
      double h = rects[off + 3];
      if (!isfinite(x) || !isfinite(y) || !isfinite(w) || !isfinite(h)) {
        continue;
      }
      if (w < 0.0) {
        w = 0.0;
      }
      if (h < 0.0) {
        h = 0.0;
      }
      NSRect frame = NSMakeRect(x, y, w, h);
      if (cls == s_container_cls && s_container_set_frame != NULL) {
        s_container_set_frame(v, s_sel_set_frame, frame);
      } else if (cls == s_static_text_cls && s_static_text_set_frame != NULL) {
        s_static_text_set_frame(v, s_sel_set_frame, frame);
      } else {
        ((void (*)(id, SEL, NSRect))objc_msgSend)(v, s_sel_set_frame, frame);
      }
    }
  }
}

#else

MOONBIT_FFI_EXPORT void *objc2_appkit_container_view_new(void) {
  return (void *)0;
}
MOONBIT_FFI_EXPORT void *objc2_appkit_container_view_class(void) {
  return (void *)0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_container_view_is(void *view) {
  (void)view;
  return 0;
}
MOONBIT_FFI_EXPORT void objc2_appkit_container_set_overflow_hit(void *view,
                                                                  int32_t has) {
  (void)view;
  (void)has;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_container_set_subclass(void *view,
                                                               void *cls_raw) {
  (void)view;
  (void)cls_raw;
  return 0;
}
MOONBIT_FFI_EXPORT void objc2_appkit_apply_frames_batch(
    int32_t count, const uint64_t *view_ptrs, const double *rects,
    const int32_t *flags) {
  (void)count;
  (void)view_ptrs;
  (void)rects;
  (void)flags;
}

#endif

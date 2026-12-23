/*
 * Opt-in per-instance NSView overlay behavior for AppKit:
 *   1. CALayer transform retention across updateLayer / setFrame: / layout /
 *      displayIfNeeded (plus CALayer-space hitTest: & coordinate conversion).
 *   2. 4-mode pointerEvents (Auto / None / BoxNone / BoxOnly) with singular /
 *      scale:0 transform axis-collapse guard.
 *   3. Per-view cursor registration via -resetCursorRects +
 *      -[NSWindow invalidateCursorRectsForView:].
 *   4. Per-view acceptsFirstMouse: modes including superview chain propagation.
 *   5. Immediate becomeFirstResponder / resignFirstResponder callbacks (works
 *      on NSTextField / NSSecureTextField / NSSearchField and custom NSViews),
 *      acceptsFirstResponder / needsPanelToBecomeKey overrides, and rounded
 *      drawFocusRingMask / focusRingMaskBounds.
 *
 * Implemented with an ivar-free per-class dynamic subclass (one per base
 * NSView subclass) + an associated MRC state holder, preserving KVO safety
 * (fixed baseClass super dispatch, never calling object_setClass on a
 * pre-existing foreign isa-swizzled instance).
 *
 * MRC (the package is compiled without ARC, like runtime.m).
 */
#include <TargetConditionals.h>
#include <math.h>
#include <moonbit.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../Objc2Runtime/runtime.h"
#include "appkit_view_overlay.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <os/lock.h>

enum { OBJC2_OVERLAY_FAMILY_OTHER_ = 5 };

/* -------------------------------------------------------------------------- */
/* Associated state holder                                                    */
/* -------------------------------------------------------------------------- */

static char kObc2AppKitViewStateKey;

@interface Obc2AppKitViewState : NSObject {
 @public
  BOOL hasTransform;
  BOOL inGeometryUpdate;
  BOOL inInternalTransformApply;
  CATransform3D transform3D;
  int32_t pointerEvents;
  NSCursor *cursor;
  int32_t firstMouseMode;
  int32_t acceptsFirstResponderMode; /* -1 = inherit, 0 = NO, 1 = YES */
  int32_t needsPanelToBecomeKeyMode; /* -1 = inherit, 0 = NO, 1 = YES */
  int8_t canBecomeKeyViewMode;       /* -1 = inherit, 0 = NO, 1 = YES */
  BOOL hasFocusRingCornerRadius;
  CGFloat focusRingCornerRadius;
  id becomeFirstResponderTarget;
  SEL becomeFirstResponderAction;
  id resignFirstResponderTarget;
  SEL resignFirstResponderAction;
}
@end

@implementation Obc2AppKitViewState

- (instancetype)init {
  self = [super init];
  if (self != nil) {
    hasTransform = NO;
    inGeometryUpdate = NO;
    inInternalTransformApply = NO;
    transform3D = CATransform3DIdentity;
    pointerEvents = OBC2_POINTER_EVENTS_AUTO;
    cursor = nil;
    firstMouseMode = OBC2_FIRST_MOUSE_INHERIT;
    acceptsFirstResponderMode = -1;
    needsPanelToBecomeKeyMode = -1;
    canBecomeKeyViewMode = -1;
    hasFocusRingCornerRadius = NO;
    focusRingCornerRadius = 0.0;
    becomeFirstResponderTarget = nil;
    becomeFirstResponderAction = NULL;
    resignFirstResponderTarget = nil;
    resignFirstResponderAction = NULL;
  }
  return self;
}

- (void)dealloc {
  [cursor release];
  cursor = nil;
  [becomeFirstResponderTarget release];
  becomeFirstResponderTarget = nil;
  [resignFirstResponderTarget release];
  resignFirstResponderTarget = nil;
  [super dealloc];
}

@end

static inline Obc2AppKitViewState *obc2_view_state_get(NSView *v) {
  if (v == nil) {
    return nil;
  }
  return (Obc2AppKitViewState *)objc_getAssociatedObject(
      v, &kObc2AppKitViewStateKey);
}

static Obc2AppKitViewState *obc2_view_state_ensure(NSView *v) {
  if (v == nil) {
    return nil;
  }
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st == nil) {
    st = [[Obc2AppKitViewState alloc] init];
    objc_setAssociatedObject(v, &kObc2AppKitViewStateKey, st,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [st release];
    obc2_container_mark_has_overlay_state(v);
  }
  return st;
}

/* -------------------------------------------------------------------------- */
/* Transform math & axis-collapse guard                                       */
/* -------------------------------------------------------------------------- */

static BOOL obc2_transform3d_is_finite(CATransform3D t) {
  return isfinite(t.m11) && isfinite(t.m12) && isfinite(t.m13) &&
         isfinite(t.m14) && isfinite(t.m21) && isfinite(t.m22) &&
         isfinite(t.m23) && isfinite(t.m24) && isfinite(t.m31) &&
         isfinite(t.m32) && isfinite(t.m33) && isfinite(t.m34) &&
         isfinite(t.m41) && isfinite(t.m42) && isfinite(t.m43) &&
         isfinite(t.m44);
}

/*
 * Matches react-native-macos RCTLayerTransformCollapsesAxis:
 * returns YES when the 2D XY projection collapses an axis (e.g. scaleX == 0
 * or scaleY == 0) or contains non-finite values, so hitTest: safely rejects
 * instead of dividing by zero or matching a degenerate (0, 0) point.
 */
static BOOL obc2_transform_collapses_axis(CATransform3D t) {
  if (!isfinite(t.m11) || !isfinite(t.m12) || !isfinite(t.m21) ||
      !isfinite(t.m22) || !isfinite(t.m41) || !isfinite(t.m42) ||
      !isfinite(t.m44) || fabs((double)t.m44) < 1e-12) {
    return YES;
  }
  double det = (double)t.m11 * (double)t.m22 - (double)t.m12 * (double)t.m21;
  return !isfinite(det) || fabs(det) < 1e-12;
}

static void obc2_view_overlay_ensure_layer_guard(CALayer *layer);

static void obc2_apply_layer_transform_no_anim(Obc2AppKitViewState *st,
                                               CALayer *layer,
                                               CATransform3D t) {
  if (layer == nil) {
    return;
  }
  if (st != nil && st->hasTransform) {
    obc2_view_overlay_ensure_layer_guard(layer);
  }
  if (CATransform3DEqualToTransform(layer.transform, t)) {
    return;
  }
  if (st != nil) {
    BOOL prev = st->inInternalTransformApply;
    st->inInternalTransformApply = YES;
    @try {
      [CATransaction begin];
      [CATransaction setDisableActions:YES];
      layer.transform = t;
      [CATransaction commit];
    } @finally {
      st->inInternalTransformApply = prev;
    }
  } else {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    layer.transform = t;
    [CATransaction commit];
  }
}

static NSPoint obc2_invert_view_layer_point(NSView *v, NSPoint superPoint,
                                            BOOL *ok_out) {
  *ok_out = NO;
  CALayer *layer = v != nil ? v.layer : nil;
  if (layer == nil) {
    return superPoint;
  }
  CATransform3D t = layer.transform;
  if (obc2_transform_collapses_axis(t)) {
    return superPoint;
  }
  double a = (double)t.m11;
  double b = (double)t.m12;
  double c = (double)t.m21;
  double d = (double)t.m22;
  double tx = (double)t.m41;
  double ty = (double)t.m42;
  double det = a * d - b * c;
  if (!isfinite(det) || fabs(det) < 1e-12) {
    return superPoint;
  }
  NSRect fr = [v frame];
  NSRect bnd = [v bounds];
  CGPoint anchor = layer.anchorPoint;
  double pos_x =
      (double)fr.origin.x + (double)anchor.x * (double)fr.size.width;
  double pos_y =
      (double)fr.origin.y + (double)anchor.y * (double)fr.size.height;
  double dx = (double)superPoint.x - pos_x - tx;
  double dy = (double)superPoint.y - pos_y - ty;
  double rx = (d * dx - c * dy) / det;
  double ry = (-b * dx + a * dy) / det;
  double lx =
      rx + (double)bnd.origin.x + (double)anchor.x * (double)bnd.size.width;
  double ly =
      ry + (double)bnd.origin.y + (double)anchor.y * (double)bnd.size.height;
  NSView *sup = [v superview];
  if (sup != nil && [v isFlipped] != [sup isFlipped]) {
    ly = (double)bnd.origin.y + (double)bnd.size.height -
         (ly - (double)bnd.origin.y);
  }
  if (!isfinite(lx) || !isfinite(ly)) {
    return superPoint;
  }
  *ok_out = YES;
  return NSMakePoint(lx, ly);
}

static BOOL obc2_layers_share_root(CALayer *a, CALayer *b) {
  if (a == nil || b == nil) {
    return NO;
  }
  CALayer *ra = a;
  while (ra.superlayer != nil) {
    ra = ra.superlayer;
  }
  CALayer *rb = b;
  while (rb.superlayer != nil) {
    rb = rb.superlayer;
  }
  return ra == rb;
}

static BOOL obc2_layer_chain_collapses_axis(CALayer *leaf, CALayer *ancestor) {
  CALayer *cur = leaf;
  while (cur != nil && cur != ancestor) {
    if (obc2_transform_collapses_axis(cur.transform)) {
      return YES;
    }
    cur = cur.superlayer;
  }
  return NO;
}

/* -------------------------------------------------------------------------- */
/* Shared overlay hook implementations                                        */
/* -------------------------------------------------------------------------- */

BOOL obc2_view_overlay_collapses_layer_axis(CALayer *layer) {
  return layer != nil && obc2_transform_collapses_axis(layer.transform);
}

BOOL obc2_view_overlay_invert_point(NSView *v, NSPoint superPoint,
                                    NSPoint *out_point) {
  BOOL ok = NO;
  NSPoint pt = obc2_invert_view_layer_point(v, superPoint, &ok);
  if (out_point != NULL) {
    *out_point = pt;
  }
  return ok;
}

BOOL obc2_view_overlay_has_transform(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  return st != nil && st->hasTransform;
}

BOOL obc2_view_overlay_begin_geometry_update(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil && st->hasTransform && !st->inGeometryUpdate) {
    st->inGeometryUpdate = YES;
    obc2_apply_layer_transform_no_anim(st, v.layer, CATransform3DIdentity);
    return YES;
  }
  return NO;
}

void obc2_view_overlay_end_geometry_update(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil) {
    st->inGeometryUpdate = NO;
    if (st->hasTransform) {
      obc2_apply_layer_transform_no_anim(st, v.layer, st->transform3D);
    }
  }
}

void obc2_view_overlay_reapply_transform(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil && st->hasTransform && !st->inGeometryUpdate) {
    obc2_apply_layer_transform_no_anim(st, v.layer, st->transform3D);
  }
}

void obc2_view_overlay_on_moved_to_window(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st == nil) {
    return;
  }
  if (st->hasTransform && !st->inGeometryUpdate) {
    obc2_apply_layer_transform_no_anim(st, v.layer, st->transform3D);
  }
  if (st->cursor != nil && v.window != nil) {
    [v.window invalidateCursorRectsForView:v];
  }
}

NSView *obc2_view_overlay_hit_test(NSView *v, NSPoint point,
                                   BOOL *handled_out) {
  *handled_out = NO;
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  int32_t mode = st != nil ? st->pointerEvents : OBC2_POINTER_EVENTS_AUTO;
  CALayer *layer = v.layer;
  BOOL hasLayerTransform =
      (st != nil && st->hasTransform) ||
      (layer != nil && !CATransform3DIsIdentity(layer.transform));

  /* Fast-path: untransformed Auto view with default behavior -> super. */
  if (mode == OBC2_POINTER_EVENTS_AUTO && !hasLayerTransform) {
    return nil;
  }

  *handled_out = YES;

  if ([v isHidden]) {
    return nil;
  }
  if (mode == OBC2_POINTER_EVENTS_NONE) {
    return nil;
  }
  if (layer != nil && obc2_transform_collapses_axis(layer.transform)) {
    return nil;
  }

  NSPoint localPoint;
  NSView *sup = [v superview];
  if (hasLayerTransform && layer != nil) {
    if (sup != nil && layer.superlayer != nil &&
        layer.superlayer == sup.layer) {
      localPoint = [layer convertPoint:point fromLayer:layer.superlayer];
    } else {
      BOOL ok = NO;
      localPoint = obc2_invert_view_layer_point(v, point, &ok);
      if (!ok) {
        return nil;
      }
    }
  } else {
    localPoint = [v convertPoint:point fromView:sup];
  }

  if (!isfinite(localPoint.x) || !isfinite(localPoint.y)) {
    return nil;
  }

  BOOL inBounds = NSPointInRect(localPoint, [v bounds]);

  if (mode == OBC2_POINTER_EVENTS_BOX_ONLY) {
    return inBounds ? v : nil;
  }

  BOOL clips = [v clipsToBounds] || (layer != nil && layer.masksToBounds);
  if (clips && !inBounds) {
    return nil;
  }

  /* Reverse subview iteration (front-most first), matching AppKit & RN. */
  NSArray<NSView *> *subs = [v subviews];
  NSUInteger count = [subs count];
  for (NSUInteger i = count; i > 0; i--) {
    NSView *sub = [subs objectAtIndex:(i - 1)];
    NSView *hit = [sub hitTest:localPoint];
    if (hit != nil) {
      return hit;
    }
  }

  if (mode == OBC2_POINTER_EVENTS_BOX_NONE) {
    return nil;
  }
  return inBounds ? v : nil;
}

void obc2_view_overlay_apply_cursor_rects(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil && st->cursor != nil) {
    [v discardCursorRects];
    NSRect b = [v bounds];
    if (b.size.width > 0.0 && b.size.height > 0.0) {
      [v addCursorRect:b cursor:st->cursor];
    }
  }
}

int32_t obc2_view_overlay_first_mouse_override(NSView *v, NSEvent *event,
                                               BOOL default_propagate) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  int32_t mode = st != nil ? st->firstMouseMode : OBC2_FIRST_MOUSE_INHERIT;
  if (mode == OBC2_FIRST_MOUSE_ACCEPT) {
    return 1;
  }
  if (mode == OBC2_FIRST_MOUSE_REJECT) {
    return 0;
  }
  if (mode == OBC2_FIRST_MOUSE_PROPAGATE ||
      (mode == OBC2_FIRST_MOUSE_INHERIT && default_propagate)) {
    NSView *sup = [v superview];
    return (sup != nil && [sup acceptsFirstMouse:event]) ? 1 : 0;
  }
  return -1;
}

int32_t obc2_view_overlay_accepts_first_responder_override(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  return st != nil ? st->acceptsFirstResponderMode : -1;
}

int32_t obc2_view_overlay_needs_panel_override(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  return st != nil ? st->needsPanelToBecomeKeyMode : -1;
}

int32_t obc2_view_overlay_can_become_key_view_override(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  return st != nil ? (int32_t)st->canBecomeKeyViewMode : -1;
}

/*
 * The field editor draws only its visible rect, which follows the frames and
 * not the layer transforms: a field that a transform brings into view showed no
 * text while it was edited. In a transformed place it counts as visible as far
 * as its own clip view shows it.
 */
static const char *const kObc2EditorPrefix = "Obc2AppKitFieldEditor_";

static NSRect obc2_super_visible_rect(id self, SEL _cmd) {
  Class cls = object_getClass(self);
  while (cls != Nil && strncmp(class_getName(cls), kObc2EditorPrefix,
                               strlen(kObc2EditorPrefix)) != 0) {
    cls = class_getSuperclass(cls);
  }
  if (cls == Nil) {
    return [(NSView *)self bounds];
  }
  struct objc_super sup = {self, class_getSuperclass(cls)};
#if defined(__x86_64__)
  return ((NSRect (*)(struct objc_super *, SEL))objc_msgSendSuper_stret)(&sup,
                                                                         _cmd);
#else
  return ((NSRect (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
#endif
}

static BOOL obc2_view_is_transformed(NSView *view) {
  for (NSView *up = [view superview]; up != nil; up = [up superview]) {
    CALayer *layer = [up layer];
    if (layer != nil && !CATransform3DIsIdentity([layer transform])) {
      return YES;
    }
  }
  return NO;
}

static NSRect obc2_imp_editor_visible_rect(id self, SEL _cmd) {
  NSView *view = (NSView *)self;
  if (obc2_view_is_transformed(view)) {
    NSView *clip = [view superview];
    return NSIntersectionRect([view convertRect:[clip bounds] fromView:clip],
                              [view bounds]);
  }
  return obc2_super_visible_rect(self, _cmd);
}

static void obc2_field_editor_follow_transforms(NSView *field) {
  if (![field isKindOfClass:[NSTextField class]]) {
    return;
  }
  NSText *editor = [(NSTextField *)field currentEditor];
  if (editor == nil) {
    return;
  }
  if (obc2_view_is_transformed(field) &&
      [editor isKindOfClass:[NSTextView class]]) {
    // TextKit 2 draws each line in a view of its own, with a visible rect of its
    // own; asking for the layout manager goes back to one drawing.
    (void)[(NSTextView *)editor layoutManager];
  }
  Class cur = object_getClass(editor);
  if (strncmp(class_getName(cur), kObc2EditorPrefix,
              strlen(kObc2EditorPrefix)) == 0) {
    return;
  }
  char name[256];
  snprintf(name, sizeof(name), "%s%s", kObc2EditorPrefix, class_getName(cur));
  Class sub = objc_getClass(name);
  if (sub == Nil) {
    sub = objc_allocateClassPair(cur, name, 0);
    if (sub == Nil) {
      return;
    }
    Method m = class_getInstanceMethod(cur, @selector(visibleRect));
    class_addMethod(sub, @selector(visibleRect),
                    (IMP)obc2_imp_editor_visible_rect, method_getTypeEncoding(m));
    objc_registerClassPair(sub);
  }
  object_setClass(editor, sub);
}

void obc2_view_overlay_notify_become_first_responder(NSView *v) {
  obc2_field_editor_follow_transforms(v);
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil && st->becomeFirstResponderTarget != nil &&
      st->becomeFirstResponderAction != NULL) {
    id target = [st->becomeFirstResponderTarget retain];
    SEL action = st->becomeFirstResponderAction;
    @try {
      ((void (*)(id, SEL, id))objc_msgSend)(target, action, v);
    } @finally {
      [target release];
    }
  }
}

void obc2_view_overlay_notify_resign_first_responder(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil && st->resignFirstResponderTarget != nil &&
      st->resignFirstResponderAction != NULL) {
    id target = [st->resignFirstResponderTarget retain];
    SEL action = st->resignFirstResponderAction;
    @try {
      ((void (*)(id, SEL, id))objc_msgSend)(target, action, v);
    } @finally {
      [target release];
    }
  }
}

BOOL obc2_view_overlay_focus_ring_mask_bounds(NSView *v, NSRect *out_bounds) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil && st->hasFocusRingCornerRadius) {
    *out_bounds = [v bounds];
    return YES;
  }
  return NO;
}

BOOL obc2_view_overlay_draw_focus_ring_mask(NSView *v) {
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil && st->hasFocusRingCornerRadius) {
    NSRect b = [v bounds];
    if (b.size.width > 0.0 && b.size.height > 0.0) {
      CGFloat maxR = (b.size.width < b.size.height ? b.size.width
                                                   : b.size.height) *
                     0.5;
      CGFloat r = st->focusRingCornerRadius;
      if (r < 0.0) {
        r = 0.0;
      }
      if (r > maxR) {
        r = maxR;
      }
      NSBezierPath *path =
          r > 0.0 ? [NSBezierPath bezierPathWithRoundedRect:b
                                                    xRadius:r
                                                    yRadius:r]
                  : [NSBezierPath bezierPathWithRect:b];
      [path fill];
    }
    return YES;
  }
  return NO;
}

/* -------------------------------------------------------------------------- */
/* Dynamic ivar-free per-class overlay subclass registry                      */
/* -------------------------------------------------------------------------- */

typedef struct {
  Class baseClass;
  Class subClass;
  BOOL hasCustomDrawRect;
} Obc2ViewOverlayEntry;

static os_unfair_lock obc2_overlay_lock = OS_UNFAIR_LOCK_INIT;
static Obc2ViewOverlayEntry *obc2_overlay_entries = NULL;
static size_t obc2_overlay_count = 0;
static size_t obc2_overlay_cap = 0;

static IMP obc2_nsview_default_draw_rect_imp(void) {
  static IMP imp = NULL;
  if (imp == NULL) {
    imp = class_getMethodImplementation([NSView class], @selector(drawRect:));
  }
  return imp;
}

/*
 * Walk the isa superclass chain of `self` to find our overlay subclass entry.
 * Always resolves `entry->baseClass` (never `class_getSuperclass(object_getClass(self))`),
 * preventing infinite recursion if KVO (`NSKVONotifying_*`) subclasses us later.
 */
static BOOL obc2_overlay_find_entry_for_instance(id self,
                                                 Class *base_out,
                                                 BOOL *has_draw_rect_out) {
  Class c = object_getClass(self);
  os_unfair_lock_lock(&obc2_overlay_lock);
  while (c != Nil) {
    for (size_t i = 0; i < obc2_overlay_count; i++) {
      if (obc2_overlay_entries[i].subClass == c) {
        *base_out = obc2_overlay_entries[i].baseClass;
        if (has_draw_rect_out != NULL) {
          *has_draw_rect_out = obc2_overlay_entries[i].hasCustomDrawRect;
        }
        os_unfair_lock_unlock(&obc2_overlay_lock);
        return YES;
      }
    }
    c = class_getSuperclass(c);
  }
  os_unfair_lock_unlock(&obc2_overlay_lock);
  return NO;
}

static BOOL obc2_overlay_class_in_chain(Class cls) {
  Class c = cls;
  os_unfair_lock_lock(&obc2_overlay_lock);
  while (c != Nil) {
    for (size_t i = 0; i < obc2_overlay_count; i++) {
      if (obc2_overlay_entries[i].subClass == c) {
        os_unfair_lock_unlock(&obc2_overlay_lock);
        return YES;
      }
    }
    c = class_getSuperclass(c);
  }
  os_unfair_lock_unlock(&obc2_overlay_lock);
  return NO;
}

/* --- Dynamic overlay IMPs --- */

static Class obc2_imp_class(id self, SEL _cmd) {
  (void)_cmd;
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    return base;
  }
  return object_getClass(self);
}

static BOOL obc2_imp_wants_update_layer(id self, SEL _cmd) {
  Class base = Nil;
  BOOL hasDrawRect = YES;
  if (!obc2_overlay_find_entry_for_instance(self, &base, &hasDrawRect)) {
    return NO;
  }
  if (!hasDrawRect && obc2_view_overlay_has_transform((NSView *)self)) {
    return YES;
  }
  struct objc_super sup = {self, base};
  return ((BOOL (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
}

static void obc2_imp_update_layer(id self, SEL _cmd) {
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  obc2_view_overlay_reapply_transform((NSView *)self);
}

static void obc2_imp_layout(id self, SEL _cmd) {
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  obc2_view_overlay_reapply_transform((NSView *)self);
}

static void obc2_imp_view_will_draw(id self, SEL _cmd) {
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  obc2_view_overlay_reapply_transform((NSView *)self);
}

static void obc2_imp_draw_layer_in_context(id self, SEL _cmd, CALayer *layer,
                                           CGContextRef ctx) {
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL, CALayer *, CGContextRef))
         objc_msgSendSuper)(&sup, _cmd, layer, ctx);
  }
  obc2_view_overlay_reapply_transform((NSView *)self);
}

static void obc2_imp_set_frame(id self, SEL _cmd, NSRect frame) {
  BOOL guarded = obc2_view_overlay_begin_geometry_update((NSView *)self);
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL, NSRect))objc_msgSendSuper)(&sup, _cmd,
                                                                    frame);
  }
  if (guarded) {
    obc2_view_overlay_end_geometry_update((NSView *)self);
  }
}

static void obc2_imp_set_frame_origin(id self, SEL _cmd, NSPoint origin) {
  BOOL guarded = obc2_view_overlay_begin_geometry_update((NSView *)self);
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL, NSPoint))objc_msgSendSuper)(
        &sup, _cmd, origin);
  }
  if (guarded) {
    obc2_view_overlay_end_geometry_update((NSView *)self);
  }
}

static void obc2_imp_set_frame_size(id self, SEL _cmd, NSSize size) {
  BOOL guarded = obc2_view_overlay_begin_geometry_update((NSView *)self);
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL, NSSize))objc_msgSendSuper)(&sup, _cmd,
                                                                    size);
  }
  if (guarded) {
    obc2_view_overlay_end_geometry_update((NSView *)self);
  }
}

static void obc2_imp_set_bounds(id self, SEL _cmd, NSRect bounds) {
  BOOL guarded = obc2_view_overlay_begin_geometry_update((NSView *)self);
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL, NSRect))objc_msgSendSuper)(&sup, _cmd,
                                                                    bounds);
  }
  if (guarded) {
    obc2_view_overlay_end_geometry_update((NSView *)self);
  }
}

static void obc2_imp_set_layer(id self, SEL _cmd, CALayer *layer) {
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL, CALayer *))objc_msgSendSuper)(
        &sup, _cmd, layer);
  }
  obc2_view_overlay_reapply_transform((NSView *)self);
}

static void obc2_imp_view_did_move_to_window(id self, SEL _cmd) {
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  obc2_view_overlay_on_moved_to_window((NSView *)self);
}

static void obc2_imp_view_did_move_to_superview(id self, SEL _cmd) {
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  obc2_view_overlay_reapply_transform((NSView *)self);
}

static NSView *obc2_imp_hit_test(id self, SEL _cmd, NSPoint point) {
  BOOL handled = NO;
  NSView *res = obc2_view_overlay_hit_test((NSView *)self, point, &handled);
  if (handled) {
    return res;
  }
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    return ((NSView * (*)(struct objc_super *, SEL, NSPoint))objc_msgSendSuper)(
        &sup, _cmd, point);
  }
  return nil;
}

static void obc2_imp_reset_cursor_rects(id self, SEL _cmd) {
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  obc2_view_overlay_apply_cursor_rects((NSView *)self);
}

static BOOL obc2_imp_accepts_first_mouse(id self, SEL _cmd, NSEvent *event) {
  int32_t ov =
      obc2_view_overlay_first_mouse_override((NSView *)self, event, NO);
  if (ov >= 0) {
    return ov != 0;
  }
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    return ((BOOL (*)(struct objc_super *, SEL, NSEvent *))objc_msgSendSuper)(
        &sup, _cmd, event);
  }
  return NO;
}

static BOOL obc2_imp_accepts_first_responder(id self, SEL _cmd) {
  int32_t ov = obc2_view_overlay_accepts_first_responder_override((NSView *)self);
  if (ov >= 0) {
    return ov != 0;
  }
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    return ((BOOL (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  return NO;
}

static BOOL obc2_imp_needs_panel_to_become_key(id self, SEL _cmd) {
  int32_t ov = obc2_view_overlay_needs_panel_override((NSView *)self);
  if (ov >= 0) {
    return ov != 0;
  }
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    return ((BOOL (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  return NO;
}

static BOOL obc2_imp_can_become_key_view(id self, SEL _cmd) {
  int32_t ov = obc2_view_overlay_can_become_key_view_override((NSView *)self);
  if (ov >= 0) {
    return ov != 0 && ![(NSView *)self isHiddenOrHasHiddenAncestor];
  }
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    return ((BOOL (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  return NO;
}

static BOOL obc2_imp_become_first_responder(id self, SEL _cmd) {
  BOOL ok = NO;
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ok = ((BOOL (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  if (ok) {
    obc2_view_overlay_notify_become_first_responder((NSView *)self);
  }
  return ok;
}

static BOOL obc2_imp_resign_first_responder(id self, SEL _cmd) {
  BOOL ok = NO;
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ok = ((BOOL (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
  if (ok) {
    obc2_view_overlay_notify_resign_first_responder((NSView *)self);
  }
  return ok;
}

static NSRect obc2_imp_focus_ring_mask_bounds(id self, SEL _cmd) {
  NSRect bounds = NSZeroRect;
  if (obc2_view_overlay_focus_ring_mask_bounds((NSView *)self, &bounds)) {
    return bounds;
  }
  Class base = Nil;
  if (self != nil && obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
#if defined(__x86_64__)
    return ((NSRect (*)(struct objc_super *, SEL))objc_msgSendSuper_stret)(
        &sup, _cmd);
#else
    return ((NSRect (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup,
                                                                     _cmd);
#endif
  }
  return NSZeroRect;
}

static void obc2_imp_draw_focus_ring_mask(id self, SEL _cmd) {
  if (obc2_view_overlay_draw_focus_ring_mask((NSView *)self)) {
    return;
  }
  Class base = Nil;
  if (obc2_overlay_find_entry_for_instance(self, &base, NULL)) {
    struct objc_super sup = {self, base};
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
  }
}

static void obc2_add_override(Class sub, Class base, SEL sel, IMP imp) {
  Method m = class_getInstanceMethod(base, sel);
  if (m != NULL) {
    const char *types = method_getTypeEncoding(m);
    if (types != NULL) {
      (void)class_addMethod(sub, sel, imp, types);
    }
  }
}

static Class obc2_view_overlay_class_for_base(Class cur) {
  if (cur == Nil) {
    return Nil;
  }
  Class sub = Nil;
  os_unfair_lock_lock(&obc2_overlay_lock);
  for (size_t i = 0; i < obc2_overlay_count; i++) {
    if (obc2_overlay_entries[i].baseClass == cur) {
      sub = obc2_overlay_entries[i].subClass;
      break;
    }
  }
  if (sub == Nil) {
    if (obc2_overlay_count == obc2_overlay_cap) {
      size_t new_cap = obc2_overlay_cap == 0 ? 32 : obc2_overlay_cap * 2;
      Obc2ViewOverlayEntry *grown = (Obc2ViewOverlayEntry *)realloc(
          obc2_overlay_entries, new_cap * sizeof(Obc2ViewOverlayEntry));
      if (grown == NULL) {
        os_unfair_lock_unlock(&obc2_overlay_lock);
        return Nil;
      }
      obc2_overlay_entries = grown;
      obc2_overlay_cap = new_cap;
    }
    char name[256];
    snprintf(name, sizeof(name), "%s_Obc2ViewOverlay_%zu", class_getName(cur),
             obc2_overlay_count);
    sub = objc_allocateClassPair(cur, name, 0);
    if (sub == Nil) {
      os_unfair_lock_unlock(&obc2_overlay_lock);
      return Nil;
    }
    BOOL hasDrawRect =
        class_getMethodImplementation(cur, @selector(drawRect:)) !=
        obc2_nsview_default_draw_rect_imp();

    obc2_add_override(sub, cur, @selector(class), (IMP)obc2_imp_class);
    obc2_add_override(sub, cur, @selector(wantsUpdateLayer),
                      (IMP)obc2_imp_wants_update_layer);
    obc2_add_override(sub, cur, @selector(updateLayer),
                      (IMP)obc2_imp_update_layer);
    obc2_add_override(sub, cur, @selector(layout), (IMP)obc2_imp_layout);
    obc2_add_override(sub, cur, @selector(viewWillDraw),
                      (IMP)obc2_imp_view_will_draw);
    if (hasDrawRect) {
      obc2_add_override(sub, cur, @selector(drawLayer:inContext:),
                        (IMP)obc2_imp_draw_layer_in_context);
    }
    obc2_add_override(sub, cur, @selector(setFrame:), (IMP)obc2_imp_set_frame);
    obc2_add_override(sub, cur, @selector(setFrameOrigin:),
                      (IMP)obc2_imp_set_frame_origin);
    obc2_add_override(sub, cur, @selector(setFrameSize:),
                      (IMP)obc2_imp_set_frame_size);
    obc2_add_override(sub, cur, @selector(setBounds:),
                      (IMP)obc2_imp_set_bounds);
    obc2_add_override(sub, cur, @selector(setLayer:), (IMP)obc2_imp_set_layer);
    obc2_add_override(sub, cur, @selector(viewDidMoveToWindow),
                      (IMP)obc2_imp_view_did_move_to_window);
    obc2_add_override(sub, cur, @selector(viewDidMoveToSuperview),
                      (IMP)obc2_imp_view_did_move_to_superview);
    obc2_add_override(sub, cur, @selector(hitTest:), (IMP)obc2_imp_hit_test);
    obc2_add_override(sub, cur, @selector(resetCursorRects),
                      (IMP)obc2_imp_reset_cursor_rects);
    obc2_add_override(sub, cur, @selector(acceptsFirstMouse:),
                      (IMP)obc2_imp_accepts_first_mouse);
    obc2_add_override(sub, cur, @selector(acceptsFirstResponder),
                      (IMP)obc2_imp_accepts_first_responder);
    obc2_add_override(sub, cur, @selector(needsPanelToBecomeKey),
                      (IMP)obc2_imp_needs_panel_to_become_key);
    obc2_add_override(sub, cur, @selector(canBecomeKeyView),
                      (IMP)obc2_imp_can_become_key_view);
    obc2_add_override(sub, cur, @selector(becomeFirstResponder),
                      (IMP)obc2_imp_become_first_responder);
    obc2_add_override(sub, cur, @selector(resignFirstResponder),
                      (IMP)obc2_imp_resign_first_responder);
    obc2_add_override(sub, cur, @selector(focusRingMaskBounds),
                      (IMP)obc2_imp_focus_ring_mask_bounds);
    obc2_add_override(sub, cur, @selector(drawFocusRingMask),
                      (IMP)obc2_imp_draw_focus_ring_mask);

    objc_registerClassPair(sub);
    obc2_overlay_entries[obc2_overlay_count].baseClass = cur;
    obc2_overlay_entries[obc2_overlay_count].subClass = sub;
    obc2_overlay_entries[obc2_overlay_count].hasCustomDrawRect = hasDrawRect;
    obc2_overlay_count++;
  }
  os_unfair_lock_unlock(&obc2_overlay_lock);
  return sub;
}

static BOOL obc2_view_overlay_ensure_installed(NSView *v) {
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return NO;
  }
  Class cur = object_getClass(v);
  if (obc2_view_overlay_is_static_text_class(cur) ||
      obc2_view_overlay_is_container_class(cur)) {
    return YES;
  }
  if (obc2_overlay_class_in_chain(cur)) {
    return YES;
  }
  if ([v class] != cur) {
    /* Already isa-swizzled by KVO or another runtime mechanism: do not clobber. */
    return NO;
  }
  Class sub = obc2_view_overlay_class_for_base(cur);
  if (sub == Nil) {
    return NO;
  }
  object_setClass(v, sub);
  return YES;
}

/* -------------------------------------------------------------------------- */
/* Dynamic ivar-free backing-layer transform guard                            */
/*                                                                            */
/* During -[NSWindow displayIfNeeded] -> NSWindowUpdateLayerTree, AppKit's    */
/* NSViewUpdateSubviewForAncestorLayerChange invokes                          */
/* -[NSView _updateLayerGeometryFromView], which resets                       */
/* -[CALayer setAffineTransform:CGAffineTransformIdentity] directly without   */
/* invoking -setFrame:, -layout, -updateLayer, -viewWillDraw, or              */
/* -drawLayer:inContext:. Guarding the view's existing backing layer (keeping */
/* NSViewBackingLayer intact for Retina contentsScale and drawRect:) prevents */
/* AppKit from silently wiping a retained layer transform using only public   */
/* CALayer selectors.                                                         */
/* -------------------------------------------------------------------------- */

typedef struct {
  Class baseClass;
  Class subClass;
} Obc2LayerGuardEntry;

static os_unfair_lock obc2_layer_guard_lock = OS_UNFAIR_LOCK_INIT;
static Obc2LayerGuardEntry *obc2_layer_guard_entries = NULL;
static size_t obc2_layer_guard_count = 0;
static size_t obc2_layer_guard_cap = 0;

static BOOL obc2_layer_guard_find_base(id self, Class *base_out) {
  Class c = object_getClass(self);
  os_unfair_lock_lock(&obc2_layer_guard_lock);
  while (c != Nil) {
    for (size_t i = 0; i < obc2_layer_guard_count; i++) {
      if (obc2_layer_guard_entries[i].subClass == c) {
        *base_out = obc2_layer_guard_entries[i].baseClass;
        os_unfair_lock_unlock(&obc2_layer_guard_lock);
        return YES;
      }
    }
    c = class_getSuperclass(c);
  }
  os_unfair_lock_unlock(&obc2_layer_guard_lock);
  return NO;
}

static BOOL obc2_layer_guard_class_in_chain(Class cls) {
  Class c = cls;
  os_unfair_lock_lock(&obc2_layer_guard_lock);
  while (c != Nil) {
    for (size_t i = 0; i < obc2_layer_guard_count; i++) {
      if (obc2_layer_guard_entries[i].subClass == c) {
        os_unfair_lock_unlock(&obc2_layer_guard_lock);
        return YES;
      }
    }
    c = class_getSuperclass(c);
  }
  os_unfair_lock_unlock(&obc2_layer_guard_lock);
  return NO;
}

static Class obc2_layer_imp_class(id self, SEL _cmd) {
  (void)_cmd;
  Class base = Nil;
  if (obc2_layer_guard_find_base(self, &base)) {
    return base;
  }
  return object_getClass(self);
}

static void obc2_layer_imp_set_transform(id self, SEL _cmd, CATransform3D t) {
  CALayer *layer = (CALayer *)self;
  Obc2AppKitViewState *guardState = nil;
  id del = [layer delegate];
  if (del != nil && [del isKindOfClass:[NSView class]]) {
    NSView *v = (NSView *)del;
    if ([v layer] == layer) {
      Obc2AppKitViewState *st = obc2_view_state_get(v);
      if (st != nil && st->hasTransform && !st->inGeometryUpdate &&
          !st->inInternalTransformApply) {
        if (CATransform3DEqualToTransform([layer transform], st->transform3D)) {
          return;
        }
        t = st->transform3D;
        guardState = [st retain];
      }
    }
  }
  Class base = Nil;
  if (obc2_layer_guard_find_base(self, &base)) {
    struct objc_super sup = {self, base};
    if (guardState != nil) {
      BOOL prev = guardState->inInternalTransformApply;
      guardState->inInternalTransformApply = YES;
      @try {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        ((void (*)(struct objc_super *, SEL, CATransform3D))objc_msgSendSuper)(
            &sup, _cmd, t);
        [CATransaction commit];
      } @finally {
        guardState->inInternalTransformApply = prev;
        [guardState release];
      }
    } else {
      ((void (*)(struct objc_super *, SEL, CATransform3D))objc_msgSendSuper)(
          &sup, _cmd, t);
    }
  } else if (guardState != nil) {
    [guardState release];
  }
}

static void obc2_view_overlay_ensure_layer_guard(CALayer *layer) {
  if (layer == nil || ![layer isKindOfClass:[CALayer class]]) {
    return;
  }
  Class cur = object_getClass(layer);
  if (obc2_layer_guard_class_in_chain(cur)) {
    return;
  }
  if ([layer class] != cur) {
    /* Already isa-swizzled by KVO or another runtime mechanism: do not clobber. */
    return;
  }
  os_unfair_lock_lock(&obc2_layer_guard_lock);
  Class sub = Nil;
  for (size_t i = 0; i < obc2_layer_guard_count; i++) {
    if (obc2_layer_guard_entries[i].baseClass == cur) {
      sub = obc2_layer_guard_entries[i].subClass;
      break;
    }
  }
  if (sub == Nil) {
    if (obc2_layer_guard_count == obc2_layer_guard_cap) {
      size_t new_cap =
          obc2_layer_guard_cap == 0 ? 8 : obc2_layer_guard_cap * 2;
      Obc2LayerGuardEntry *grown = (Obc2LayerGuardEntry *)realloc(
          obc2_layer_guard_entries, new_cap * sizeof(Obc2LayerGuardEntry));
      if (grown == NULL) {
        os_unfair_lock_unlock(&obc2_layer_guard_lock);
        return;
      }
      obc2_layer_guard_entries = grown;
      obc2_layer_guard_cap = new_cap;
    }
    char name[256];
    snprintf(name, sizeof(name), "%s_Obc2TransformGuard_%zu",
             class_getName(cur), obc2_layer_guard_count);
    sub = objc_allocateClassPair(cur, name, 0);
    if (sub == Nil) {
      os_unfair_lock_unlock(&obc2_layer_guard_lock);
      return;
    }
    obc2_add_override(sub, cur, @selector(class), (IMP)obc2_layer_imp_class);
    obc2_add_override(sub, cur, @selector(setTransform:),
                      (IMP)obc2_layer_imp_set_transform);
    objc_registerClassPair(sub);
    obc2_layer_guard_entries[obc2_layer_guard_count].baseClass = cur;
    obc2_layer_guard_entries[obc2_layer_guard_count].subClass = sub;
    obc2_layer_guard_count++;
  }
  os_unfair_lock_unlock(&obc2_layer_guard_lock);
  object_setClass(layer, sub);
}

/* -------------------------------------------------------------------------- */
/* MoonBit C FFI exports                                                      */
/* -------------------------------------------------------------------------- */

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_transform3d(void *view,
                                                             double *m16) {
  if (m16 == NULL || Moonbit_array_length(m16) < 16) {
    return 0;
  }
  CATransform3D t;
  t.m11 = m16[0];
  t.m12 = m16[1];
  t.m13 = m16[2];
  t.m14 = m16[3];
  t.m21 = m16[4];
  t.m22 = m16[5];
  t.m23 = m16[6];
  t.m24 = m16[7];
  t.m31 = m16[8];
  t.m32 = m16[9];
  t.m33 = m16[10];
  t.m34 = m16[11];
  t.m41 = m16[12];
  t.m42 = m16[13];
  t.m43 = m16[14];
  t.m44 = m16[15];
  if (!obc2_transform3d_is_finite(t)) {
    return 0;
  }
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      BOOL isId = CATransform3DIsIdentity(t);
      if (isId) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil) {
          st->hasTransform = NO;
          st->transform3D = CATransform3DIdentity;
        }
        obc2_apply_layer_transform_no_anim(st, v.layer, CATransform3DIdentity);
        ok = 1;
      } else if (obc2_view_overlay_ensure_installed(v)) {
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        st->hasTransform = YES;
        st->transform3D = t;
        if (!v.wantsLayer) {
          [v setWantsLayer:YES];
        }
        obc2_apply_layer_transform_no_anim(st, v.layer, t);
        ok = 1;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_get_transform3d(void *view,
                                                             double *out16) {
  if (out16 == NULL || Moonbit_array_length(out16) < 16) {
    return 0;
  }
  CATransform3D t = CATransform3DIdentity;
  int32_t has = 0;
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v != nil) {
    Obc2AppKitViewState *st = obc2_view_state_get(v);
    if (st != nil && st->hasTransform) {
      t = st->transform3D;
      has = 1;
    }
  }
  out16[0] = (double)t.m11;
  out16[1] = (double)t.m12;
  out16[2] = (double)t.m13;
  out16[3] = (double)t.m14;
  out16[4] = (double)t.m21;
  out16[5] = (double)t.m22;
  out16[6] = (double)t.m23;
  out16[7] = (double)t.m24;
  out16[8] = (double)t.m31;
  out16[9] = (double)t.m32;
  out16[10] = (double)t.m33;
  out16[11] = (double)t.m34;
  out16[12] = (double)t.m41;
  out16[13] = (double)t.m42;
  out16[14] = (double)t.m43;
  out16[15] = (double)t.m44;
  return has;
}

static BOOL obc2_convert_point_walking_ancestors(NSView *target, NSView *from,
                                                 NSPoint pt,
                                                 NSPoint *out_point) {
  /* Collect target's view chain up to `from` (or window contentView / root). */
  NSView *chain[64];
  int depth = 0;
  NSView *cur = target;
  while (cur != nil && cur != from && depth < 64) {
    chain[depth++] = cur;
    cur = [cur superview];
  }
  if (depth == 0) {
    *out_point = pt;
    return YES;
  }
  NSPoint p = pt;
  NSView *topSuper = [chain[depth - 1] superview];
  if (topSuper != from) {
    if (topSuper != nil) {
      p = [topSuper convertPoint:pt fromView:from];
    } else if (from != nil) {
      p = [from convertPoint:pt toView:nil];
    }
  }
  for (int i = depth - 1; i >= 0; i--) {
    NSView *v = chain[i];
    CALayer *vl = v.layer;
    if (vl != nil && !CATransform3DIsIdentity(vl.transform)) {
      BOOL ok = NO;
      NSPoint inv = obc2_invert_view_layer_point(v, p, &ok);
      if (!ok) {
        return NO;
      }
      p = inv;
    } else {
      p = [v convertPoint:p fromView:[v superview]];
    }
  }
  *out_point = p;
  return YES;
}

MOONBIT_FFI_EXPORT void objc2_appkit_view_convert_layer_point(void *view,
                                                              void *from_view,
                                                              double px,
                                                              double py,
                                                              double *out2) {
  if (out2 == NULL || Moonbit_array_length(out2) < 2) {
    return;
  }
  NSView *v = (NSView *)objc2_unwrap(view);
  NSView *from = (NSView *)objc2_unwrap(from_view);
  NSPoint res = NSMakePoint(px, py);
  if (v != nil && [v isKindOfClass:[NSView class]]) {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      CALayer *vl = v.layer;
      if (from == nil) {
        NSWindow *win = v.window;
        NSView *content = win != nil ? win.contentView : nil;
        CALayer *cl = content != nil ? content.layer : nil;
        if (vl != nil && cl != nil && obc2_layers_share_root(vl, cl) &&
            !obc2_layer_chain_collapses_axis(vl, cl)) {
          NSPoint inContent = [content convertPoint:NSMakePoint(px, py)
                                           fromView:nil];
          res = [vl convertPoint:inContent fromLayer:cl];
        } else {
          NSPoint walked = res;
          if (obc2_convert_point_walking_ancestors(v, nil, NSMakePoint(px, py),
                                                   &walked)) {
            res = walked;
          } else {
            res = [v convertPoint:NSMakePoint(px, py) fromView:nil];
          }
        }
      } else {
        CALayer *fl = from.layer;
        if (vl != nil && fl != nil && obc2_layers_share_root(vl, fl) &&
            !obc2_transform_collapses_axis(vl.transform)) {
          res = [vl convertPoint:NSMakePoint(px, py) fromLayer:fl];
        } else {
          NSPoint walked = res;
          if (obc2_convert_point_walking_ancestors(v, from, NSMakePoint(px, py),
                                                   &walked)) {
            res = walked;
          } else {
            res = [v convertPoint:NSMakePoint(px, py) fromView:from];
          }
        }
      }
    } @catch (id e) {
      objc2_catch_store(e);
    }
  }
  out2[0] = (double)res.x;
  out2[1] = (double)res.y;
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_pointer_events(void *view,
                                                                int32_t mode) {
  if (mode < OBC2_POINTER_EVENTS_AUTO || mode > OBC2_POINTER_EVENTS_BOX_ONLY) {
    mode = OBC2_POINTER_EVENTS_AUTO;
  }
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      if (obc2_view_overlay_is_container_class(object_getClass(v))) {
        obc2_container_set_pointer_events(v, mode);
        ok = 1;
      } else if (mode == OBC2_POINTER_EVENTS_AUTO) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil) {
          st->pointerEvents = OBC2_POINTER_EVENTS_AUTO;
        }
        ok = 1;
      } else if (obc2_view_overlay_ensure_installed(v)) {
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        st->pointerEvents = mode;
        ok = 1;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_get_pointer_events(void *view) {
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v != nil && obc2_view_overlay_is_container_class(object_getClass(v))) {
    return obc2_container_get_pointer_events(v);
  }
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  return st != nil ? st->pointerEvents : OBC2_POINTER_EVENTS_AUTO;
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_cursor(void *view,
                                                        void *cursor_obj) {
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  NSCursor *cur = (NSCursor *)objc2_unwrap(cursor_obj);
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      if (obc2_view_overlay_is_container_class(object_getClass(v))) {
        obc2_container_set_cursor(v, cur);
        ok = 1;
      } else if (cur == nil) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil && st->cursor != nil) {
          [st->cursor release];
          st->cursor = nil;
        }
        [v discardCursorRects];
        if (v.window != nil) {
          [v.window invalidateCursorRectsForView:v];
        }
        ok = 1;
      } else {
        BOOL installed = obc2_view_overlay_ensure_installed(v);
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        if (st->cursor != cur) {
          NSCursor *old = st->cursor;
          st->cursor = [cur retain];
          [old release];
        }
        if (v.window != nil) {
          [v.window invalidateCursorRectsForView:v];
        }
        ok = installed ? 1 : 0;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT void *objc2_appkit_view_get_cursor(void *view) {
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v != nil && obc2_view_overlay_is_container_class(object_getClass(v))) {
    NSCursor *cur = obc2_container_get_cursor(v);
    return objc2_wrap_returned((void *)cur, OBJC2_OVERLAY_FAMILY_OTHER_);
  }
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  NSCursor *cur = st != nil ? st->cursor : nil;
  return objc2_wrap_returned((void *)cur, OBJC2_OVERLAY_FAMILY_OTHER_);
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_first_mouse(void *view,
                                                             int32_t mode) {
  if (mode < OBC2_FIRST_MOUSE_INHERIT || mode > OBC2_FIRST_MOUSE_PROPAGATE) {
    mode = OBC2_FIRST_MOUSE_INHERIT;
  }
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      if (obc2_view_overlay_is_container_class(object_getClass(v))) {
        obc2_container_set_first_mouse(v, mode);
        ok = 1;
      } else if (mode == OBC2_FIRST_MOUSE_INHERIT &&
          !obc2_view_overlay_is_static_text_class(object_getClass(v))) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil) {
          st->firstMouseMode = OBC2_FIRST_MOUSE_INHERIT;
        }
        ok = 1;
      } else if (obc2_view_overlay_ensure_installed(v)) {
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        st->firstMouseMode = mode;
        ok = 1;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_get_first_mouse(void *view) {
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil) {
    return OBC2_FIRST_MOUSE_INHERIT;
  }
  if (obc2_view_overlay_is_container_class(object_getClass(v))) {
    return obc2_container_get_first_mouse(v);
  }
  Obc2AppKitViewState *st = obc2_view_state_get(v);
  if (st != nil && st->firstMouseMode != OBC2_FIRST_MOUSE_INHERIT) {
    return st->firstMouseMode;
  }
  if (obc2_view_overlay_is_static_text_class(object_getClass(v))) {
    return OBC2_FIRST_MOUSE_PROPAGATE;
  }
  return OBC2_FIRST_MOUSE_INHERIT;
}

MOONBIT_FFI_EXPORT int32_t
objc2_appkit_view_set_accepts_first_responder(void *view, int32_t mode) {
  if (mode < -1 || mode > 1) {
    mode = -1;
  }
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      if (mode == -1) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil) {
          st->acceptsFirstResponderMode = -1;
        }
        ok = 1;
      } else if (obc2_view_overlay_ensure_installed(v)) {
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        st->acceptsFirstResponderMode = mode;
        ok = 1;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t
objc2_appkit_view_set_needs_panel_to_become_key(void *view, int32_t mode) {
  if (mode < -1 || mode > 1) {
    mode = -1;
  }
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      if (mode == -1) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil) {
          st->needsPanelToBecomeKeyMode = -1;
        }
        ok = 1;
      } else if (obc2_view_overlay_ensure_installed(v)) {
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        st->needsPanelToBecomeKeyMode = mode;
        ok = 1;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t
objc2_appkit_view_set_can_become_key_view(void *view, int32_t mode) {
  if (mode < -1 || mode > 1) {
    mode = -1;
  }
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      if (mode == -1) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil) {
          st->canBecomeKeyViewMode = -1;
        }
        ok = 1;
      } else if (obc2_view_overlay_ensure_installed(v)) {
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        st->canBecomeKeyViewMode = (int8_t)mode;
        ok = 1;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_focus_ring_radius(
    void *view, int32_t enabled, double radius) {
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  if (enabled && !isfinite(radius)) {
    return 0;
  }
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      if (!enabled) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil) {
          st->hasFocusRingCornerRadius = NO;
          st->focusRingCornerRadius = 0.0;
        }
        [v noteFocusRingMaskChanged];
        ok = 1;
      } else if (obc2_view_overlay_ensure_installed(v)) {
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        st->hasFocusRingCornerRadius = YES;
        st->focusRingCornerRadius = radius > 0.0 ? (CGFloat)radius : 0.0;
        [v noteFocusRingMaskChanged];
        ok = 1;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_responder_hook(
    void *view, int32_t is_resign, void *target_obj, void *sel_raw) {
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  id target = (id)objc2_unwrap(target_obj);
  SEL action = (SEL)sel_raw;
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      if (target == nil || action == NULL) {
        Obc2AppKitViewState *st = obc2_view_state_get(v);
        if (st != nil) {
          if (is_resign) {
            [st->resignFirstResponderTarget release];
            st->resignFirstResponderTarget = nil;
            st->resignFirstResponderAction = NULL;
          } else {
            [st->becomeFirstResponderTarget release];
            st->becomeFirstResponderTarget = nil;
            st->becomeFirstResponderAction = NULL;
          }
        }
        ok = 1;
      } else if (obc2_view_overlay_ensure_installed(v)) {
        Obc2AppKitViewState *st = obc2_view_state_ensure(v);
        if (is_resign) {
          id old = st->resignFirstResponderTarget;
          st->resignFirstResponderTarget = [target retain];
          st->resignFirstResponderAction = action;
          [old release];
        } else {
          id old = st->becomeFirstResponderTarget;
          st->becomeFirstResponderTarget = [target retain];
          st->becomeFirstResponderAction = action;
          [old release];
        }
        ok = 1;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_clear_responder_hook(
    void *view, int32_t is_resign, void *expected_target_obj) {
  NSView *v = (NSView *)objc2_unwrap(view);
  if (v == nil || ![v isKindOfClass:[NSView class]]) {
    return 0;
  }
  id expected = (id)objc2_unwrap(expected_target_obj);
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      Obc2AppKitViewState *st = obc2_view_state_get(v);
      if (st != nil) {
        if (is_resign) {
          if (expected == nil || st->resignFirstResponderTarget == expected) {
            [st->resignFirstResponderTarget release];
            st->resignFirstResponderTarget = nil;
            st->resignFirstResponderAction = NULL;
          }
        } else {
          if (expected == nil || st->becomeFirstResponderTarget == expected) {
            [st->becomeFirstResponderTarget release];
            st->becomeFirstResponderTarget = nil;
            st->becomeFirstResponderAction = NULL;
          }
        }
      }
      ok = 1;
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

MOONBIT_FFI_EXPORT void *objc2_appkit_search_field_new_overlay(void) {
  id sf = nil;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      Class sub = obc2_view_overlay_class_for_base([NSSearchField class]);
      if (sub != Nil) {
        sf = [[sub alloc] initWithFrame:NSZeroRect];
      }
    } @catch (id e) {
      objc2_catch_store(e);
      sf = nil;
    }
  }
  return objc2_wrap_returned((void *)sf, OBJC2_FAMILY_NEW);
}

/* -------------------------------------------------------------------------- */
/* Menu of the Dock icon                                                      */
/* -------------------------------------------------------------------------- */

@interface Obc2DockMenuDelegate : NSObject <NSApplicationDelegate>
@end
@implementation Obc2DockMenuDelegate
@end

static NSMenu *obc2_dock_menu;
static Obc2DockMenuDelegate *obc2_dock_menu_delegate;

static NSMenu *obc2_application_dock_menu(id self, SEL _cmd,
                                          NSApplication *sender) {
  (void)self;
  (void)_cmd;
  (void)sender;
  return obc2_dock_menu;
}

/* The Dock asks the application's delegate for the menu. Whoever made that
 * delegate keeps it: its class only learns to answer this one question, and
 * not when it answers it already. An application without one gets one. */
MOONBIT_FFI_EXPORT int32_t objc2_appkit_set_dock_menu(void *menu) {
  NSMenu *m = (NSMenu *)objc2_unwrap(menu);
  int32_t ok = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    @try {
      NSApplication *app = [NSApplication sharedApplication];
      id<NSApplicationDelegate> d = [app delegate];
      if (d == nil && m != nil) {
        if (obc2_dock_menu_delegate == nil) {
          obc2_dock_menu_delegate = [[Obc2DockMenuDelegate alloc] init];
        }
        d = obc2_dock_menu_delegate;
        [app setDelegate:d];
      }
      SEL sel = @selector(applicationDockMenu:);
      if (d != nil && ![d respondsToSelector:sel]) {
        class_addMethod(object_getClass(d), sel,
                        (IMP)obc2_application_dock_menu, "@@:@");
      }
      ok = d == nil || class_getMethodImplementation(object_getClass(d), sel) ==
                           (IMP)obc2_application_dock_menu;
      if (ok && m != obc2_dock_menu) {
        [m retain];
        [obc2_dock_menu release];
        obc2_dock_menu = m;
      }
    } @catch (id e) {
      objc2_catch_store(e);
      ok = 0;
    }
  }
  return ok;
}

#else

MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_transform3d(void *view,
                                                             double *m16) {
  (void)view;
  (void)m16;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_get_transform3d(void *view,
                                                             double *out16) {
  (void)view;
  if (out16 != NULL && Moonbit_array_length(out16) >= 16) {
    for (int i = 0; i < 16; i++) {
      out16[i] = (i % 5 == 0) ? 1.0 : 0.0;
    }
  }
  return 0;
}
MOONBIT_FFI_EXPORT void objc2_appkit_view_convert_layer_point(void *view,
                                                              void *from_view,
                                                              double px,
                                                              double py,
                                                              double *out2) {
  (void)view;
  (void)from_view;
  if (out2 != NULL && Moonbit_array_length(out2) >= 2) {
    out2[0] = px;
    out2[1] = py;
  }
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_pointer_events(void *view,
                                                                int32_t mode) {
  (void)view;
  (void)mode;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_get_pointer_events(void *view) {
  (void)view;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_cursor(void *view,
                                                        void *cursor_obj) {
  (void)view;
  (void)cursor_obj;
  return 0;
}
MOONBIT_FFI_EXPORT void *objc2_appkit_view_get_cursor(void *view) {
  (void)view;
  return (void *)0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_first_mouse(void *view,
                                                             int32_t mode) {
  (void)view;
  (void)mode;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_get_first_mouse(void *view) {
  (void)view;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t
objc2_appkit_view_set_accepts_first_responder(void *view, int32_t mode) {
  (void)view;
  (void)mode;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t
objc2_appkit_view_set_needs_panel_to_become_key(void *view, int32_t mode) {
  (void)view;
  (void)mode;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t
objc2_appkit_view_set_can_become_key_view(void *view, int32_t mode) {
  (void)view;
  (void)mode;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_focus_ring_radius(
    void *view, int32_t enabled, double radius) {
  (void)view;
  (void)enabled;
  (void)radius;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_set_responder_hook(
    void *view, int32_t is_resign, void *target_obj, void *sel_raw) {
  (void)view;
  (void)is_resign;
  (void)target_obj;
  (void)sel_raw;
  return 0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_view_clear_responder_hook(
    void *view, int32_t is_resign, void *expected_target_obj) {
  (void)view;
  (void)is_resign;
  (void)expected_target_obj;
  return 0;
}
MOONBIT_FFI_EXPORT void *objc2_appkit_search_field_new_overlay(void) {
  return (void *)0;
}
MOONBIT_FFI_EXPORT int32_t objc2_appkit_set_dock_menu(void *menu) {
  (void)menu;
  return 0;
}

#endif
/*
 * Internal declarations shared between appkit_view_overlay.m and
 * appkit_static_text.m. MRC (no ARC).
 */
#ifndef OBJC2_APPKIT_VIEW_OVERLAY_H
#define OBJC2_APPKIT_VIEW_OVERLAY_H

#include <TargetConditionals.h>
#include <stdint.h>

#if TARGET_OS_OSX && defined(__OBJC__)
#import <AppKit/AppKit.h>

/* 4-mode pointerEvents matching CSS / React Native semantics. */
enum {
  OBC2_POINTER_EVENTS_AUTO = 0,
  OBC2_POINTER_EVENTS_NONE = 1,
  OBC2_POINTER_EVENTS_BOX_NONE = 2,
  OBC2_POINTER_EVENTS_BOX_ONLY = 3,
};

/* acceptsFirstMouse: mode. */
enum {
  OBC2_FIRST_MOUSE_INHERIT = 0,
  OBC2_FIRST_MOUSE_ACCEPT = 1,
  OBC2_FIRST_MOUSE_REJECT = 2,
  OBC2_FIRST_MOUSE_PROPAGATE = 3,
};

/* Defined in appkit_static_text.m / appkit_container_view.m; recognized without isa-swapping. */
BOOL obc2_view_overlay_is_static_text_class(Class cls);
BOOL obc2_view_overlay_is_container_class(Class cls);

void obc2_container_mark_has_overlay_state(NSView *v);
void obc2_container_set_first_mouse(NSView *v, int32_t mode);
int32_t obc2_container_get_first_mouse(NSView *v);
void obc2_container_set_pointer_events(NSView *v, int32_t mode);
int32_t obc2_container_get_pointer_events(NSView *v);
void obc2_container_set_cursor(NSView *v, NSCursor *cursor);
NSCursor *obc2_container_get_cursor(NSView *v);

BOOL obc2_view_overlay_collapses_layer_axis(CALayer *layer);
BOOL obc2_view_overlay_invert_point(NSView *v, NSPoint superPoint,
                                    NSPoint *out_point);

/* Shared overlay hooks called by both dynamic overlay subclasses and
 * Obc2AppKitStaticTextView. */
BOOL obc2_view_overlay_has_transform(NSView *v);
BOOL obc2_view_overlay_begin_geometry_update(NSView *v);
void obc2_view_overlay_end_geometry_update(NSView *v);
void obc2_view_overlay_reapply_transform(NSView *v);
void obc2_view_overlay_on_moved_to_window(NSView *v);
NSView *obc2_view_overlay_hit_test(NSView *v, NSPoint point, BOOL *handled_out);
void obc2_view_overlay_apply_cursor_rects(NSView *v);
int32_t obc2_view_overlay_first_mouse_override(NSView *v, NSEvent *event,
                                               BOOL default_propagate);
int32_t obc2_view_overlay_accepts_first_responder_override(NSView *v);
int32_t obc2_view_overlay_needs_panel_override(NSView *v);
int32_t obc2_view_overlay_can_become_key_view_override(NSView *v);
void obc2_view_overlay_notify_become_first_responder(NSView *v);
void obc2_view_overlay_notify_resign_first_responder(NSView *v);
BOOL obc2_view_overlay_focus_ring_mask_bounds(NSView *v, NSRect *out_bounds);
BOOL obc2_view_overlay_draw_focus_ring_mask(NSView *v);

#endif /* TARGET_OS_OSX && defined(__OBJC__) */
#endif /* OBJC2_APPKIT_VIEW_OVERLAY_H */

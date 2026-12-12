///|
/// - **Overlay**: raii-async
///
/// Ergonomic standard `NSCursor` helpers and `NSView` cursor-rect assignment.

///|
/// Standard macOS pointer cursor styles backed by `NSCursor`.
#derive(Eq, Debug)
pub(all) enum CursorStyle {
  Arrow
  PointingHand
  IBeam
  Crosshair
  ResizeLeftRight
  ResizeUpDown
  OpenHand
  ClosedHand
  OperationNotAllowed
  ZoomIn
  ZoomOut
  Invisible
}

///|
pub extend CursorStyle with Eq::{equal, not_equal}

///|
pub extend CursorStyle with @debug.Debug::{to_repr}

///|
pub impl Show for CursorStyle with fn output(self, logger) {
  let name = match self {
    Arrow => "Arrow"
    PointingHand => "PointingHand"
    IBeam => "IBeam"
    Crosshair => "Crosshair"
    ResizeLeftRight => "ResizeLeftRight"
    ResizeUpDown => "ResizeUpDown"
    OpenHand => "OpenHand"
    ClosedHand => "ClosedHand"
    OperationNotAllowed => "OperationNotAllowed"
    ZoomIn => "ZoomIn"
    ZoomOut => "ZoomOut"
    Invisible => "Invisible"
  }
  logger.write_string(name)
}

///|
pub extend CursorStyle with Show::{output, to_string}

///|
/// Resolve this `CursorStyle` to its standard shared `NSCursor` instance.
pub fn CursorStyle::to_nscursor(self : CursorStyle) -> NSCursor {
  match self {
    Arrow => NSCursor::arrow_cursor()
    PointingHand => NSCursor::pointing_hand_cursor()
    IBeam => NSCursor::i_beam_cursor()
    Crosshair => NSCursor::crosshair_cursor()
    ResizeLeftRight => NSCursor::resize_left_right_cursor()
    ResizeUpDown => NSCursor::resize_up_down_cursor()
    OpenHand => NSCursor::open_hand_cursor()
    ClosedHand => NSCursor::closed_hand_cursor()
    OperationNotAllowed => NSCursor::operation_not_allowed_cursor()
    ZoomIn => NSCursor::zoom_in()
    ZoomOut => NSCursor::zoom_out()
    Invisible => NSCursor::invisible()
  }
}

///|
/// Make this `CursorStyle` the current `NSCursor` (`-[NSCursor set]`).
pub fn CursorStyle::set(self : CursorStyle) -> Unit {
  self.to_nscursor().set()
}

///|
/// Return the standard `NSCursor` for `style`.
pub fn NSCursor::from_style(style : CursorStyle) -> NSCursor {
  style.to_nscursor()
}

///|
/// Standard arrow cursor (`+[NSCursor arrowCursor]`).
pub fn NSCursor::arrow() -> NSCursor {
  NSCursor::arrow_cursor()
}

///|
/// Standard pointing-hand link cursor (`+[NSCursor pointingHandCursor]`).
pub fn NSCursor::pointing_hand() -> NSCursor {
  NSCursor::pointing_hand_cursor()
}

///|
/// Standard text I-beam cursor (`+[NSCursor IBeamCursor]`).
pub fn NSCursor::ibeam() -> NSCursor {
  NSCursor::i_beam_cursor()
}

///|
/// Standard crosshair cursor (`+[NSCursor crosshairCursor]`).
pub fn NSCursor::crosshair() -> NSCursor {
  NSCursor::crosshair_cursor()
}

///|
/// Standard horizontal resize cursor (`+[NSCursor resizeLeftRightCursor]`).
pub fn NSCursor::resize_left_right() -> NSCursor {
  NSCursor::resize_left_right_cursor()
}

///|
/// Standard vertical resize cursor (`+[NSCursor resizeUpDownCursor]`).
pub fn NSCursor::resize_up_down() -> NSCursor {
  NSCursor::resize_up_down_cursor()
}

///|
/// Standard open-hand grab cursor (`+[NSCursor openHandCursor]`).
pub fn NSCursor::open_hand() -> NSCursor {
  NSCursor::open_hand_cursor()
}

///|
/// Standard closed-hand grabbing cursor (`+[NSCursor closedHandCursor]`).
pub fn NSCursor::closed_hand() -> NSCursor {
  NSCursor::closed_hand_cursor()
}

///|
/// Standard operation-not-allowed cursor (`+[NSCursor operationNotAllowedCursor]`).
pub fn NSCursor::operation_not_allowed() -> NSCursor {
  NSCursor::operation_not_allowed_cursor()
}

///|
/// Register `cursor` as `self`'s per-view cursor via `-resetCursorRects` and
/// invalidate cursor rects on `self.window()` (`invalidateCursorRectsForView:`),
/// so AppKit preserves the cursor across window resizes, scrolling, and layout
/// passes.
pub fn NSView::set_cursor(self : NSView, cursor : NSCursor) -> Unit {
  view_overlay_set_cursor(self, cursor)
}

///|
/// Register the standard `NSCursor` for `style` on `self` via
/// `-resetCursorRects` + `invalidateCursorRectsForView:`.
pub fn NSView::set_cursor_style(self : NSView, style : CursorStyle) -> Unit {
  self.set_cursor(style.to_nscursor())
}

///|
/// Clear `self`'s stored per-view cursor, discard cursor rects, and invalidate
/// cursor rects on `self.window()`.
pub fn NSView::clear_cursor(self : NSView) -> Unit {
  view_overlay_clear_cursor(self)
}

///|
/// Return the per-view `NSCursor` currently registered via `NSView::set_cursor`,
/// if any.
pub fn NSView::cursor(self : NSView) -> NSCursor? {
  view_overlay_get_cursor(self)
}

///|
let cached_invisible_cursor : Ref[NSCursor?] = { val: None, }

///|
/// A 1×1 transparent `NSCursor` (`NSCursor::invisible()`), cached per process.
pub fn NSCursor::invisible() -> NSCursor {
  match cached_invisible_cursor.val {
    Some(c) => c
    None => {
      let img = NSImage::alloc().init_with_size(
        @CoreFoundation.CGSize::new(1.0, 1.0),
      )
      let cur = NSCursor::alloc().init_with_image(
        img,
        hot_spot=@CoreFoundation.CGPoint::new(0.0, 0.0),
      )
      cached_invisible_cursor.val = Some(cur)
      cur
    }
  }
}

///|
/// Zoom-in cursor (`+[NSCursor zoomInCursor]` on macOS 15+, falling back to `arrowCursor`).
pub fn NSCursor::zoom_in() -> NSCursor {
  if NSCursor::zoom_in_cursor_available() {
    try NSCursor::zoom_in_cursor() catch {
      _ => NSCursor::arrow_cursor()
    } noraise {
      c => c
    }
  } else {
    NSCursor::arrow_cursor()
  }
}

///|
/// Zoom-out cursor (`+[NSCursor zoomOutCursor]` on macOS 15+, falling back to `arrowCursor`).
pub fn NSCursor::zoom_out() -> NSCursor {
  if NSCursor::zoom_out_cursor_available() {
    try NSCursor::zoom_out_cursor() catch {
      _ => NSCursor::arrow_cursor()
    } noraise {
      c => c
    }
  } else {
    NSCursor::arrow_cursor()
  }
}

///|
/// NW–SE diagonal resize cursor (`+[NSCursor frameResizeCursorFromPosition:inDirections:]` on macOS 15+, falling back to `openHandCursor`).
pub fn NSCursor::frame_resize_nwse() -> NSCursor {
  if NSCursor::frame_resize_cursor_from_position_available() {
    try
      NSCursor::frame_resize_cursor_from_position(
        NSCursorFrameResizePosition::top_left(),
        in_directions=NSCursorFrameResizeDirections::all(),
      )
    catch {
      _ => NSCursor::open_hand_cursor()
    } noraise {
      c => c
    }
  } else {
    NSCursor::open_hand_cursor()
  }
}

///|
/// NE–SW diagonal resize cursor (`+[NSCursor frameResizeCursorFromPosition:inDirections:]` on macOS 15+, falling back to `openHandCursor`).
pub fn NSCursor::frame_resize_nesw() -> NSCursor {
  if NSCursor::frame_resize_cursor_from_position_available() {
    try
      NSCursor::frame_resize_cursor_from_position(
        NSCursorFrameResizePosition::top_right(),
        in_directions=NSCursorFrameResizeDirections::all(),
      )
    catch {
      _ => NSCursor::open_hand_cursor()
    } noraise {
      c => c
    }
  } else {
    NSCursor::open_hand_cursor()
  }
}

///|
/// Install a local `NSEvent` monitor (`+[NSEvent addLocalMonitorForEventsMatchingMask:handler:]`)
/// and return an idempotent `@Objc2Runtime.Subscription` whose `cancel()` calls `removeMonitor:`.
pub fn NSEvent::on_local_events(
  mask : @Objc2Runtime.Bitflags[NSEventMask],
  handler : (NSEvent) -> NSEvent?,
) -> @Objc2Runtime.Subscription {
  match NSEvent::add_local_monitor_for_events_matching_mask(mask, handler~) {
    None => @Objc2Runtime.Subscription::empty()
    Some(tok) => {
      let slot : Ref[@Foundation.NSObject?] = { val: Some(tok), }
      @Objc2Runtime.Subscription::with_active(
        fn() {
          match slot.val {
            Some(t) => {
              slot.val = None
              NSEvent::remove_monitor(t)
            }
            None => ()
          }
        },
        fn() { slot.val is Some(_) },
      )
    }
  }
}

///|
/// Install a global `NSEvent` monitor (`+[NSEvent addGlobalMonitorForEventsMatchingMask:handler:]`)
/// and return an idempotent `@Objc2Runtime.Subscription` whose `cancel()` calls `removeMonitor:`.
pub fn NSEvent::on_global_events(
  mask : @Objc2Runtime.Bitflags[NSEventMask],
  handler : (NSEvent) -> Unit,
) -> @Objc2Runtime.Subscription {
  match NSEvent::add_global_monitor_for_events_matching_mask(mask, handler~) {
    None => @Objc2Runtime.Subscription::empty()
    Some(tok) => {
      let slot : Ref[@Foundation.NSObject?] = { val: Some(tok), }
      @Objc2Runtime.Subscription::with_active(
        fn() {
          match slot.val {
            Some(t) => {
              slot.val = None
              NSEvent::remove_monitor(t)
            }
            None => ()
          }
        },
        fn() { slot.val is Some(_) },
      )
    }
  }
}

///|
priv struct TrackingOwnerState {
  token : Int64
  mut active : Bool
  weak_view : @Objc2Runtime.WeakRef[NSView]
  mut area : NSTrackingArea?
  mut on_moved : ((NSEvent) -> Unit)?
  mut on_entered : ((NSEvent) -> Unit)?
  mut on_exited : ((NSEvent) -> Unit)?
  mut on_cursor_update : ((NSEvent) -> Unit)?
  occlusion_guard : Bool
}

///|
let tracking_owner_class : Ref[@Objc2Runtime.Class?] = { val: None, }

///|
let tracking_owners : Map[Int64, TrackingOwnerState] = Map([])

///|
let tracking_owner_next_token : Ref[Int64] = { val: 1L, }

///|
fn deactivate_tracking_owner(addr : Int64, state : TrackingOwnerState) -> Unit {
  match tracking_owners.get(addr) {
    Some(cur) if cur.token == state.token => tracking_owners.remove(addr)
    _ => ()
  }
  if state.active {
    state.active = false
    match (state.weak_view.get(), state.area) {
      (Some(v), Some(a)) => v.remove_tracking_area(a)
      _ => ()
    }
    state.area = None
    state.on_moved = None
    state.on_entered = None
    state.on_exited = None
    state.on_cursor_update = None
  }
}

///|
fn tracking_owner_shared_class() -> @Objc2Runtime.Class? {
  match tracking_owner_class.val {
    Some(c) => Some(c)
    None => {
      let ns_object_cls = match @Foundation.NSObject::static_class() {
        Some(c) => c
        None => return None
      }
      let sel_mouse_moved = @Objc2Runtime.sel_register(b"mouseMoved:")
      let sel_mouse_entered = @Objc2Runtime.sel_register(b"mouseEntered:")
      let sel_mouse_exited = @Objc2Runtime.sel_register(b"mouseExited:")
      let sel_cursor_update = @Objc2Runtime.sel_register(b"cursorUpdate:")
      let base_decl = @Objc2Runtime.ClassDecl::deriving(
        "Obc2TrackingOwner_\{@Objc2Runtime.image_id()}",
        Some(ns_object_cls),
      )
      let decl = base_decl.with_methods(fn(m) {
        m
        .add_void_id("mouseMoved:", fn(me, ev_opt) {
          match tracking_owners.get(me.raw_ptr().addr()) {
            Some(st) if st.active =>
              match (st.on_moved, ev_opt) {
                (Some(cb), Some(o)) => cb(NSEvent::from_object(o))
                _ => ()
              }
            _ => ()
          }
        })
        .add_void_id("mouseEntered:", fn(me, ev_opt) {
          match tracking_owners.get(me.raw_ptr().addr()) {
            Some(st) if st.active =>
              match (st.on_entered, ev_opt) {
                (Some(cb), Some(o)) => {
                  let ev = NSEvent::from_object(o)
                  if st.occlusion_guard {
                    match st.weak_view.get() {
                      Some(v) =>
                        if v.is_hit_at_window_point(ev.location_in_window()) {
                          cb(ev)
                        }
                      None => ()
                    }
                  } else {
                    cb(ev)
                  }
                }
                _ => ()
              }
            _ => ()
          }
        })
        .add_void_id("mouseExited:", fn(me, ev_opt) {
          match tracking_owners.get(me.raw_ptr().addr()) {
            Some(st) if st.active =>
              match (st.on_exited, ev_opt) {
                (Some(cb), Some(o)) => cb(NSEvent::from_object(o))
                _ => ()
              }
            _ => ()
          }
        })
        .add_void_id("cursorUpdate:", fn(me, ev_opt) {
          match tracking_owners.get(me.raw_ptr().addr()) {
            Some(st) if st.active =>
              match (st.on_cursor_update, ev_opt) {
                (Some(cb), Some(o)) => cb(NSEvent::from_object(o))
                _ => ()
              }
            _ => ()
          }
        })
        .add_invocation("respondsToSelector:", b"B@::", fn(me, inv) {
          let sel = inv.arg_sel(0)
          let ans = if sel == sel_mouse_moved {
            match tracking_owners.get(me.raw_ptr().addr()) {
              Some(st) if st.active => st.on_moved is Some(_)
              _ => false
            }
          } else if sel == sel_mouse_entered {
            match tracking_owners.get(me.raw_ptr().addr()) {
              Some(st) if st.active => st.on_entered is Some(_)
              _ => false
            }
          } else if sel == sel_mouse_exited {
            match tracking_owners.get(me.raw_ptr().addr()) {
              Some(st) if st.active => st.on_exited is Some(_)
              _ => false
            }
          } else if sel == sel_cursor_update {
            match tracking_owners.get(me.raw_ptr().addr()) {
              Some(st) if st.active => st.on_cursor_update is Some(_)
              _ => false
            }
          } else {
            base_decl.call_super_bool_sel(me, "respondsToSelector:", sel)
          }
          inv.set_return_bool(ans)
        })
      })
      let cls = decl.register()
      tracking_owner_class.val = cls
      cls
    }
  }
}

///|
/// Attach an `NSTrackingArea` to `self` with a MoonBit-owned owner object
/// handling `mouseMoved:`, `mouseEntered:`, `mouseExited:`, and `cursorUpdate:`.
///
/// When `options` is omitted, only the tracking flags required by the provided
/// callbacks are enabled (`mouse_moved()` only when `on_moved` is `Some`,
/// `mouse_entered_and_exited()` only when `on_entered` or `on_exited` is `Some`,
/// and `cursor_update()` only when `on_cursor_update` is `Some`), combined with
/// `active_always() | in_visible_rect()`.
///
/// When `occlusion_guard` is `true`, `mouseEntered:` checks
/// `self.is_hit_at_window_point(ev.location_in_window())` before invoking
/// `on_entered`, preventing occluded views beneath overlays/popovers from
/// receiving spurious hover-enter callbacks.
///
/// Returns an idempotent `@Objc2Runtime.Subscription` whose `cancel()` removes
/// the tracking area from `self` (safely via `WeakRef`).
pub fn NSView::on_mouse_tracking(
  self : NSView,
  on_moved? : (NSEvent) -> Unit,
  on_entered? : (NSEvent) -> Unit,
  on_exited? : (NSEvent) -> Unit,
  on_cursor_update? : (NSEvent) -> Unit,
  options? : @Objc2Runtime.Bitflags[NSTrackingAreaOptions],
  occlusion_guard~ : Bool = false,
) -> @Objc2Runtime.Subscription {
  let weak_view = @Objc2Runtime.WeakRef::new(self)
  let owner_obj = match
    tracking_owner_shared_class().bind(@Objc2Runtime.class_new_plain) {
    Some(o) => @Foundation.NSObject::from_object(o)
    None => return @Objc2Runtime.Subscription::empty()
  }
  let addr = owner_obj.as_object().raw_ptr().addr()
  let token = tracking_owner_next_token.val
  tracking_owner_next_token.val = token + 1L
  let state : TrackingOwnerState = {
    token,
    active: true,
    weak_view,
    area: None,
    on_moved,
    on_entered,
    on_exited,
    on_cursor_update,
    occlusion_guard,
  }
  tracking_owners.set(addr, state)
  let dealloc_sub = @Objc2Runtime.on_dealloc(owner_obj.as_object(), fn() {
    deactivate_tracking_owner(addr, state)
  })
  let opts = match options {
    Some(o) => o
    None => {
      let mut flags = NSTrackingAreaOptions::active_always() |
        NSTrackingAreaOptions::in_visible_rect()
      let mut has_event_type = false
      if on_moved is Some(_) {
        flags = flags | NSTrackingAreaOptions::mouse_moved()
        has_event_type = true
      }
      if on_entered is Some(_) || on_exited is Some(_) {
        flags = flags | NSTrackingAreaOptions::mouse_entered_and_exited()
        has_event_type = true
      }
      if on_cursor_update is Some(_) {
        flags = flags | NSTrackingAreaOptions::cursor_update()
        has_event_type = true
      }
      if !has_event_type {
        flags = flags | NSTrackingAreaOptions::mouse_entered_and_exited()
      }
      flags
    }
  }
  let area = NSTrackingArea::alloc().init_with_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 0.0, 0.0),
    options=opts,
    owner=owner_obj,
  )
  state.area = Some(area)
  self.add_tracking_area(area)
  let owner_slot : Ref[@Foundation.NSObject?] = { val: Some(owner_obj), }
  @Objc2Runtime.Subscription::with_active(
    fn() {
      if state.active {
        deactivate_tracking_owner(addr, state)
        dealloc_sub.cancel()
        owner_slot.val = None
      }
    },
    fn() { state.active },
  )
}

///|
/// - **Overlay**: higher-order
///
/// Opt-in per-view AppKit overlay primitives: `CALayer` transform retention
/// across `updateLayer` / `setFrame:` / `displayIfNeeded`, layer-space
/// `hitTest:` and coordinate conversion, 4-mode `PointerEvents`,
/// `acceptsFirstMouse:` superview propagation, per-view `resetCursorRects`,
/// immediate responder focus hooks, field-editor-safe focus/blur helpers, and
/// rounded-corner focus ring masks.

///|
/// Controls how an `NSView` participates in AppKit hit-testing
/// (`-[NSView hitTest:]`), matching CSS / React Native `pointerEvents` modes.
#derive(Eq, Debug)
pub(all) enum PointerEvents {
  /// Normal hit-testing: both the view and its subviews can be hit (`0`).
  Auto
  /// Neither the view nor its subviews can be hit (`1`).
  None_
  /// The view itself cannot be hit, while its subviews can (`2`).
  BoxNone
  /// The view can be hit, while its subviews are skipped (`3`).
  BoxOnly
}

///|
pub extend PointerEvents with Eq::{equal, not_equal}

///|
pub extend PointerEvents with @debug.Debug::{to_repr}

///|
pub impl Show for PointerEvents with fn output(self, logger) {
  let name = match self {
    Auto => "Auto"
    None_ => "None_"
    BoxNone => "BoxNone"
    BoxOnly => "BoxOnly"
  }
  logger.write_string(name)
}

///|
pub extend PointerEvents with Show::{output, to_string}

///|
/// Convert `PointerEvents` to its canonical integer code (`0=Auto`, `1=None_`,
/// `2=BoxNone`, `3=BoxOnly`).
pub fn PointerEvents::to_code(self : PointerEvents) -> Int32 {
  match self {
    Auto => 0
    None_ => 1
    BoxNone => 2
    BoxOnly => 3
  }
}

///|
/// Decode a canonical integer code (`0=Auto`, `1=None_`, `2=BoxNone`,
/// `3=BoxOnly`; unknown values default to `Auto`).
pub fn PointerEvents::from_code(code : Int32) -> PointerEvents {
  match code {
    1 => None_
    2 => BoxNone
    3 => BoxOnly
    _ => Auto
  }
}

///|
/// Controls how an `NSView` answers `-[NSView acceptsFirstMouse:]` when
/// clicked in an inactive window.
#derive(Eq, Debug)
pub(all) enum FirstMouseBehavior {
  /// Defer to the view's superclass `acceptsFirstMouse:` implementation (`0`).
  Inherit
  /// Always accept the first click (`YES`, `1`).
  Accept
  /// Never accept the first click (`NO`, `2`).
  Reject
  /// Propagate up `self.superview` (`[self.superview acceptsFirstMouse:ev]`,
  /// returning `NO` when detached, `3`).
  PropagateToSuperview
}

///|
pub extend FirstMouseBehavior with Eq::{equal, not_equal}

///|
pub extend FirstMouseBehavior with @debug.Debug::{to_repr}

///|
pub impl Show for FirstMouseBehavior with fn output(self, logger) {
  let name = match self {
    Inherit => "Inherit"
    Accept => "Accept"
    Reject => "Reject"
    PropagateToSuperview => "PropagateToSuperview"
  }
  logger.write_string(name)
}

///|
pub extend FirstMouseBehavior with Show::{output, to_string}

///|
/// Convert `FirstMouseBehavior` to its canonical integer code (`0=Inherit`,
/// `1=Accept`, `2=Reject`, `3=PropagateToSuperview`).
pub fn FirstMouseBehavior::to_code(self : FirstMouseBehavior) -> Int32 {
  match self {
    Inherit => 0
    Accept => 1
    Reject => 2
    PropagateToSuperview => 3
  }
}

///|
/// Decode a canonical `FirstMouseBehavior` integer code (unknown values default
/// to `Inherit`).
pub fn FirstMouseBehavior::from_code(code : Int32) -> FirstMouseBehavior {
  match code {
    1 => Accept
    2 => Reject
    3 => PropagateToSuperview
    _ => Inherit
  }
}

///|
#borrow(view, m16)
extern "C" fn objc2_appkit_view_set_transform3d(
  view : @Objc2Runtime.Object,
  m16 : FixedArray[Double],
) -> Int32 = "objc2_appkit_view_set_transform3d"

///|
#borrow(view, out16)
extern "C" fn objc2_appkit_view_get_transform3d(
  view : @Objc2Runtime.Object,
  out16 : FixedArray[Double],
) -> Int32 = "objc2_appkit_view_get_transform3d"

///|
#borrow(view, from_view, out2)
extern "C" fn objc2_appkit_view_convert_layer_point(
  view : @Objc2Runtime.Object,
  from_view : @Objc2Runtime.NullableObject,
  px : Double,
  py : Double,
  out2 : FixedArray[Double],
) -> Unit = "objc2_appkit_view_convert_layer_point"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_set_pointer_events(
  view : @Objc2Runtime.Object,
  mode : Int32,
) -> Int32 = "objc2_appkit_view_set_pointer_events"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_get_pointer_events(
  view : @Objc2Runtime.Object,
) -> Int32 = "objc2_appkit_view_get_pointer_events"

///|
#borrow(view, cursor_obj)
extern "C" fn objc2_appkit_view_set_cursor(
  view : @Objc2Runtime.Object,
  cursor_obj : @Objc2Runtime.NullableObject,
) -> Int32 = "objc2_appkit_view_set_cursor"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_get_cursor(
  view : @Objc2Runtime.Object,
) -> @Objc2Runtime.NullableObject = "objc2_appkit_view_get_cursor"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_set_first_mouse(
  view : @Objc2Runtime.Object,
  mode : Int32,
) -> Int32 = "objc2_appkit_view_set_first_mouse"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_get_first_mouse(
  view : @Objc2Runtime.Object,
) -> Int32 = "objc2_appkit_view_get_first_mouse"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_set_accepts_first_responder(
  view : @Objc2Runtime.Object,
  mode : Int32,
) -> Int32 = "objc2_appkit_view_set_accepts_first_responder"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_set_needs_panel_to_become_key(
  view : @Objc2Runtime.Object,
  mode : Int32,
) -> Int32 = "objc2_appkit_view_set_needs_panel_to_become_key"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_set_can_become_key_view(
  view : @Objc2Runtime.Object,
  mode : Int32,
) -> Int32 = "objc2_appkit_view_set_can_become_key_view"

///|
#borrow(view)
extern "C" fn objc2_appkit_view_set_focus_ring_radius(
  view : @Objc2Runtime.Object,
  enabled : Int32,
  radius : Double,
) -> Int32 = "objc2_appkit_view_set_focus_ring_radius"

///|
#borrow(view, target, sel)
extern "C" fn objc2_appkit_view_set_responder_hook(
  view : @Objc2Runtime.Object,
  is_resign : Int32,
  target : @Objc2Runtime.NullableObject,
  sel : @Objc2Runtime.Sel,
) -> Int32 = "objc2_appkit_view_set_responder_hook"

///|
#borrow(view, expected_target)
extern "C" fn objc2_appkit_view_clear_responder_hook(
  view : @Objc2Runtime.Object,
  is_resign : Int32,
  expected_target : @Objc2Runtime.NullableObject,
) -> Int32 = "objc2_appkit_view_clear_responder_hook"

///|
#borrow(o)
extern "C" fn objc2_appkit_view_overlay_nullable(
  o : @Objc2Runtime.Object,
) -> @Objc2Runtime.NullableObject = "objc2_clone_gc_handle"

///|
fn transform3d_to_array16(t : @QuartzCore.CATransform3D) -> FixedArray[Double] {
  [
    t.m11,
    t.m12,
    t.m13,
    t.m14,
    t.m21,
    t.m22,
    t.m23,
    t.m24,
    t.m31,
    t.m32,
    t.m33,
    t.m34,
    t.m41,
    t.m42,
    t.m43,
    t.m44,
  ]
}

///|
fn affine_to_array16(
  m : @CoreFoundation.CGAffineTransform,
) -> FixedArray[Double] {
  [
    m.a,
    m.b,
    0.0,
    0.0,
    m.c,
    m.d,
    0.0,
    0.0,
    0.0,
    0.0,
    1.0,
    0.0,
    m.tx,
    m.ty,
    0.0,
    1.0,
  ]
}

///|
/// Set a retained `CATransform3D` on `self.layer` (enabling `wantsLayer = true`
/// when non-identity). The transform is automatically re-applied across AppKit
/// `updateLayer`, `layout`, `displayIfNeeded`, and `setFrame:` cycles, and
/// `hitTest:` converts points through `CALayer` space with a singular /
/// `scale:0` axis-collapse guard.
///
/// Passing `CATransform3D::identity()` clears the retained transform. Returns
/// `false` if any component is non-finite (`NaN`/`Inf`) or if the view cannot
/// install the overlay (for example, an already KVO-swizzled view).
pub fn NSView::set_layer_transform_3d(
  self : NSView,
  transform : @QuartzCore.CATransform3D,
) -> Bool {
  objc2_appkit_view_set_transform3d(
    self.as_object(),
    transform3d_to_array16(transform),
  ) !=
  0
}

///|
/// Set a retained 2D `CGAffineTransform` on `self.layer` (enabling
/// `wantsLayer = true` when non-identity). The transform is automatically
/// re-applied across `updateLayer`, `layout`, `displayIfNeeded`, and
/// `setFrame:`, and `hitTest:` converts points through `CALayer` space with a
/// singular / `scale:0` axis-collapse guard.
///
/// Passing `CGAffineTransform::identity()` clears the retained transform.
/// Returns `false` if any component is non-finite or the view cannot install
/// the overlay.
pub fn NSView::set_layer_affine_transform(
  self : NSView,
  transform : @CoreFoundation.CGAffineTransform,
) -> Bool {
  objc2_appkit_view_set_transform3d(
    self.as_object(),
    affine_to_array16(transform),
  ) !=
  0
}

///|
/// Clear any retained layer transform on `self` and reset `self.layer.transform`
/// to `CATransform3D::identity()` without implicit animation.
pub fn NSView::clear_layer_transform(self : NSView) -> Unit {
  ignore(self.set_layer_transform_3d(@QuartzCore.CATransform3D::identity()))
}

///|
/// Return `true` when `self` has a non-identity retained layer transform.
pub fn NSView::has_retained_layer_transform(self : NSView) -> Bool {
  let out : FixedArray[Double] = FixedArray::make(16, 0.0)
  objc2_appkit_view_get_transform3d(self.as_object(), out) != 0
}

///|
/// Read the retained `CATransform3D` stored on `self` (or
/// `CATransform3D::identity()` when none is set).
pub fn NSView::layer_transform_3d(self : NSView) -> @QuartzCore.CATransform3D {
  let out : FixedArray[Double] = FixedArray::make(16, 0.0)
  ignore(objc2_appkit_view_get_transform3d(self.as_object(), out))
  {
    m11: out[0],
    m12: out[1],
    m13: out[2],
    m14: out[3],
    m21: out[4],
    m22: out[5],
    m23: out[6],
    m24: out[7],
    m31: out[8],
    m32: out[9],
    m33: out[10],
    m34: out[11],
    m41: out[12],
    m42: out[13],
    m43: out[14],
    m44: out[15],
  }
}

///|
/// Read the 2D affine projection of the retained layer transform stored on
/// `self` (or `CGAffineTransform::identity()` when none is set).
pub fn NSView::layer_affine_transform(
  self : NSView,
) -> @CoreFoundation.CGAffineTransform {
  let t = self.layer_transform_3d()
  { a: t.m11, b: t.m12, c: t.m21, d: t.m22, tx: t.m41, ty: t.m42, }
}

///|
/// Convert `point` from `view` (or window coordinates when `view` is omitted,
/// matching `NSView::convert_point_from_view`) into `self`'s local coordinates
/// through `CALayer::convertPoint:fromLayer:`, honoring `CALayer.transform`
/// along the view hierarchy.
pub fn NSView::convert_layer_point_from_view(
  self : NSView,
  point : @CoreFoundation.CGPoint,
  view? : NSView,
) -> @CoreFoundation.CGPoint {
  let out : FixedArray[Double] = [point.x, point.y]
  let from_raw = match view {
    Some(v) => objc2_appkit_view_overlay_nullable(v.as_object())
    None => @Objc2Runtime.null_object()
  }
  objc2_appkit_view_convert_layer_point(
    self.as_object(),
    from_raw,
    point.x,
    point.y,
    out,
  )
  @CoreFoundation.CGPoint::new(out[0], out[1])
}

///|
/// Configure 4-mode CSS / React Native `pointerEvents` hit-testing behavior on
/// `self` (`Auto`, `None_`, `BoxNone`, `BoxOnly`). Returns `false` if the view
/// cannot install the overlay (for example, an already KVO-swizzled view).
pub fn NSView::set_pointer_events(self : NSView, mode : PointerEvents) -> Bool {
  objc2_appkit_view_set_pointer_events(self.as_object(), mode.to_code()) != 0
}

///|
/// Return the currently configured `PointerEvents` mode on `self` (defaults to
/// `PointerEvents::Auto`).
pub fn NSView::pointer_events(self : NSView) -> PointerEvents {
  PointerEvents::from_code(
    objc2_appkit_view_get_pointer_events(self.as_object()),
  )
}

///|
/// Configure how `self` answers `-[NSView acceptsFirstMouse:]` when clicked in
/// an inactive window (`Inherit`, `Accept`, `Reject`, or
/// `PropagateToSuperview`).
///
/// Display-only static text views (`NSView::static_text`) default to
/// `PropagateToSuperview` so labels inside interactive views forward first-mouse
/// queries up their ancestor chain.
pub fn NSView::set_first_mouse_behavior(
  self : NSView,
  behavior : FirstMouseBehavior,
) -> Bool {
  objc2_appkit_view_set_first_mouse(self.as_object(), behavior.to_code()) != 0
}

///|
/// Return the configured `FirstMouseBehavior` on `self`.
pub fn NSView::first_mouse_behavior(self : NSView) -> FirstMouseBehavior {
  FirstMouseBehavior::from_code(
    objc2_appkit_view_get_first_mouse(self.as_object()),
  )
}

///|
/// Override `-[NSResponder acceptsFirstResponder]` per view (`Some(true)` ->
/// `YES`, `Some(false)` -> `NO`, `None` -> inherit superclass implementation).
pub fn NSView::set_accepts_first_responder(
  self : NSView,
  accepts : Bool?,
) -> Bool {
  let code = match accepts {
    Some(true) => 1
    Some(false) => 0
    None => -1
  }
  objc2_appkit_view_set_accepts_first_responder(self.as_object(), code) != 0
}

///|
/// Override `-[NSView needsPanelToBecomeKey]` per view (`Some(false)` prevents
/// mouse clicks from stealing keyboard focus while keeping Tab navigation,
/// `Some(true)` -> `YES`, `None` -> inherit superclass implementation).
pub fn NSView::set_needs_panel_to_become_key(
  self : NSView,
  needs : Bool?,
) -> Bool {
  let code = match needs {
    Some(true) => 1
    Some(false) => 0
    None => -1
  }
  objc2_appkit_view_set_needs_panel_to_become_key(self.as_object(), code) != 0
}

///|
/// Override `-[NSView canBecomeKeyView]` per view (`Some(true)` -> `YES` while
/// visible / without a hidden ancestor so custom interactive views can join
/// `NSWindow`'s key-view loop, `Some(false)` -> `NO` to exclude a view or
/// control from `nextValidKeyView`, `None` -> inherit superclass
/// implementation).
pub fn NSView::set_can_become_key_view(
  self : NSView,
  can_become : Bool?,
) -> Bool {
  let code = match can_become {
    Some(true) => 1
    Some(false) => 0
    None => -1
  }
  objc2_appkit_view_set_can_become_key_view(self.as_object(), code) != 0
}

///|
/// Configure a custom rounded-rectangle system focus ring mask on `self`
/// (`focusRingMaskBounds` = `self.bounds()`, `drawFocusRingMask` fills an
/// `NSBezierPath` rounded rect clamped to `min(w, h) / 2`) and notify AppKit
/// via `-[NSView noteFocusRingMaskChanged]`.
///
/// Pass `None` to restore the superclass focus ring mask behavior.
pub fn NSView::set_focus_ring_corner_radius(
  self : NSView,
  radius : Double?,
) -> Bool {
  match radius {
    Some(r) =>
      objc2_appkit_view_set_focus_ring_radius(self.as_object(), 1, r) != 0
    None =>
      objc2_appkit_view_set_focus_ring_radius(self.as_object(), 0, 0.0) != 0
  }
}

///|
fn view_install_responder_hook(
  view : NSView,
  is_resign : Bool,
  handler : (NSView) -> Unit,
) -> @Objc2Runtime.Subscription {
  let active = Ref(true)
  let weak_self = @Objc2Runtime.WeakRef::new(view)
  let target = @Objc2Runtime.ClassDecl::anonymous()
    .action("invokeAction:", fn(_me, sender) {
      if active.val {
        match sender {
          Some(obj) => handler(NSView::from_object(obj))
          None =>
            match weak_self.get() {
              Some(v) => handler(v)
              None => ()
            }
        }
      }
    })
    .instance()
  match target {
    None => @Objc2Runtime.Subscription::empty()
    Some(target_obj) => {
      let flag = if is_resign { 1 } else { 0 }
      let sel = @Objc2Runtime.sel_register(b"invokeAction:")
      let target_raw = objc2_appkit_view_overlay_nullable(target_obj)
      let ok = objc2_appkit_view_set_responder_hook(
        view.as_object(),
        flag,
        target_raw,
        sel,
      )
      if ok == 0 {
        active.val = false
        return @Objc2Runtime.Subscription::empty()
      }
      let target_slot : Ref[@Objc2Runtime.Object?] = { val: Some(target_obj), }
      @Objc2Runtime.Subscription::with_active(
        fn() {
          if active.val {
            active.val = false
            match (weak_self.get(), target_slot.val) {
              (Some(v), Some(t)) =>
                ignore(
                  objc2_appkit_view_clear_responder_hook(
                    v.as_object(),
                    flag,
                    objc2_appkit_view_overlay_nullable(t),
                  ),
                )
              _ => ()
            }
            target_slot.val = None
          }
        },
        fn() { active.val },
      )
    }
  }
}

///|
/// Register a callback invoked immediately whenever `-[NSResponder becomeFirstResponder]`
/// succeeds on `self` (including `NSTextField`, `NSSecureTextField`,
/// `NSSearchField`, and custom interactive `NSView`s — before any editing
/// notification fires). Returns an idempotent `@Objc2Runtime.Subscription`.
pub fn NSView::on_become_first_responder(
  self : NSView,
  handler : (NSView) -> Unit,
) -> @Objc2Runtime.Subscription {
  view_install_responder_hook(self, false, handler)
}

///|
/// Register a callback invoked whenever `-[NSResponder resignFirstResponder]`
/// succeeds on `self`. Returns an idempotent `@Objc2Runtime.Subscription`.
pub fn NSView::on_resign_first_responder(
  self : NSView,
  handler : (NSView) -> Unit,
) -> @Objc2Runtime.Subscription {
  view_install_responder_hook(self, true, handler)
}

///|
/// Return `true` when `self`'s window's `firstResponder` is either `self`
/// directly OR `self`'s active AppKit field editor (`NSTextView` with
/// `isFieldEditor == true` and `delegate == self`, or `NSControl.currentEditor`).
pub fn NSView::is_first_responder_or_field_editor(self : NSView) -> Bool {
  let win = match self.window() {
    Some(w) => w
    None => return false
  }
  let fr = match win.first_responder() {
    Some(r) => r
    None => return false
  }
  if fr == self.as_nsresponder() {
    return true
  }
  match NSControl::cast(self) {
    Some(ctrl) =>
      match ctrl.current_editor() {
        Some(ed) => if ed.as_nsresponder() == fr { return true }
        None => ()
      }
    None => ()
  }
  match NSTextView::cast(fr) {
    Some(tv) =>
      if tv.is_field_editor() {
        match tv.delegate() {
          Some(del) =>
            @Objc2Runtime.object_is_equal(del.as_object(), self.as_object())
          None => false
        }
      } else {
        false
      }
    None => false
  }
}

///|
/// Resign first responder on `self`'s window (`win.make_first_responder(None)`)
/// if and only if `self.is_first_responder_or_field_editor()` is `true`.
/// Returns `true` when focus was resigned, `false` otherwise.
pub fn NSView::resign_if_focused(self : NSView) -> Bool {
  if !self.is_first_responder_or_field_editor() {
    return false
  }
  match self.window() {
    Some(win) => win.make_first_responder(None)
    None => false
  }
}

///|
/// Return `true` if a window-level `hitTest:` at `window_point` (e.g.
/// `event.location_in_window()`) lands on `self` or one of its descendants
/// (not occluded by an overlapping sibling/overlay view).
pub fn NSView::is_hit_at_window_point(
  self : NSView,
  window_point : @CoreFoundation.CGPoint,
) -> Bool {
  let win = match self.window() {
    Some(w) => w
    None => return false
  }
  let content = match win.content_view() {
    Some(c) => c
    None => return false
  }
  let root = content.superview().unwrap_or(content)
  let pt = match root.superview() {
    Some(rs) => rs.convert_point_from_view(window_point)
    None => window_point
  }
  match root.hit_test(pt) {
    Some(hit) => hit.is_descendant_of(self)
    None => false
  }
}

///|
extern "C" fn objc2_appkit_search_field_new_overlay() -> @Objc2Runtime.NullableObject = "objc2_appkit_search_field_new_overlay"

///|
/// Allocate an `NSSearchField` whose AppKit view overlay subclass is installed
/// *before* `-initWithFrame:` runs (so macOS's internal KVO on `NSSearchField`
/// attaches cleanly on top of the overlay). Supports immediate
/// `on_become_first_responder`, retained layer transforms, 4-mode
/// `PointerEvents`, per-view cursors, and focus ring masks.
pub fn NSSearchField::new_with_overlay() -> NSSearchField {
  match @Objc2Runtime.adopt_object(objc2_appkit_search_field_new_overlay()) {
    Some(obj) => NSSearchField::from_object(obj)
    None => NSSearchField::new()
  }
}

///|
fn view_overlay_set_cursor(view : NSView, cursor : NSCursor) -> Unit {
  ignore(
    objc2_appkit_view_set_cursor(
      view.as_object(),
      objc2_appkit_view_overlay_nullable(cursor.as_object()),
    ),
  )
}

///|
fn view_overlay_clear_cursor(view : NSView) -> Unit {
  ignore(
    objc2_appkit_view_set_cursor(view.as_object(), @Objc2Runtime.null_object()),
  )
}

///|
fn view_overlay_get_cursor(view : NSView) -> NSCursor? {
  match
    @Objc2Runtime.adopt_object(objc2_appkit_view_get_cursor(view.as_object())) {
    Some(obj) => Some(NSCursor::from_object(obj))
    None => None
  }
}

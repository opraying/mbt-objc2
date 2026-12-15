///|
/// - **Overlay**: higher-order
///
/// Pure Objective-C flipped container `NSView` (`Obc2AppKitContainerView`) with
/// direct ivars for `firstMouseMode`, `pointerEvents`, overflow hit-testing, and
/// cursors — zero MoonBit FFI trampolines and zero `Obc2AppKitViewState`
/// associated-object allocations on container views.

///|
extern "C" fn objc2_appkit_container_view_new() -> @Objc2Runtime.NullableObject = "objc2_appkit_container_view_new"

///|
extern "C" fn objc2_appkit_container_view_class() -> @Objc2Runtime.Class = "objc2_appkit_container_view_class"

///|
#borrow(view)
extern "C" fn objc2_appkit_container_view_is(
  view : @Objc2Runtime.Object,
) -> Int32 = "objc2_appkit_container_view_is"

///|
#borrow(view)
extern "C" fn objc2_appkit_container_set_overflow_hit(
  view : @Objc2Runtime.Object,
  has : Int32,
) -> Unit = "objc2_appkit_container_set_overflow_hit"

///|
#borrow(view)
extern "C" fn objc2_appkit_container_set_subclass(
  view : @Objc2Runtime.Object,
  cls : @Objc2Runtime.Class,
) -> Int32 = "objc2_appkit_container_set_subclass"

///|
#borrow(view_ptrs, rects, flags)
extern "C" fn objc2_appkit_apply_frames_batch(
  count : Int32,
  view_ptrs : FixedArray[UInt64],
  rects : FixedArray[Double],
  flags : FixedArray[Int32],
) -> Unit = "objc2_appkit_apply_frames_batch"

///|
/// Return the shared Objective-C `Obc2AppKitContainerView` class object
/// (useful as superclass when deriving interactive container subclasses).
pub fn NSView::flipped_container_class() -> @Objc2Runtime.Class {
  objc2_appkit_container_view_class()
}

///|
/// Allocate a top-left-origin (`isFlipped == true`) container `NSView` with
/// ivar-backed `pointerEvents`, `firstMouseMode` (`PropagateToSuperview`),
/// overflow hit-testing, and cursor support.
pub fn NSView::flipped_container() -> NSView {
  match @Objc2Runtime.adopt_object(objc2_appkit_container_view_new()) {
    Some(obj) => NSView::from_object(obj)
    None =>
      NSView::flipped_with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 0.0, 0.0),
      )
  }
}

///|
/// Whether `self` is an `Obc2AppKitContainerView` (or subclass).
pub fn NSView::is_flipped_container(self : NSView) -> Bool {
  objc2_appkit_container_view_is(self.as_object()) != 0
}

///|
/// Enable or disable out-of-bounds subview hit-test pruning bypass on an
/// `Obc2AppKitContainerView` (used for elevated overflow popups/dropdowns).
pub fn NSView::set_container_overflow_hit(self : NSView, has : Bool) -> Unit {
  objc2_appkit_container_set_overflow_hit(
    self.as_object(),
    if has {
      1
    } else {
      0
    },
  )
}

///|
/// Lazily promote a plain `Obc2AppKitContainerView` instance to a layout-compatible
/// subclass `cls` (which must derive from `NSView::flipped_container_class()`).
pub fn NSView::upgrade_container_subclass(
  self : NSView,
  cls : @Objc2Runtime.Class,
) -> Bool {
  objc2_appkit_container_set_subclass(self.as_object(), cls) != 0
}

///|
/// Batch-apply `setFrameOrigin:` (`flags[i] == 0`) or `setFrame:`
/// (`flags[i] != 0`) across `count` raw `NSView*` pointers in a tight C loop
/// with cached IMPs for `Obc2AppKitContainerView` and `Obc2AppKitStaticTextView`.
pub fn apply_frames_batch(
  count : Int32,
  view_ptrs : FixedArray[UInt64],
  rects : FixedArray[Double],
  flags : FixedArray[Int32],
) -> Unit {
  if count <= 0 ||
    count > view_ptrs.length() ||
    count > flags.length() ||
    count > rects.length() / 4 {
    return
  }
  objc2_appkit_apply_frames_batch(count, view_ptrs, rects, flags)
}

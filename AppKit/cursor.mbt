///|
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
}

///|
pub extend CursorStyle with Eq::{equal, not_equal}

///|
pub extend CursorStyle with @debug.Debug::{to_repr}

///|
pub impl Show for CursorStyle with output(self, logger) {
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
/// Replace `self`'s cursor rects with `cursor` spanning `self.bounds()`.
pub fn NSView::set_cursor(self : NSView, cursor : NSCursor) -> Unit {
  self.discard_cursor_rects()
  self.add_cursor_rect(self.bounds(), cursor~)
}

///|
/// Replace `self`'s cursor rects with the standard cursor for `style`.
pub fn NSView::set_cursor_style(self : NSView, style : CursorStyle) -> Unit {
  self.set_cursor(style.to_nscursor())
}

///|
/// Discard all cursor rects on `self` (`-[NSView discardCursorRects]`).
pub fn NSView::clear_cursor(self : NSView) -> Unit {
  self.discard_cursor_rects()
}

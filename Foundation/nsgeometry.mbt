///|
/// - **Overlay**: builder-values
///
/// Geometry (objc2 `geometry.rs`): `NSPoint`/`NSSize`/`NSRect` are
/// aliases of the CoreFoundation CG types. Re-export those.

///|
/// Re-export of the CoreGraphics geometry structs (`NSPoint` / `NSSize` / `NSRect` are the same types).
pub using @CoreFoundation {type CGPoint, type CGSize, type CGRect}

///|
/// `NSRectEdge` minimum-x edge (`NSMinXEdge`).
pub const NS_RECT_EDGE_MIN_X : UInt64 = 0UL

///|
/// `NSRectEdge` minimum-y edge (`NSMinYEdge`).
pub const NS_RECT_EDGE_MIN_Y : UInt64 = 1UL

///|
/// `NSRectEdge` maximum-x edge (`NSMaxXEdge`).
pub const NS_RECT_EDGE_MAX_X : UInt64 = 2UL

///|
/// `NSRectEdge` maximum-y edge (`NSMaxYEdge`).
pub const NS_RECT_EDGE_MAX_Y : UInt64 = 3UL

///|
/// Wrap a `CGPoint` (`NSPoint`) in an `NSValue` (`valueWithPoint:`).
pub fn NSValue::from_point(p : CGPoint) -> NSValue {
  NSValue::value_with_point(p)
}

///|
/// Extract `CGPoint` (`pointValue`).
pub fn NSValue::point(self : NSValue) -> CGPoint {
  self.point_value()
}

///|
/// Checked `CGPoint` extraction (`objc2` `NSValue::get_point`).
/// Returns `None` if `self` does not hold a `CGPoint`/`NSPoint`.
pub fn NSValue::get_point(self : NSValue) -> CGPoint? {
  let enc = self.obj_c_type()
  if enc == b"{CGPoint=dd}" || enc == b"{_NSPoint=dd}" {
    Some(self.point())
  } else {
    None
  }
}

///|
/// Wrap a `CGSize` (`NSSize`) in an `NSValue` (`valueWithSize:`).
pub fn NSValue::from_size(s : CGSize) -> NSValue {
  NSValue::value_with_size(s)
}

///|
/// Extract `CGSize` (`sizeValue`).
pub fn NSValue::size(self : NSValue) -> CGSize {
  self.size_value()
}

///|
/// Checked `CGSize` extraction (`objc2` `NSValue::get_size`).
/// Returns `None` if `self` does not hold a `CGSize`/`NSSize`.
pub fn NSValue::get_size(self : NSValue) -> CGSize? {
  let enc = self.obj_c_type()
  if enc == b"{CGSize=dd}" || enc == b"{_NSSize=dd}" {
    Some(self.size())
  } else {
    None
  }
}

///|
/// Wrap a `CGRect` (`NSRect`) in an `NSValue` (`valueWithRect:`).
pub fn NSValue::from_rect(r : CGRect) -> NSValue {
  NSValue::value_with_rect(r)
}

///|
/// Extract `CGRect` (`rectValue`).
pub fn NSValue::rect(self : NSValue) -> CGRect {
  self.rect_value()
}

///|
/// Checked `CGRect` extraction (`objc2` `NSValue::get_rect`).
/// Returns `None` if `self` does not hold a `CGRect`/`NSRect`.
pub fn NSValue::get_rect(self : NSValue) -> CGRect? {
  let enc = self.obj_c_type()
  if enc == b"{CGRect={CGPoint=dd}{CGSize=dd}}" ||
    enc == b"{_NSRect={_NSPoint=dd}{_NSSize=dd}}" {
    Some(self.rect())
  } else {
    None
  }
}

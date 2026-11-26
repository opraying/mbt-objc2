///|
/// - **Overlay**: builder-values
///
/// `NSRange` itself is defined in `values.mbt` (`NSRange.h`).

///|
/// Boxes `r` (`valueWithRange:`).
pub fn NSValue::from_range(r : NSRange) -> NSValue {
  NSValue::value_with_range(r)
}

///|
/// The boxed `NSRange` (`rangeValue`).
pub fn NSValue::range(self : NSValue) -> NSRange {
  self.range_value()
}

///|
/// Checked `NSRange` extraction (`objc2` `NSValue::get_range`).
/// Returns `None` if `self` does not hold an `NSRange`.
pub fn NSValue::get_range(self : NSValue) -> NSRange? {
  let enc = self.obj_c_type()
  if enc == b"{_NSRange=QQ}" || enc == b"{_NSRange=II}" {
    Some(self.range())
  } else {
    None
  }
}

///|
/// - **Overlay**: stdlib-traits
///
/// `NSComparisonResult` (objc2 `comparison_result.rs`) is the generated
/// newtype: `NSComparisonResult::ordered_ascending()` / `ordered_same()` /
/// `ordered_descending()`, raw `NSOrderedAscending` … for `match` on `.0`.

///|
/// `-compare:` (kept as the objc2-style name).
pub fn NSString::compare_to(
  self : NSString,
  other : NSString,
) -> NSComparisonResult {
  self.compare(other)
}

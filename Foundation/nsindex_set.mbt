///|
/// - **Overlay**: stdlib-traits
///
/// Handwritten `NSIndexSet` iteration helpers.
const NS_NOT_FOUND_U64 : UInt64 = 0x7FFF_FFFF_FFFF_FFFFUL

///|
/// Lazy `Iter[UInt64]` over every index in ascending order (`firstIndex` /
/// `indexGreaterThanIndex:`). Yields nothing when `self` is empty.
pub fn NSIndexSet::iter(self : NSIndexSet) -> Iter[UInt64] {
  let first = self.first_index()
  let cur : Ref[UInt64] = { val: first, }
  Iter(fn() {
    let idx = cur.val
    if idx == NS_NOT_FOUND_U64 {
      return None
    }
    cur.val = self.index_greater_than_index(idx)
    Some(idx)
  })
}

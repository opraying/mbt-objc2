///|
/// Fast enumeration of an untyped `NSOrderedSet` (`for x in set.iter()`).
pub fn NSOrderedSet::iter(self : NSOrderedSet) -> Iter[NSObject] {
  @Objc2Runtime.fast_enumerate(self.as_object()).map(NSObject::from_object)
}

///|
/// Fast enumeration of an `NSEnumerator` (`for x in enumerator.iter()`).
pub fn NSEnumerator::iter(self : NSEnumerator) -> Iter[NSObject] {
  @Objc2Runtime.fast_enumerate(self.as_object()).map(NSObject::from_object)
}

///|
/// Statically-typed wrapper around `NSOrderedSet` whose elements are of type
/// `T` (`NSOrderedSet<T *> *` in headers).
#warnings("-unused_type_variable")
pub struct NSOrderedSetOf[T] {
  priv raw : NSOrderedSet
}

///|
/// Typed view of `s`. No copy and no element check: the caller asserts every element is a `T`.
pub fn[T] NSOrderedSetOf::from_nsorderedset(s : NSOrderedSet) -> NSOrderedSetOf[T] {
  { raw: s }
}

///|
/// The untyped `NSOrderedSet` behind this view (no copy).
pub fn[T] NSOrderedSetOf::as_nsorderedset(self : NSOrderedSetOf[T]) -> NSOrderedSet {
  self.raw
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSOrderedSetOf[T] with as_object(self) {
  self.raw.as_object()
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSOrderedSetOf[T] with from_object(raw) {
  { raw: NSOrderedSet::from_object(raw) }
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSOrderedSetOf[T] with static_class() {
  NSOrderedSet::static_class()
}

///|
pub extend NSOrderedSetOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
}

///|
pub impl[T] Eq for NSOrderedSetOf[T] with equal(self, other) {
  self.raw == other.raw
}

///|
pub extend NSOrderedSetOf with Eq::{equal, not_equal}

///|
pub impl[T] Hash for NSOrderedSetOf[T] with hash_combine(self, hasher) {
  self.raw.hash_combine(hasher)
}

///|
pub extend NSOrderedSetOf with Hash::{hash_combine, hash}

///|
pub impl[T] Show for NSOrderedSetOf[T] with output(self, logger) {
  self.raw.output(logger)
}

///|
pub extend NSOrderedSetOf with Show::{output, to_string}

///|
/// Create an empty `NSOrderedSetOf[T]`.
pub fn[T] NSOrderedSetOf::empty() -> NSOrderedSetOf[T] {
  match NSOrderedSet::ordered_set() {
    Some(s) => { raw: s }
    None => abort("NSOrderedSet::ordered_set returned nil")
  }
}

///|
/// `+orderedSetWithArray:` from a MoonBit `Array[T]` (duplicates dropped,
/// first occurrence kept).
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::from_array(
  items : Array[T],
) -> NSOrderedSetOf[T] {
  let arr = NSArrayOf::from_array(items)
  match NSOrderedSet::ordered_set_with_array(arr.as_nsarray()) {
    Some(s) => { raw: s }
    None => abort("NSOrderedSet::ordered_set_with_array returned nil")
  }
}

///|
/// `-count`.
pub fn[T] NSOrderedSetOf::count(self : NSOrderedSetOf[T]) -> UInt64 {
  self.raw.count()
}

///|
/// Number of elements (`count`).
pub fn[T] NSOrderedSetOf::len(self : NSOrderedSetOf[T]) -> Int {
  self.raw.count().to_int()
}

///|
/// `true` when the set has no elements.
pub fn[T] NSOrderedSetOf::is_empty(self : NSOrderedSetOf[T]) -> Bool {
  self.raw.count() == 0UL
}

///|
/// `-objectAtIndex:`, typed. `None` when out of range (no exception).
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::object_at_index(
  self : NSOrderedSetOf[T],
  index : UInt64,
) -> T? {
  if index >= self.raw.count() {
    return None
  }
  self.raw.object_at_index(index).map(fn(o) { T::from_object(o.as_object()) })
}

///|
/// Element at `index` (`set[index]`), `None` when out of range.
#alias("_[_]")
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::get(
  self : NSOrderedSetOf[T],
  index : Int,
) -> T? {
  if index < 0 {
    None
  } else {
    self.object_at_index(index.to_uint64())
  }
}

///|
/// `-firstObject`, typed.
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::first_object(
  self : NSOrderedSetOf[T],
) -> T? {
  self.raw.first_object().map(fn(o) { T::from_object(o.as_object()) })
}

///|
/// `-lastObject`, typed.
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::last_object(
  self : NSOrderedSetOf[T],
) -> T? {
  self.raw.last_object().map(fn(o) { T::from_object(o.as_object()) })
}

///|
/// `-containsObject:`.
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::contains_object(
  self : NSOrderedSetOf[T],
  item : T,
) -> Bool {
  self.raw.contains_object(NSObject::from_object(item.as_object()))
}

///|
/// `-indexOfObject:`; `None` for `NSNotFound`.
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::index_of_object(
  self : NSOrderedSetOf[T],
  item : T,
) -> UInt64? {
  let i = self.raw.index_of_object(NSObject::from_object(item.as_object()))
  if i >= self.raw.count() {
    None
  } else {
    Some(i)
  }
}

///|
/// Elements in order as a MoonBit `Array[T]`.
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::to_array(
  self : NSOrderedSetOf[T],
) -> Array[T] {
  let out : Array[T] = []
  let n = self.raw.count()
  let mut i = 0UL
  while i < n {
    match self.raw.object_at_index(i) {
      Some(o) => out.push(T::from_object(o.as_object()))
      None => ()
    }
    i = i + 1UL
  }
  out
}

///|
/// Lazy `Iter[T]` over the elements in order (fast enumeration, no
/// intermediate `Array`).
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::iter(
  self : NSOrderedSetOf[T],
) -> Iter[T] {
  @Objc2Runtime.fast_enumerate(self.raw.as_object()).map(T::from_object)
}

///|
/// Call `f` on each typed element in order.
pub fn[T : @Objc2Runtime.ObjCObject] NSOrderedSetOf::each(
  self : NSOrderedSetOf[T],
  f : (T) -> Unit,
) -> Unit {
  for x in self.iter() {
    f(x)
  }
}

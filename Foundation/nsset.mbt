///|
/// - **Overlay**: stdlib-traits
///
/// Handwritten NSSet entry points (objc2 `set.rs`).

///|
/// Number of elements (`count`).
pub fn NSSet::len(self : NSSet) -> Int64 {
  self.count().reinterpret_as_int64()
}

///|
/// `true` when the set has no elements.
pub fn NSSet::is_empty(self : NSSet) -> Bool {
  self.len() == 0L
}

///|
/// New set holding `objs` (duplicates by `isEqual:` collapse).
pub fn NSSet::from_objects(objs : ArrayView[NSObject]) -> NSSet {
  NSMutableSet::from_objects(objs).as_nsset()
}

///|
/// `for (id x in set)` (objc2 `NSSet::iter`): fast enumeration with objc2's
/// mutation check (aborts if the set is mutated while iterating).
pub fn NSSet::iter(self : NSSet) -> Iter[NSObject] {
  @Objc2Runtime.fast_enumerate(self.as_object()).map(NSObject::from_object)
}

///|
/// New mutable set holding `objs` (duplicates by `isEqual:` collapse).
pub fn NSMutableSet::from_objects(objs : ArrayView[NSObject]) -> NSMutableSet {
  let s = NSMutableSet::set()
  for o in objs {
    s.add_object(o)
  }
  s
}

///|
/// Statically-typed wrapper around `NSSet` whose elements are of type `T`.
#warnings("-unused_type_variable")
pub struct NSSetOf[T](NSSet)

///|
/// Typed view of `s`. No copy and no element check: the caller asserts every element is a `T`.
pub fn[T] NSSetOf::from_nsset(s : NSSet) -> NSSetOf[T] {
  NSSetOf(s)
}

///|
/// The untyped `NSSet` behind this view (no copy).
pub fn[T] NSSetOf::as_nsset(self : NSSetOf[T]) -> NSSet {
  self.0
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSSetOf[T] with fn as_object(self) {
  self.0.as_object()
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSSetOf[T] with fn from_object(raw) {
  NSSetOf(NSSet::from_object(raw))
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSSetOf[T] with fn static_class() {
  NSSet::static_class()
}

///|
pub extend NSSetOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl[T] Eq for NSSetOf[T] with fn equal(self, other) {
  self.0 == other.0
}

///|
pub extend NSSetOf with Eq::{equal, not_equal}

///|
pub impl[T] Hash for NSSetOf[T] with fn hash_combine(self, hasher) {
  self.0.hash_combine(hasher)
}

///|
pub extend NSSetOf with Hash::{hash_combine, hash}

///|
pub impl[T] Show for NSSetOf[T] with fn output(self, logger) {
  self.0.output(logger)
}

///|
pub extend NSSetOf with Show::{output, to_string}

///|
/// Create an empty `NSSetOf[T]`.
pub fn[T] NSSetOf::empty() -> NSSetOf[T] {
  NSSetOf(NSSet::set())
}

///|
/// Create an `NSSetOf[T]` from a slice or MoonBit `Array[T]`.
pub fn[T : @Objc2Runtime.ObjCObject] NSSetOf::from_array(
  items : ArrayView[T],
) -> NSSetOf[T] {
  let arr = NSArrayOf::from_array(items)
  NSSetOf(NSSet::set_with_array(arr.as_nsarray()))
}

///|
/// Number of elements (`count`).
pub fn[T] NSSetOf::len(self : NSSetOf[T]) -> Int32 {
  self.0.len().to_int()
}

///|
/// `true` when the set has no elements.
pub fn[T] NSSetOf::is_empty(self : NSSetOf[T]) -> Bool {
  self.0.is_empty()
}

///|
/// `true` when the set holds an element equal (`isEqual:`) to `item`.
pub fn[T : @Objc2Runtime.ObjCObject] NSSetOf::contains(
  self : NSSetOf[T],
  item : T,
) -> Bool {
  self.0.contains_object(NSObject::from_object(item.as_object()))
}

///|
/// The elements in unspecified order (`allObjects`).
pub fn[T : @Objc2Runtime.ObjCObject] NSSetOf::to_array(
  self : NSSetOf[T],
) -> Array[T] {
  NSArrayOf::from_nsarray(self.0.all_objects().as_nsarray()).to_array()
}

///|
/// `-count` (Apple name; `len` is the MoonBit one).
pub fn[T] NSSetOf::count(self : NSSetOf[T]) -> UInt64 {
  self.0.count()
}

///|
/// `-containsObject:`.
pub fn[T : @Objc2Runtime.ObjCObject] NSSetOf::contains_object(
  self : NSSetOf[T],
  item : T,
) -> Bool {
  self.contains(item)
}

///|
/// `-anyObject`, typed. `None` for an empty set.
pub fn[T : @Objc2Runtime.ObjCObject] NSSetOf::any_object(
  self : NSSetOf[T],
) -> T? {
  match self.0.any_object() {
    None => None
    Some(obj) => Some(T::from_object(obj.as_object()))
  }
}

///|
/// `-member:`, typed: the set's element equal to `item`.
pub fn[T : @Objc2Runtime.ObjCObject] NSSetOf::member_(
  self : NSSetOf[T],
  item : T,
) -> T? {
  match self.0.member_(NSObject::from_object(item.as_object())) {
    None => None
    Some(obj) => Some(T::from_object(obj.as_object()))
  }
}

///|
/// Fast enumeration over the typed elements (unordered).
pub fn[T : @Objc2Runtime.ObjCObject] NSSetOf::iter(
  self : NSSetOf[T],
) -> Iter[T] {
  self.0.iter().map(fn(o) { T::from_object(o.as_object()) })
}

///|
/// Call `f` on each typed element (unordered).
pub fn[T : @Objc2Runtime.ObjCObject] NSSetOf::each(
  self : NSSetOf[T],
  f : (T) -> Unit,
) -> Unit {
  for x in self.iter() {
    f(x)
  }
}

///|
/// Checked cast of `-anyObject` to another class.
pub fn[T, U : @Objc2Runtime.ObjCObject] NSSetOf::any_object_as(
  self : NSSetOf[T],
) -> U? {
  match self.0.any_object() {
    None => None
    Some(obj) => @Objc2Runtime.cast(obj)
  }
}

///|
/// Statically-typed wrapper around `NSMutableSet` whose elements are of type `T`.
#warnings("-unused_type_variable")
pub struct NSMutableSetOf[T](NSMutableSet)

///|
/// Typed view of `s`. No copy and no element check: the caller asserts every element is a `T`.
pub fn[T] NSMutableSetOf::from_nsmutableset(
  s : NSMutableSet,
) -> NSMutableSetOf[T] {
  NSMutableSetOf(s)
}

///|
/// The untyped `NSMutableSet` behind this view (no copy).
pub fn[T] NSMutableSetOf::as_nsmutableset(
  self : NSMutableSetOf[T],
) -> NSMutableSet {
  self.0
}

///|
/// The same set as an untyped `NSSet` (no copy).
pub fn[T] NSMutableSetOf::as_nsset(self : NSMutableSetOf[T]) -> NSSet {
  self.0.as_nsset()
}

///|
/// Immutable typed view of the same set (no copy; later mutations are visible through it).
pub fn[T] NSMutableSetOf::as_nsset_of(self : NSMutableSetOf[T]) -> NSSetOf[T] {
  NSSetOf(self.0.as_nsset())
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSMutableSetOf[T] with fn as_object(
  self,
) {
  self.0.as_object()
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSMutableSetOf[T] with fn from_object(
  raw,
) {
  NSMutableSetOf(NSMutableSet::from_object(raw))
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSMutableSetOf[T] with fn static_class() {
  NSMutableSet::static_class()
}

///|
pub extend NSMutableSetOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl[T] Eq for NSMutableSetOf[T] with fn equal(self, other) {
  self.0 == other.0
}

///|
pub extend NSMutableSetOf with Eq::{equal, not_equal}

///|
pub impl[T] Hash for NSMutableSetOf[T] with fn hash_combine(self, hasher) {
  self.0.hash_combine(hasher)
}

///|
pub extend NSMutableSetOf with Hash::{hash_combine, hash}

///|
pub impl[T] Show for NSMutableSetOf[T] with fn output(self, logger) {
  self.0.output(logger)
}

///|
pub extend NSMutableSetOf with Show::{output, to_string}

///|
/// Create a new empty `NSMutableSetOf[T]`.
pub fn[T] NSMutableSetOf::new() -> NSMutableSetOf[T] {
  NSMutableSetOf(NSMutableSet::set())
}

///|
/// Create a new `NSMutableSetOf[T]` from a slice or MoonBit `Array[T]`.
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableSetOf::from_array(
  items : ArrayView[T],
) -> NSMutableSetOf[T] {
  let out : NSMutableSetOf[T] = NSMutableSetOf::new()
  for x in items {
    out.insert(x)
  }
  out
}

///|
/// Number of elements (`count`).
pub fn[T] NSMutableSetOf::len(self : NSMutableSetOf[T]) -> Int32 {
  self.0.as_nsset().len().to_int()
}

///|
/// `true` when the set has no elements.
pub fn[T] NSMutableSetOf::is_empty(self : NSMutableSetOf[T]) -> Bool {
  self.0.as_nsset().is_empty()
}

///|
/// `true` when the set holds an element equal (`isEqual:`) to `item`.
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableSetOf::contains(
  self : NSMutableSetOf[T],
  item : T,
) -> Bool {
  self.0.as_nsset().contains_object(NSObject::from_object(item.as_object()))
}

///|
/// Adds `item` (`addObject:`; no-op when an equal element is present).
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableSetOf::insert(
  self : NSMutableSetOf[T],
  item : T,
) -> Unit {
  self.0.add_object(NSObject::from_object(item.as_object()))
}

///|
/// Removes the element equal to `item`, if any (`removeObject:`).
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableSetOf::remove(
  self : NSMutableSetOf[T],
  item : T,
) -> Unit {
  self.0.remove_object(NSObject::from_object(item.as_object()))
}

///|
/// Removes every element (`removeAllObjects`).
pub fn[T] NSMutableSetOf::clear(self : NSMutableSetOf[T]) -> Unit {
  self.0.remove_all_objects()
}

///|
/// The elements in unspecified order (`allObjects`).
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableSetOf::to_array(
  self : NSMutableSetOf[T],
) -> Array[T] {
  self.as_nsset_of().to_array()
}

///|
/// Lazy `Iter[T]` over the elements (unordered, fast enumeration). Mutating
/// `self` while the iterator is live aborts.
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableSetOf::iter(
  self : NSMutableSetOf[T],
) -> Iter[T] {
  self.as_nsset_of().iter()
}

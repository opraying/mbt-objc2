///|
/// - **Overlay**: stdlib-traits
///
/// Handwritten NSArray / NSMutableArray entry points (objc2 `array.rs`).
/// `initWithObjects:count:` is skipped (`r^@`); we build via `NSMutableArray`.

///|
/// Number of elements (`count`).
pub fn NSArray::len(self : NSArray) -> Int64 {
  self.count().reinterpret_as_int64()
}

///|
/// `true` when the array has no elements.
pub fn NSArray::is_empty(self : NSArray) -> Bool {
  self.len() == 0L
}

///|
/// Bounds-checked `objectAtIndex:`. OOB → None (does not throw).
pub fn NSArray::get(self : NSArray, i : Int64) -> NSObject? {
  if i < 0L || i >= self.len() {
    None
  } else {
    Some(self.object_at_index(i.reinterpret_as_uint64()))
  }
}

///|
/// `from_slice` analogue. Empty slice → empty immutable array.
pub fn NSArray::from_objects(objs : ArrayView[NSObject]) -> NSArray {
  NSArray::array_with_array(NSMutableArray::from_objects(objs).as_nsarray())
}

///|
/// Copy of the elements via bounds-checked `get`.
pub fn NSArray::to_objects(self : NSArray) -> Array[NSObject] {
  let out : Array[NSObject] = []
  let n = self.len()
  let mut i = 0L
  while i < n {
    match self.get(i) {
      None => ()
      Some(o) => out.push(o)
    }
    i = i + 1L
  }
  out
}

///|
/// New mutable array holding `objs` in order.
pub fn NSMutableArray::from_objects(
  objs : ArrayView[NSObject],
) -> NSMutableArray {
  let a = NSMutableArray::array()
  for o in objs {
    a.add_object(o)
  }
  a
}

///|
/// Build an immutable `NSArray` from any slice of `ObjCObject` values without
/// manual `.as_nsobject()` upcasts.
pub fn[T : @Objc2Runtime.ObjCObject] NSArray::of(
  items : ArrayView[T],
) -> NSArray {
  let m = NSMutableArray::array()
  for x in items {
    m.add_object(NSObject::from_object(x.as_object()))
  }
  NSArray::array_with_array(m.as_nsarray())
}

///|
/// Bounds-checked element lookup + dynamic `isKindOfClass:` cast into `T`.
pub fn[T : @Objc2Runtime.ObjCObject] NSArray::get_as(
  self : NSArray,
  i : Int32,
) -> T? {
  match self.get(i.to_int64()) {
    None => None
    Some(obj) => @Objc2Runtime.cast(obj)
  }
}

///|
/// Collect all elements matching `T` into a MoonBit `Array[T]`.
pub fn[T : @Objc2Runtime.ObjCObject] NSArray::to_array(
  self : NSArray,
) -> Array[T] {
  let out : Array[T] = []
  let n = self.len().to_int()
  let mut i = 0
  while i < n {
    match self.get_as(i) {
      Some(v) => out.push(v)
      None => ()
    }
    i = i + 1
  }
  out
}

///|
/// Calls `f(element, index)` for each element in order.
pub fn NSArray::each(self : NSArray, f : (NSObject, Int32) -> Unit) -> Unit {
  let n = self.len().to_int()
  let mut i = 0
  while i < n {
    match self.get(i.to_int64()) {
      Some(o) => f(o, i)
      None => ()
    }
    i = i + 1
  }
}

///|
/// `for (id x in array)` (objc2 `NSArray::iter`): fast enumeration with
/// objc2's mutation check. Mutating the array while the iterator is live
/// aborts with `mutation detected during enumeration`.
pub fn NSArray::iter(self : NSArray) -> Iter[NSObject] {
  @Objc2Runtime.fast_enumerate(self.as_object()).map(NSObject::from_object)
}

///|
/// New mutable array holding `items` in order (each upcast to `NSObject`).
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArray::of(
  items : ArrayView[T],
) -> NSMutableArray {
  let m = NSMutableArray::array()
  for x in items {
    m.add_object(NSObject::from_object(x.as_object()))
  }
  m
}

///|
/// Bounds-checked element lookup (`arr[index]`). Out-of-bounds → `None`.
#alias("_[_]")
pub fn NSMutableArray::get(self : NSMutableArray, index : Int32) -> NSObject? {
  self.as_nsarray().get(index.to_int64())
}

///|
/// Replace element at `index` (`arr[index] = value` / `replaceObjectAtIndex:withObject:`).
#alias("_[_]=_")
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArray::set(
  self : NSMutableArray,
  index : Int32,
  value : T,
) -> Unit {
  self.replace_object_at_index(
    index.to_uint64(),
    with_object=NSObject::from_object(value.as_object()),
  )
}

///|
/// Appends `item` (`addObject:`).
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArray::push(
  self : NSMutableArray,
  item : T,
) -> Unit {
  self.add_object(NSObject::from_object(item.as_object()))
}

///|
/// Appends `item` (`addObject:`).
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArray::push_obj(
  self : NSMutableArray,
  item : T,
) -> Unit {
  self.push(item)
}

///|
/// Statically-typed wrapper around `NSArray` whose elements are of type `T`.
///
/// Every generated Objective-C class and protocol implements
/// `@Objc2Runtime.ObjCObject`, so `NSArrayOf[T]` works with `NSString`,
/// `NSNumber`, `NSURL`, `NSView`, or any class across all frameworks.
#warnings("-unused_type_variable")
pub struct NSArrayOf[T](NSArray)

///|
/// Typed view of `arr`. No copy and no element check: the caller asserts every element is a `T`.
pub fn[T] NSArrayOf::from_nsarray(arr : NSArray) -> NSArrayOf[T] {
  NSArrayOf(arr)
}

///|
/// The untyped `NSArray` behind this view (no copy).
pub fn[T] NSArrayOf::as_nsarray(self : NSArrayOf[T]) -> NSArray {
  self.0
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSArrayOf[T] with fn as_object(self) {
  self.0.as_object()
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSArrayOf[T] with fn from_object(raw) {
  NSArrayOf(NSArray::from_object(raw))
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSArrayOf[T] with fn static_class() {
  NSArray::static_class()
}

///|
pub extend NSArrayOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl[T] Eq for NSArrayOf[T] with fn equal(self, other) {
  self.0 == other.0
}

///|
pub extend NSArrayOf with Eq::{equal, not_equal}

///|
pub impl[T] Hash for NSArrayOf[T] with fn hash_combine(self, hasher) {
  self.0.hash_combine(hasher)
}

///|
pub extend NSArrayOf with Hash::{hash_combine, hash}

///|
pub impl[T] Show for NSArrayOf[T] with fn output(self, logger) {
  self.0.output(logger)
}

///|
pub extend NSArrayOf with Show::{output, to_string}

///|
/// Create an empty `NSArrayOf[T]`.
pub fn[T] NSArrayOf::empty() -> NSArrayOf[T] {
  NSArrayOf(NSArray::array())
}

///|
/// Create an `NSArrayOf[T]` from a slice or `Array[T]`.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::from_array(
  items : ArrayView[T],
) -> NSArrayOf[T] {
  NSArrayOf(NSArray::of(items))
}

///|
/// Number of elements in the array.
pub fn[T] NSArrayOf::len(self : NSArrayOf[T]) -> Int32 {
  self.0.len().to_int()
}

///|
/// True when the array has no elements.
pub fn[T] NSArrayOf::is_empty(self : NSArrayOf[T]) -> Bool {
  self.0.is_empty()
}

///|
/// Return the typed element at `index` (`arr[index]`), or `None` if `index` is out of bounds.
#alias("_[_]")
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::get(
  self : NSArrayOf[T],
  index : Int32,
) -> T? {
  match self.0.get(index.to_int64()) {
    None => None
    Some(obj) => Some(T::from_object(obj.as_object()))
  }
}

///|
/// First element of the array, if non-empty.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::first(
  self : NSArrayOf[T],
) -> T? {
  match self.0.first_object() {
    None => None
    Some(obj) => Some(T::from_object(obj.as_object()))
  }
}

///|
/// Last element of the array, if non-empty.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::last(self : NSArrayOf[T]) -> T? {
  match self.0.last_object() {
    None => None
    Some(obj) => Some(T::from_object(obj.as_object()))
  }
}

///|
/// True if `self` contains an element equal to `item` (`-containsObject:`).
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::contains(
  self : NSArrayOf[T],
  item : T,
) -> Bool {
  self.0.contains_object(NSObject::from_object(item.as_object()))
}

///|
/// Copy all elements into a MoonBit `Array[T]`.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::to_array(
  self : NSArrayOf[T],
) -> Array[T] {
  let n = self.len()
  let out : Array[T] = Array(capacity=n)
  for i in 0..<n {
    if self.get(i) is Some(v) {
      out.push(v)
    }
  }
  out
}

///|
/// Iterate over each typed element in order.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::each(
  self : NSArrayOf[T],
  f : (T) -> Unit,
) -> Unit {
  let n = self.len()
  for i in 0..<n {
    if self.get(i) is Some(v) {
      f(v)
    }
  }
}

///|
/// Lazy `Iter[T]` over the elements in order (`for x in arr.iter() { ... }`).
/// Uses `NSFastEnumeration` (no intermediate `Array`); like `NSArray::iter`,
/// mutating a backing `NSMutableArray` while the iterator is live aborts with
/// `mutation detected during enumeration`.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::iter(
  self : NSArrayOf[T],
) -> Iter[T] {
  @Objc2Runtime.fast_enumerate(self.0.as_object()).map(T::from_object)
}

///|
/// Transform each element of `self` with error-polymorphic closure `f` (`raise?`).
pub fn[T : @Objc2Runtime.ObjCObject, U] NSArrayOf::map(
  self : NSArrayOf[T],
  f : (T) -> U raise?,
) -> Array[U] raise? {
  let out : Array[U] = Array(capacity=self.len())
  for item in self.iter() {
    out.push(f(item))
  }
  out
}

///|
/// Return elements of `self` satisfying error-polymorphic predicate `pred` (`raise?`).
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::filter(
  self : NSArrayOf[T],
  pred : (T) -> Bool raise?,
) -> Array[T] raise? {
  let out : Array[T] = []
  for item in self.iter() {
    if pred(item) {
      out.push(item)
    }
  }
  out
}

///|
/// Transform and filter elements of `self` with error-polymorphic closure `f` (`raise?`).
pub fn[T : @Objc2Runtime.ObjCObject, U] NSArrayOf::filter_map(
  self : NSArrayOf[T],
  f : (T) -> U? raise?,
) -> Array[U] raise? {
  let out : Array[U] = []
  for item in self.iter() {
    if f(item) is Some(v) {
      out.push(v)
    }
  }
  out
}

///|
/// Statically-typed wrapper around `NSMutableArray` whose elements are of type `T`.
#warnings("-unused_type_variable")
pub struct NSMutableArrayOf[T](NSMutableArray)

///|
/// Typed view of `arr`. No copy and no element check: the caller asserts every element is a `T`.
pub fn[T] NSMutableArrayOf::from_nsmutablearray(
  arr : NSMutableArray,
) -> NSMutableArrayOf[T] {
  NSMutableArrayOf(arr)
}

///|
/// The untyped `NSMutableArray` behind this view (no copy).
pub fn[T] NSMutableArrayOf::as_nsmutablearray(
  self : NSMutableArrayOf[T],
) -> NSMutableArray {
  self.0
}

///|
/// Untyped immutable view (`NSArray`).
pub fn[T] NSMutableArrayOf::as_nsarray(self : NSMutableArrayOf[T]) -> NSArray {
  self.0.as_nsarray()
}

///|
/// Immutable typed view of the same array (no copy; later mutations are visible through it).
pub fn[T] NSMutableArrayOf::as_nsarray_of(
  self : NSMutableArrayOf[T],
) -> NSArrayOf[T] {
  NSArrayOf(self.0.as_nsarray())
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSMutableArrayOf[T] with fn as_object(
  self,
) {
  self.0.as_object()
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSMutableArrayOf[T] with fn from_object(
  raw,
) {
  NSMutableArrayOf(NSMutableArray::from_object(raw))
}

///|
pub impl[T] @Objc2Runtime.ObjCObject for NSMutableArrayOf[T] with fn static_class() {
  NSMutableArray::static_class()
}

///|
pub extend NSMutableArrayOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl[T] Eq for NSMutableArrayOf[T] with fn equal(self, other) {
  self.0 == other.0
}

///|
pub extend NSMutableArrayOf with Eq::{equal, not_equal}

///|
pub impl[T] Hash for NSMutableArrayOf[T] with fn hash_combine(self, hasher) {
  self.0.hash_combine(hasher)
}

///|
pub extend NSMutableArrayOf with Hash::{hash_combine, hash}

///|
pub impl[T] Show for NSMutableArrayOf[T] with fn output(self, logger) {
  self.0.output(logger)
}

///|
pub extend NSMutableArrayOf with Show::{output, to_string}

///|
/// Create a new empty `NSMutableArrayOf[T]`.
pub fn[T] NSMutableArrayOf::new() -> NSMutableArrayOf[T] {
  NSMutableArrayOf(NSMutableArray::array())
}

///|
/// Create a new `NSMutableArrayOf[T]` from a slice or `Array[T]`.
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArrayOf::from_array(
  items : ArrayView[T],
) -> NSMutableArrayOf[T] {
  NSMutableArrayOf(NSMutableArray::of(items))
}

///|
/// Number of elements (`count`).
pub fn[T] NSMutableArrayOf::len(self : NSMutableArrayOf[T]) -> Int32 {
  self.0.as_nsarray().len().to_int()
}

///|
/// `true` when the array has no elements.
pub fn[T] NSMutableArrayOf::is_empty(self : NSMutableArrayOf[T]) -> Bool {
  self.0.as_nsarray().is_empty()
}

///|
#alias("_[_]")
/// Element at `index`, or `None` when `index` is out of range.
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArrayOf::get(
  self : NSMutableArrayOf[T],
  index : Int32,
) -> T? {
  self.as_nsarray_of().get(index)
}

///|
#alias("_[_]=_")
/// Replaces the element at `index` (`replaceObjectAtIndex:withObject:`).
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArrayOf::set(
  self : NSMutableArrayOf[T],
  index : Int32,
  value : T,
) -> Unit {
  self.0.replace_object_at_index(
    index.to_uint64(),
    with_object=NSObject::from_object(value.as_object()),
  )
}

///|
/// Append `item` to the end of `self` (`-addObject:`).
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArrayOf::push(
  self : NSMutableArrayOf[T],
  item : T,
) -> Unit {
  self.0.add_object(NSObject::from_object(item.as_object()))
}

///|
/// Remove and return the last element, or `None` if empty.
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArrayOf::pop(
  self : NSMutableArrayOf[T],
) -> T? {
  match self.0.as_nsarray().last_object() {
    None => None
    Some(obj) => {
      let v = T::from_object(obj.as_object())
      self.0.remove_last_object()
      Some(v)
    }
  }
}

///|
/// Remove all elements (`-removeAllObjects`).
pub fn[T] NSMutableArrayOf::clear(self : NSMutableArrayOf[T]) -> Unit {
  self.0.remove_all_objects()
}

///|
/// Copy all elements into a MoonBit `Array[T]`.
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArrayOf::to_array(
  self : NSMutableArrayOf[T],
) -> Array[T] {
  self.as_nsarray_of().to_array()
}

///|
/// Lazy `Iter[T]` over the elements in order (fast enumeration). Mutating
/// `self` while the iterator is live aborts; iterate `to_array()` instead
/// when the loop body pushes / removes.
pub fn[T : @Objc2Runtime.ObjCObject] NSMutableArrayOf::iter(
  self : NSMutableArrayOf[T],
) -> Iter[T] {
  self.as_nsarray_of().iter()
}

///|
/// `-count` (Apple name; `len` is the MoonBit one).
pub fn[T] NSArrayOf::count(self : NSArrayOf[T]) -> UInt64 {
  self.0.count()
}

///|
/// `-objectAtIndex:`, typed. `None` when out of bounds.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::object_at_index(
  self : NSArrayOf[T],
  index : UInt64,
) -> T? {
  if index >= self.0.count() {
    return None
  }
  Some(T::from_object(self.0.object_at_index(index).as_object()))
}

///|
/// `-firstObject`, typed.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::first_object(
  self : NSArrayOf[T],
) -> T? {
  self.first()
}

///|
/// `-lastObject`, typed.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::last_object(
  self : NSArrayOf[T],
) -> T? {
  self.last()
}

///|
/// `-containsObject:`.
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::contains_object(
  self : NSArrayOf[T],
  item : T,
) -> Bool {
  self.contains(item)
}

///|
/// `-indexOfObject:` (`NSNotFound` when absent).
pub fn[T : @Objc2Runtime.ObjCObject] NSArrayOf::index_of_object(
  self : NSArrayOf[T],
  item : T,
) -> UInt64 {
  self.0.index_of_object(NSObject::from_object(item.as_object()))
}

///|
/// Checked cast of element `i` to another class (`NSArray::get_as`).
pub fn[T, U : @Objc2Runtime.ObjCObject] NSArrayOf::get_as(
  self : NSArrayOf[T],
  i : Int32,
) -> U? {
  self.0.get_as(i)
}

///|
/// - **Overlay**: stdlib-traits
///
/// Handwritten NSDictionary entry points (objc2 `dictionary.rs`).
/// `initWithObjects:forKeys:count:` is a C array of ids; we loop
/// `setObject:forKey:` on `NSMutableDictionary`.

///|
/// Number of entries (`count`).
pub fn NSDictionary::len(self : NSDictionary) -> Int64 {
  self.count().reinterpret_as_int64()
}

///|
/// `true` when the dictionary has no entries.
pub fn NSDictionary::is_empty(self : NSDictionary) -> Bool {
  self.len() == 0L
}

///|
/// `objectForKey:`.
pub fn NSDictionary::get(self : NSDictionary, key : NSObject) -> NSObject? {
  self.object_for_key(key)
}

///|
/// objc2 `NSDictionary::keys`: fast enumeration of the dictionary (keys),
/// with objc2's mutation check — inserting into an `NSMutableDictionary`
/// while this iterator is live aborts with `mutation detected during
/// enumeration`.
pub fn NSDictionary::keys_iter(self : NSDictionary) -> Iter[NSObject] {
  @Objc2Runtime.fast_enumerate(self.as_object()).map(NSObject::from_object)
}

///|
/// objc2 `NSDictionary::objects`: fast enumeration of `-objectEnumerator`.
pub fn NSDictionary::objects_iter(self : NSDictionary) -> Iter[NSObject] {
  @Objc2Runtime.fast_enumerate(self.object_enumerator().as_object()).map(
    NSObject::from_object,
  )
}

///|
/// Iterate `(key, value)` pairs of an `NSDictionary` via `for k, v in dict.iter2()`.
pub fn NSDictionary::iter2(self : NSDictionary) -> Iter2[NSObject, NSObject] {
  let keys = self.keys_iter()
  Iter2(
    Iter(fn() {
      for k in keys {
        if self.get(k) is Some(v) {
          return Some((k, v))
        }
      }
      None
    }),
  )
}

///|
/// Keys and objects must be the same length (objc2 panics otherwise).
pub fn NSDictionary::from_objects(
  keys : ArrayView[NSObject],
  objects : ArrayView[NSObject],
) -> NSDictionary {
  if keys.length() != objects.length() {
    abort("NSDictionary::from_objects: key/object length mismatch")
  }
  let d = NSMutableDictionary::dictionary()
  let n = keys.length()
  let mut i = 0
  while i < n {
    d.set_object_for_key(objects[i], keys[i])
    i = i + 1
  }
  d.as_nsdictionary()
}

///|
/// Build an `NSDictionary` from `(key, value)` pairs of any `ObjCObject` types.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionary::of_pairs(
  pairs : ArrayView[(K, V)],
) -> NSDictionary {
  let d = NSMutableDictionary::dictionary()
  for pair in pairs {
    let (k, v) = pair
    d.set_object_for_key(
      NSObject::from_object(v.as_object()),
      NSObject::from_object(k.as_object()),
    )
  }
  NSDictionary::dictionary_with_dictionary(d.as_nsdictionary())
}

///|
/// Lookup `key` and dynamically cast the value to `V`.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionary::get_as(
  self : NSDictionary,
  key : K,
) -> V? {
  match self.object_for_key(NSObject::from_object(key.as_object())) {
    None => None
    Some(obj) => @Objc2Runtime.cast(obj)
  }
}

///|
/// Lookup a MoonBit `String` key and dynamically cast the value to `V`.
pub fn[V : @Objc2Runtime.ObjCObject] NSDictionary::get_str(
  self : NSDictionary,
  key : String,
) -> V? {
  self.get_as(NSString::of(key))
}

///|
/// Lookup `key` (`dict[key]` / `objectForKey:`).
#alias("_[_]")
pub fn NSMutableDictionary::get(
  self : NSMutableDictionary,
  key : NSObject,
) -> NSObject? {
  self.as_nsdictionary().get(key)
}

///|
/// Insert or overwrite `key` with `val` (`dict[key] = val` / `setObject:forKey:`).
#alias("_[_]=_")
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSMutableDictionary::set(
  self : NSMutableDictionary,
  key : K,
  val : V,
) -> Unit {
  self.set_object_for_key(
    NSObject::from_object(val.as_object()),
    NSObject::from_object(key.as_object()),
  )
}

///|
/// Insert or overwrite `NSString` `key` with `val` (`setObject:forKey:`).
pub fn[V : @Objc2Runtime.ObjCObject] NSMutableDictionary::put_str(
  self : NSMutableDictionary,
  key : String,
  val : V,
) -> Unit {
  self.set(NSString::of(key), val)
}

///|
/// Sets `key` to `val` (`setObject:forKey:`; the key is copied, as in Objective-C).
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSMutableDictionary::put_obj(
  self : NSMutableDictionary,
  key : K,
  val : V,
) -> Unit {
  self.set(key, val)
}

///|
/// Statically-typed wrapper around `NSDictionary` with keys of type `K` and values of type `V`.
#warnings("-unused_type_variable")
pub struct NSDictionaryOf[K, V](NSDictionary)

///|
/// Typed view of `dict`. No copy and no entry check: the caller asserts every key is a `K` and every value a `V`.
pub fn[K, V] NSDictionaryOf::from_nsdictionary(
  dict : NSDictionary,
) -> NSDictionaryOf[K, V] {
  NSDictionaryOf(dict)
}

///|
/// The untyped `NSDictionary` behind this view (no copy).
pub fn[K, V] NSDictionaryOf::as_nsdictionary(
  self : NSDictionaryOf[K, V],
) -> NSDictionary {
  self.0
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSDictionaryOf[K, V] with fn as_object(
  self,
) {
  self.0.as_object()
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSDictionaryOf[K, V] with fn from_object(
  raw,
) {
  NSDictionaryOf(NSDictionary::from_object(raw))
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSDictionaryOf[K, V] with fn static_class() {
  NSDictionary::static_class()
}

///|
pub extend NSDictionaryOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl[K, V] Eq for NSDictionaryOf[K, V] with fn equal(self, other) {
  self.0 == other.0
}

///|
pub extend NSDictionaryOf with Eq::{equal, not_equal}

///|
pub impl[K, V] Hash for NSDictionaryOf[K, V] with fn hash_combine(self, hasher) {
  self.0.hash_combine(hasher)
}

///|
pub extend NSDictionaryOf with Hash::{hash_combine, hash}

///|
pub impl[K, V] Show for NSDictionaryOf[K, V] with fn output(self, logger) {
  self.0.output(logger)
}

///|
pub extend NSDictionaryOf with Show::{output, to_string}

///|
/// Create an empty `NSDictionaryOf[K, V]`.
pub fn[K, V] NSDictionaryOf::empty() -> NSDictionaryOf[K, V] {
  NSDictionaryOf(NSDictionary::dictionary())
}

///|
/// Create an `NSDictionaryOf[K, V]` from a slice or array of `(K, V)` pairs.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::from_pairs(
  pairs : ArrayView[(K, V)],
) -> NSDictionaryOf[K, V] {
  NSDictionaryOf(NSDictionary::of_pairs(pairs))
}

///|
/// Number of key-value entries in the dictionary.
pub fn[K, V] NSDictionaryOf::len(self : NSDictionaryOf[K, V]) -> Int32 {
  self.0.len().to_int()
}

///|
/// True when the dictionary has no entries.
pub fn[K, V] NSDictionaryOf::is_empty(self : NSDictionaryOf[K, V]) -> Bool {
  self.0.is_empty()
}

///|
/// Look up the value associated with `key` (`dict[key]` / `-objectForKey:`).
#alias("_[_]")
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::get(
  self : NSDictionaryOf[K, V],
  key : K,
) -> V? {
  match self.0.object_for_key(NSObject::from_object(key.as_object())) {
    None => None
    Some(obj) => Some(V::from_object(obj.as_object()))
  }
}

///|
/// Look up an `NSString`-keyed entry from a zero-copy `StringView` slice.
pub fn[K, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::get_str_view(
  self : NSDictionaryOf[K, V],
  key : StringView,
) -> V? {
  match self.0.object_for_key(NSString::from_view(key).as_nsobject()) {
    None => None
    Some(obj) => Some(V::from_object(obj.as_object()))
  }
}

///|
/// True when `key` is present in the dictionary.
pub fn[K : @Objc2Runtime.ObjCObject, V] NSDictionaryOf::contains_key(
  self : NSDictionaryOf[K, V],
  key : K,
) -> Bool {
  self.0.object_for_key(NSObject::from_object(key.as_object())) is Some(_)
}

///|
/// Return all keys as a MoonBit `Array[K]`.
pub fn[K : @Objc2Runtime.ObjCObject, V] NSDictionaryOf::keys(
  self : NSDictionaryOf[K, V],
) -> Array[K] {
  NSArrayOf::from_nsarray(self.0.all_keys().as_nsarray()).to_array()
}

///|
/// Return all values as a MoonBit `Array[V]`.
pub fn[K, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::values(
  self : NSDictionaryOf[K, V],
) -> Array[V] {
  NSArrayOf::from_nsarray(self.0.all_values().as_nsarray()).to_array()
}

///|
/// Return all `(K, V)` entries as a MoonBit `Array[(K, V)]`.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::to_array(
  self : NSDictionaryOf[K, V],
) -> Array[(K, V)] {
  let ks = self.keys()
  let out : Array[(K, V)] = Array(capacity=ks.length())
  for k in ks {
    if self.get(k) is Some(v) {
      out.push((k, v))
    }
  }
  out
}

///|
/// Statically-typed wrapper around `NSMutableDictionary` with keys `K` and values `V`.
#warnings("-unused_type_variable")
pub struct NSMutableDictionaryOf[K, V](NSMutableDictionary)

///|
/// Typed view of `dict`. No copy and no entry check: the caller asserts every key is a `K` and every value a `V`.
pub fn[K, V] NSMutableDictionaryOf::from_nsmutabledictionary(
  dict : NSMutableDictionary,
) -> NSMutableDictionaryOf[K, V] {
  NSMutableDictionaryOf(dict)
}

///|
/// The untyped `NSMutableDictionary` behind this view (no copy).
pub fn[K, V] NSMutableDictionaryOf::as_nsmutabledictionary(
  self : NSMutableDictionaryOf[K, V],
) -> NSMutableDictionary {
  self.0
}

///|
/// The same dictionary as an untyped `NSDictionary` (no copy).
pub fn[K, V] NSMutableDictionaryOf::as_nsdictionary(
  self : NSMutableDictionaryOf[K, V],
) -> NSDictionary {
  self.0.as_nsdictionary()
}

///|
/// Immutable typed view of the same dictionary (no copy; later mutations are visible through it).
pub fn[K, V] NSMutableDictionaryOf::as_nsdictionary_of(
  self : NSMutableDictionaryOf[K, V],
) -> NSDictionaryOf[K, V] {
  NSDictionaryOf(self.0.as_nsdictionary())
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSMutableDictionaryOf[K, V] with fn as_object(
  self,
) {
  self.0.as_object()
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSMutableDictionaryOf[K, V] with fn from_object(
  raw,
) {
  NSMutableDictionaryOf(NSMutableDictionary::from_object(raw))
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSMutableDictionaryOf[K, V] with fn static_class() {
  NSMutableDictionary::static_class()
}

///|
pub extend NSMutableDictionaryOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl[K, V] Eq for NSMutableDictionaryOf[K, V] with fn equal(self, other) {
  self.0 == other.0
}

///|
pub extend NSMutableDictionaryOf with Eq::{equal, not_equal}

///|
pub impl[K, V] Hash for NSMutableDictionaryOf[K, V] with fn hash_combine(
  self,
  hasher,
) {
  self.0.hash_combine(hasher)
}

///|
pub extend NSMutableDictionaryOf with Hash::{hash_combine, hash}

///|
pub impl[K, V] Show for NSMutableDictionaryOf[K, V] with fn output(self, logger) {
  self.0.output(logger)
}

///|
pub extend NSMutableDictionaryOf with Show::{output, to_string}

///|
/// Create a new empty `NSMutableDictionaryOf[K, V]`.
pub fn[K, V] NSMutableDictionaryOf::new() -> NSMutableDictionaryOf[K, V] {
  NSMutableDictionaryOf(NSMutableDictionary::dictionary())
}

///|
/// Create a new `NSMutableDictionaryOf[K, V]` from a slice or array of `(K, V)` pairs.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSMutableDictionaryOf::from_pairs(
  pairs : ArrayView[(K, V)],
) -> NSMutableDictionaryOf[K, V] {
  let out : NSMutableDictionaryOf[K, V] = NSMutableDictionaryOf::new()
  for pair in pairs {
    let (k, v) = pair
    out.set(k, v)
  }
  out
}

///|
/// Number of entries (`count`).
pub fn[K, V] NSMutableDictionaryOf::len(
  self : NSMutableDictionaryOf[K, V],
) -> Int32 {
  self.0.as_nsdictionary().len().to_int()
}

///|
/// `true` when the dictionary has no entries.
pub fn[K, V] NSMutableDictionaryOf::is_empty(
  self : NSMutableDictionaryOf[K, V],
) -> Bool {
  self.0.as_nsdictionary().is_empty()
}

///|
#alias("_[_]")
/// Value for `key` (`objectForKey:`), or `None` when absent.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSMutableDictionaryOf::get(
  self : NSMutableDictionaryOf[K, V],
  key : K,
) -> V? {
  self.as_nsdictionary_of().get(key)
}

///|
/// Insert or overwrite `key` with `value` (`dict[key] = value` / `-setObject:forKey:`).
#alias("_[_]=_")
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSMutableDictionaryOf::set(
  self : NSMutableDictionaryOf[K, V],
  key : K,
  value : V,
) -> Unit {
  self.0.set_object_for_key(
    NSObject::from_object(value.as_object()),
    NSObject::from_object(key.as_object()),
  )
}

///|
/// Remove the entry for `key` (`-removeObjectForKey:`).
pub fn[K : @Objc2Runtime.ObjCObject, V] NSMutableDictionaryOf::remove(
  self : NSMutableDictionaryOf[K, V],
  key : K,
) -> Unit {
  self.0.remove_object_for_key(NSObject::from_object(key.as_object()))
}

///|
/// Remove all entries (`-removeAllObjects`).
pub fn[K, V] NSMutableDictionaryOf::clear(
  self : NSMutableDictionaryOf[K, V],
) -> Unit {
  self.0.remove_all_objects()
}

///|
/// True when `key` is present (`-objectForKey:` is non-nil).
pub fn[K : @Objc2Runtime.ObjCObject, V] NSMutableDictionaryOf::contains_key(
  self : NSMutableDictionaryOf[K, V],
  key : K,
) -> Bool {
  self.as_nsdictionary_of().contains_key(key)
}

///|
/// Lazy `Iter[K]` over the keys (fast enumeration). Mutating `self` while
/// the iterator is live aborts; collect `keys()` first to remove in a loop.
pub fn[K : @Objc2Runtime.ObjCObject, V] NSMutableDictionaryOf::keys_iter(
  self : NSMutableDictionaryOf[K, V],
) -> Iter[K] {
  self.as_nsdictionary_of().keys_iter()
}

///|
/// Lazy `Iter[V]` over the values (`-objectEnumerator`).
pub fn[K, V : @Objc2Runtime.ObjCObject] NSMutableDictionaryOf::values_iter(
  self : NSMutableDictionaryOf[K, V],
) -> Iter[V] {
  self.as_nsdictionary_of().values_iter()
}

///|
/// Lazy `(key, value)` pairs: `for k, v in dict.iter2() { ... }`.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSMutableDictionaryOf::iter2(
  self : NSMutableDictionaryOf[K, V],
) -> Iter2[K, V] {
  self.as_nsdictionary_of().iter2()
}

///|
/// All keys as a MoonBit `Array[K]` (a snapshot; safe to mutate `self` while
/// looping over it).
pub fn[K : @Objc2Runtime.ObjCObject, V] NSMutableDictionaryOf::keys(
  self : NSMutableDictionaryOf[K, V],
) -> Array[K] {
  self.as_nsdictionary_of().keys()
}

///|
/// All values as a MoonBit `Array[V]` (a snapshot).
pub fn[K, V : @Objc2Runtime.ObjCObject] NSMutableDictionaryOf::values(
  self : NSMutableDictionaryOf[K, V],
) -> Array[V] {
  self.as_nsdictionary_of().values()
}

///|
/// Iterate typed keys of an `NSDictionaryOf[K, V]` via fast enumeration.
pub fn[K : @Objc2Runtime.ObjCObject, V] NSDictionaryOf::keys_iter(
  self : NSDictionaryOf[K, V],
) -> Iter[K] {
  @Objc2Runtime.fast_enumerate(self.0.as_object()).map(K::from_object)
}

///|
/// Iterate typed values of an `NSDictionaryOf[K, V]` via `-objectEnumerator`.
pub fn[K, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::values_iter(
  self : NSDictionaryOf[K, V],
) -> Iter[V] {
  @Objc2Runtime.fast_enumerate(self.0.object_enumerator().as_object()).map(
    V::from_object,
  )
}

///|
/// Iterate typed `(key, value)` pairs of an `NSDictionaryOf[K, V]` via
/// `for k, v in dict.iter2()`.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::iter2(
  self : NSDictionaryOf[K, V],
) -> Iter2[K, V] {
  let keys = self.keys_iter()
  Iter2(
    Iter(fn() {
      for k in keys {
        if self.get(k) is Some(v) {
          return Some((k, v))
        }
      }
      None
    }),
  )
}

///|
/// `-count` (Apple name; `len` is the MoonBit one).
pub fn[K, V] NSDictionaryOf::count(self : NSDictionaryOf[K, V]) -> UInt64 {
  self.0.count()
}

///|
/// `-objectForKey:`, typed.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::object_for_key(
  self : NSDictionaryOf[K, V],
  key : K,
) -> V? {
  self.get(key)
}

///|
/// Value for a string key (`NSDictionary::get_str`), typed.
pub fn[K, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::get_str(
  self : NSDictionaryOf[K, V],
  key : String,
) -> V? {
  match
    self.0.object_for_key(NSObject::from_object(NSString::of(key).as_object())) {
    None => None
    Some(obj) => Some(V::from_object(obj.as_object()))
  }
}

///|
/// Checked cast of the value for `key` (`NSDictionary::get_as`).
pub fn[K, V, K2 : @Objc2Runtime.ObjCObject, U : @Objc2Runtime.ObjCObject] NSDictionaryOf::get_as(
  self : NSDictionaryOf[K, V],
  key : K2,
) -> U? {
  self.0.get_as(key)
}

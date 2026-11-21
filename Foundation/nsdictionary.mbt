///|
/// Handwritten NSDictionary entry points (objc2 `dictionary.rs`).
/// `initWithObjects:forKeys:count:` is a C array of ids; we loop
/// `setObject:forKey:` on `NSMutableDictionary`.

///|
pub fn NSDictionary::len(self : NSDictionary) -> Int64 {
  self.count().reinterpret_as_int64()
}

///|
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
  match self.object_enumerator() {
    None => Iter::empty()
    Some(e) =>
      @Objc2Runtime.fast_enumerate(e.as_object()).map(NSObject::from_object)
  }
}

///|
/// Keys and objects must be the same length (objc2 panics otherwise).
pub fn NSDictionary::from_objects(
  keys : Array[NSObject],
  objects : Array[NSObject],
) -> NSDictionary? {
  if keys.length() != objects.length() {
    abort("NSDictionary::from_objects: key/object length mismatch")
  }
  match NSMutableDictionary::dictionary() {
    None => None
    Some(d) => {
      let n = keys.length()
      let mut i = 0
      while i < n {
        d.set_object_for_key(objects[i], keys[i])
        i = i + 1
      }
      Some(d.as_nsdictionary())
    }
  }
}

///|
/// Build an `NSDictionary` from `(key, value)` pairs of any `ObjCObject` types.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionary::of_pairs(
  pairs : Array[(K, V)],
) -> NSDictionary {
  let d = match NSMutableDictionary::dictionary() {
    Some(m) => m
    None => abort("NSMutableDictionary::dictionary returned nil")
  }
  for pair in pairs {
    let (k, v) = pair
    d.set_object_for_key(
      NSObject::from_object(v.as_object()),
      NSObject::from_object(k.as_object()),
    )
  }
  match NSDictionary::dictionary_with_dictionary(d.as_nsdictionary()) {
    Some(imm) => imm
    None => d.as_nsdictionary()
  }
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
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSMutableDictionary::put_obj(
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
/// Statically-typed wrapper around `NSDictionary` with keys of type `K` and values of type `V`.
#warnings("-unused_type_variable")
pub struct NSDictionaryOf[K, V] {
  priv raw : NSDictionary
}

///|
pub fn[K, V] NSDictionaryOf::from_nsdictionary(
  dict : NSDictionary,
) -> NSDictionaryOf[K, V] {
  { raw: dict }
}

///|
pub fn[K, V] NSDictionaryOf::as_nsdictionary(
  self : NSDictionaryOf[K, V],
) -> NSDictionary {
  self.raw
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSDictionaryOf[K, V] with as_object(
  self,
) {
  self.raw.as_object()
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSDictionaryOf[K, V] with from_object(
  raw,
) {
  { raw: NSDictionary::from_object(raw) }
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSDictionaryOf[K, V] with static_class() {
  NSDictionary::static_class()
}

///|
pub extend NSDictionaryOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
}

///|
pub impl[K, V] Eq for NSDictionaryOf[K, V] with equal(self, other) {
  self.raw == other.raw
}

///|
pub extend NSDictionaryOf with Eq::{equal, not_equal}

///|
pub impl[K, V] Hash for NSDictionaryOf[K, V] with hash_combine(self, hasher) {
  self.raw.hash_combine(hasher)
}

///|
pub extend NSDictionaryOf with Hash::{hash_combine, hash}

///|
pub impl[K, V] Show for NSDictionaryOf[K, V] with output(self, logger) {
  self.raw.output(logger)
}

///|
pub extend NSDictionaryOf with Show::{output, to_string}

///|
/// Create an empty `NSDictionaryOf[K, V]`.
pub fn[K, V] NSDictionaryOf::empty() -> NSDictionaryOf[K, V] {
  match NSDictionary::dictionary() {
    Some(d) => { raw: d }
    None => abort("NSDictionary::dictionary returned nil")
  }
}

///|
/// Create an `NSDictionaryOf[K, V]` from an array of `(K, V)` pairs.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::from_pairs(
  pairs : Array[(K, V)],
) -> NSDictionaryOf[K, V] {
  { raw: NSDictionary::of_pairs(pairs) }
}

///|
/// Number of key-value entries in the dictionary.
pub fn[K, V] NSDictionaryOf::len(self : NSDictionaryOf[K, V]) -> Int {
  self.raw.len().to_int()
}

///|
/// True when the dictionary has no entries.
pub fn[K, V] NSDictionaryOf::is_empty(self : NSDictionaryOf[K, V]) -> Bool {
  self.raw.is_empty()
}

///|
/// Look up the value associated with `key` (`dict[key]` / `-objectForKey:`).
#alias("_[_]")
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::get(
  self : NSDictionaryOf[K, V],
  key : K,
) -> V? {
  match self.raw.object_for_key(NSObject::from_object(key.as_object())) {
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
  self.raw.object_for_key(NSObject::from_object(key.as_object())) is Some(_)
}

///|
/// Return all keys as a MoonBit `Array[K]`.
pub fn[K : @Objc2Runtime.ObjCObject, V] NSDictionaryOf::keys(
  self : NSDictionaryOf[K, V],
) -> Array[K] {
  match self.raw.all_keys() {
    None => []
    Some(arr) => NSArrayOf::from_nsarray(arr.as_nsarray()).to_array()
  }
}

///|
/// Return all values as a MoonBit `Array[V]`.
pub fn[K, V : @Objc2Runtime.ObjCObject] NSDictionaryOf::values(
  self : NSDictionaryOf[K, V],
) -> Array[V] {
  match self.raw.all_values() {
    None => []
    Some(arr) => NSArrayOf::from_nsarray(arr.as_nsarray()).to_array()
  }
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
pub struct NSMutableDictionaryOf[K, V] {
  priv raw : NSMutableDictionary
}

///|
pub fn[K, V] NSMutableDictionaryOf::from_nsmutabledictionary(
  dict : NSMutableDictionary,
) -> NSMutableDictionaryOf[K, V] {
  { raw: dict }
}

///|
pub fn[K, V] NSMutableDictionaryOf::as_nsmutabledictionary(
  self : NSMutableDictionaryOf[K, V],
) -> NSMutableDictionary {
  self.raw
}

///|
pub fn[K, V] NSMutableDictionaryOf::as_nsdictionary(
  self : NSMutableDictionaryOf[K, V],
) -> NSDictionary {
  self.raw.as_nsdictionary()
}

///|
pub fn[K, V] NSMutableDictionaryOf::as_nsdictionary_of(
  self : NSMutableDictionaryOf[K, V],
) -> NSDictionaryOf[K, V] {
  { raw: self.raw.as_nsdictionary() }
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSMutableDictionaryOf[K, V] with as_object(
  self,
) {
  self.raw.as_object()
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSMutableDictionaryOf[K, V] with from_object(
  raw,
) {
  { raw: NSMutableDictionary::from_object(raw) }
}

///|
pub impl[K, V] @Objc2Runtime.ObjCObject for NSMutableDictionaryOf[K, V] with static_class() {
  NSMutableDictionary::static_class()
}

///|
pub extend NSMutableDictionaryOf with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
}

///|
pub impl[K, V] Eq for NSMutableDictionaryOf[K, V] with equal(self, other) {
  self.raw == other.raw
}

///|
pub extend NSMutableDictionaryOf with Eq::{equal, not_equal}

///|
pub impl[K, V] Hash for NSMutableDictionaryOf[K, V] with hash_combine(
  self,
  hasher,
) {
  self.raw.hash_combine(hasher)
}

///|
pub extend NSMutableDictionaryOf with Hash::{hash_combine, hash}

///|
pub impl[K, V] Show for NSMutableDictionaryOf[K, V] with output(self, logger) {
  self.raw.output(logger)
}

///|
pub extend NSMutableDictionaryOf with Show::{output, to_string}

///|
/// Create a new empty `NSMutableDictionaryOf[K, V]`.
pub fn[K, V] NSMutableDictionaryOf::new() -> NSMutableDictionaryOf[K, V] {
  match NSMutableDictionary::dictionary() {
    Some(d) => { raw: d }
    None => abort("NSMutableDictionary::dictionary returned nil")
  }
}

///|
/// Create a new `NSMutableDictionaryOf[K, V]` from an array of `(K, V)` pairs.
pub fn[K : @Objc2Runtime.ObjCObject, V : @Objc2Runtime.ObjCObject] NSMutableDictionaryOf::from_pairs(
  pairs : Array[(K, V)],
) -> NSMutableDictionaryOf[K, V] {
  let out : NSMutableDictionaryOf[K, V] = NSMutableDictionaryOf::new()
  for pair in pairs {
    let (k, v) = pair
    out.set(k, v)
  }
  out
}

///|
pub fn[K, V] NSMutableDictionaryOf::len(
  self : NSMutableDictionaryOf[K, V],
) -> Int {
  self.raw.as_nsdictionary().len().to_int()
}

///|
pub fn[K, V] NSMutableDictionaryOf::is_empty(
  self : NSMutableDictionaryOf[K, V],
) -> Bool {
  self.raw.as_nsdictionary().is_empty()
}

///|
#alias("_[_]")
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
  self.raw.set_object_for_key(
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
  self.raw.remove_object_for_key(NSObject::from_object(key.as_object()))
}

///|
/// Remove all entries (`-removeAllObjects`).
pub fn[K, V] NSMutableDictionaryOf::clear(
  self : NSMutableDictionaryOf[K, V],
) -> Unit {
  self.raw.remove_all_objects()
}

///|
/// `-count` (Apple name; `len` is the MoonBit one).
pub fn[K, V] NSDictionaryOf::count(self : NSDictionaryOf[K, V]) -> UInt64 {
  self.raw.count()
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
  match self.raw.object_for_key(NSObject::from_object(NSString::of(key).as_object())) {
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
  self.raw.get_as(key)
}
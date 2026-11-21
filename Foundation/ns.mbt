///|
/// Runtime `Object` so generated stubs typecheck in this package.
/// `Class` / `Sel` are `#external` (no unwrap). CFType is from
/// `opraying/objc2/CoreFoundation` (objc2-foundation uses CF types).
///
/// Handwritten vs objc2 `src/*.rs` (28 files):
/// - Cover: string, array, set, data, dictionary, number, error, range,
///   comparison_result, url, bundle, thread, exception, geometry, process_info.
/// - Init-family skip (double-wrap): uuid, attributed_string `from_nsstring`.
/// - Cannot: decimal bitfields, ns_consumed, fast_enumeration_state.
/// - Skip (Rust-only): Display/Debug/ToOwned/iter/enumerator/copying
///   traits, generics (`NSArray<T>`), macros (`ns_string!`), Send/Sync
///   (`user_defaults.rs`), util pointer casts, value.rs generic Encode.
pub using @Objc2Runtime { type Object, type NullableObject, type Class, type Sel }
/// Re-export of `@CoreFoundation.CFType` so Foundation users can name CF values without importing CoreFoundation.
pub using @CoreFoundation { type CFType }

///|
/// Object-typed wrappers over the generated class methods.
/// Prefer typed `NSString::from_str` / `NSArray::from_objects`.
/// These `nsstring_*` names wrap `Object` for hello-era callers.

///|
/// Typed `NSString::from_str` then `as_object`.
pub fn nsstring_from_utf8(utf8 : Bytes) -> Object? {
  match NSString::from_utf8(utf8) {
    None => None
    Some(s) => Some(s.as_object())
  }
}

///|
/// `-[NSString length]`.
pub fn nsstring_len(s : Object) -> Int64 {
  NSString::from_object(s).length().reinterpret_as_int64()
}

///|
/// `-[NSString UTF8String]`.
pub fn nsstring_utf8(s : Object) -> Bytes {
  NSString::from_object(s).utf8_string()
}

///|
/// `-[NSObject isEqual:]`.
pub fn nsobject_equal(a : Object, b : Object) -> Bool {
  NSObject::from_object(a).is_equal(NSObject::from_object(b))
}

///|
/// `-[NSObject hash]`.
pub fn nsobject_hash_of(obj : Object) -> Int64 {
  NSObject::from_object(obj).hash().reinterpret_as_int64()
}

///|
/// `+[NSData dataWithBytes:length:]`. Family Other: +0 then retain. Nil → None.
pub fn nsdata_from_bytes(bytes : Bytes) -> Object? {
  match NSData::data_with_bytes_length(bytes, bytes.length().to_uint64()) {
    None => None
    Some(d) => Some(d.as_object())
  }
}

///|
/// `-[NSData length]`.
pub fn nsdata_len(d : Object) -> Int64 {
  NSData::from_object(d).length().reinterpret_as_int64()
}

///|
/// `-[NSObject class]`. Immortal Class; Nil → None.
pub fn nsobject_class_of(obj : Object) -> Class? {
  @Objc2Runtime.adopt_class(NSObject::from_object(obj).class())
}

///|
/// `-[NSObject isKindOfClass:]`.
pub fn nsobject_is_kind_of(obj : Object, cls : Class) -> Bool {
  NSObject::from_object(obj).is_kind_of_class(cls)
}

///|
/// `-[NSObject respondsToSelector:]`.
pub fn nsobject_responds_to(obj : Object, sel : Sel) -> Bool {
  NSObject::from_object(obj).responds_to_selector(sel)
}

///|
/// `+[NSString stringWithString:]`. Family Other. Nil → None.
pub fn nsstring_from_string(s : Object) -> Object? {
  match NSString::string_with_string(NSString::from_object(s)) {
    None => None
    Some(t) => Some(t.as_object())
  }
}

///|
/// `-[NSString isEqualToString:]`.
pub fn nsstring_equal(a : Object, b : Object) -> Bool {
  NSString::from_object(a).is_equal_to_string(NSString::from_object(b))
}

///|
/// `-[NSString hasPrefix:]`.
pub fn nsstring_has_prefix(s : Object, prefix : Object) -> Bool {
  NSString::from_object(s).has_prefix(NSString::from_object(prefix))
}

///|
/// `-[NSString lowercaseString]`. Family Other. Nil → None.
pub fn nsstring_lower(s : Object) -> Object? {
  match NSString::from_object(s).lowercase_string() {
    None => None
    Some(t) => Some(t.as_object())
  }
}

///|
/// `-[NSString stringByAppendingString:]`. Family Other. Nil → None.
pub fn nsstring_append(s : Object, other : Object) -> Object? {
  match NSString::from_object(s).string_by_appending_string(
    NSString::from_object(other),
  ) {
    None => None
    Some(t) => Some(t.as_object())
  }
}

///|
/// `+[NSArray arrayWithObject:]`. Family Other: +0 then retain. Nil → None.
pub fn nsarray_from_object(obj : Object) -> Object? {
  match NSArray::array_with_object(NSObject::from_object(obj)) {
    None => None
    Some(a) => Some(a.as_object())
  }
}

///|
/// `+[NSArray array]`. Empty immutable array. Nil → None.
pub fn nsarray_empty() -> Object? {
  match NSArray::array() {
    None => None
    Some(a) => Some(a.as_object())
  }
}

///|
/// `+[NSMutableArray array]`. Empty mutable array. Nil → None.
pub fn nsmutablearray_empty() -> Object? {
  match NSMutableArray::array() {
    None => None
    Some(a) => Some(a.as_object())
  }
}

///|
/// `-[NSMutableArray addObject:]`.
pub fn nsmutablearray_add(arr : Object, obj : Object) -> Unit {
  NSMutableArray::from_object(arr).add_object(NSObject::from_object(obj))
}

///|
/// `+[NSDictionary dictionaryWithObject:forKey:]`. Family Other. Nil → None.
pub fn nsdictionary_from_pair(value : Object, key : Object) -> Object? {
  match NSDictionary::dictionary_with_object_for_key(
    NSObject::from_object(value),
    NSObject::from_object(key),
  ) {
    None => None
    Some(d) => Some(d.as_object())
  }
}

///|
/// `-[NSDictionary objectForKey:]`. Missing key → None.
pub fn nsdictionary_get(dict : Object, key : Object) -> Object? {
  match NSDictionary::from_object(dict).object_for_key(NSObject::from_object(key)) {
    None => None
    Some(v) => Some(v.as_object())
  }
}

///|
/// `+[NSNumber numberWithInteger:]`. Family Other. Nil → None.
pub fn nsnumber_from_int(n : Int64) -> Object? {
  match NSNumber::number_with_integer(n) {
    None => None
    Some(num) => Some(num.as_object())
  }
}

///|
/// `-[NSNumber integerValue]`.
pub fn nsnumber_int(n : Object) -> Int64 {
  NSNumber::from_object(n).integer_value()
}

///|
/// `-[NSArray count]`.
pub fn nsarray_len(a : Object) -> Int64 {
  NSArray::from_object(a).count().reinterpret_as_int64()
}

///|
/// `-[NSArray objectAtIndex:]`. Bounds-unchecked. Nil → None.
pub fn nsarray_at(a : Object, i : Int64) -> Object? {
  match NSArray::from_object(a).object_at_index(i.reinterpret_as_uint64()) {
    None => None
    Some(v) => Some(v.as_object())
  }
}

// Dictionaries.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "dictionary: test_keys_and_objects and test_arrays" {
  let dict = port_sample_dict("abcd")
  let keys = need(dict.all_keys(), "allKeys")
  let objs = need(dict.all_values(), "allValues")
  assert_eq(keys.len(), 1)
  assert_eq(objs.len(), 1)
  assert_eq(port_str_of(keys.get(0)), "abcd")
  let k0 = need(keys.get(0), "k0")
  assert_true(
    port_same(need(objs.get(0), "o0"), need(dict.object_for_key(k0), "lookup")),
  )
}

///|
test "dictionary: test_iter_keys and test_iter_objects" {
  let dict = port_sample_dict("abcd")
  let n = Ref(0)
  let key = Ref("")
  let saw_obj = Ref(false)
  dict.enumerate_keys_and_objects_using_block(fn(k, _v) {
    n.val = n.val + 1
    key.val = @Foundation.NSString::from_object(k).to_str()
    saw_obj.val = true
    false
  })
  assert_eq(n.val, 1)
  assert_eq(key.val, "abcd")
  assert_true(saw_obj.val)
}

///|
test "dictionary: new_different_lengths" {
  let keys = @Foundation.NSArray::of([port_ns("a"), port_ns("b"), port_ns("c")])
  let objs = @Foundation.NSArray::of(
    [need(@Foundation.NSObject::new(), "1"), need(@Foundation.NSObject::new(), "2")],
  )
  ignore(@Objc2Runtime.take_exception())
  let dict = @Foundation.NSDictionary::dictionary_with_objects_for_keys(objs, keys)
  assert_true(dict is None)
  let exc = need(@Objc2Runtime.take_exception(), "count mismatch exception")
  let msg = port_exc_text(exc)
  assert_true(msg.contains("NSInvalidArgumentException"), msg~)
}

// --------------------------------------------------- mutable_dictionary.rs

///|
test "mutable_dictionary: dict_from_mutable" {
  let key = need(@Foundation.NSMutableString::of("a"), "key")
  let val = need(@Foundation.NSMutableString::of("b"), "val")
  let dict = need(@Foundation.NSMutableDictionary::new(), "dict")
  dict.set_object_for_key(val.as_nsobject(), key.as_nsobject())
  // Keys are copied: mutating the original key does not disturb the entry.
  key.append_string(port_ns("zzz"))
  assert_eq(port_str_of(dict.as_nsdictionary().object_for_key(port_ns("a").as_nsobject())), "b")
  assert_true(dict.as_nsdictionary().object_for_key(key.as_nsobject()) is None)
}

///|
test "mutable_dictionary: test_new" {
  assert_true(need(@Foundation.NSMutableDictionary::new(), "new").as_nsdictionary().is_empty())
}

///|
test "mutable_dictionary: test_get" {
  let dict = port_sample_mut_dict().as_nsdictionary()
  assert_true(dict.object_for_key(port_i32(1).as_nsobject()) is Some(_))
  assert_true(dict.object_for_key(port_i32(2).as_nsobject()) is Some(_))
  assert_true(dict.object_for_key(port_i32(4).as_nsobject()) is None)
}

///|
test "mutable_dictionary: test_to_vecs and test_to_array" {
  let dict = port_sample_mut_dict().as_nsdictionary()
  assert_eq(need(dict.all_keys(), "keys").len(), 3)
  assert_eq(need(dict.all_values(), "values").len(), 3)
}

///|
/// objc2 `#[should_panic = "mutation detected during enumeration"]`.
test "panic mutable_dictionary: test_iter_mutation_detection" {
  let dict = port_sample_mut_dict()
  let iter = dict.as_nsdictionary().keys_iter()
  ignore(iter.next())
  dict.set_object_for_key(
    need(@Foundation.NSObject::new(), "obj"),
    need(@Foundation.NSNumber::new_usize(1UL), "1").as_nsobject(),
  )
  ignore(iter.next())
}

///|
test "mutable_dictionary: keys_iter and objects_iter" {
  let dict = port_sample_mut_dict().as_nsdictionary()
  let keys = dict.keys_iter().map(fn(k) { @Foundation.NSNumber::from_object(k.as_object()).as_i32() }).collect()
  keys.sort()
  assert_eq(keys, [1, 2, 3])
  assert_eq(dict.objects_iter().count(), 3)
  // Same steps as the panic test, through the raising cursor.
  let mdict = port_sample_mut_dict()
  let e = @Objc2Runtime.FastEnumerator::new(mdict.as_object())
  ignore(e.try_next())
  mdict.set_object_for_key(
    need(@Foundation.NSObject::new(), "obj"),
    need(@Foundation.NSNumber::new_usize(1UL), "1").as_nsobject(),
  )
  let res = try Ok(e.try_next()) catch { err => Err(err) }
  assert_true(res is Err(@Objc2Runtime.MutationDetected))
}

///|
test "mutable_dictionary: test_insert" {
  let dict = need(@Foundation.NSMutableDictionary::new(), "dict")
  for k in [1, 2, 3, 1] {
    dict.set_object_for_key(
      need(@Foundation.NSObject::new(), "v"),
      port_i32(k).as_nsobject(),
    )
  }
  assert_eq(dict.as_nsdictionary().len(), 3L)
}

///|
test "mutable_dictionary: test_remove" {
  let dict = port_sample_mut_dict()
  assert_eq(dict.as_nsdictionary().len(), 3L)
  for k in [1, 2, 1, 4] {
    dict.remove_object_for_key(port_i32(k).as_nsobject())
  }
  assert_eq(dict.as_nsdictionary().len(), 1L)
  assert_true(dict.as_nsdictionary().object_for_key(port_i32(3).as_nsobject()) is Some(_))
}

///|
test "mutable_dictionary: test_clear" {
  let dict = port_sample_mut_dict()
  assert_eq(dict.as_nsdictionary().len(), 3L)
  dict.remove_all_objects()
  assert_true(dict.as_nsdictionary().is_empty())
}

// ------------------------------------------------------- __ns_macros/*.rs

///|
test "ns_dictionary: empty" {
  assert_eq(need(@Foundation.NSDictionary::new(), "new").len(), 0L)
  assert_eq(need(@Foundation.NSDictionary::from_objects([], []), "empty").len(), 0L)
}

///|
test "ns_dictionary: duplicate_keys" {
  let foo = port_ns("foo")
  let dict = need(
    @Foundation.NSDictionary::from_objects(
      [foo.as_nsobject(), foo.as_nsobject()],
      [port_ns("bar1").as_nsobject(), port_ns("bar2").as_nsobject()],
    ),
    "dict",
  )
  assert_eq(dict.len(), 1L)
  let v = @Foundation.NSString::from_object(
    need(dict.object_for_key(foo.as_nsobject()), "foo").as_object(),
  )
  assert_true(v.has_prefix(port_ns("bar")))
}

// --------------------------------------------------------------- number.rs

///|
test "NSDictionary from_objects get" {
  let key = need(@Foundation.NSString::from_str(b"abcd"), "key")
  let miss = need(@Foundation.NSString::from_str(b"abcde"), "miss")
  let obj = need(@Foundation.NSObject::new(), "obj")
  let dict = need(
    @Foundation.NSDictionary::from_objects(
      [key.as_nsobject()],
      [obj],
    ),
    "dict",
  )
  assert_eq(dict.len(), 1L)
  match dict.get(key.as_nsobject()) {
    None => abort("missing key")
    Some(_) => ()
  }
  match dict.get(miss.as_nsobject()) {
    None => ()
    Some(_) => abort("unexpected key")
  }
  let keys = need(dict.all_keys(), "allKeys")
  assert_eq(keys.len(), 1)
}
// ----------------------------------------- dictionary.rs (root-class keys)

///|
test "dictionary: no_copy" {
  let cls = port_base_class(b"NoCopy")
  port_add(cls, b"hash", IdentityHash)
  port_add(cls, b"isEqual:", IdentityIsEqual)
  @Objc2Runtime.register_class_pair(cls)
  let msg = need(port_from_base_class(cls), "expected an exception")
  assert_true(msg.contains("does not recognize: -[NoCopy copyWithZone:]"), msg~)
}

///|
test "dictionary: no_is_equal_hash" {
  let cls = port_base_class(b"NoIsEqualHash")
  port_add(cls, b"copyWithZone:", CopyCreateInstance)
  @Objc2Runtime.register_class_pair(cls)
  let msg = need(port_from_base_class(cls), "expected an exception")
  assert_true(msg.contains("does not recognize: -[NoIsEqualHash hash]"), msg~)
}

///|
test "dictionary: root_object" {
  let cls = port_base_class(b"RootObject")
  port_add(cls, b"copyWithZone:", CopySendNew)
  port_add(cls, b"hash", IdentityHash)
  port_add(cls, b"isEqual:", IdentityIsEqual)
  @Objc2Runtime.register_class_pair(cls)
  assert_true(port_from_base_class(cls) is None)
}
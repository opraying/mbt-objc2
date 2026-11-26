// Dictionaries.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "cf_dictionary: duplicate_keys" {
  let foo = port_str("foo")
  let dict = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (foo.raw(), port_str("bar1").raw()),
      (foo.raw(), port_str("bar2").raw()),
    ]),
    "dict",
  )
  assert_eq(@CoreFoundation.cf_dictionary_count(dict.raw()), 1L)
  let got = need(
    @CoreFoundation.cf_dictionary_get(dict.raw(), foo.raw()),
    "foo",
  )
  assert_true(
    @CoreFoundation.cf_string_has_prefix(
      @CoreFoundation.CFString::from_cftype(got),
      port_str("bar").raw(),
    ),
  )
  dict.release()
}

// ------------------------------------------------------------ date.rs

///|
test "dictionary: empty" {
  let alloc = @CoreFoundation.cf_null()
  let null_p = @Objc2Runtime.Ptr::null()
  let dict1 = need(
    @CoreFoundation.cf_dictionary_create(
      alloc, null_p, null_p, 0L, null_p, null_p,
    ),
    "dict1",
  )
  let dict2 = need(
    @CoreFoundation.cf_dictionary_create(
      alloc, null_p, null_p, 0L, null_p, null_p,
    ),
    "dict2",
  )
  assert_true(dict1 == dict2)
  assert_eq(@CoreFoundation.cf_dictionary_count(dict1.raw()), 0L)
  assert_true(
    @CoreFoundation.cf_dictionary_get(dict1.raw(), dict1.raw()) is None,
  )
  assert_false(
    @CoreFoundation.cf_dictionary_contains_key(dict1.raw(), dict1.raw()),
  )
  assert_false(
    @CoreFoundation.cf_dictionary_contains_value(dict1.raw(), dict1.raw()),
  )
  dict1.release()
  dict2.release()
}

///|
test "dictionary: mutable_dictionary" {
  let dict = need(@CoreFoundation.cf_mutable_dictionary(), "dict")
  let d = dict.raw()
  let get = fn(k : String) {
    match @CoreFoundation.cf_dictionary_get(d, port_str(k).raw()) {
      Some(v) => Some(port_to_string(@CoreFoundation.CFString::from_cftype(v)))
      None => None
    }
  }
  @CoreFoundation.cf_dictionary_add_value(
    d,
    port_str("a").raw(),
    port_str("b").raw(),
  )
  @CoreFoundation.cf_dictionary_add_value(
    d,
    port_str("c").raw(),
    port_str("d").raw(),
  )
  assert_eq(@CoreFoundation.cf_dictionary_count(d), 2L)
  // add does not overwrite.
  @CoreFoundation.cf_dictionary_add_value(
    d,
    port_str("c").raw(),
    port_str("e").raw(),
  )
  assert_eq(@CoreFoundation.cf_dictionary_count(d), 2L)
  assert_eq(get("c"), Some("d"))
  @CoreFoundation.cf_dictionary_replace_value(
    d,
    port_str("c").raw(),
    port_str("f").raw(),
  )
  assert_eq(@CoreFoundation.cf_dictionary_count(d), 2L)
  assert_eq(get("c"), Some("f"))
  @CoreFoundation.cf_dictionary_remove_value(d, port_str("a").raw())
  assert_eq(@CoreFoundation.cf_dictionary_count(d), 1L)
  assert_eq(get("a"), None)
  @CoreFoundation.cf_dictionary_remove_all_values(d)
  assert_eq(@CoreFoundation.cf_dictionary_count(d), 0L)
  dict.release()
}

///|
test "dictionary: contains" {
  let dict = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (port_str("key").raw(), port_str("value").raw()),
    ]),
    "dict",
  )
  let d = dict.raw()
  assert_true(
    @CoreFoundation.cf_dictionary_contains_key(d, port_str("key").raw()),
  )
  assert_true(
    @CoreFoundation.cf_dictionary_get(d, port_str("key").raw()) is Some(_),
  )
  assert_false(
    @CoreFoundation.cf_dictionary_contains_key(d, port_str("invalid key").raw()),
  )
  assert_true(
    @CoreFoundation.cf_dictionary_get(d, port_str("invalid key").raw()) is None,
  )
  assert_true(
    @CoreFoundation.cf_dictionary_contains_value(d, port_str("value").raw()),
  )
  assert_false(
    @CoreFoundation.cf_dictionary_contains_value(
      d,
      port_str("invalid value").raw(),
    ),
  )
  dict.release()
}

///|
test "dictionary: heterogenous" {
  let num = fn(v : Int64) { need(@CoreFoundation.cf_number_i64(v), "num") }
  let t = @CoreFoundation.cf_boolean(true)
  let f = @CoreFoundation.cf_boolean(false)
  let dict = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (
        port_str("string key").raw().as_cftype(),
        port_str("a string value").raw().as_cftype(),
      ),
      (num(4L).raw().as_cftype(), num(2L).raw().as_cftype()),
      (t.as_cftype(), f.as_cftype()),
    ]),
    "dict",
  )
  let d = dict.raw()
  assert_eq(@CoreFoundation.cf_dictionary_count(d), 3L)
  let s = need(
    @CoreFoundation.cf_dictionary_get(d, port_str("string key").raw()),
    "s",
  )
  assert_eq(
    port_to_string(@CoreFoundation.CFString::from_cftype(s)),
    "a string value",
  )
  let n = need(@CoreFoundation.cf_dictionary_get(d, num(4L).raw()), "n")
  assert_true(@CoreFoundation.cf_equal(n, num(2L).raw()))
  let b = need(@CoreFoundation.cf_dictionary_get(d, t), "b")
  assert_true(@CoreFoundation.cf_equal(b, f))
  assert_true(@CoreFoundation.cf_dictionary_get(d, f) is None)
  dict.release()
}

///|
test "dictionary: cf_dictionary_from_pairs loop with_raw" {
  let k1 = port_str("k1")
  let k2 = port_str("k2")
  let v1 = port_str("v1")
  let v2 = port_str("v2")
  for _ in 0..<200 {
    let dict = need(
      @CoreFoundation.cf_dictionary_from_pairs([
        (k1.raw(), v1.raw()),
        (k2.raw(), v2.raw()),
      ]),
      "dict",
    )
    assert_eq(@CoreFoundation.cf_dictionary_count(dict.raw()), 2L)
    dict.release()
  }
}

// ------------------------------------------------------------ error.rs

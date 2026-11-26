// Arrays, mutation, and enumeration.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "array: array_with_invalid_pointers" {
  // without_provenance pointer values, NULL callbacks: CF never derefs them.
  let (buf, p) = port_scratch(40)
  let raw = Bytes::from_array(
    [
      ..port_le(0L, 8).to_array(),
      ..port_le(1L, 8).to_array(),
      ..port_le(2L, 8).to_array(),
      ..port_le(3L, 8).to_array(),
      ..port_le(-1L, 8).to_array(),
    ],
  )
  @Objc2Runtime.ptr_write_bytes(p, raw)
  let array = need(
    @CoreFoundation.cf_array_create(
      @CoreFoundation.cf_null(),
      p,
      1L,
      @Objc2Runtime.Ptr::null(),
    ),
    "array",
  )
  assert_eq(@CoreFoundation.cf_array_get_count(array.raw()), 1L)
  let value = @CoreFoundation.cf_array_get_value_at_index(array.raw(), 0L)
  assert_true(@Objc2Runtime.cftype_is_null(value))
  array.release()
  buf.release()
}

///|
test "array: correct_retain_count" {
  // CFRetained::raw() hands out an autoreleased +1 and the test thread never
  // drains a pool, so absolute counts drift; take each raw handle once and
  // assert the same transitions as objc2 as deltas from that baseline.
  let s0 = port_str("some long string that doesn't get small-string optimized")
  let s1 = port_str(
    "another long string that doesn't get small-string optimized",
  )
  let r0 = s0.raw()
  let r1 = s1.raw()
  let base0 = @CoreFoundation.cf_get_retain_count(r0)
  let base1 = @CoreFoundation.cf_get_retain_count(r1)
  let array = need(@CoreFoundation.cf_array_from_values([r0, r1]), "array")
  let arr = array.raw()
  let arr_base = @CoreFoundation.cf_get_retain_count(arr)
  let count = fn(i : Int64) {
    @CoreFoundation.cf_get_retain_count(
      need(@CoreFoundation.cf_array_get_value(arr, i), "elem"),
    )
  }
  // Creating array retains elements.
  assert_eq(count(0L), base0 + 1L)
  assert_eq(count(1L), base1 + 1L)
  // Dropping our references leaves only the array's.
  s0.release()
  s1.release()
  assert_eq(count(0L), base0)
  assert_eq(count(1L), base1)
  // Retaining array doesn't affect retain count of elements.
  let array2 = @CoreFoundation.cf_retain(arr)
  assert_eq(@CoreFoundation.cf_get_retain_count(arr), arr_base + 1L)
  assert_eq(count(0L), base0)
  assert_eq(count(1L), base1)
  // Using retaining API changes retain count.
  let got = need(@CoreFoundation.cf_array_get_retained(arr, 0L), "get")
  assert_eq(count(0L), base0 + 1L)
  got.release()
  assert_eq(count(0L), base0)
  @CoreFoundation.cf_release(array2)
  assert_eq(@CoreFoundation.cf_get_retain_count(arr), arr_base)
  array.release()
}

///|
test "array: iter" {
  let s1 = port_str("a")
  let s2 = port_str("b")
  let array = need(
    @CoreFoundation.cf_array_from_values([s1.raw(), s2.raw(), s1.raw()]),
    "array",
  )
  let got : Array[String] = []
  for i in 0L..<@CoreFoundation.cf_array_count(array.raw()) {
    let v = need(@CoreFoundation.cf_array_get_retained(array.raw(), i), "v")
    got.push(port_to_string(@CoreFoundation.CFString::from_cftype(v.raw())))
    v.release()
  }
  assert_eq(got, ["a", "b", "a"])
  // iter_unchecked: borrowed +0 elements are the same objects.
  let first = need(@CoreFoundation.cf_array_get_value(array.raw(), 0L), "0")
  let last = need(@CoreFoundation.cf_array_get_value(array.raw(), 2L), "2")
  assert_true(
    @Objc2Runtime.cftype_as_ptr(first) == @Objc2Runtime.cftype_as_ptr(s1.raw()),
  )
  assert_true(
    @Objc2Runtime.cftype_as_ptr(last) == @Objc2Runtime.cftype_as_ptr(s1.raw()),
  )
  array.release()
}

///|
test "array: iter_fused" {
  let s1 = port_str("a")
  let s2 = port_str("b")
  let array = need(
    @CoreFoundation.cf_array_from_values([s1.raw(), s2.raw()]),
    "array",
  )
  let v0 = need(@CoreFoundation.cf_array_get_retained(array.raw(), 0L), "0")
  let v1 = need(@CoreFoundation.cf_array_get_retained(array.raw(), 1L), "1")
  assert_true(v0 == s1.cast_unchecked())
  assert_true(v1 == s2.cast_unchecked())
  for _ in 0..<7 {
    assert_true(@CoreFoundation.cf_array_get_retained(array.raw(), 2L) is None)
    assert_true(@CoreFoundation.cf_array_get_value(array.raw(), 2L) is None)
  }
  v0.release()
  v1.release()
  array.release()
}

///|
test "array: mutate" {
  let array = need(@CoreFoundation.cf_mutable_array(capacity=10L), "array")
  @CoreFoundation.cf_array_insert_value_at_index(
    array.raw(),
    0L,
    port_str("a").raw(),
  )
  @CoreFoundation.cf_array_append_value(array.raw(), port_str("c").raw())
  @CoreFoundation.cf_array_insert_value_at_index(
    array.raw(),
    1L,
    port_str("b").raw(),
  )
  assert_eq(@CoreFoundation.cf_array_count(array.raw()), 3L)
  let got : Array[String] = []
  for i in 0L..<3L {
    got.push(
      port_to_string(
        @CoreFoundation.CFString::from_cftype(
          need(@CoreFoundation.cf_array_get_value(array.raw(), i), "v"),
        ),
      ),
    )
  }
  assert_eq(got, ["a", "b", "c"])
  array.release()
}

///|
test "array: cf_array_from_values loop with_raw no autorelease buildup" {
  let s1 = port_str("k1")
  let s2 = port_str("k2")
  for _ in 0..<200 {
    let arr = need(
      @CoreFoundation.cf_array_from_values([s1.raw(), s2.raw()]),
      "arr",
    )
    assert_eq(@CoreFoundation.cf_array_count(arr.raw()), 2L)
    arr.release()
  }
}

// ----------------------------------------------------------- bundle.rs

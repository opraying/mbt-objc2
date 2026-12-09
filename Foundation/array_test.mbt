// Arrays, mutation, and enumeration.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "array: test_two_empty" {
  let a = @Foundation.NSArray::new()
  let b = @Foundation.NSArray::new()
  assert_eq(a.len(), 0L)
  assert_eq(b.len(), 0L)
  assert_true(a.is_equal_to_array(b))
}

///|
test "array: test_creation" {
  let empty = @Foundation.NSArray::from_objects([])
  assert_eq(empty.len(), 0L)
  let a = @Foundation.NSArray::from_objects([
    port_i32(4).as_nsobject(),
    port_i32(2).as_nsobject(),
  ])
  assert_eq(a.len(), 2L)
  assert_true(need(a.get(0L), "a[0]") == port_i32(4).as_nsobject())
  assert_true(need(a.get(1L), "a[1]") == port_i32(2).as_nsobject())
  let m = @Foundation.NSMutableArray::from_objects([
    port_i32(4).as_nsobject(),
    port_i32(2).as_nsobject(),
  ])
  assert_eq(m.as_nsarray().len(), 2L)
  assert_true(m.as_nsarray().is_equal_to_array(a))
  let m0 = @Foundation.NSMutableArray::from_objects([])
  assert_true(m0.as_nsarray().is_empty())
}

///|
test "array: test_len" {
  assert_eq(@Foundation.NSArray::new().len(), 0L)
  assert_eq(port_sample_array(4).len(), 4L)
}

///|
test "array: test_equality" {
  // Distinct NSObjects compare by identity.
  assert_false(port_sample_array(3).is_equal_to_array(port_sample_array(3)))
  assert_true(
    port_sample_number_array(3).is_equal_to_array(port_sample_number_array(3)),
  )
  assert_true(port_sample_number_array(3) == port_sample_number_array(3))
  assert_false(
    port_sample_number_array(3).is_equal_to_array(port_sample_number_array(4)),
  )
}

///|
test "array: test_get" {
  let array = port_sample_array(4)
  let o0 = array.object_at_index(0UL)
  let o3 = array.object_at_index(3UL)
  assert_true(o0 != o3)
  assert_true(port_same(need(array.first_object(), "first"), o0))
  assert_true(port_same(need(array.last_object(), "last"), o3))
  let empty = @Foundation.NSArray::new()
  assert_true(empty.first_object() is None)
  assert_true(empty.last_object() is None)
}

///|
test "array: test_iter" {
  let array = port_sample_number_array(4)
  let vec1 = array.to_objects()
  let vec2 : Array[@Foundation.NSObject] = []
  array.each(fn(o, _) { vec2.push(o) })
  assert_eq(vec1.length(), 4)
  assert_eq(vec2.length(), 4)
  for i in 0..<4 {
    assert_true(vec1[i] == vec2[i])
  }
  let typed : @Foundation.NSArrayOf[@Foundation.NSNumber] = @Foundation.NSArrayOf::from_nsarray(
    array,
  )
  let mut iterations = 0
  for n in typed.iter() {
    assert_eq(n.as_i32(), iterations)
    iterations = iterations + 1
  }
  assert_eq(iterations, 4)
}

///|
test "array: test_objects_in_range" {
  let array = port_sample_array(4)
  let middle = array.subarray_with_range(@Foundation.NSRange::new(1UL, 2UL))
  assert_eq(middle.len(), 2)
  assert_true(port_same(need(middle.get(0), "m0"), need(array.get(1L), "a1")))
  assert_true(port_same(need(middle.get(1), "m1"), need(array.get(2L), "a2")))
  assert_true(
    array.subarray_with_range(@Foundation.NSRange::new(1UL, 0UL)).is_empty(),
  )
  assert_eq(
    array.subarray_with_range(@Foundation.NSRange::new(0UL, 4UL)).len(),
    4,
  )
  // Out-of-range is an NSRangeException trapped by the trampoline.
  ignore(@Objc2Runtime.take_exception())
  // A void send that raises is trapped too (a non-null result would abort).
  @Foundation.NSMutableArray::array().remove_object_at_index(5UL)
  assert_true(@Objc2Runtime.take_exception() is Some(_))
}

///|
test "array: test_access_anyobject" {
  let obj = @Foundation.NSObject::new()
  let array = @Foundation.NSArray::from_objects([obj, obj])
  assert_true(port_same(array.object_at_index(0UL), obj))
  assert_true(port_same(array.object_at_index(1UL), obj))
  let mut n = 0
  array.each(fn(o, _) {
    assert_true(port_same(o, obj)) catch {
      _ => abort("each identity")
    }
    n = n + 1
  })
  assert_eq(n, 2)
}

///|
test "array: test_cast" {
  let array = @Foundation.NSArray::from_objects([
    @Foundation.NSNumber::new_i64(42L).as_nsobject(),
  ])
  let value : @Foundation.NSValue = need(
    @Objc2Runtime.cast(array.object_at_index(0UL)),
    "NSNumber is an NSValue",
  )
  let buf = Bytes::make(8, b'\xff')
  value.get_value(buf)
  assert_eq(buf, b"\x2a\x00\x00\x00\x00\x00\x00\x00")
}

// -------------------------------------------------------- mutable_array.rs

///|
test "mutable_array: test_containing_another_array" {
  let inner = @Foundation.NSMutableArray::new()
  let array = @Foundation.NSMutableArray::from_objects([inner.as_nsobject()])
  let a = array.as_nsarray()
  let first = need(a.first_object(), "first")
  assert_true(port_same(a.object_at_index(0UL), inner.as_nsobject()))
  assert_true(port_same(first, inner.as_nsobject()))
  assert_true(port_same(need(a.last_object(), "last"), inner.as_nsobject()))
  assert_true(first.is_kind_of_class(@Foundation.NSMutableArray::class()))
}

///|
test "mutable_array: test_allowed_mutation_while_iterating" {
  let s0 = @Foundation.NSMutableString::new()
  let s1 = @Foundation.NSMutableString::new()
  let array = @Foundation.NSMutableArray::from_objects([
    s0.as_nsobject(),
    s1.as_nsobject(),
  ])
  let to_add = port_ns("test")
  array
  .as_nsarray()
  .each(fn(o, _) {
    @Foundation.NSMutableString::from_object(o.as_object()).append_string(
      to_add,
    )
  })
  assert_eq(port_str_of(array.as_nsarray().get(0L)), "test")
  assert_eq(port_str_of(array.as_nsarray().get(1L)), "test")
  assert_eq(s0.to_string(), "test")
}

///|
/// objc2 `#[should_panic = "mutation detected during enumeration"]`.
test "panic mutable_array: test_iter_mutation_detection" {
  let array = @Foundation.NSMutableArray::from_objects([
    @Foundation.NSObject::new(),
    @Foundation.NSObject::new(),
  ])
  for item in array.as_nsarray().iter() {
    array.remove_object(item)
  }
}

///|
test "mutable_array: fast enumeration iter and try_next mutation error" {
  let array = port_sample_number_array(20)
  let seen = array
    .iter()
    .map(fn(o) { @Foundation.NSNumber::from_object(o.as_object()).as_i32() })
    .collect()
  assert_eq(seen, Array::makei(20, fn(i) { i }))
  let marr = @Foundation.NSMutableArray::from_objects(array.to_objects())
  let e = @Objc2Runtime.FastEnumerator::new(marr.as_object())
  let first = need(e.try_next(), "first")
  marr.remove_object(@Foundation.NSObject::from_object(first))
  let res = Ok(e.try_next()) catch { err => Err(err) }
  assert_true(res is Err(@Objc2Runtime.MutationDetected))
}

///|
test "mutable_array: test_threaded" {
  let made = Ref(-1L)
  let allocated = Ref(false)
  let q = @Foundation.NSOperationQueue::new()
  q.add_operation_with_block_raw(
    need(
      @Objc2Runtime.with_any_thread_block(fn() {
        @Objc2Runtime.block_void(fn() {
          let a = @Foundation.NSMutableArray::from_objects([
            @Foundation.NSObject::new(),
            @Foundation.NSObject::new(),
          ])
          made.val = a.as_nsarray().len()
        })
      }),
      "b1",
    ),
  )
  q.add_operation_with_block_raw(
    need(
      @Objc2Runtime.with_any_thread_block(fn() {
        @Objc2Runtime.block_void(fn() {
          ignore(@Foundation.NSMutableArray::alloc())
          allocated.val = true
        })
      }),
      "b2",
    ),
  )
  q.wait_until_all_operations_are_finished()
  assert_eq(made.val, 2L)
  assert_true(allocated.val)
}

///|
test "mutable_array: test_to_vec" {
  let array = @Foundation.NSMutableArray::from_objects([
    @Foundation.NSString::new().as_nsobject(),
  ])
  let v = array.as_nsarray().to_objects()
  assert_eq(v.length(), 1)
  assert_eq(port_str_of(Some(v[0])), "")
}

///|
test "mutable_array: test_sort" {
  let strings = @Foundation.NSMutableArray::from_objects([
    port_ns("hello").as_nsobject(),
    port_ns("hi").as_nsobject(),
  ])
  // Typed closure form: the NSComparator Block is built internally.
  strings.sort_using_comparator(fn(a, b) {
    let la = @Foundation.NSString::from_object(a).len_utf16()
    let lb = @Foundation.NSString::from_object(b).len_utf16()
    if la < lb {
      @Foundation.NSComparisonResult::ordered_ascending()
    } else if la > lb {
      @Foundation.NSComparisonResult::ordered_descending()
    } else {
      @Foundation.NSComparisonResult::ordered_same()
    }
  })
  assert_eq(port_str_of(strings.as_nsarray().get(0L)), "hi")
  assert_eq(port_str_of(strings.as_nsarray().get(1L)), "hello")
}

// ----------------------------------------------------------------- iter.rs

///|
test "iter: test_enumerator" {
  let objs : Array[@Foundation.NSObject] = []
  for i in 0..<4 {
    objs.push(@Foundation.NSNumber::new_usize(i.to_uint64()).as_nsobject())
  }
  let array = @Foundation.NSArray::from_objects(objs)
  let mut count = 0
  array.each(fn(obj, i) {
    let n = @Foundation.NSNumber::from_object(obj.as_object())
    assert_eq(n.as_usize(), i.to_uint64()) catch {
      _ => abort("index mismatch")
    }
    count = count + 1
  })
  assert_eq(count, 4)
}

// ------------------------------------------------------------------ set.rs

///|
test "array: toll_free_bridging" {
  let array = @Foundation.NSArray::of([@Foundation.NSNumber::new_bool(true)])
  // Counted on the NSArray itself: CFRetained::raw() may park an extra
  // autoreleased reference, so the box is not used for counting.
  let before = @Objc2Runtime.retain_count(array)
  let cf_array = @Objc2Runtime.bridge_to_cf(array)
  assert_eq(@Objc2Runtime.retain_count(array), before + 1L)
  assert_eq(
    @CoreFoundation.cf_array_count(
      @CoreFoundation.CFArray::from_cftype(cf_array.raw()),
    ),
    1L,
  )
  let back : @Foundation.NSArray = need(
    @Objc2Runtime.bridge_from_cf(cf_array.raw()),
    "CFArray as NSArray",
  )
  assert_true(back == array)
  assert_eq(back.count(), 1UL)
  let held = @Objc2Runtime.retain_count(array)
  cf_array.release()
  // release_now drops exactly our bridged reference. (Absolute counts also
  // include `back` and references raw() parks in the autorelease pool.)
  assert_eq(@Objc2Runtime.retain_count(array), held - 1L)
}

///|
test "NSArray to_objects" {
  let s = need(@Foundation.NSString::from_utf8(b"x"), "x")
  let arr = @Foundation.NSArray::from_objects([s.as_nsobject()])
  let objs = arr.to_objects()
  assert_eq(objs.length(), 1)
}

///|
test "NSArray enumerateObjectsUsingBlock" {
  let a = @Foundation.NSObject::new()
  let b = @Foundation.NSObject::new()
  let arr = @Foundation.NSArray::from_objects([a, b])
  let n = Ref(0)
  let last : Ref[UInt64?] = Ref(None)
  arr.enumerate_objects_using_block(fn(_obj, idx) {
    n.val = n.val + 1
    last.val = Some(idx)
    false
  })
  assert_eq(n.val, 2)
  assert_eq(last.val, Some(1UL))
  let early = Ref(0)
  let stop = need(
    @Objc2Runtime.block_id_idx_stop(fn(_obj, idx) {
      early.val = early.val + 1
      idx == 0UL
    }),
    "stop",
  )
  // Raw form with a prebuilt Block.
  arr.enumerate_objects_using_block_raw(stop)
  assert_eq(early.val, 1)
}

///|
test "NSArray::of get_as to_array and NSDictionary::of_pairs get_str" {
  let xs = @Foundation.NSArray::of([
    @Foundation.NSString::of("one"),
    @Foundation.NSString::of("two"),
  ])
  assert_eq(xs.len(), 2L)
  let first : @Foundation.NSString = need(xs.get_as(0), "xs[0]")
  assert_eq(first.to_string(), "one")
  let round : Array[@Foundation.NSString] = xs.to_array()
  assert_eq(round.length(), 2)
  assert_eq(round[1].to_string(), "two")

  let n1 = @Foundation.NSNumber::new_i64(100L)
  let n2 = @Foundation.NSNumber::new_i64(200L)
  let dict = @Foundation.NSDictionary::of_pairs([
    (@Foundation.NSString::of("k1"), n1),
    (@Foundation.NSString::of("k2"), n2),
  ])
  let got : @Foundation.NSNumber = need(dict.get_str("k2"), "k2")
  assert_eq(got.as_i64(), 200L)
  let miss : @Foundation.NSNumber? = dict.get_str("k3")
  assert_true(miss is None)
}

///|
test "const id * arrays: arrayWithObjects:count: and setWithObjects:count:" {
  let a = need(@Foundation.NSString::from_utf8(b"a"), "a")
  let b = need(@Foundation.NSString::from_utf8(b"b"), "b")
  let c = need(@Foundation.NSString::from_utf8(b"c"), "c")
  let objs : Array[@Foundation.NSObject] = [
    a.as_nsobject(),
    b.as_nsobject(),
    c.as_nsobject(),
  ]
  let arr = @Foundation.NSArray::array_with_objects_count(objs)
  assert_eq(arr.count(), 3UL)
  let empty = @Foundation.NSArray::array_with_objects_count([])
  assert_eq(empty.count(), 0UL)
  let set = @Foundation.NSSet::set_with_objects_count(objs)
  assert_eq(set.count(), 3UL)
}

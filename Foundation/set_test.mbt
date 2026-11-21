// Sets.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "set: test_new" {
  let set = need(@Foundation.NSSet::new(), "new")
  assert_true(set.is_empty())
  let objs = need(
    @Foundation.NSSet::from_objects([need(@Foundation.NSObject::new(), "o")]),
    "from NSObject",
  )
  assert_eq(objs.len(), 1L)
}

///|
test "set: test_from_retained_slice" {
  assert_true(need(@Foundation.NSSet::from_objects([]), "empty").is_empty())
  let strs = [port_ns("one"), port_ns("two"), port_ns("three")]
  let set = need(
    @Foundation.NSSet::from_objects(strs.map(fn(s) { s.as_nsobject() })),
    "strs",
  )
  for s in strs {
    assert_true(set.contains_object(s.as_nsobject()))
  }
  // Equal (not identical) strings are members too.
  assert_true(set.contains_object(port_ns("two").as_nsobject()))
  let nums = [port_i32(1), port_i32(2), port_i32(3)]
  let nset = need(
    @Foundation.NSSet::from_objects(nums.map(fn(n) { n.as_nsobject() })),
    "nums",
  )
  for n in nums {
    assert_true(nset.contains_object(n.as_nsobject()))
  }
  assert_false(nset.contains_object(port_i32(4).as_nsobject()))
}

///|
test "set: test_len" {
  let set = need(
    @Foundation.NSSet::from_objects(
      [
        port_ns("one").as_nsobject(),
        port_ns("two").as_nsobject(),
        port_ns("two").as_nsobject(),
      ],
    ),
    "set",
  )
  assert_eq(set.len(), 2L)
  let nums = need(
    @Foundation.NSSet::from_objects(
      [port_i32(1).as_nsobject(), port_i32(2).as_nsobject(), port_i32(3).as_nsobject()],
    ),
    "nums",
  )
  assert_eq(nums.len(), 3L)
}

///|
test "set: test_get" {
  let empty = need(@Foundation.NSSet::new(), "empty")
  assert_true(empty.member_(port_ns("one").as_nsobject()) is None)
  let one = port_ns("one")
  let set = need(
    @Foundation.NSSet::from_objects(
      [one.as_nsobject(), port_ns("two").as_nsobject(), port_ns("two").as_nsobject()],
    ),
    "set",
  )
  assert_true(set.member_(port_ns("two").as_nsobject()) is Some(_))
  assert_true(set.member_(port_ns("three").as_nsobject()) is None)
  // test_get_return_lifetime: the result is the stored member, found by a
  // different-but-equal key that has since gone out of scope.
  let res = {
    let value = need(@Foundation.NSString::from_str(b"one"), "value")
    set.member_(value.as_nsobject())
  }
  let got = need(res, "member one")
  assert_eq(port_str_of(Some(got)), "one")
  assert_true(port_same(got, one.as_nsobject()))
}

///|
test "set: test_get_any" {
  assert_true(need(@Foundation.NSSet::new(), "empty").any_object() is None)
  let strs = [port_ns("one"), port_ns("two"), port_ns("three")]
  let set = need(
    @Foundation.NSSet::from_objects(strs.map(fn(s) { s.as_nsobject() })),
    "set",
  )
  let any = need(set.any_object(), "any")
  assert_true(strs.iter().any(fn(s) { port_same(any, s.as_nsobject()) }))
}

///|
test "set: test_intersection" {
  let mk = fn(xs : Array[String]) {
    need(
      @Foundation.NSSet::from_objects(xs.map(fn(x) { port_ns(x).as_nsobject() })),
      "set",
    )
  }
  let set1 = mk(["one", "two"])
  let set2 = mk(["one", "two", "three"])
  let set3 = mk(["four", "five", "six"])
  assert_true(set1.intersects_set(set2))
  assert_false(set1.intersects_set(set3))
  assert_false(set2.intersects_set(set3))
}

///|
test "set: test_to_array" {
  let set = need(
    @Foundation.NSSet::from_objects(
      [port_i32(1).as_nsobject(), port_i32(2).as_nsobject(), port_i32(3).as_nsobject()],
    ),
    "set",
  )
  let all = need(set.all_objects(), "allObjects")
  assert_eq(all.len(), 3)
  let seen : Array[Int] = []
  all.each(fn(o) { seen.push(@Foundation.NSNumber::from_object(o.as_object()).as_i32()) })
  seen.sort()
  assert_eq(seen, [1, 2, 3])
}

///|
test "set: test_iter and test_into_vec" {
  let set = need(
    @Foundation.NSSet::from_objects(
      [port_i32(1).as_nsobject(), port_i32(2).as_nsobject(), port_i32(3).as_nsobject()],
    ),
    "set",
  )
  let typed : @Foundation.NSSetOf[@Foundation.NSNumber] = @Foundation.NSSetOf::from_nsset(
    set,
  )
  let items = typed.to_array()
  assert_eq(items.length(), 3)
  assert_true(items.iter().all(fn(n) { [1, 2, 3].contains(n.as_i32()) }))
  let strs = need(
    @Foundation.NSSet::from_objects(
      [port_ns("one").as_nsobject(), port_ns("two").as_nsobject(), port_ns("three").as_nsobject()],
    ),
    "strs",
  )
  assert_eq(strs.len(), 3L)
  let v : Array[@Foundation.NSString] = @Foundation.NSSetOf::from_nsset(strs).to_array()
  assert_eq(v.length(), 3)
}

///|
test "set: test_equality" {
  let set1 = need(@Foundation.NSSet::new(), "1")
  let set2 = need(@Foundation.NSSet::new(), "2")
  assert_true(set1.is_equal_to_set(set2))
  assert_true(set1 == set2)
  let set3 = need(@Foundation.NSSet::from_objects([port_ns("x").as_nsobject()]), "3")
  assert_false(set1.is_equal_to_set(set3))
}

///|
test "set: test_copy" {
  let set1 = need(
    @Foundation.NSSet::from_objects(
      [port_ns("one").as_nsobject(), port_ns("two").as_nsobject(), port_ns("three").as_nsobject()],
    ),
    "set1",
  )
  let set2 = @Foundation.NSSet::from_object(
    need(set1.as_nsobject().copy(), "copy").as_object(),
  )
  assert_true(set1.is_equal_to_set(set2))
  assert_eq(set2.len(), 3L)
}

// ---------------------------------------------------------- mutable_set.rs

///|
test "mutable_set: test_insert" {
  let set = need(@Foundation.NSMutableSet::new(), "set")
  assert_true(set.as_nsset().is_empty())
  set.add_object(port_ns("one").as_nsobject())
  set.add_object(port_ns("one").as_nsobject())
  assert_eq(set.as_nsset().count(), 1UL)
  set.add_object(port_ns("two").as_nsobject())
  assert_eq(set.as_nsset().count(), 2UL)
}

///|
test "mutable_set: test_insert_number" {
  let set = need(@Foundation.NSMutableSet::new(), "set")
  set.add_object(need(@Foundation.NSNumber::new_u32(42U), "42").as_nsobject())
  set.add_object(need(@Foundation.NSNumber::new_u32(42U), "42").as_nsobject())
  assert_eq(set.as_nsset().count(), 1UL)
}

///|
test "mutable_set: test_remove" {
  let set = need(
    @Foundation.NSMutableSet::from_objects(
      [port_ns("one").as_nsobject(), port_ns("two").as_nsobject(), port_ns("three").as_nsobject()],
    ),
    "set",
  )
  assert_true(set.as_nsset().contains_object(port_ns("one").as_nsobject()))
  set.remove_object(port_ns("one").as_nsobject())
  assert_false(set.as_nsset().contains_object(port_ns("one").as_nsobject()))
  assert_eq(set.as_nsset().count(), 2UL)
  set.remove_object(port_ns("one").as_nsobject())
  assert_eq(set.as_nsset().count(), 2UL)
}

///|
test "mutable_set: test_clear" {
  let set = need(
    @Foundation.NSMutableSet::from_objects(
      [port_ns("one").as_nsobject(), port_ns("two").as_nsobject(), port_ns("three").as_nsobject()],
    ),
    "set",
  )
  assert_eq(set.as_nsset().len(), 3L)
  set.remove_all_objects()
  assert_true(set.as_nsset().is_empty())
}

///|
test "mutable_set: test_to_vec" {
  let strs = ["one", "two", "three"].map(fn(s) {
    need(@Foundation.NSMutableString::of(s), "mutable")
  })
  let set = need(
    @Foundation.NSMutableSet::from_objects(strs.map(fn(s) { s.as_nsobject() })),
    "set",
  )
  let vec = need(set.as_nsset().all_objects(), "allObjects").to_array()
  for o in vec {
    @Foundation.NSMutableString::from_object(o.as_object()).append_string(
      port_ns(" times zero is zero"),
    )
  }
  assert_eq(vec.length(), 3)
  let zero = port_ns("zero")
  assert_true(
    vec.iter().all(fn(o) { @Foundation.NSString::from_object(o.as_object()).has_suffix(zero) }),
  )
  // The set holds the very same mutable strings.
  assert_eq(strs[0].to_str(), "one times zero is zero")
}

///|
test "mutable_set: test_extend" {
  let set = need(@Foundation.NSMutableSet::new(), "set")
  assert_true(set.as_nsset().is_empty())
  set.add_objects_from_array(
    @Foundation.NSArray::of([port_ns("one"), port_ns("two"), port_ns("three")]),
  )
  assert_eq(set.as_nsset().len(), 3L)
}

///|
test "mutable_set: test_mutable_copy" {
  let set1 = need(
    @Foundation.NSSet::from_objects(
      [port_ns("one").as_nsobject(), port_ns("two").as_nsobject(), port_ns("three").as_nsobject()],
    ),
    "set1",
  )
  let set2 = @Foundation.NSMutableSet::from_object(
    need(set1.as_nsobject().mutable_copy(), "mutableCopy").as_object(),
  )
  set2.add_object(port_ns("four").as_nsobject())
  assert_true(set1.is_subset_of_set(set2.as_nsset()))
  assert_eq(set1.len(), 3L)
  let again = @Foundation.NSSet::from_object(
    need(set1.as_nsobject().mutable_copy(), "again").as_object(),
  )
  assert_false(again.is_equal_to_set(set2.as_nsset()))
}

// ----------------------------------------------------------- dictionary.rs

///|
test "NSSet from_objects" {
  let one = need(@Foundation.NSString::from_str(b"one"), "one")
  let two = need(@Foundation.NSString::from_str(b"two"), "two")
  let three = need(@Foundation.NSString::from_str(b"three"), "three")
  let s1 = need(
    @Foundation.NSSet::from_objects([one.as_nsobject(), two.as_nsobject()]),
    "s1",
  )
  let s2 = need(
    @Foundation.NSSet::from_objects(
      [one.as_nsobject(), two.as_nsobject(), three.as_nsobject()],
    ),
    "s2",
  )
  assert_eq(s1.len(), 2L)
  assert_eq(s2.len(), 3L)
  assert_true(s1.contains_object(one.as_nsobject()))
  assert_false(s1.contains_object(three.as_nsobject()))
  assert_true(s1.is_subset_of_set(s2))
  assert_false(s2.is_subset_of_set(s1))
  let empty = need(@Foundation.NSSet::from_objects([]), "empty")
  assert_true(empty.is_empty())
}
///|
test "NSSetOf: count, contains_object, any_object, member_, iter, each" {
  let set : @Foundation.NSSetOf[@Foundation.NSString] = @Foundation.NSSetOf::from_array([
    port_ns("a"),
    port_ns("b"),
    port_ns("b"),
  ])
  assert_eq(set.count(), 2UL)
  assert_eq(set.len(), 2)
  assert_true(set.contains_object(port_ns("a")))
  assert_false(set.contains_object(port_ns("c")))
  let any = need(set.any_object(), "any_object")
  assert_true(any.to_str() == "a" || any.to_str() == "b")
  assert_eq(need(set.member_(port_ns("b")), "member").to_str(), "b")
  assert_true(set.member_(port_ns("z")) is None)
  let seen = set.iter().map(fn(s) { s.to_str() }).collect()
  seen.sort()
  assert_eq(seen, ["a", "b"])
  let mut n = 0
  set.each(fn(_) { n = n + 1 })
  assert_eq(n, 2)
  let as_str : @Foundation.NSString? = set.any_object_as()
  assert_true(as_str is Some(_))
  let empty : @Foundation.NSSetOf[@Foundation.NSString] = @Foundation.NSSetOf::empty()
  assert_true(empty.any_object() is None)
  assert_eq(empty.iter().count(), 0)
}
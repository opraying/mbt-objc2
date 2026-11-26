///|
test "NSOrderedSetOf keeps order and drops duplicates" {
  let a = @Foundation.NSString::of("a")
  let b = @Foundation.NSString::of("b")
  let s = @Foundation.NSOrderedSetOf::from_array([b, a, b])
  assert_eq(s.len(), 2)
  assert_eq(s.count(), 2UL)
  assert_eq(s.to_array().map(fn(x) { x.to_string() }), ["b", "a"])
  assert_true(s.contains_object(a))
  assert_eq(s.index_of_object(a), Some(1UL))
  assert_eq(s.index_of_object(@Foundation.NSString::of("z")), None)
  assert_true(s.get(5) is None)
  assert_eq(s.first_object().map(fn(x) { x.to_string() }), Some("b"))
  let empty : @Foundation.NSOrderedSetOf[@Foundation.NSString] = @Foundation.NSOrderedSetOf::empty()
  assert_true(empty.is_empty())
}

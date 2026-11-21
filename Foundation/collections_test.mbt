// Generic collection wrappers.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "Generic collections NSArrayOf, NSMutableArrayOf, NSDictionaryOf, NSMutableDictionaryOf, NSSetOf, NSMutableSetOf" {
  // 1. NSArrayOf[NSString] & NSMutableArrayOf[NSString]
  let s1 = @Foundation.NSString::of("alpha")
  let s2 = @Foundation.NSString::of("beta")
  let s3 = @Foundation.NSString::of("gamma")
  let arr : @Foundation.NSArrayOf[@Foundation.NSString] = @Foundation.NSArrayOf::from_array([
    s1, s2, s3,
  ])
  assert_eq(arr.len(), 3)
  assert_true(!arr.is_empty())
  assert_eq(need(arr[0], "arr[0]").to_str(), "alpha")
  assert_eq(need(arr[2], "arr[2]").to_str(), "gamma")
  assert_true(arr[99] is None)
  assert_eq(need(arr.first(), "first").to_str(), "alpha")
  assert_eq(need(arr.last(), "last").to_str(), "gamma")
  assert_true(arr.contains(s2))

  let mut_arr : @Foundation.NSMutableArrayOf[@Foundation.NSString] = @Foundation.NSMutableArrayOf::from_array([
    s1, s2,
  ])
  mut_arr.push(s3)
  mut_arr[1] = @Foundation.NSString::of("BETA")
  assert_eq(need(mut_arr[1], "mut_arr[1]").to_str(), "BETA")
  assert_eq(need(mut_arr.pop(), "pop").to_str(), "gamma")
  assert_eq(mut_arr.len(), 2)

  // 2. NSDictionaryOf[NSString, NSNumber] & NSMutableDictionaryOf[NSString, NSNumber]
  let k1 = @Foundation.NSString::of("one")
  let k2 = @Foundation.NSString::of("two")
  let n1 = need(@Foundation.NSNumber::number_with_integer(10L), "n1")
  let n2 = need(@Foundation.NSNumber::number_with_integer(20L), "n2")
  let dict : @Foundation.NSDictionaryOf[
    @Foundation.NSString,
    @Foundation.NSNumber,
  ] = @Foundation.NSDictionaryOf::from_pairs([(k1, n1), (k2, n2)])
  assert_eq(dict.len(), 2)
  assert_true(dict.contains_key(k1))
  assert_eq(need(dict[k1], "dict[k1]").integer_value(), 10L)
  assert_eq(need(dict[k2], "dict[k2]").integer_value(), 20L)

  let mut_dict : @Foundation.NSMutableDictionaryOf[
    @Foundation.NSString,
    @Foundation.NSNumber,
  ] = @Foundation.NSMutableDictionaryOf::new()
  mut_dict[k1] = n1
  mut_dict[k2] = n2
  assert_eq(mut_dict.len(), 2)
  mut_dict.remove(k1)
  assert_true(mut_dict[k1] is None)
  assert_eq(mut_dict.len(), 1)

  // 3. NSSetOf[NSString] & NSMutableSetOf[NSString]
  let set : @Foundation.NSSetOf[@Foundation.NSString] = @Foundation.NSSetOf::from_array([
    s1, s2, s1,
  ])
  assert_eq(set.len(), 2)
  assert_true(set.contains(s1))
  assert_true(set.contains(s2))
  assert_true(!set.contains(s3))

  let mut_set : @Foundation.NSMutableSetOf[@Foundation.NSString] = @Foundation.NSMutableSetOf::new()
  mut_set.insert(s1)
  mut_set.insert(s3)
  assert_eq(mut_set.len(), 2)
  mut_set.remove(s1)
  assert_true(!mut_set.contains(s1))
  assert_true(mut_set.contains(s3))

  // 4. Nested generic collection: NSArrayOf[NSDictionaryOf[NSString, NSNumber]]
  let nested : @Foundation.NSArrayOf[
    @Foundation.NSDictionaryOf[@Foundation.NSString, @Foundation.NSNumber],
  ] = @Foundation.NSArrayOf::from_array([dict])
  assert_eq(nested.len(), 1)
  let first_dict = need(nested[0], "nested[0]")
  assert_eq(need(first_dict[k2], "first_dict[k2]").integer_value(), 20L)
}

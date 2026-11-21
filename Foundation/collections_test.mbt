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

///|
test "NSDictionaryOf iter2/keys_iter/values_iter, NSOrderedSet::iter, NSEnumerator::iter" {
  let k1 = @Foundation.NSString::of("alpha")
  let k2 = @Foundation.NSString::of("beta")
  let v1 = @Foundation.NSNumber::number_with_integer(100L).unwrap()
  let v2 = @Foundation.NSNumber::number_with_integer(200L).unwrap()
  let dict : @Foundation.NSDictionaryOf[@Foundation.NSString, @Foundation.NSNumber] =
    @Foundation.NSDictionaryOf::from_pairs([(k1, v1), (k2, v2)])

  // Typed iter2
  let mut sum = 0L
  let mut key_count = 0
  for k, v in dict.iter2() {
    assert_true(k.len() > 0L)
    sum = sum + v.integer_value()
    key_count = key_count + 1
  }
  assert_eq(key_count, 2)
  assert_eq(sum, 300L)

  // Typed keys_iter / values_iter
  assert_eq(dict.keys_iter().count(), 2)
  let mut vsum = 0L
  for v in dict.values_iter() {
    vsum = vsum + v.integer_value()
  }
  assert_eq(vsum, 300L)

  // Untyped NSDictionary::iter2
  let mut raw_pairs = 0
  for _k, _v in dict.as_nsdictionary().iter2() {
    raw_pairs = raw_pairs + 1
  }
  assert_eq(raw_pairs, 2)

  // Untyped NSOrderedSet::iter
  let oset = @Foundation.NSOrderedSetOf::from_array([k1, k2]).as_nsorderedset()
  let mut ocount = 0
  for _item in oset.iter() {
    ocount = ocount + 1
  }
  assert_eq(ocount, 2)

  // NSEnumerator::iter
  let arr = @Foundation.NSArrayOf::from_array([k1, k2]).as_nsarray()
  let enum_ = arr.object_enumerator().unwrap()
  let mut ecount = 0
  for _item in enum_.iter() {
    ecount = ecount + 1
  }
  assert_eq(ecount, 2)
}

///|
test "typed collections: lazy iter(), op_get, mutable iter / iter2" {
  let a = @Foundation.NSString::of("a")
  let b = @Foundation.NSString::of("b")
  let c = @Foundation.NSString::of("c")
  // NSArrayOf::iter is lazy, ordered, and composes with Iter combinators.
  let arr = @Foundation.NSArrayOf::from_array([a, b, c])
  assert_eq(arr.iter().map(fn(s) { s.to_str() }).collect(), ["a", "b", "c"])
  assert_eq(arr.iter().take(1).map(fn(s) { s.to_str() }).collect(), ["a"])
  let empty : @Foundation.NSArrayOf[@Foundation.NSString] = @Foundation.NSArrayOf::empty()
  assert_eq(empty.iter().count(), 0)
  // NSMutableArrayOf::iter
  let m : @Foundation.NSMutableArrayOf[@Foundation.NSString] = @Foundation.NSMutableArrayOf::new()
  m.push(c)
  m.push(a)
  assert_eq(m.iter().map(fn(s) { s.to_str() }).collect(), ["c", "a"])
  // NSOrderedSetOf: op_get + lazy iter
  let os = @Foundation.NSOrderedSetOf::from_array([b, a, b])
  assert_eq(need(os[0], "os[0]").to_str(), "b")
  assert_eq(need(os[1], "os[1]").to_str(), "a")
  assert_true(os[2] is None)
  assert_eq(os.iter().map(fn(s) { s.to_str() }).collect(), ["b", "a"])
  // NSMutableSetOf::iter
  let ms : @Foundation.NSMutableSetOf[@Foundation.NSString] = @Foundation.NSMutableSetOf::new()
  ms.insert(a)
  ms.insert(b)
  ms.insert(a)
  let got = ms.iter().map(fn(s) { s.to_str() }).collect()
  got.sort()
  assert_eq(got, ["a", "b"])
  // NSMutableDictionaryOf: contains_key / iter2 / keys_iter / values_iter
  let one = @Foundation.NSNumber::number_with_integer(1L).unwrap()
  let two = @Foundation.NSNumber::number_with_integer(2L).unwrap()
  let md : @Foundation.NSMutableDictionaryOf[@Foundation.NSString, @Foundation.NSNumber] = @Foundation.NSMutableDictionaryOf::new()
  md[a] = one
  md[b] = two
  assert_true(md.contains_key(a))
  assert_true(!md.contains_key(c))
  let mut total = 0L
  for k, v in md.iter2() {
    assert_true(k.to_str() == "a" || k.to_str() == "b")
    total = total + v.integer_value()
  }
  assert_eq(total, 3L)
  assert_eq(md.keys_iter().count(), 2)
  assert_eq(md.values_iter().fold(init=0L, fn(acc, v) { acc + v.integer_value() }), 3L)
  // keys() is a snapshot: removing while looping over it is fine.
  for k in md.keys() {
    md.remove(k)
  }
  assert_true(md.is_empty())
}

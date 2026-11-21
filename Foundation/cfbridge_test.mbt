///|
test "toll-free bridging: NSString <-> CFString, no copy" {
  let ns = @Foundation.NSString::of("bridge me")
  let cf = ns.to_cf()
  assert_eq(@CoreFoundation.cfstring_to_string(cf.raw()), "bridge me")
  assert_eq(@CoreFoundation.cf_string_get_length(cf.raw()), 9L)
  // Same object both ways.
  let back = @Foundation.NSString::from_cf(cf.raw()).unwrap()
  assert_true(back == ns)
  // A NULL handle is None, not an abort.
  assert_true(@Foundation.NSString::from_cf(@CoreFoundation.null_cfstring()) is None)
  // A CFString passes where an NSString parameter is expected (ToNSString).
  let cfs = @CoreFoundation.cfstring_from_string("abc").unwrap()
  let m = @Foundation.NSMutableString::of("x").unwrap()
  m.append_string(cfs.raw())
  assert_eq(m.to_str(), "xabc")
}

///|
test "toll-free bridging: collections, numbers, booleans" {
  let arr = @Foundation.NSMutableArray::new().unwrap()
  arr.add_object(@Foundation.NSString::of("a").as_nsobject())
  arr.add_object(@Foundation.NSString::of("b").as_nsobject())
  let cfa = arr.to_cf()
  assert_eq(@CoreFoundation.cf_array_count(cfa.raw()), 2L)
  // CFMutableArray passes where CFArrayRef is taken (AsCFArray).
  assert_eq(@CoreFoundation.cf_array_get_count(cfa.raw()), 2L)
  let n = @CoreFoundation.cf_number_i64(42L).unwrap()
  let ns_n = @Foundation.NSNumber::from_cf(n.raw()).unwrap()
  assert_eq(ns_n.long_long_value(), 42L)
  let t = @Foundation.NSNumber::from_cfboolean(@CoreFoundation.cf_boolean(true)).unwrap()
  assert_true(t.bool_value())
  let d = @Foundation.NSData::from_cf(
    @CoreFoundation.cf_data_from_bytes(b"\x01\x02\x03").unwrap().raw(),
  ).unwrap()
  assert_eq(d.length(), 3UL)
}

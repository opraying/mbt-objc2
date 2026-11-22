///|
test "NSRunLoop mode constants are the CF symbols, not their C names" {
  let common = need(@Foundation.NSRunLoop::common_modes(), "common")
  let default = need(@Foundation.NSRunLoop::default_mode(), "default")
  assert_eq(common.to_string(), "kCFRunLoopCommonModes")
  assert_eq(default.to_string(), "kCFRunLoopDefaultMode")
  assert_false(common == @Foundation.NSString::of("NSRunLoopCommonModes"))
  assert_true(common == @Foundation.NSString::of("kCFRunLoopCommonModes"))
  assert_false(common == default)
}

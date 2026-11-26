///|
/// `^?` returns are raw `Ptr`s (`Objc2Tools/emit_raw_ptr.mbt`).

///|
test "methodForSelector: / instanceMethodForSelector: return the IMP" {
  let obj = @Foundation.NSObject::new()
  let sel = @Objc2Runtime.Sel::from_string("description")
  let imp = obj.method_for_selector(sel)
  assert_false(imp.is_null())
  assert_true(imp == @Foundation.NSObject::instance_method_for_selector(sel))
}

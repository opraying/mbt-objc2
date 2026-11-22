// Bundles.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "bundle: try_running_functions" {
  let bundle = @Foundation.NSBundle::main_bundle()
  assert_true(need(bundle.as_nsobject().description(), "description").length() > 0)
  let info = need(bundle.info_dictionary(), "infoDictionary")
  assert_eq(info.len(), 0)
  assert_true(bundle.name() is None)
}

///|
test "NSBundle main name" {
  let bundle = @Foundation.NSBundle::main_bundle()
  match bundle.name() {
    None => ()
    Some(_) => ()
  }
}
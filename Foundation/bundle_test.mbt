// Bundles.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "bundle: try_running_functions" {
  let bundle = need(@Foundation.NSBundle::main_bundle(), "mainBundle")
  assert_true(need(bundle.as_nsobject().description(), "description").len() > 0L)
  let info = need(bundle.info_dictionary(), "infoDictionary")
  assert_eq(info.len(), 0)
  assert_true(bundle.name() is None)
}

///|
test "NSBundle main name" {
  let bundle = need(@Foundation.NSBundle::main_bundle(), "mainBundle")
  match bundle.name() {
    None => ()
    Some(_) => ()
  }
}
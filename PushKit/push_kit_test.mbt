///|
/// Black-box PushKit. No objc2 `src/tests`. `PKPushRegistry` on the main
/// queue (`initWithQueue:nil`): delegate and `desiredPushTypes` round-trip
/// (registration with apsd fails silently without the aps entitlement; no
/// token, no prompt), plus the push-type constants per platform (VoIP and
/// Complication are `API_UNAVAILABLE(macos)`). Runs on macOS and ios-sim.
/// No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// `NSAppleScript` is a macOS-only Foundation class.
fn on_macos() -> Bool {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSAppleScript")) is Some(_)
}

///|
test "PKPushRegistry class" {
  assert_true(
    @PushKit.PKPushRegistry::is_subclass_of_class(
      @Foundation.NSObject::class_cls(),
    ),
  )
  match @PushKit.PKPushRegistry::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
}

///|
test "PKPushType constants" {
  match @PushKit.pk_push_type_file_provider() {
    // File Provider pushes are not offered on watchOS.
    None if @Objc2Runtime.target_os() is WatchOS =>
      println("skip: PKPushTypeFileProvider unavailable on watchOS")
    t => assert_eq(need(t, "PKPushTypeFileProvider").to_str(), "PKPushTypeFileProvider")
  }
  match @PushKit.pk_push_type_vo_ip() {
    None => assert_true(on_macos())
    Some(t) => assert_eq(t.to_str(), "PKPushTypeVoIP")
  }
  match @PushKit.pk_push_type_complication() {
    None => assert_true(on_macos())
    Some(t) => assert_eq(t.to_str(), "PKPushTypeComplication")
  }
}

///|
test "PKPushRegistry delegate and desired push types" {
  if @Objc2Runtime.target_os() is WatchOS &&
    @PushKit.pk_push_type_file_provider() is None {
    println("skip: PKPushTypeFileProvider unavailable on watchOS")
    return
  }
  let registry = need(
    need(@PushKit.PKPushRegistry::alloc(), "alloc").init_with_queue(None),
    "initWithQueue:",
  )
  assert_true(registry.desired_push_types() is None)
  assert_true(registry.delegate() is None)
  let delegate = need(@Foundation.NSObject::new(), "delegate")
  registry.set_delegate(Some(@PushKit.PKPushRegistryDelegate::from_object(delegate.as_object())))
  assert_true(need(registry.delegate(), "delegate back").as_object() == delegate.as_object())

  let file_provider = need(@PushKit.pk_push_type_file_provider(), "FileProvider")
  registry.set_desired_push_types(
    Some(@Foundation.NSSetOf::from_array([file_provider])),
  )
  let types = need(registry.desired_push_types(), "desiredPushTypes")
  assert_eq(types.count(), 1UL)
  assert_true(types.contains_object(file_provider))
  // No aps entitlement in a test binary: never a token.
  assert_true(registry.push_token_for_type(file_provider) is None)

  registry.set_desired_push_types(None)
  assert_true(registry.desired_push_types() is None)
  registry.set_delegate(None)
  assert_true(registry.delegate() is None)
}
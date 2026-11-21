///|
/// Black-box ScriptingBridge. No objc2 `src/tests` (lib.rs only). Offline
/// only: `SBApplication` built from a bundle id (its scripting dictionary
/// is read, no Apple event is sent, so no Automation/TCC prompt), its
/// timeout / send-mode / launch-flags / delegate round-trips, the dynamic
/// scripting class lookup, and a bare `SBObject` (anything beyond
/// `description` on an unattached `SBObject` forwards to
/// `__NSMessageBuilder` and traps, so it is not probed further). AEDesc stays skipped.
/// `-[SBApplicationDelegate eventDidFail:withError:]` takes
/// `const AppleEvent *` and is typed `Ptr` (struct-pointer hole).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// ScriptingBridge is macOS-only.
fn has_sb() -> Bool {
  @ScriptingBridge.SBObject::static_class() is Some(_)
}

///|
fn text_edit() -> @ScriptingBridge.SBApplication {
  need(
    @ScriptingBridge.SBApplication::application_with_bundle_identifier(
      @Foundation.NSString::of("com.apple.TextEdit"),
    ),
    "SBApplication TextEdit",
  )
}

///|
test "SBObject new" {
  if !has_sb() {
    return
  }
  let obj = need(@ScriptingBridge.SBObject::new(), "SBObject")
  let desc = need(obj.as_nsobject().description(), "description")
  assert_true(desc.len() > 0L)
}

///|
test "SBApplication from bundle id: settings round-trip without sending events" {
  if !has_sb() {
    return
  }
  let app = text_edit()
  assert_true(
    @Foundation.NSObject::from_object(app.as_object()).is_kind_of_class(
      @ScriptingBridge.SBApplication::class(),
    ),
  )
  ignore(app.is_running())
  app.set_timeout(1800L) // ticks
  assert_eq(app.timeout(), 1800L)
  // kAEWaitReply 0x00000003, kAENeverInteract 0x00000010
  app.set_send_mode(0x13)
  assert_eq(app.send_mode(), 0x13)
  let flags = @CoreServices.LSLaunchFlags::dont_switch().insert(
    @CoreServices.LSLaunchFlags::and_hide(),
  )
  app.set_launch_flags(flags)
  assert_eq(app.launch_flags(), flags)
  assert_eq(flags.bits(), 0x00100200L)
  assert_true(app.delegate() is None)
  let d = need(@Foundation.NSObject::new(), "delegate")
  app.set_delegate(Some(@ScriptingBridge.SBApplicationDelegate::from_object(d.as_object())))
  assert_true(need(app.delegate(), "delegate").as_object() == d.as_object())
  app.set_delegate(None)
  assert_true(app.delegate() is None)
}

///|
test "SBApplication scripting classes and unknown bundle ids" {
  if !has_sb() {
    return
  }
  let app = text_edit()
  let doc = app.class_for_scripting_class(@Foundation.NSString::of("document"))
  let name = @Objc2Runtime.class_name(doc)
  // Generated on the fly from TextEdit's sdef, e.g. "TextEditDocument".
  // The sdef read goes through a system helper that sometimes refuses
  // (error -600 in non-GUI or sandboxed sessions): skip, like iTunesLibrary.
  if name.length() == 0 {
    println("skip: TextEdit scripting definition unavailable in this session")
    return
  }
  assert_true(@Objc2Runtime.class_name(app.class_for_scripting_class(
    @Foundation.NSString::of("application"),
  )).length() >
  0)
  assert_true(
    @ScriptingBridge.SBApplication::application_with_bundle_identifier(
      @Foundation.NSString::of("dev.objc2.scripting-bridge.does-not-exist"),
    )
    is None,
  )
}
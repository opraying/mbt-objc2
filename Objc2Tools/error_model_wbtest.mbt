///|
fn em_ty(spelling : String, encode : String) -> TypeIr {
  { spelling, encode, nullability: None, }
}

///|
test "error model: status return without outs raises, raw form kept" {
  let f : FnIr = {
    name: "AudioQueueStart",
    framework: "AudioToolbox",
    return_ty: em_ty("OSStatus", "i"),
    args: [
      { name: "inAQ", ty: em_ty("AudioQueueRef", "^{OpaqueAudioQueue=}"), },
    ],
    returns_retained: false,
    returns_not_retained: false,
  }
  let chunk =
    #|///|
    #|extern "C" fn objc2_ffi_audio_queue_start(in_aq : AudioQueue) -> Int32 = "objc2_AudioQueueStart"
    #|
    #|/// Begins playing.
    #|pub fn audio_queue_start(in_aq : AudioQueue) -> Int32 {
    #|  objc2_ffi_audio_queue_start(in_aq)
    #|}
  let out = apply_error_model([chunk], f, Map([])).join("\n")
  inspect(
    out.contains(
      "pub fn audio_queue_start_status(in_aq : AudioQueue) -> Int32 {",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn audio_queue_start(in_aq : AudioQueue) -> Unit raise @Objc2Runtime.StatusError {",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "@Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, audio_queue_start_status(in_aq))",
    ),
    content="true",
  )
  // The FFI call is not mistaken for a call of the renamed function.
  inspect(out.contains("objc2_ffi_audio_queue_start_status"), content="false")
}

///|
test "error model: typed CGError enum unwraps .0" {
  let f : FnIr = {
    name: "CGDisplayHideCursor",
    framework: "CoreGraphics",
    return_ty: em_ty("CGError", "i"),
    args: [{ name: "display", ty: em_ty("CGDirectDisplayID", "I"), }],
    returns_retained: false,
    returns_not_retained: false,
  }
  let chunk =
    #|///|
    #|extern "C" fn objc2_ffi_cg_display_hide_cursor(display : Int32) -> Int32 = "objc2_CGDisplayHideCursor"
    #|
    #|pub fn cg_display_hide_cursor(display : UInt) -> CGError {
    #|  CGError(objc2_ffi_cg_display_hide_cursor(display.reinterpret_as_int()))
    #|}
  let out = apply_error_model([chunk], f, Map([])).join("\n")
  inspect(
    out.contains(
      "pub fn cg_display_hide_cursor_status(display : UInt) -> CGError {",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "StatusKind::CGError, cg_display_hide_cursor_status(display).0)",
    ),
    content="true",
  )
}

///|
test "error model: leading status in a tuple of scalar outs" {
  assert_true(
    status_tuple_rest("(Int32, UInt, UInt)") == Some(["UInt", "UInt"]),
  )
  assert_true(
    status_tuple_rest("(Int32, (UInt, Bool))") == Some(["(UInt, Bool)"]),
  )
  assert_true(status_tuple_rest("(Int, UInt)") is None)
  assert_true(status_tuple_rest("Int32") is None)
}

///|
test "error model: CFErrorRef out raises CocoaError" {
  let f : FnIr = {
    name: "SecKeyCopyExternalRepresentation",
    framework: "Security",
    return_ty: em_ty("CFDataRef", "^{__CFData=}"),
    args: [
      { name: "key", ty: em_ty("SecKeyRef", "^{__SecKey=}"), },
      { name: "error", ty: em_ty("CFErrorRef *", "^^{__CFError=}"), },
    ],
    returns_retained: false,
    returns_not_retained: false,
  }
  inspect(captures_cferror(f), content="true")
  let chunk =
    #|///|
    #|extern "C" fn objc2_ffi_sec_key_copy_external_representation(key : SecKey) -> CFType = "objc2_SecKeyCopyExternalRepresentation"
    #|
    #|pub fn sec_key_copy_external_representation(key : SecKey) -> CFType {
    #|  objc2_ffi_sec_key_copy_external_representation(key)
    #|}
  let out = apply_error_model([chunk], f, Map([])).join("\n")
  inspect(
    out.contains(
      "fn objc2_ce_sec_key_copy_external_representation(key : SecKey) -> CFType {",
    ),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn sec_key_copy_external_representation(key : SecKey) -> CFType raise @Objc2Runtime.CocoaError {",
    ),
    content="true",
  )
  inspect(out.contains("@Objc2Runtime.check_cferror()"), content="true")
}

///|
test "error model: other return types are left alone" {
  let f : FnIr = {
    name: "CGRectIsEmpty",
    framework: "CoreGraphics",
    return_ty: em_ty("bool", "B"),
    args: [],
    returns_retained: false,
    returns_not_retained: false,
  }
  assert_true(
    apply_error_model(["pub fn x() -> Bool {\n}"], f, Map([])) ==
    ["pub fn x() -> Bool {\n}"],
  )
  inspect(calls_name("  objc2_ffi_foo(x)", "foo"), content="false")
  inspect(calls_name("  foo(x) + bar(y)", "bar"), content="true")
  inspect(calls_name("  self.foo(x)", "foo"), content="false")
}

///|
fn cf_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/sdk-stubs/CoreFoundation.h").unwrap()
}

///|
fn cf_cfg() -> TranslationConfig {
  load_config_file("CoreFoundation/translation-config.toml").unwrap()
}

///|
fn cf_out() -> Emitted {
  emit_with_config(cf_ir(), "cf.generated.c", cf_cfg()).unwrap()
}

///|
test "CoreFoundation sdk-stubs parse CFRetain/CFRelease/CFString" {
  let ir = cf_ir()
  inspect(ir.classes.length(), content="0")
  // Five functions plus `@opaque:CFAllocatorRef` and `@opaque:CFStringRef`.
  inspect(ir.functions.length(), content="7")
  inspect(ir.function("CFRetain").unwrap().name, content="CFRetain")
  inspect(ir.function("CFRelease").unwrap().name, content="CFRelease")
  inspect(
    ir.function("CFStringGetLength").unwrap().name,
    content="CFStringGetLength",
  )
  inspect(
    ir.function("CFStringCreateWithCString").unwrap().name,
    content="CFStringCreateWithCString",
  )
  inspect(
    ir.function("CFNotAllowlisted").unwrap().name,
    content="CFNotAllowlisted",
  )
}

///|
test "CoreFoundation IR encodings for allowlist types" {
  let ir = cf_ir()
  let retain = ir.function("CFRetain").unwrap()
  inspect(retain.return_ty.spelling, content="CFTypeRef")
  inspect(retain.return_ty.encode, content="^v")
  inspect(retain.args[0].name, content="cf")
  inspect(retain.args[0].ty.spelling, content="CFTypeRef")
  let release = ir.function("CFRelease").unwrap()
  inspect(release.return_ty.encode, content="v")
  let len = ir.function("CFStringGetLength").unwrap()
  inspect(len.args[0].ty.spelling, content="CFStringRef")
  inspect(len.return_ty.encode, content="q")
  inspect(len.args[0].ty.encode, content="^{__CFString=}")
  let create = ir.function("CFStringCreateWithCString").unwrap()
  inspect(create.args.length(), content="3")
  inspect(create.args[0].ty.spelling, content="CFAllocatorRef")
  inspect(create.args[0].ty.encode, content="^{__CFAllocator=}")
  inspect(create.args[1].ty.spelling, content="const char *")
  inspect(create.args[1].ty.encode, content="r*")
  inspect(create.args[2].ty.spelling, content="CFStringEncoding")
  inspect(create.args[2].ty.encode, content="I")
}

///|
test "CoreFoundation skiplist default emits stub symbols" {
  let ir = cf_ir()
  let applied = cf_cfg().apply(ir)
  inspect(applied.functions.length(), content="7")
  inspect(
    applied.function("CFNotAllowlisted").unwrap().name,
    content="CFNotAllowlisted",
  )
  let out = cf_out()
  inspect(out.c.contains("objc2_CFRetain"), content="false")
  inspect(out.c.contains("objc2_CFRelease"), content="false")
  inspect(out.c.contains("objc2_CFStringGetLength"), content="false")
  inspect(out.c.contains("objc2_CFStringCreateWithCString"), content="false")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.c.contains("objc2_msg_send"), content="false")
  inspect(out.mbt.contains("extern \"C\" fn cf_retain"), content="true")
  inspect(
    out.mbt.contains("extern \"C\" fn cf_string_get_length"),
    content="true",
  )
  inspect(out.mbt.contains("= \"CFRetain\""), content="true")
  inspect(out.mbt.contains("= \"CFRelease\""), content="true")
  inspect(out.mbt.contains("cf_retain"), content="true")
  inspect(out.mbt.contains("pub type CFType"), content="false")
}

///|
test "CoreFoundation emit binds Apple symbols, not msg_send" {
  let out = cf_out()
  inspect(out.mbt.contains("= \"CFRetain\""), content="true")
  inspect(out.mbt.contains("= \"CFRelease\""), content="true")
  inspect(out.mbt.contains("= \"CFStringGetLength\""), content="true")
  inspect(out.mbt.contains("= \"CFStringCreateWithCString\""), content="true")
  inspect(out.c.contains("objc_msgSend"), content="false")
}

///|
test "CoreFoundation generated C/.mbt/native-stub goldens" {
  match sdk_root() {
    None => inspect(true, content="true")
    Some(_) => {
      let golden_mbt = read_utf8_file("CoreFoundation/cf.generated.mbt").unwrap()
      inspect(golden_mbt.contains("cf_retain("), content="true")
      inspect(golden_mbt.contains("cf_string_get_length("), content="true")
    }
  }
}

///|
test "core-foundation translation-config.toml lives next to moon.pkg" {
  inspect(cf_cfg().unit.get("framework").unwrap(), content="CoreFoundation")
}

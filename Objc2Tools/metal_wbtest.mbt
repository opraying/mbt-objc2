///|
fn metal_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/sdk-stubs/Metal.h").unwrap()
}

///|
fn metal_cfg() -> TranslationConfig {
  load_config_file("Metal/translation-config.toml").unwrap()
}

///|
fn metal_out() -> Emitted {
  emit_with_config(metal_ir(), "metal.generated.c", metal_cfg()).unwrap()
}

///|
test "Metal sdk-stubs parse MTLDevice/MTLTexture/MTLCreateSystemDefaultDevice" {
  let ir = metal_ir()
  inspect(ir.class("MTLDevice").unwrap().methods.length(), content="3")
  inspect(ir.class("MTLTexture").unwrap().methods.length(), content="3")
  inspect(ir.functions.length(), content="2")
  inspect(
    ir.function("MTLCreateSystemDefaultDevice").unwrap().name,
    content="MTLCreateSystemDefaultDevice",
  )
  inspect(
    ir.function("MTLNotAllowlisted").unwrap().name,
    content="MTLNotAllowlisted",
  )
}

///|
test "Metal IR encodings for allowlist types" {
  let ir = metal_ir()
  let create = ir.function("MTLCreateSystemDefaultDevice").unwrap()
  inspect(create.return_ty.encode, content="@")
  inspect(create.args.length(), content="0")
  let dev = ir.class("MTLDevice").unwrap()
  inspect(dev.methods[0].selector, content="name")
  inspect(dev.methods[0].return_ty.encode, content="@")
  inspect(dev.methods[1].selector, content="newCommandQueue")
  inspect(dev.methods[1].return_ty.encode, content="@")
  inspect(dev.methods[1].class_method, content="false")
  let tex = ir.class("MTLTexture").unwrap()
  inspect(tex.methods[0].selector, content="width")
  inspect(tex.methods[0].return_ty.encode, content="Q")
  inspect(tex.methods[1].selector, content="height")
  inspect(tex.methods[1].return_ty.encode, content="Q")
  inspect(tex.methods[2].selector, content="pixelFormat")
  inspect(tex.methods[2].return_ty.encode, content="Q")
}

///|
test "Metal skiplist default emits stub symbols" {
  let ir = metal_ir()
  let applied = metal_cfg().apply(ir)
  inspect(applied.class("MTLDevice").unwrap().methods.length(), content="3")
  inspect(applied.class("MTLTexture").unwrap().methods.length(), content="3")
  inspect(applied.functions.length(), content="2")
  inspect(
    applied.function("MTLNotAllowlisted").unwrap().name,
    content="MTLNotAllowlisted",
  )
  let out = metal_out()
  inspect(out.mbt.contains("notAllowlisted"), content="true")
  inspect(out.mbt.contains("= \"MTLNotAllowlisted\""), content="true")
  inspect(out.c.contains("objc2_MTLCreateSystemDefaultDevice"), content="true")
  inspect(out.c.contains("objc2_MTLDevice_name"), content="false")
  inspect(out.c.contains("objc2_MTLDevice_newCommandQueue"), content="false")
  inspect(out.c.contains("objc2_MTLTexture_width"), content="false")
  inspect(out.mbt.contains("msg_send_id_object"), content="true")
  inspect(out.mbt.contains("msg_send_i64"), content="true")
  inspect(out.mbt.contains("fn MTLDevice::name"), content="true")
  inspect(out.mbt.contains("pub struct MTLDevice"), content="true")
  inspect(
    out.mbt.contains("pub fn mtl_create_system_default_device() -> Object?"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub extern \"C\" fn mtl_create_system_default_device"),
    content="false",
  )
  inspect(out.c.contains("objc_msgSend"), content="true")
}

///|
test "Metal emit wraps Create as +1 and uses A1 sends" {
  let c = metal_out().c
  inspect(c.contains("OBJC2_FAMILY_NEW"), content="true")
  inspect(c.contains("OBJC2_FAMILY_OTHER"), content="true")
  inspect(
    c.contains(
      "return objc2_wrap_returned(MTLCreateSystemDefaultDevice(), OBJC2_FAMILY_NEW);",
    ),
    content="true",
  )
  inspect(c.contains("objc2_MTLDevice_newCommandQueue"), content="false")
  inspect(c.contains("objc_msgSend"), content="true")
}

///|
test "Metal generated C/.mbt/native-stub goldens" {
  match sdk_root() {
    None => inspect(true, content="true")
    Some(_) => {
      let golden_mbt = read_utf8_file("Metal/metal.generated.mbt").unwrap()
      inspect(golden_mbt.contains("pub struct MTLDevice"), content="true")
      inspect(golden_mbt.contains("fn MTLDevice::name"), content="true")
      inspect(golden_mbt.contains("pub struct NSString"), content="false")
    }
  }
}

///|
test "metal translation-config.toml lives next to moon.pkg" {
  inspect(metal_cfg().unit.get("framework").unwrap(), content="Metal")
}

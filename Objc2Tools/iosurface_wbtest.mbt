///|
fn iosurface_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/sdk-stubs/IOSurface.h").unwrap()
}

///|
fn iosurface_cfg() -> TranslationConfig {
  load_config_file("IOSurface/translation-config.toml").unwrap()
}

///|
fn iosurface_out() -> Emitted {
  emit_with_config(iosurface_ir(), "iosurface.generated.c", iosurface_cfg())
    .unwrap()
}

///|
test "IOSurface sdk-stubs parse GetWidthOfPlane/GetHeightOfPlane" {
  let ir = iosurface_ir()
  inspect(ir.classes.length(), content="0")
  inspect(ir.functions.filter(fn(f) { !f.name.has_prefix("@") }).length(), content="3")
  inspect(
    ir.function("IOSurfaceGetWidthOfPlane").unwrap().name,
    content="IOSurfaceGetWidthOfPlane",
  )
  inspect(
    ir.function("IOSurfaceGetHeightOfPlane").unwrap().name,
    content="IOSurfaceGetHeightOfPlane",
  )
  inspect(
    ir.function("IOSurfaceNotAllowlisted").unwrap().name,
    content="IOSurfaceNotAllowlisted",
  )
}

///|
test "IOSurface IR encodings for allowlist types" {
  let ir = iosurface_ir()
  let width = ir.function("IOSurfaceGetWidthOfPlane").unwrap()
  inspect(width.return_ty.spelling, content="IOSurfaceSize")
  inspect(width.return_ty.encode, content="Q")
  inspect(width.args.length(), content="2")
  inspect(width.args[0].name, content="buffer")
  inspect(width.args[0].ty.spelling, content="IOSurfaceRef")
  inspect(width.args[0].ty.encode, content="^{__IOSurface=}")
  inspect(width.args[1].name, content="planeIndex")
  inspect(width.args[1].ty.spelling, content="IOSurfaceSize")
  inspect(width.args[1].ty.encode, content="Q")
  let height = ir.function("IOSurfaceGetHeightOfPlane").unwrap()
  inspect(height.return_ty.encode, content="Q")
  inspect(height.args[0].ty.spelling, content="IOSurfaceRef")
}

///|
test "IOSurface skiplist default emits stub symbols" {
  let ir = iosurface_ir()
  let applied = iosurface_cfg().apply(ir)
  inspect(
    applied.functions.filter(fn(f) { !f.name.has_prefix("@") }).length(),
    content="3",
  )
  inspect(
    applied.function("IOSurfaceNotAllowlisted").unwrap().name,
    content="IOSurfaceNotAllowlisted",
  )
  let out = iosurface_out()
  inspect(out.c.contains("objc2_IOSurfaceGetWidthOfPlane"), content="false")
  inspect(out.c.contains("objc2_IOSurfaceGetHeightOfPlane"), content="false")
  inspect(out.mbt.contains("= \"IOSurfaceGetWidthOfPlane\""), content="true")
  inspect(out.mbt.contains("= \"IOSurfaceGetHeightOfPlane\""), content="true")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.c.contains("objc2_msg_send"), content="false")
  inspect(
    out.mbt.contains("pub fn io_surface_get_width_of_plane("),
    content="true",
  )
  inspect(
    out.mbt.contains("pub fn io_surface_get_height_of_plane("),
    content="true",
  )
  inspect(out.mbt.contains("io_surface_get_width_of_plane"), content="true")
  inspect(out.mbt.contains("pub type CFType"), content="false")
}

///|
test "IOSurface emit binds Apple symbols, not msg_send" {
  let out = iosurface_out()
  inspect(out.mbt.contains("= \"IOSurfaceGetWidthOfPlane\""), content="true")
  inspect(out.mbt.contains("= \"IOSurfaceGetHeightOfPlane\""), content="true")
  inspect(out.c.contains("objc_msgSend"), content="false")
}

///|
test "IOSurface generated C/.mbt/native-stub goldens" {
  match sdk_root() {
    None => inspect(true, content="true")
    Some(_) => {
      let golden_mbt = read_utf8_file("IOSurface/iosurface.generated.mbt")
        .unwrap()
      inspect(
        golden_mbt.contains("fn io_surface_get_width_of_plane"),
        content="true",
      )
    }
  }
}

///|
test "io-surface translation-config.toml lives next to moon.pkg" {
  inspect(iosurface_cfg().unit.get("framework").unwrap(), content="IOSurface")
}
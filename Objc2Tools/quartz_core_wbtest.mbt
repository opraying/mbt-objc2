///|
fn quartz_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/sdk-stubs/QuartzCore.h").unwrap()
}

///|
fn quartz_cfg() -> TranslationConfig {
  load_config_file("QuartzCore/translation-config.toml").unwrap()
}

///|
fn quartz_out() -> Emitted {
  emit_with_config(quartz_ir(), "quartz-core.generated.c", quartz_cfg()).unwrap()
}

///|
test "QuartzCore sdk-stubs parse CAMetalLayer" {
  let ir = quartz_ir()
  inspect(ir.class("NSObject").unwrap().methods.length(), content="0")
  inspect(ir.class("CALayer").unwrap().super_name.unwrap(), content="NSObject")
  inspect(
    ir.class("CAMetalLayer").unwrap().super_name.unwrap(),
    content="CALayer",
  )
  inspect(ir.class("CAMetalLayer").unwrap().methods.length(), content="4")
}

///|
test "QuartzCore IR encodings for allowlist types" {
  let ir = quartz_ir()
  let cam = ir.class("CAMetalLayer").unwrap()
  inspect(cam.methods[0].selector, content="new")
  inspect(cam.methods[0].class_method, content="true")
  inspect(cam.methods[0].return_ty.encode, content="@")
  inspect(cam.methods[1].selector, content="drawableSize")
  inspect(cam.methods[1].return_ty.spelling, content="CGSize")
  inspect(cam.methods[1].return_ty.encode, content="{CGSize=dd}")
  inspect(cam.methods[2].selector, content="setDrawableSize:")
  inspect(cam.methods[2].return_ty.encode, content="v")
  inspect(cam.methods[2].args[0].ty.spelling, content="CGSize")
  inspect(cam.methods[2].args[0].ty.encode, content="{CGSize=dd}")
  inspect(cam.methods[3].selector, content="notAllowlisted")
}

///|
test "QuartzCore skiplist default emits stub selectors" {
  let ir = quartz_ir()
  let applied = quartz_cfg().apply(ir)
  inspect(applied.class("CAMetalLayer").unwrap().methods.length(), content="4")
  let out = quartz_out()
  inspect(out.mbt.contains("notAllowlisted"), content="true")
  inspect(out.c.contains("objc2_CAMetalLayer_new"), content="false")
  inspect(out.mbt.contains("msg_send_id("), content="true")
  inspect(out.mbt.contains("@Objc2Runtime.New"), content="true")
  inspect(
    out.c.contains("objc2_CAMetalLayer_drawableSize_width"),
    content="false",
  )
  inspect(
    out.c.contains("objc2_CAMetalLayer_setDrawableSize_"),
    content="false",
  )
  inspect(out.mbt.contains("fn CAMetalLayer::new"), content="true")
  inspect(out.mbt.contains("pub struct CAMetalLayer"), content="true")
  inspect(out.mbt.contains("msg_send_d2_tuple"), content="true")
  inspect(out.mbt.contains("msg_send_void_d2"), content="true")
  inspect(out.mbt.contains("objc_msgSend"), content="false")
}

///|
test "QuartzCore emit splits CGSize to Double fields" {
  let out = quartz_out()
  inspect(out.c.contains("objc2_send_struct_CGSize"), content="false")
  inspect(out.mbt.contains("msg_send_d2_tuple"), content="true")
  inspect(out.mbt.contains("msg_send_void_d2"), content="true")
  inspect(out.c.contains("objc2_CAMetalLayer_new"), content="false")
  inspect(out.mbt.contains("msg_send_id("), content="true")
}

///|
test "QuartzCore generated C/.mbt/native-stub goldens" {
  match sdk_root() {
    None => inspect(true, content="true")
    Some(_) => {
      let golden_mbt = read_utf8_file("QuartzCore/quartz-core.generated.mbt").unwrap()
      inspect(golden_mbt.contains("pub struct CAMetalLayer"), content="true")
      inspect(golden_mbt.contains("fn CAMetalLayer::new"), content="true")
      inspect(golden_mbt.contains("pub struct NSString"), content="false")
    }
  }
}

///|
test "quartz-core translation-config.toml lives next to moon.pkg" {
  inspect(quartz_cfg().unit.get("framework").unwrap(), content="QuartzCore")
}

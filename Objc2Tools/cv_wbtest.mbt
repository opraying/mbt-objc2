///|
fn cv_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/sdk-stubs/CoreVideo.h").unwrap()
}

///|
fn cv_cfg() -> TranslationConfig {
  load_config_file("CoreVideo/translation-config.toml").unwrap()
}

///|
fn cv_out() -> Emitted {
  emit_with_config(cv_ir(), "cv.generated.c", cv_cfg()).unwrap()
}

///|
test "CoreVideo sdk-stubs parse CVMetalTextureCacheCreate/import plane" {
  let ir = cv_ir()
  inspect(ir.classes.length(), content="0")
  inspect(
    ir.functions.filter(fn(f) { !f.name.has_prefix("@") }).length(),
    content="3",
  )
  inspect(
    ir.function("CVMetalTextureCacheCreate").unwrap().name,
    content="CVMetalTextureCacheCreate",
  )
  inspect(
    ir.function("CVMetalTextureCacheCreateTextureFromImage").unwrap().name,
    content="CVMetalTextureCacheCreateTextureFromImage",
  )
  inspect(
    ir.function("CVNotAllowlisted").unwrap().name,
    content="CVNotAllowlisted",
  )
}

///|
test "CoreVideo IR encodings for allowlist types" {
  let ir = cv_ir()
  let create = ir.function("CVMetalTextureCacheCreate").unwrap()
  inspect(create.return_ty.spelling, content="CVReturn")
  inspect(create.return_ty.encode, content="i")
  inspect(create.args.length(), content="5")
  inspect(create.args[0].name, content="allocator")
  inspect(create.args[0].ty.spelling, content="CFAllocatorRef")
  inspect(create.args[0].ty.encode, content="^{__CFAllocator=}")
  inspect(create.args[1].name, content="cacheAttributes")
  inspect(create.args[1].ty.spelling, content="CFDictionaryRef")
  inspect(create.args[1].ty.encode, content="^{__CFDictionary=}")
  inspect(create.args[2].name, content="metalDevice")
  inspect(create.args[2].ty.spelling, content="MTLDeviceRef")
  inspect(create.args[2].ty.encode, content="^{__MTLDevice=}")
  inspect(create.args[3].name, content="textureAttributes")
  inspect(create.args[4].name, content="cacheOut")
  inspect(create.args[4].ty.encode, content="r^^{__CVMetalTextureCache}")
  let import_plane = ir
    .function("CVMetalTextureCacheCreateTextureFromImage")
    .unwrap()
  inspect(import_plane.args.length(), content="9")
  inspect(import_plane.args[1].name, content="textureCache")
  inspect(import_plane.args[2].name, content="sourceImage")
  inspect(import_plane.args[4].name, content="pixelFormat")
  inspect(import_plane.args[5].name, content="width")
  inspect(import_plane.args[6].name, content="height")
  inspect(import_plane.args[7].name, content="planeIndex")
  inspect(import_plane.args[8].name, content="textureOut")
  inspect(import_plane.args[4].ty.encode, content="Q")
  inspect(import_plane.args[5].ty.encode, content="Q")
  inspect(import_plane.args[7].ty.encode, content="Q")
  inspect(import_plane.args[8].ty.encode, content="r^^{__CVMetalTexture}")
}

///|
test "CoreVideo skiplist default emits stub symbols" {
  let ir = cv_ir()
  let applied = cv_cfg().apply(ir)
  inspect(
    applied.functions.filter(fn(f) { !f.name.has_prefix("@") }).length(),
    content="3",
  )
  inspect(
    applied.function("CVNotAllowlisted").unwrap().name,
    content="CVNotAllowlisted",
  )
  let out = cv_out()
  inspect(out.mbt.contains("= \"CVNotAllowlisted\""), content="true")
  inspect(out.c.contains("objc2_CVMetalTextureCacheCreate"), content="true")
  inspect(
    out.c.contains("objc2_CVMetalTextureCacheCreateTextureFromImage"),
    content="true",
  )
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.c.contains("objc2_msg_send"), content="false")
  inspect(
    out.mbt.contains("fn objc2_st_cv_metal_texture_cache_create("),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn cv_metal_texture_cache_create(allocator? : @Objc2Runtime.CFAllocator,",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("fn cv_metal_texture_cache_create_texture_from_image("),
    content="true",
  )
  inspect(out.mbt.contains("cache_out"), content="false")
  inspect(out.mbt.contains("pub type CFType"), content="false")
}

///|
test "CoreVideo emit keeps out-params on the C stack" {
  let c = cv_out().c
  inspect(c.contains("void *cache_out = 0;"), content="true")
  inspect(c.contains("&cache_out"), content="true")
  inspect(c.contains("void *texture_out = 0;"), content="true")
  inspect(c.contains("&texture_out"), content="true")
  inspect(c.contains("if (os_status != 0)"), content="true")
}

///|
test "CoreVideo generated C/.mbt/native-stub goldens" {
  match sdk_root() {
    None => inspect(true, content="true")
    Some(_) => {
      let golden_mbt = read_utf8_file("CoreVideo/cv.generated.mbt").unwrap()
      inspect(
        golden_mbt.contains("cv_metal_texture_cache_create("),
        content="true",
      )
      inspect(golden_mbt.contains("pub struct NSString"), content="false")
      inspect(golden_mbt.contains("pub struct NSObject"), content="false")
    }
  }
}

///|
test "core-video translation-config.toml lives next to moon.pkg" {
  inspect(cv_cfg().unit.get("framework").unwrap(), content="CoreVideo")
}

///|
test "P0-13: fn_releases_gil marks CVDisplayLinkStop and CVDisplayLinkRelease" {
  assert_true(fn_releases_gil("CVDisplayLinkStop"))
  assert_true(fn_releases_gil("CVDisplayLinkRelease"))
}

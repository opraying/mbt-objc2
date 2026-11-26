///|
fn foundation_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/sdk-stubs/Foundation.h").unwrap()
}

///|
fn foundation_cfg() -> TranslationConfig {
  load_config_file("Foundation/translation-config.toml").unwrap()
}

///|
fn foundation_out() -> Emitted {
  emit_with_config(foundation_ir(), "foundation.generated.c", foundation_cfg()).unwrap()
}

///|
test "Foundation sdk-stubs parse NSObject/NSString/NSData/NSArray" {
  let ir = foundation_ir()
  inspect(ir.class("NSObject").unwrap().methods.length(), content="7")
  inspect(ir.class("NSString").unwrap().super_name.unwrap(), content="NSObject")
  inspect(ir.class("NSString").unwrap().methods.length(), content="14")
  inspect(ir.class("NSData").unwrap().methods.length(), content="3")
  inspect(ir.class("NSArray").unwrap().methods.length(), content="8")
  inspect(
    ir.class("NSMutableArray").unwrap().super_name.unwrap(),
    content="NSArray",
  )
  inspect(ir.class("NSDictionary").unwrap().methods.length(), content="4")
  inspect(ir.class("NSNumber").unwrap().super_name.unwrap(), content="NSValue")
  inspect(ir.class("NSNumber").unwrap().methods.length(), content="6")
  inspect(ir.class("NSValue").unwrap().methods.length(), content="2")
  inspect(ir.class("NSError").unwrap().methods.length(), content="4")
  inspect(ir.class("NSURL").unwrap().methods.length(), content="3")
  inspect(ir.class("NSDate").unwrap().methods.length(), content="2")
  inspect(
    ir.class("NSMutableDictionary").unwrap().super_name.unwrap(),
    content="NSDictionary",
  )
  inspect(
    ir.class("NSMutableString").unwrap().super_name.unwrap(),
    content="NSString",
  )
  inspect(
    ir.class("NSMutableData").unwrap().super_name.unwrap(),
    content="NSData",
  )
}

///|
test "Foundation skiplist default emits stub selectors" {
  let ir = foundation_ir()
  let applied = foundation_cfg().apply(ir)
  inspect(applied.class("NSObject").unwrap().methods.length(), content="7")
  let out = foundation_out()
  inspect(out.mbt.contains("notAllowlisted"), content="true")
  inspect(out.c.contains("objc2_NSObject_hash"), content="false")
  inspect(out.mbt.contains("fn NSObject::hash"), content="true")
  inspect(out.mbt.contains("msg_send_i64"), content="true")
  inspect(out.mbt.contains("msg_send_bool_id"), content="true")
  inspect(out.mbt.contains("msg_send_class"), content="true")
  inspect(out.mbt.contains("msg_send_bool_cls"), content="true")
  inspect(out.mbt.contains("msg_send_bool_sel"), content="true")
  inspect(out.mbt.contains("msg_send_void_id"), content="true")
  inspect(out.mbt.contains("msg_send_id_id"), content="true")
  inspect(out.mbt.contains("msg_send_id_i64_class"), content="true")
  inspect(
    out.c.contains("objc2_NSError_errorWithDomain_code_userInfo_"),
    content="false",
  )
  inspect(out.mbt.contains("msg_send_id_id_i64_id_class"), content="true")
  inspect(out.mbt.contains("msg_send_id_id_class"), content="true")
  inspect(out.mbt.contains("msg_send_id("), content="true")
  inspect(out.mbt.contains("msg_send_void_id_id"), content="true")
  inspect(out.mbt.contains("pub struct NSNumber(Object)"), content="true")
  inspect(out.mbt.contains("fn NSNumber::as_nsobject"), content="true")
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.mbt.contains("msg_send_cstr"), content="true")
  inspect(out.mbt.contains("msg_send_id_cstr"), content="true")
  inspect(out.mbt.contains("msg_send_id_ptr_u64"), content="true")
  inspect(out.mbt.contains("msg_send_ptr"), content="true")
  inspect(out.mbt.contains("msg_send_id_u64"), content="true")
  inspect(out.c.contains("objc2_unwrap"), content="true")
  inspect(out.mbt.contains("fn NSArray::object_at_index"), content="true")
  inspect(out.mbt.contains("fn NSArray::array_with_object"), content="true")
  inspect(out.mbt.contains("fn NSString::length"), content="true")
  inspect(out.mbt.contains("pub struct NSString"), content="true")
  inspect(out.mbt.contains("pub struct NSObject"), content="true")
  inspect(out.c.contains("objc_msgSend"), content="true")
}

///|
test "Foundation IR encodings for allowlist types" {
  let ir = foundation_ir()
  let nso = ir.class("NSObject").unwrap()
  inspect(nso.methods[0].selector, content="hash")
  inspect(nso.methods[0].return_ty.encode, content="Q")
  inspect(nso.methods[1].selector, content="description")
  inspect(nso.methods[1].return_ty.encode, content="@")
  inspect(nso.methods[2].selector, content="isEqual:")
  inspect(nso.methods[2].return_ty.encode, content="B")
  inspect(nso.methods[2].args[0].ty.encode, content="@")
  let str = ir.class("NSString").unwrap()
  inspect(str.methods[0].selector, content="UTF8String")
  inspect(str.methods[0].return_ty.encode, content="r*")
  inspect(str.methods[1].selector, content="length")
  inspect(str.methods[1].return_ty.encode, content="Q")
  inspect(str.methods[2].selector, content="stringWithUTF8String:")
  inspect(str.methods[2].class_method, content="true")
  inspect(str.methods[2].args[0].ty.encode, content="r*")
  let data = ir.class("NSData").unwrap()
  inspect(data.methods[0].selector, content="dataWithBytes:length:")
  inspect(data.methods[0].args[0].ty.encode, content="r^v")
  inspect(data.methods[0].args[1].ty.encode, content="Q")
  inspect(data.methods[2].selector, content="bytes")
  inspect(data.methods[2].return_ty.encode, content="r^v")
}

///|
test "Foundation emit uses shared trampolines; long-tail stays C" {
  let out = foundation_out()
  inspect(out.mbt.contains("@Objc2Runtime.Other"), content="true")
  inspect(out.mbt.contains("fn NSNumber::number_with_double"), content="true")
  inspect(out.c.contains("objc2_NSNumber_numberWithDouble_"), content="false")
  inspect(out.mbt.contains("msg_send_id_f64_class"), content="true")
  inspect(out.c.contains("objc2_NSValue_valueWithPointer_"), content="true")
  inspect(out.c.contains("objc_msgSend"), content="true")
  inspect(out.c.contains("objc2_unwrap"), content="true")
  inspect(out.c.contains("objc2_wrap_returned"), content="true")
  inspect(out.c.contains("objc2_NSString_length"), content="false")
  inspect(out.c.contains("objc2_msg_send_bool_id"), content="false")
}

///|
test "Foundation generated C/.mbt/native-stub goldens" {
  match sdk_root() {
    None => inspect(true, content="true")
    Some(_) => {
      let golden_mbt = read_utf8_file("Foundation/foundation.generated.mbt").unwrap()
      inspect(golden_mbt.contains("pub struct NSString"), content="true")
      inspect(golden_mbt.contains("fn NSString::length"), content="true")
      inspect(golden_mbt.contains("pub struct NSError"), content="true")
    }
  }
}

///|
test "foundation translation-config.toml lives next to moon.pkg" {
  inspect(foundation_cfg().unit.get("framework").unwrap(), content="Foundation")
  inspect(
    foundation_cfg().unit.get("crate").unwrap(),
    content="objc2-foundation",
  )
}

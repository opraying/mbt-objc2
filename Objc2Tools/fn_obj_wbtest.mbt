///|
test "C functions: ObjC object args are typed, nullable ones are T?" {
  let out = emit(
    parse_header_file("Objc2Tools/testdata/FnObj.h").unwrap(),
    "fnobj.generated.m",
  ).unwrap()
  inspect(
    out.mbt.contains("pub fn obj_fn_takes_string(s : NSString) -> Unit"),
    content="true",
  )
  inspect(out.mbt.contains("s.as_object()"), content="true")
  inspect(
    out.mbt.contains("pub fn obj_fn_takes_maybe_string(s : NSString?) -> Unit"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub fn obj_fn_takes_device(d : MTLDevice) -> Unit"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub fn obj_fn_takes_anything(x : Object?) -> Unit"),
    content="true",
  )
  // `const char *`: String (UTF-8 + NUL); nullable ones String? (None → NULL).
  inspect(
    out.mbt.contains(
      "pub fn obj_fn_takes_name(name : String, maybe : String?) -> Unit",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("@Objc2Runtime.cstring_or_null(maybe)"),
    content="true",
  )
  inspect(out.mbt.contains("@Objc2Runtime.cstring(name)"), content="true")
  // ObjC methods too (trampoline and long-tail stubs); not next to an encoding.
  inspect(
    out.mbt.contains("pub fn Thing::set_c_name(self : Thing, name : String)"),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "Thing::set_long_c_name_extra_other_tail(self : Thing, name : String,",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("init_with_c_string_encoding(self : Thing, s : Bytes,"),
    content="true",
  )
  inspect(
    out.mbt.contains("name_with_bytes_length(bytes : Bytes,"),
    content="true",
  )
}

///|
/// Struct pointer arguments, nullable CF arguments, CF subtype upcasts
/// (`testdata/StructPtr.h`; no SDK needed).
fn sp_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/testdata/StructPtr.h").unwrap()
}

///|
fn sp_out() -> Emitted {
  emit(sp_ir(), "sp.generated.m").unwrap()
}

///|
test "StructPtr IR keeps pointer-arg nullability and typedef chains" {
  let ir = sp_ir()
  let add = ir.function("CGPathAddRect").unwrap()
  inspect(add.args[1].ty.encode, content="r^{CGAffineTransform=dddddd}")
  assert_true(add.args[1].ty.nullability == Some("nullable"))
  let divide = ir.function("CGRectDivide").unwrap()
  assert_true(divide.args[1].ty.nullability == Some("nonnull"))
  // Scalars still drop nullability.
  assert_true(divide.args[4].ty.nullability is None)
  let pb = ir.function("@typedef:CVPixelBufferRef").unwrap()
  inspect(pb.return_ty.spelling, content="CVImageBufferRef")
  let ib = ir.function("@typedef:CVImageBufferRef").unwrap()
  inspect(ib.return_ty.spelling, content="CVBufferRef")
}

///|
test "const struct pointer: flattened fields, Option when nullable" {
  let out = sp_out()
  inspect(
    out.mbt.contains(
      "pub fn cg_path_add_rect(path : @Objc2Runtime.CGMutablePath, m : @CoreFoundation.CGAffineTransform?, rect : @CoreFoundation.CGRect)",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "CGPathAddRect(path, (m_some ? (void *)&m : (void *)0), rect);",
    ),
    content="true",
  )
  inspect(
    out.c.contains("objc2_struct_CGRect rect;\n  rect.f0 = rect_f0;"),
    content="true",
  )
  inspect(
    out.c.contains("objc2_struct_CGAffineTransform m;\n  m.f0 = m_f0;"),
    content="true",
  )
  // Non-null: plain fields, no wrapper.
  inspect(
    out.mbt.contains(
      "pub extern \"C\" fn cg_context_concat_like(t_f0 : Double, t_f1 : Double, t_f2 : Double, t_f3 : Double, t_f4 : Double, t_f5 : Double) -> Unit = \"objc2_CGContextConcatLike\"",
    ),
    content="true",
  )
  inspect(out.c.contains("CGContextConcatLike((void *)&t);"), content="true")
}

///|
test "non-const struct pointer: zeroed local, tuple result via TLS lanes" {
  let out = sp_out()
  inspect(
    out.mbt.contains(
      "pub fn cg_rect_divide(rect : @CoreFoundation.CGRect, edge : CGRectEdge, amount : Double) -> (@CoreFoundation.CGRect, @CoreFoundation.CGRect) {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "height: @Objc2Runtime.lane_f64(7) } } : @CoreFoundation.CGRect))",
    ),
    content="true",
  )
  inspect(
    out.c.contains("__builtin_memset(&slice, 0, sizeof(slice));"),
    content="true",
  )
  inspect(
    out.c.contains("objc2_set_lane_f64(4, remainder.f0);"),
    content="true",
  )
  // Status return + out struct: `(Bool, (x, y, w, h))`.
  inspect(
    out.mbt.contains(
      "pub fn cg_rect_make_with_dictionary_representation(dict : @Objc2Runtime.CFDictionary?) -> (Bool, @CoreFoundation.CGRect) {",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "int32_t objc2_r = (int32_t)CGRectMakeWithDictionaryRepresentation(dict, (void *)&rect);",
    ),
    content="true",
  )
}

///|
test "array-like struct pointers keep the untyped shape" {
  let out = sp_out()
  // plural name + count is a typed input array now (struct_array_wbtest.mbt)
  inspect(out.mbt.contains("points : CFType, count : Int64"), content="false")
  // `CGPoint buffer[]` (non-opaque struct pointer)
  inspect(
    out.mbt.contains("range_length : Int64, buffer : @Objc2Runtime.Ptr)"),
    content="true",
  )
  // ObjC `drawRects:count:`: typed input array now
  inspect(
    out.mbt.contains("rects : @Objc2Runtime.Ptr, count : Int64"),
    content="false",
  )
}

///|
test "ObjC struct pointers: NSRangePointer out, nullable const in" {
  let out = sp_out()
  inspect(
    out.mbt.contains(
      "pub fn Host::attributes_at_index_effective_range(self : Host, i : UInt64) -> (Object?, @Foundation.NSRange) {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn Host::maybe_transform(self : Host, t : @CoreFoundation.CGAffineTransform?) -> Unit {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn Host::apply_transform(self : Host, t : @CoreFoundation.CGAffineTransform) -> Unit {",
    ),
    content="true",
  )
  // Lanes are published before the send too (defined after an exception).
  inspect(
    out.c.contains(
      "objc2_set_lane_i64(1, (int64_t)(range.length));\n  OBJC2_TRY",
    ),
    content="true",
  )
}

///|
test "nullable CF arguments take an Option; nonnull CFAllocator stays positional" {
  let out = sp_out()
  inspect(
    out.mbt.contains(
      "pub fn cf_copy_maybe(allocator : @Objc2Runtime.CFAllocator, s : @Objc2Runtime.CFString?, other : @Objc2Runtime.CFString) -> @Objc2Runtime.CFRetained[@Objc2Runtime.CFString]? {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("None => @Objc2Runtime.null_cfstring()"),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn cg_color_maybe(color : @Objc2Runtime.CGColor?) -> Unit {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn Host::set_color(self : Host, c : @Objc2Runtime.CGColor?) -> Unit {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("None => @Objc2Runtime.null_cgcolor()"),
    content="true",
  )
  // Nonnull stays a direct extern bind.
  inspect(
    out.mbt.contains(
      "pub fn cv_pixel_buffer_get_width(pixel_buffer : @Objc2Runtime.CVPixelBuffer) -> UInt64 {",
    ),
    content="true",
  )
}

///|
test "CF subtype upcasts from typedef chains and shared struct tags" {
  let ops : Map[String, Bool] = Map([])
  note_named_opaques(sp_ir(), ops)
  let txt = emit_opaques_mbt(ops)
  inspect(
    txt.contains(
      "pub fn CVPixelBuffer::as_cvimagebuffer(self : CVPixelBuffer) -> CVImageBuffer {",
    ),
    content="true",
  )
  inspect(
    txt.contains(
      "pub fn CVPixelBuffer::as_cvbuffer(self : CVPixelBuffer) -> CVBuffer {",
    ),
    content="true",
  )
  inspect(
    txt.contains(
      "pub fn CVImageBuffer::as_cvbuffer(self : CVImageBuffer) -> CVBuffer {",
    ),
    content="true",
  )
  inspect(txt.contains("CVBuffer::as_cvimagebuffer"), content="false")
  inspect(txt.contains("pub impl IsCFType for CVPixelBuffer"), content="true")
  // Seeding from an existing opaques file keeps the relation.
  let seeded : Map[String, Bool] = Map([])
  seed_existing_opaques(txt, seeded)
  inspect(
    seeded.contains(opaque_super_key("CVPixelBuffer", "CVImageBuffer")),
    content="true",
  )
}

///|
test "protocol conformance emits as_<protocol> upcasts" {
  let ir = sp_ir()
  inspect(
    ir.function("@conforms:Host:MediaTiming").unwrap().return_ty.spelling,
    content="MediaTiming",
  )
  let out = sp_out()
  inspect(
    out.mbt.contains(
      "pub fn Host::as_mediatiming(self : Host) -> MediaTiming {\n  MediaTiming::from_object(self.as_object())\n}",
    ),
    content="true",
  )
  // Pseudo entries never become C functions.
  inspect(out.c.contains("@conforms"), content="false")
  inspect(out.mbt.contains("typedef"), content="false")
}

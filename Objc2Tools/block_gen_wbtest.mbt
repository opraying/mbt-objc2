///|
/// Generated per-package Block builders (`emit_block_gen.mbt`).
fn blkgen_meth(
  selector : String,
  spelling : String,
  encode : String,
) -> MethodIr {
  {
    class_method: false,
    selector,
    return_ty: blk_ty("void", "v"),
    args: [blk_arg("block", spelling, encode)],
  }
}

///|
fn blkgen_ir() -> HeaderIr {
  {
    classes: [
      { name: "NSObject", super_name: None, framework: "", methods: [], },
      {
        name: "NSString",
        super_name: Some("NSObject"),
        framework: "",
        methods: [],
      },
      {
        name: "Gen",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          blkgen_meth(
            "loadUsingBlock:", "void (^)(NSString * _Nullable, BOOL, NSError * _Nullable)",
            "@?\tv\t@\tNSString * _Nullable\tB\tBOOL\t@\tNSError * _Nullable",
          ),
          // Same shape again: one builder per package.
          blkgen_meth(
            "readUsingBlock:", "void (^)(NSString * _Nullable, BOOL, NSError * _Nullable)",
            "@?\tv\t@\tNSString * _Nullable\tB\tBOOL\t@\tNSError * _Nullable",
          ),
          blkgen_meth(
            "enumerateRangesUsingBlock:", "void (^)(NSRange, BOOL *)", "@?\tv\t{_NSRange=QQ}\tNSRange\t^B\tBOOL * _Nonnull",
          ),
          blkgen_meth(
            "floatBlock:", "void (^)(float, uint8_t, unichar)", "@?\tv\tf\tfloat\tC\tuint8_t\tS\tunichar",
          ),
          blkgen_meth(
            "countBlock:", "int (^)(id _Nonnull)", "@?\ti\t@\tid _Nonnull",
          ),
          blkgen_meth(
            "imageBlock:", "void (^)(CGImageRef _Nonnull, void * _Nullable)", "@?\tv\t^{CGImage=}\tCGImageRef _Nonnull\t^v\tvoid * _Nullable",
          ),
          blkgen_meth(
            "frameBlock:", "CGRect (^)(id)", "@?\t{CGRect={CGPoint=dd}{CGSize=dd}}\t@\tid",
          ),
          blkgen_meth(
            "nestedBlock:", "void (^)(void (^)(void))", "@?\tv\t@?\tvoid (^)(void)",
          ),
          blkgen_meth(
            "indexOfObjectPassingTest:", "BOOL (^)(id _Nonnull, NSUInteger, BOOL * _Nonnull)",
            "@?\tB\t@\tid _Nonnull\tQ\tNSUInteger\t^B\tBOOL * _Nonnull",
          ),
          blkgen_meth(
            "namesBlock:", "void (^)(const char * _Nonnull, double * _Nonnull)",
            "@?\tv\tr*\tconst char * _Nonnull\t^d\tdouble * _Nonnull",
          ),
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
}

///|
test "Block shapes without a runtime builder get a generated per-package builder" {
  let out = emit(blkgen_ir(), "blkgen.generated.m").unwrap()
  let mbt = out.mbt
  let c = out.c
  // Typed wrapper over the package-private builder.
  inspect(
    mbt.contains(
      "block : (Object?, Bool, @Objc2Runtime.CocoaError?) -> Unit) -> Unit {\n  Gen::load_using_block_raw(self, objc2_blk_v_of_id_bool_id(fn(objc2_b0, objc2_b1, objc2_b2) { block(objc2_b0, objc2_b1, @Objc2Runtime.CocoaError::from_object(objc2_b2)) }).unwrap())",
    ),
    content="true",
  )
  // MoonBit builder: FuncRef over FFI lanes, package-prefixed C symbol.
  inspect(
    mbt.contains(
      "extern \"C\" fn objc2_blk_v_of_id_bool_id_ffi(\n  invoke : FuncRef[(((@Objc2Runtime.Object?, Bool, @Objc2Runtime.Object?) -> Unit), @Objc2Runtime.NullableObject, Int, @Objc2Runtime.NullableObject) -> Unit],\n  closure : (@Objc2Runtime.Object?, Bool, @Objc2Runtime.Object?) -> Unit,\n) -> @Objc2Runtime.NullableObject = \"objc2_blkgen_blk_v_of_id_bool_id\"",
    ),
    content="true",
  )
  inspect(
    mbt.contains(
      "fn objc2_blk_v_of_id_bool_id(f : (@Objc2Runtime.Object?, Bool, @Objc2Runtime.Object?) -> Unit) -> @Objc2Runtime.Block? {\n  @Objc2Runtime.adopt_block(objc2_blk_v_of_id_bool_id_ffi(fn(g, x0, x1, x2) { g(@Objc2Runtime.adopt_object(x0), (x1 != 0), @Objc2Runtime.adopt_object(x2)) }, f))\n}",
    ),
    content="true",
  )
  // Deduplicated: one definition per shape.
  inspect(
    c
    .split("MOONBIT_FFI_EXPORT void *objc2_blkgen_blk_v_of_id_bool_id(")
    .count() -
    1,
    content="1",
  )
  inspect(mbt.split("fn objc2_blk_v_of_id_bool_id(").count() - 1, content="1")
  // C call + auto-hop invoke: real argument types, MoonBit lock, pool, id wrap, BOOL widen, main-hop tag.
  inspect(
    c.contains(
      "static void objc2_blkgen_blk_v_of_id_bool_id_call(void *objc2_blk, void * a0, objc2_BOOL a1, void * a2) {\n  int32_t objc2_gil_acq_ __attribute__((cleanup(objc2_gil_exit_ptr), unused)) = objc2_gil_enter();",
    ) &&
    c.contains(
      "objc2_block_record_main_hop_tag(\"objc2_blkgen_blk_v_of_id_bool_id\");",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "((void (*)(void *, void *, int32_t, void *))b->call)(objc2_cl, objc2_wrap_returned(a0, 5 /* OBJC2_FAMILY_OTHER */), (int32_t)(a1 != 0), objc2_wrap_returned(a2, 5 /* OBJC2_FAMILY_OTHER */));",
    ),
    content="true",
  )
  // Clang-style signature: arg slots rounded up to 4 bytes, BOOL per ABI.
  inspect(
    c.contains("\"v28@?0@8\" OBJC2_GEN_SIG_B \"16@20\", 0,"),
    content="true",
  )
  inspect(c.contains("#define OBJC2_GEN_SIG_B \"B\""), content="true")
  // NSRange by value: struct typedef, split into lanes, rebuilt in MoonBit.
  inspect(
    mbt.contains(
      "block : (@Foundation.NSRange) -> Bool) -> Unit {\n  Gen::enumerate_ranges_using_block_raw(self, objc2_blk_v_of_s_NSRange_stop(block).unwrap())",
    ),
    content="true",
  )
  inspect(
    mbt.contains(
      "fn(g, x0_0, x0_1) { if g(({ location: (x0_0).reinterpret_as_uint64(), length: (x0_1).reinterpret_as_uint64() } : @Foundation.NSRange)) { 1 } else { 0 } }",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "objc2_r = ((int32_t (*)(void *, int64_t, int64_t))b->call)(objc2_cl, (int64_t)a0.location, (int64_t)a0.length);",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "if (objc2_r != 0 && objc2_stop != 0) {\n    *objc2_stop = 1;\n  }",
    ),
    content="true",
  )
  inspect(
    c.contains("\"v32@?0{_NSRange=QQ}8^\" OBJC2_GEN_SIG_B \"24\", 0,"),
    content="true",
  )
  inspect(c.contains("} objc2_struct__NSRange;"), content="true")
  // Narrow scalars: float on a Double lane, uint8_t → Byte, unichar → UInt16.
  inspect(
    mbt.contains(
      "block : (Double, Byte, UInt16) -> Unit) -> Unit {\n  Gen::float_block_raw(self, objc2_blk_v_of_f32_u8_u16(fn(objc2_b0, objc2_b1, objc2_b2) { block(objc2_b0, objc2_b1.to_byte(), objc2_b2.to_uint16()) }).unwrap())",
    ),
    content="true",
  )
  inspect(
    c.contains("(objc2_cl, (double)a0, (int32_t)a1, (int32_t)a2);"),
    content="true",
  )
  inspect(c.contains("\"v20@?0f8C12S16\", 0,"), content="true")
  // Scalar return (int).
  inspect(
    mbt.contains(
      "block : (Object) -> Int) -> Unit {\n  Gen::count_block_raw(self, objc2_blk_i32_of_id(fn(objc2_b0) { block(objc2_b0.unwrap()) }).unwrap())",
    ),
    content="true",
  )
  inspect(c.contains("  return objc2_r;\n}"), content="true")
  inspect(c.contains("\"i16@?0@8\", 0,"), content="true")
  // CF opaque and void * slots (borrowed, +0).
  inspect(
    mbt.contains(
      "block : (@Objc2Runtime.CGImage, @Objc2Runtime.Ptr) -> Unit) -> Unit {\n  Gen::image_block_raw(self, objc2_blk_v_of_oCGImage_ptr(block).unwrap())",
    ),
    content="true",
  )
  inspect(c.contains("\"v24@?0^{CGImage=}8^v16\", 0,"), content="true")
  // `BOOL (^)(…, BOOL *stop)`: result plus a `Ref[Bool]` stop flag.
  inspect(
    mbt.contains(
      "block : (Object, UInt64, Ref[Bool]) -> Bool) -> Unit {\n  Gen::index_of_object_passing_test_raw(self, objc2_blk_bool_of_id_u64_stop(fn(objc2_b0, objc2_b1, objc2_stop) { block(objc2_b0.unwrap(), objc2_b1.reinterpret_as_uint64(), objc2_stop) }).unwrap())",
    ),
    content="true",
  )
  inspect(
    mbt.contains(
      "fn(g, x0, x1) { let objc2_stop = Ref(false); let objc2_r = g(@Objc2Runtime.adopt_object(x0), x1, objc2_stop); (if objc2_r { 1 } else { 0 }) + (if objc2_stop.val { 2 } else { 0 }) }",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "  if ((objc2_r & 2) != 0 && objc2_stop != 0) {\n    *objc2_stop = 1;\n  }\n  return (objc2_BOOL)((objc2_r & 1) != 0);",
    ),
    content="true",
  )
  // `const char *` → copied UTF-8 `Bytes`; scalar pointers → `Ptr`.
  inspect(
    mbt.contains(
      "block : (Bytes, @Objc2Runtime.Ptr) -> Unit) -> Unit {\n  Gen::names_block_raw(self, objc2_blk_v_of_cstr_ptr(block).unwrap())",
    ),
    content="true",
  )
  inspect(
    c.contains("(objc2_cl, objc2_cstr_to_bytes(a0), a1);"),
    content="true",
  )
  inspect(c.contains("\"v24@?0*8^v16\", 0,"), content="true")
  // Nested Blocks stay raw-only (struct returns: block_main_wbtest.mbt).
  inspect(
    mbt.contains(
      "pub fn Gen::nested_block(self : Gen, block : @Objc2Runtime.Block)",
    ),
    content="true",
  )
  inspect(mbt.contains("nested_block_raw"), content="false")
}

///|
test "generated Block builders: id results and C-only emits" {
  let ir : HeaderIr = {
    classes: [
      { name: "NSObject", super_name: None, framework: "", methods: [], },
      {
        name: "Gen",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          blkgen_meth(
            "mapBlock:", "id _Nullable (^)(id _Nonnull, id _Nonnull)", "@?\t@\t@\tid _Nonnull\t@\tid _Nonnull",
          ),
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "app-kit.generated.m").unwrap()
  // id result: retained inside the pool, autoreleased (+0) after it.
  inspect(
    out.c.contains(
      "    objc2_res = objc2_block_take_result(objc2_r);\n  }\n  return objc2_autorelease_ptr(objc2_res);",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "void *objc2_app_kit_blk_id_of_id_id(void *call, void *closure)",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "@Objc2Runtime.object_or_none(g(@Objc2Runtime.adopt_object(x0), @Objc2Runtime.adopt_object(x1)))",
    ),
    content="true",
  )
  // A C-only (union alt slice) emit still defines the builder.
  let cfg = TranslationConfig::empty()
  cfg.emit_mbt = false
  let c_only = emit_with_config(ir, "app-kit.generated.m", cfg).unwrap()
  inspect(
    c_only.c.contains(
      "void *objc2_app_kit_blk_id_of_id_id(void *call, void *closure)",
    ),
    content="true",
  )
  inspect(c_only.mbt, content="")
}

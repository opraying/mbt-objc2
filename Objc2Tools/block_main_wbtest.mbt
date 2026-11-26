///|
/// Main-queue completion builders, struct / opaque results, `NSError **`
/// closures and recorded Block return spellings (`emit_block_gen.mbt`).
fn blkmain_meth(
  selector : String,
  name : String,
  spelling : String,
  encode : String,
) -> MethodIr {
  {
    class_method: false,
    selector,
    return_ty: blk_ty("void", "v"),
    args: [blk_arg(name, spelling, encode)],
  }
}

///|
fn blkmain_ir() -> HeaderIr {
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
        name: "NSView",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "tag",
            return_ty: blk_ty("NSInteger", "q"),
            args: [],
          },
        ],
      },
      {
        name: "Host",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          // Generated shape as a completion handler: main-queue builder.
          blkmain_meth(
            "loadWithCompletionHandler:", "completionHandler", "void (^)(NSString * _Nullable, BOOL, NSError * _Nullable)",
            "@?\tv\t@\tNSString * _Nullable\tB\tBOOL\t@\tNSError * _Nullable",
          ),
          // Runtime shape without `block_main_*` (`block_f64`).
          blkmain_meth(
            "measureWithCompletion:", "completion", "void (^)(double)", "@?\tv\td\tdouble",
          ),
          // Borrowed pointer lane: cannot outlive the call, stays inline.
          blkmain_meth(
            "readWithCompletionHandler:", "completionHandler", "void (^)(const void * _Nullable, NSUInteger)",
            "@?\tv\tr^v\tconst void * _Nullable\tQ\tNSUInteger",
          ),
          // C string + CF ref lanes: duplicated / CFRetained for the hop.
          blkmain_meth(
            "nameWithCompletionHandler:", "completionHandler", "void (^)(const char * _Nonnull, CFStringRef _Nullable, int32_t)",
            "@?\tv\tr*\tconst char * _Nonnull\t^{__CFString=}\tCFStringRef _Nullable\ti\tint32_t",
          ),
          // By-value struct result.
          blkmain_meth(
            "frameBlock:", "block", "CGRect (^)(id)", "@?\t{CGRect={CGPoint=dd}{CGSize=dd}}\t@\tid\tCGRect",
          ),
          // Named CF opaque result.
          blkmain_meth(
            "colorBlock:", "block", "CGColorRef _Nullable (^)(NSUInteger)", "@?\t^{CGColor=}\tQ\tNSUInteger\tCGColorRef _Nullable",
          ),
          // `BOOL *stop` before the last argument.
          blkmain_meth(
            "progressBlock:", "block", "void (^)(double, BOOL *, id)", "@?\tv\td\tdouble\t^B\tBOOL * _Nonnull\t@\tNSDictionary * _Nullable",
          ),
          // `NSError **`: the closure raises.
          blkmain_meth(
            "renderBlock:", "block", "NSString * _Nullable (^)(id _Nonnull, NSError * _Nullable * _Nullable)",
            "@?\t@\t@\tid _Nonnull\t^@\tNSError * _Nullable * _Nullable\tNSString * _Nullable",
          ),
          // Typedef'd Block: the result spelling comes from the encode.
          blkmain_meth(
            "setViewProvider:", "value", "ViewProvider", "@?\t@\t@\tNSString * _Nonnull\tNSView * _Nonnull",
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
test "completion handlers with generated shapes hop to the main queue" {
  let out = emit(blkmain_ir(), "host-kit.generated.m").unwrap()
  let mbt = out.mbt
  let c = out.c
  inspect(
    mbt.contains(
      "Host::load_with_completion_handler_raw(self, objc2_blk_main_v_of_id_bool_id(fn(objc2_b0, objc2_b1, objc2_b2) {",
    ),
    content="true",
  )
  inspect(
    mbt.contains(
      "/// Block builder (generated shape; hops to the main queue when invoked off it).\nfn objc2_blk_main_v_of_id_bool_id(",
    ),
    content="true",
  )
  // Off the main thread: retain the ids into a packet, hop, release there.
  inspect(
    c.contains(
      "static void objc2_host_kit_blk_main_v_of_id_bool_id_invoke(void *objc2_blk, void * a0, signed char a1, void * a2) {\n  if (objc2_is_main_thread() != 0) {\n    objc2_host_kit_blk_main_v_of_id_bool_id_call(objc2_blk, a0, a1, a2);\n    return;\n  }",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "  k->a0 = objc2_hop_retain(a0);\n  k->a1 = a1;\n  k->a2 = objc2_hop_retain(a2);\n  objc2_block_main_hop(objc2_blk, k, objc2_host_kit_blk_main_v_of_id_bool_id_run);",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "    objc2_host_kit_blk_main_v_of_id_bool_id_call(objc2_blk, k->a0, k->a1, k->a2);\n  }\n  objc2_hop_release(k->a0);\n  objc2_hop_release(k->a2);\n  objc2_hop_free(k);",
    ),
    content="true",
  )
  // The `_call` half holds the MoonBit lock, like the inline invoke.
  inspect(
    c.contains(
      "static void objc2_host_kit_blk_main_v_of_id_bool_id_call(void *objc2_blk, void * a0, signed char a1, void * a2) {\n  int32_t objc2_gil_acq_",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "(void (*)(void *, ...))objc2_host_kit_blk_main_v_of_id_bool_id_invoke, call, closure);",
    ),
    content="true",
  )
  // A runtime shape without `block_main_*` gets a generated main builder.
  inspect(
    mbt.contains(
      "Host::measure_with_completion_raw(self, objc2_blk_main_v_of_f64(completion).unwrap())",
    ),
    content="true",
  )
  // C strings are duplicated and CF refs retained for the hop.
  inspect(
    mbt.contains(
      "completion_handler : (Bytes, @Objc2Runtime.CFString, Int) -> Unit) -> Unit {\n  Host::name_with_completion_handler_raw(self, objc2_blk_main_v_of_cstr_oCFString_i32(completion_handler).unwrap())",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "  k->a0 = (const char *)objc2_hop_strdup(a0);\n  k->a1 = objc2_hop_cf_retain(a1);\n  k->a2 = a2;",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "  objc2_hop_free((void *)k->a0);\n  objc2_hop_cf_release(k->a1);\n  objc2_hop_free(k);",
    ),
    content="true",
  )
  // Borrowed pointers cannot outlive the call: inline builder.
  inspect(
    mbt.contains(
      "Host::read_with_completion_handler_raw(self, objc2_blk_v_of_ptr_u64(",
    ),
    content="true",
  )
  inspect(c.contains("blk_main_v_of_ptr_u64"), content="false")
  // A C-only (union alt slice) emit defines the main builder too.
  let cfg = TranslationConfig::empty()
  cfg.emit_mbt = false
  let c_only = emit_with_config(blkmain_ir(), "host-kit.generated.m", cfg).unwrap()
  inspect(
    c_only.c.contains(
      "MOONBIT_FFI_EXPORT void *objc2_host_kit_blk_main_v_of_id_bool_id(void *call, void *closure)",
    ),
    content="true",
  )
}

///|
test "struct and opaque Block results, inner BOOL *stop, NSError ** closures" {
  let out = emit(blkmain_ir(), "host-kit.generated.m").unwrap()
  let mbt = out.mbt
  let c = out.c
  // CGRect result: fields through the TLS lanes, rebuilt in C.
  inspect(
    mbt.contains(
      "block : (Object?) -> @CoreFoundation.CGRect) -> Unit {\n  Host::frame_block_raw(self, objc2_blk_sCGRect_of_id(block).unwrap())",
    ),
    content="true",
  )
  inspect(
    mbt.contains(
      "let objc2_v = g(@Objc2Runtime.adopt_object(x0)); @Objc2Runtime.set_lane_f64(0, objc2_v.origin.x); @Objc2Runtime.set_lane_f64(1, objc2_v.origin.y); @Objc2Runtime.set_lane_f64(2, objc2_v.size.width); @Objc2Runtime.set_lane_f64(3, objc2_v.size.height)",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "static objc2_struct_CGRect objc2_host_kit_blk_sCGRect_of_id_invoke(void *objc2_blk, void * a0) {",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "    objc2_sr.f0 = (double)objc2_lane_f64(0);\n    objc2_sr.f1 = (double)objc2_lane_f64(1);",
    ),
    content="true",
  )
  inspect(
    c.contains("\"{CGRect={CGPoint=dd}{CGSize=dd}}16@?0@8\", 0,"),
    content="true",
  )
  // Named CF opaque result (+0, like C).
  inspect(
    mbt.contains("block : (UInt64) -> @Objc2Runtime.CGColor) -> Unit {"),
    content="true",
  )
  inspect(c.contains("\"^{CGColor=}16@?0Q8\", 0,"), content="true")
  // `BOOL *stop` in the middle: dropped from the closure, set in C.
  inspect(
    mbt.contains(
      "block : (Double, Object?) -> Bool) -> Unit {\n  Host::progress_block_raw(self, objc2_blk_v_of_f64_stop_id(block).unwrap())",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "static void objc2_host_kit_blk_v_of_f64_stop_id_invoke(void *objc2_blk, double a0, signed char *objc2_stop, void * a2) {",
    ),
    content="true",
  )
  inspect(
    c.contains("\"v32@?0d8^\" OBJC2_GEN_SIG_B \"16@24\", 0,"),
    content="true",
  )
  // `NSError **`: the closure raises; the invoke stores the error.
  inspect(
    mbt.contains(
      "block : (Object) -> Object? raise @Objc2Runtime.CocoaError) -> Unit {\n  Host::render_block_raw(self, objc2_blk_id_of_id_err(fn(objc2_b0) raise @Objc2Runtime.CocoaError { block(objc2_b0.unwrap()) }).unwrap())",
    ),
    content="true",
  )
  inspect(
    mbt.contains(
      "try g(@Objc2Runtime.adopt_object(x0)) catch { objc2_e => { @Objc2Runtime.block_error_out(objc2_e); @Objc2Runtime.object_or_none(None) } } noraise { objc2_r => @Objc2Runtime.object_or_none(objc2_r) }",
    ),
    content="true",
  )
  inspect(
    c.contains(
      "  void *objc2_e = objc2_take_out_id(3);\n  if (objc2_e != 0) {\n    if (objc2_err != 0) {\n      *objc2_err = objc2_autorelease_ptr(objc2_e);",
    ),
    content="true",
  )
  inspect(c.contains("\"@24@?0@8^@16\", 0,"), content="true")
}

///|
test "clang_ir records Block result spellings, no-prototype and wide Blocks" {
  let ir = parse_header_file("Objc2Tools/testdata/BlockSig.h").unwrap()
  let host = ir.classes.filter(fn(c) { c.name == "BSHost" })[0]
  let enc = fn(sel : String) {
    host.methods.filter(fn(m) { m.selector == sel })[0].args[0].ty.encode
  }
  inspect(
    enc("setViewProvider:").replace_all(old="\t", new="|"),
    content="@?|@|@|NSObject * _Nonnull|NSView * _Nonnull",
  )
  inspect(
    enc("runBlock:").replace_all(old="\t", new="|"),
    content="@?|@|NSObject * _Nonnull",
  )
  inspect(
    enc("setWideHandler:").replace_all(old="\t", new="|"),
    content="@?|v|@|NSObject *|f|float|f|float|f|float|c|BOOL",
  )
  let out = emit(ir, "bs.generated.m").unwrap()
  inspect(
    out.mbt.contains("provider : (Object) -> NSView) -> Unit {"),
    content="true",
  )
  inspect(out.mbt.contains("block : () -> Object?) -> Unit {"), content="true")
  inspect(
    out.mbt.contains(
      "handler : (Object?, Double, Double, Double, Bool) -> Unit) -> Unit {",
    ),
    content="true",
  )
}

///|
test "typedef'd Blocks carry their return spelling in the encode" {
  let enc = "@?\t@\t@\tNSString * _Nonnull\tNSView * _Nonnull"
  inspect(
    block_sig_ret_spelling(enc).unwrap_or("-"),
    content="NSView * _Nonnull",
  )
  inspect(block_sig_ret_spelling("@?\tv\t@\tid").unwrap_or("-"), content="-")
  match parse_block_sig(enc) {
    Some((ret, args)) => {
      inspect(ret, content="@")
      inspect(args.length(), content="1")
    }
    None => fail("parse_block_sig")
  }
  let out = emit(blkmain_ir(), "host-kit.generated.m").unwrap()
  inspect(
    out.mbt.contains("value : (Object) -> NSView) -> Unit {"),
    content="true",
  )
  // Union widening keeps an agreeing return spelling.
  inspect(
    widen_block_encode(
      "@?\t@\t@\tNSString *\tNSView *", "@?\t@\t@\tNSURL *\tNSView *",
    ) ==
    Some("@?\t@\t@\tid\tNSView *"),
    content="true",
  )
}

///|
test "NSURLSession downloadTask completion handler stays inline to preserve temp file" {
  let ir : HeaderIr = {
    classes: [
      { name: "NSObject", super_name: None, framework: "", methods: [], },
      {
        name: "NSURL",
        super_name: Some("NSObject"),
        framework: "",
        methods: [],
      },
      {
        name: "NSURLResponse",
        super_name: Some("NSObject"),
        framework: "",
        methods: [],
      },
      {
        name: "NSURLSessionDownloadTask",
        super_name: Some("NSObject"),
        framework: "",
        methods: [],
      },
      {
        name: "NSURLSession",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "downloadTaskWithURL:completionHandler:",
            return_ty: blk_ty("NSURLSessionDownloadTask * _Nonnull", "@"),
            args: [
              blk_arg("url", "NSURL * _Nonnull", "@"),
              blk_arg(
                "completionHandler", "void (^ _Nonnull)(NSURL * _Nullable, NSURLResponse * _Nullable, NSError * _Nullable)",
                "@?\tv\t@\tNSURL * _Nullable\t@\tNSURLResponse * _Nullable\t@\tNSError * _Nullable",
              ),
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "sess.generated.m").unwrap()
  inspect(out.mbt.contains("@Objc2Runtime.block_id_id_id("), content="true")
  inspect(
    out.mbt.contains("@Objc2Runtime.block_main_id_id_id("),
    content="false",
  )
}

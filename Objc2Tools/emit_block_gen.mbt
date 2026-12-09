///|
/// Per-package Block builders for Block shapes the runtime has no
/// hand-written builder for (`Objc2Runtime` `block_*`), and main-queue
/// builders for completion shapes without a `block_main_*`.
///
/// `block_closure_plan` (emit_block.mbt) publishes a typed closure for a Block
/// parameter whenever every argument and the return have a lane here; when
/// `block_builder_name` has no runtime builder for the shape, the wrapper calls the
/// package-private `objc2_blk_<ret>_of_<args>` that this file emits into the
/// package's `.generated.mbt`, backed by `objc2_<pkg>_blk_<ret>_of_<args>` in its
/// `.generated.m` (package-prefixed, so two packages never define one symbol).
/// Shapes are deduplicated per package by key. The C mirrors runtime.m: a
/// static descriptor with the runtime copy/dispose helpers and a clang-style
/// signature, an invoke taking the real C argument types that holds the
/// MoonBit lock inside an `@autoreleasepool`, wraps `id` arguments (+0, retained by
/// the wrapper), widens scalars to the FFI lane, splits by-value structs
/// into lanes, maps a trailing `BOOL *stop` to the closure's `Bool` result, and
/// returns `id` results autoreleased (+0) like clang Blocks.
///
/// Threads: a builder runs the closure on the invoking thread. Completion
/// handlers (`method_block_completion`) whose shape has no runtime
/// `block_main_*` get a `main_` builder instead: off the main thread its
/// invoke copies the arguments into a C packet (ids retained, `CF…Ref`s
/// CFRetained, C strings duplicated, scalars and structs by value) and
/// `objc2_block_main_hop` (runtime.m) runs the closure on the main queue,
/// where it takes the MoonBit lock. Shapes with borrowed pointer lanes (`Ptr`,
/// named opaques) or a result stay inline.

///|
/// One Block argument: the invoke's C parameter type, its signature encode
/// (`\u{1}` stands for `BOOL`) and size, its FFI lanes (C type, MoonBit FFI
/// type, C expression from the parameter name), the closure lane type, and
/// the MoonBit expression building that lane from the FFI lane variables.
priv struct GenLane {
  c_ty : String
  sig : String
  sig_size : Int32
  ffi : Array[(String, String, (String) -> String)]
  lane_ty : String
  from_ffi : (Array[String]) -> String
  /// Main-queue hop: `""` copy by value, `id` retain, `cf` CFRetain,
  /// `cstr` duplicate, `x` cannot outlive the call (borrowed pointers).
  hop : String
}

///|
priv struct GenRet {
  c_ty : String
  sig : String
  ffi_c : String
  ffi_mbt : String
  lane_ty : String
  to_ffi : (String) -> String
  /// C return expression from the FFI result `objc2_r`.
  c_ret : String
  /// By-value struct result: the closure's value travels back through the
  /// TLS lanes (`set_lane_*`) and the invoke rebuilds it in `objc2_sr`.
  split : SplitStruct?
}

///|
priv struct GenShape {
  key : String
  ret : GenRet
  args : Array[GenLane]
  stop : Bool
  /// C typedefs the invoke needs (`objc2_struct_CGRect`).
  typedefs : Array[String]
  /// Main-queue hopping variant (completion handlers).
  main : Bool
}

///|
fn gen_block_fn_name(key : String) -> String {
  "objc2_blk_\{key}"
}

///|
/// `<ret>_of_<args>` (`v_of_id_bool_id`, `i32_of_void`).
fn gen_block_key(ret_lane : String, key : String) -> String {
  "\{ret_lane}_of_\{if key.is_empty() { "void" } else { key }}"
}

///|
fn gen_round4(n : Int32) -> Int32 {
  (n + 3) / 4 * 4
}

///|
/// Byte size of a by-value struct encode (`{CGRect=…}` → 32).
fn gen_struct_size(encode : String) -> Int32? {
  match @Objc2Encode.Encoding::parse(struct_layout_encode(encode_key(encode))) {
    Err(_) => None
    Ok(enc) =>
      match nested_c_layout(enc) {
        None => None
        Some((size, _, _)) => Some(size)
      }
  }
}

///|
/// C lane type of a MoonBit FFI scalar.
fn gen_lane_c_ty(mbt : String) -> String {
  match mbt {
    "Double" => "double"
    "Int64" => "int64_t"
    "UInt" => "uint32_t"
    _ => "int32_t"
  }
}

///|
fn gen_scalar_lane(
  c_ty : String,
  sig : String,
  size : Int32,
  ffi_c : String,
  ffi_mbt : String,
) -> GenLane {
  {
    c_ty,
    sig,
    sig_size: size,
    ffi: [
      (
        ffi_c,
        ffi_mbt,
        fn(a) { if ffi_c == c_ty { a } else { "(\{ffi_c})\{a}" } },
      ),
    ],
    lane_ty: ffi_mbt,
    from_ffi: fn(v) { v[0] },
    hop: "",
  }
}

///|
/// Lane of one Block argument whose `block_slot` kind is `slot`.
fn gen_lane(slot : String, ty : TypeIr, config : TranslationConfig) -> GenLane? {
  match slot {
    "id" =>
      Some({
        c_ty: "void *",
        sig: "@",
        sig_size: 8,
        ffi: [
          (
            "void *",
            "@Objc2Runtime.NullableObject",
            fn(a) { "objc2_wrap_returned(\{a}, 5 /* OBJC2_FAMILY_OTHER */)" },
          ),
        ],
        lane_ty: "@Objc2Runtime.Object?",
        from_ffi: fn(v) { "@Objc2Runtime.adopt_object(\{v[0]})" },
        hop: "id",
      })
    "bool" =>
      Some({
        c_ty: "objc2_BOOL",
        sig: "\u{1}",
        sig_size: 1,
        ffi: [("int32_t", "Int", fn(a) { "(int32_t)(\{a} != 0)" })],
        lane_ty: "Bool",
        from_ffi: fn(v) { "(\{v[0]} != 0)" },
        hop: "",
      })
    "i64" => Some(gen_scalar_lane("int64_t", "q", 8, "int64_t", "Int64"))
    "u64" => Some(gen_scalar_lane("uint64_t", "Q", 8, "int64_t", "Int64"))
    "i32" => Some(gen_scalar_lane("int32_t", "i", 4, "int32_t", "Int"))
    "u32" => Some(gen_scalar_lane("uint32_t", "I", 4, "uint32_t", "UInt"))
    "f64" => Some(gen_scalar_lane("double", "d", 8, "double", "Double"))
    "f32" => Some(gen_scalar_lane("float", "f", 4, "double", "Double"))
    "u8" => Some(gen_scalar_lane("uint8_t", "C", 1, "int32_t", "Int"))
    "i8" => Some(gen_scalar_lane("int8_t", "c", 1, "int32_t", "Int"))
    "u16" => Some(gen_scalar_lane("uint16_t", "S", 2, "int32_t", "Int"))
    "i16" => Some(gen_scalar_lane("int16_t", "s", 2, "int32_t", "Int"))
    "cstr" =>
      Some({
        c_ty: "const char *",
        sig: "*",
        sig_size: 8,
        ffi: [("void *", "Bytes", fn(a) { "objc2_cstr_to_bytes(\{a})" })],
        lane_ty: "Bytes",
        from_ffi: fn(v) { v[0] },
        hop: "cstr",
      })
    // `NSError **`: no FFI lane; a raised `CocoaError` comes back through
    // out-id slot 3 (`block_error_out`) and is stored autoreleased.
    "err" =>
      Some({
        c_ty: "void **",
        sig: "^@",
        sig_size: 8,
        ffi: [],
        lane_ty: "",
        from_ffi: fn(_) { "" },
        hop: "x",
      })
    "stop" =>
      Some({
        c_ty: "objc2_BOOL *",
        sig: "^\u{1}",
        sig_size: 8,
        ffi: [],
        lane_ty: "",
        from_ffi: fn(_) { "" },
        hop: "x",
      })
    _ =>
      if slot.has_prefix("s") {
        // By-value struct: one FFI lane per flattened field.
        let sp = match type_split(ty, config) {
          None => return None
          Some(sp) => sp
        }
        let size = match gen_struct_size(ty.encode) {
          None => return None
          Some(n) => n
        }
        let ffi : Array[(String, String, (String) -> String)] = sp.fields.map(fn(
          f,
        ) {
          let lc = gen_lane_c_ty(f.mbt_ty)
          (lc, f.mbt_ty, fn(a) { "(\{lc})\{a}.\{f.access}" })
        })
        Some({
          c_ty: split_pack_ty(sp),
          sig: encode_key(ty.encode),
          sig_size: size,
          ffi,
          lane_ty: split_value_ty(sp),
          from_ffi: fn(v) { split_build(sp, v) },
          hop: "",
        })
      } else {
        // Pointer lanes: named opaque, CFType, raw `Ptr`.
        match block_ptr_lane_ty(ty) {
          None => None
          Some(t) =>
            Some({
              c_ty: "void *",
              // One key per lane type: `ptr` / `cf` cover several pointee
              // encodes, so their signature slot is the generic `^v`.
              sig: if slot.has_prefix("o") {
                encode_key(ty.encode)
              } else {
                "^v"
              },
              sig_size: 8,
              ffi: [("void *", t, fn(a) { a })],
              lane_ty: t,
              from_ffi: fn(v) { v[0] },
              hop: if slot == "cf" ||
                is_known_cf_opaque_mbt(t, active_cf_opaques.val) {
                "cf"
              } else {
                "x"
              },
            })
        }
      }
  }
}

///|
/// MoonBit type of a pointer Block argument, typed like method arguments:
/// a named CF-style opaque (`@CoreMedia.CMSampleBuffer`), the `CF*` family
/// (`@Objc2Runtime.CFType`), else `void *` / struct pointers as `@Objc2Runtime.Ptr`.
/// The value is borrowed (+0) for the duration of the call.
fn block_ptr_lane_ty(ty : TypeIr) -> String? {
  let k = encode_key(ty.encode)
  // Scalar pointers (`AVMusicTimeStamp *`, `const uint8_t *` buffers) are
  // raw `Ptr`s too; `BOOL *` is `stop` (or unsupported when not last).
  if k == "^B" || k == "^c" {
    return None
  }
  // `void **` / `CFTypeRef *` / struct-pointer pointers: raw `Ptr`.
  if k == "^^v" || k.has_prefix("^^{") {
    return Some("@Objc2Runtime.Ptr")
  }
  if (k == "*" || is_scalar_ptr_encode(k)) && k != "^" {
    return Some("@Objc2Runtime.Ptr")
  }
  if k != "^v" && !k.has_prefix("^{") {
    return None
  }
  match named_opaque_mbt(ty) {
    Some(t) => return Some(t)
    None => ()
  }
  // Block argument spellings keep their nullability (`CFStringRef _Nullable`).
  let bare : TypeIr = {
    ..ty,
    spelling: ty.spelling
    .replace_all(old="_Nullable", new="")
    .replace_all(old="_Nonnull", new="")
    .replace_all(old="_Null_unspecified", new="")
    .trim()
    .to_owned(),
  }
  if is_cf_family_ptr(bare) {
    Some("@Objc2Runtime.CFType")
  } else {
    Some("@Objc2Runtime.Ptr")
  }
}

///|
/// `block_slot` kind of a pointer argument (`ptr`, `cf`, `oCMSampleBuffer`).
fn block_ptr_slot(ty : TypeIr) -> BlockSlot? {
  match block_ptr_lane_ty(ty) {
    None => None
    Some(t) => {
      let slot = match t {
        "@Objc2Runtime.Ptr" => "ptr"
        "@Objc2Runtime.CFType" => "cf"
        _ =>
          match t.rev_find(".") {
            Some(p) => "o\{t[p + 1:]}"
            None => "o\{t}"
          }
      }
      Some({ slot, pub_ty: t, conv: fn(v) { v }, })
    }
  }
}

///|
/// `block_slot` kind of a by-value struct argument (`sCGRect`): named value
/// structs (`values.mbt`) and tuples alike; SIMD records stay unsupported.
fn block_struct_slot(ty : TypeIr, config : TranslationConfig) -> BlockSlot? {
  if !encode_key(ty.encode).has_prefix("{") {
    return None
  }
  match type_split(ty, config) {
    Some(sp) if !split_uses_simd(sp) &&
      sp.record_decl.is_empty() &&
      gen_struct_size(ty.encode) is Some(_) => {
      let id = StringBuilder()
      for c in sp.type_name {
        id.write_char(if is_ident_cont(c) { c } else { '_' })
      }
      Some({
        slot: "s\{id.to_string()}",
        pub_ty: split_value_ty(sp),
        conv: fn(v) { v },
      })
    }
    _ => None
  }
}

///|
fn gen_ret(lane : String, ty : TypeIr, config : TranslationConfig) -> GenRet? {
  let same = fn(e : String) { e }
  match lane {
    "v" =>
      Some({
        c_ty: "void",
        sig: "v",
        ffi_c: "void",
        ffi_mbt: "Unit",
        lane_ty: "Unit",
        to_ffi: same,
        c_ret: "",
        split: None,
      })
    "id" =>
      Some({
        c_ty: "void *",
        sig: "@",
        ffi_c: "void *",
        ffi_mbt: "@Objc2Runtime.Object",
        lane_ty: "@Objc2Runtime.Object?",
        to_ffi: fn(e) { "@Objc2Runtime.object_or_none(\{e})" },
        c_ret: "objc2_autorelease_ptr(objc2_res)",
        split: None,
      })
    "bool" =>
      Some({
        c_ty: "objc2_BOOL",
        sig: "\u{1}",
        ffi_c: "int32_t",
        ffi_mbt: "Int",
        lane_ty: "Bool",
        to_ffi: fn(e) { "if \{e} { 1 } else { 0 }" },
        c_ret: "(objc2_BOOL)(objc2_r != 0)",
        split: None,
      })
    "i64" =>
      Some(gen_scalar_ret("int64_t", "q", "int64_t", "Int64", "Int64", same))
    "u64" =>
      Some(
        gen_scalar_ret("uint64_t", "Q", "int64_t", "Int64", "UInt64", fn(e) {
          "(\{e}).reinterpret_as_int64()"
        }),
      )
    "i32" => Some(gen_scalar_ret("int32_t", "i", "int32_t", "Int", "Int", same))
    "u32" =>
      Some(gen_scalar_ret("uint32_t", "I", "uint32_t", "UInt", "UInt", same))
    "f64" =>
      Some(gen_scalar_ret("double", "d", "double", "Double", "Double", same))
    "f32" =>
      Some(gen_scalar_ret("float", "f", "double", "Double", "Double", same))
    "ptr" =>
      Some(
        gen_scalar_ret(
          "void *", "^v", "void *", "@Objc2Runtime.Ptr", "@Objc2Runtime.Ptr", same,
        ),
      )
    _ =>
      if lane.has_prefix("s") {
        // By-value struct result (`block_struct_slot`).
        match type_split(ty, config) {
          None => None
          Some(sp) =>
            Some({
              c_ty: split_pack_ty(sp),
              sig: encode_key(ty.encode),
              ffi_c: "void",
              ffi_mbt: "Unit",
              lane_ty: split_value_ty(sp),
              to_ffi: fn(e) { gen_struct_ret_lanes(sp, e) },
              c_ret: "objc2_sr",
              split: Some(sp),
            })
        }
      } else {
        // `CF…Ref` / named opaque result, handed back at +0 like C.
        match block_ptr_lane_ty(ty) {
          None => None
          Some(t) =>
            Some(
              gen_scalar_ret(
                "void *",
                if lane.has_prefix("o") {
                  encode_key(ty.encode)
                } else {
                  "^v"
                },
                "void *",
                t,
                t,
                same,
              ),
            )
        }
      }
  }
}

///|
/// FFI value an invoke returns when the closure raised (`NSError **`
/// Blocks): `None` for result lanes that cannot carry one.
fn gen_ret_zero(lane : String) -> String? {
  match lane {
    "v" => Some("()")
    "id" => Some("@Objc2Runtime.object_or_none(None)")
    "bool" | "i32" => Some("0")
    "u32" => Some("0U")
    "i64" | "u64" => Some("0L")
    "f64" | "f32" => Some("0.0")
    _ => None
  }
}

///|
/// MoonBit statements handing a by-value struct result `e` to C: each
/// flattened field into TLS lane `k` (read back by `gen_struct_ret_c`).
fn gen_struct_ret_lanes(sp : SplitStruct, e : String) -> String {
  let sets = split_field_exprs(sp, "objc2_v").mapi(fn(k, x) {
    match sp.fields[k].mbt_ty {
      "Double" => "@Objc2Runtime.set_lane_f64(\{k}, \{x})"
      "Int64" => "@Objc2Runtime.set_lane_i64(\{k}, \{x})"
      "Bool" => "@Objc2Runtime.set_lane_i64(\{k}, if \{x} { 1L } else { 0L })"
      _ => "@Objc2Runtime.set_lane_i64(\{k}, (\{x}).to_int64())"
    }
  })
  "let objc2_v = \{e}; \{sets.join("; ")}"
}

///|
/// C statements rebuilding a struct result in `objc2_sr` from the lanes.
fn gen_struct_ret_c(sp : SplitStruct) -> String {
  let buf = StringBuilder()
  for k, f in sp.fields {
    let rd = if f.mbt_ty == "Double" {
      "objc2_lane_f64(\{k})"
    } else {
      "objc2_lane_i64(\{k})"
    }
    let v = if f.mbt_ty == "Bool" { "(\{rd} != 0)" } else { rd }
    buf.write_string(
      "    objc2_sr.\{f.name} = (\{field_member_c_ty(f)})\{v};\n",
    )
  }
  buf.to_string()
}

///|
fn gen_scalar_ret(
  c_ty : String,
  sig : String,
  ffi_c : String,
  ffi_mbt : String,
  lane_ty : String,
  to_ffi : (String) -> String,
) -> GenRet {
  {
    c_ty,
    sig,
    ffi_c,
    ffi_mbt,
    lane_ty,
    to_ffi,
    c_ret: if c_ty == ffi_c {
      "objc2_r"
    } else {
      "(\{c_ty})objc2_r"
    },
    split: None,
  }
}

///|
/// Generated builder shape for one Block encode, or `None` when a runtime
/// builder covers it or some lane is unsupported. `main`: the main-queue
/// variant of a completion handler (`None` when `block_main_*` covers the
/// shape, it returns a value, or a lane cannot be copied off-thread).
fn gen_block_shape(
  encode : String,
  config : TranslationConfig,
  main~ : Bool = false,
) -> GenShape? {
  let (ret_lane, _, slots, stop) = match block_lanes(encode, Map([]), config) {
    None => return None
    Some(x) => x
  }
  let key = slots.map(fn(s) { s.slot }).join("_")
  match block_builder_name(key, ret_lane) {
    Some(b) => if !main || has_main_block_builder(b) { return None }
    None => ()
  }
  if main && (ret_lane != "v" || stop) {
    return None
  }
  let (ret_ty, arg_tys) = match
    (block_ret_ty(encode), parse_block_sig(encode)) {
    (Some(r), Some((_, a))) => (r, a)
    _ => return None
  }
  let ret = match gen_ret(ret_lane, ret_ty, config) {
    None => return None
    Some(r) => r
  }
  let args : Array[GenLane] = []
  let typedefs : Array[String] = []
  match ret.split {
    Some(sp) => push_unique(typedefs, emit_struct_typedef(sp))
    None => ()
  }
  for i, s in slots {
    match gen_lane(s.slot, arg_tys[i], config) {
      None => return None
      Some(l) => {
        if main && l.hop == "x" {
          return None
        }
        args.push(l)
      }
    }
    if s.slot.has_prefix("s") && s.slot != "stop" {
      match type_split(arg_tys[i], config) {
        Some(sp) => push_unique(typedefs, emit_struct_typedef(sp))
        None => ()
      }
    }
  }
  let k = gen_block_key(ret_lane, key)
  Some({
    key: if main {
      "main_\{k}"
    } else {
      k
    },
    ret,
    args,
    stop,
    typedefs,
    main,
  })
}

///|
/// C string literal of a signature with `\u{1}` as `OBJC2_GEN_SIG_B`.
fn gen_sig_literal(sig : String) -> String {
  let parts = sig
    .split("\u{1}")
    .map(fn(p) { c_string_literal(p.to_owned()) })
    .collect()
  parts
  .join(" OBJC2_GEN_SIG_B ")
  .replace_all(old="\"\" ", new="")
  .replace_all(old=" \"\"", new="")
}

///|
fn gen_block_signature(sh : GenShape) -> String {
  let buf = StringBuilder()
  let mut off = 8
  for a in sh.args {
    buf.write_string("\{a.sig}\{off}")
    off = off + gen_round4(a.sig_size)
  }
  "\{sh.ret.sig}\{off}@?0\{buf.to_string()}"
}

///|
/// C declarations the generated builders share (once per `.generated.m`).
const GEN_BLOCK_C_DECLS : String =
  #|/* MoonBit-closure Blocks (Objc2Runtime/runtime.h; Objc2Tools/emit_block_gen.mbt). */
  #|struct objc2_gen_block {
  #|  void *isa;
  #|  int flags;
  #|  int reserved;
  #|  void (*invoke)(void *, ...);
  #|  void *descriptor;
  #|  void *call;
  #|  void *closure;
  #|};
  #|struct objc2_gen_block_desc {
  #|  unsigned long reserved;
  #|  unsigned long size;
  #|  void (*copy)(void *dst, void *src);
  #|  void (*dispose)(void *src);
  #|  const char *signature;
  #|  const char *layout;
  #|};
  #|void objc2_block_copy_helper(void *dst, void *src);
  #|void objc2_block_dispose_helper(void *src);
  #|void *objc2_block_from_closure(void *desc, void (*invoke)(void *, ...), void *call, void *closure);
  #|void *objc2_block_take_result(void *wrapped);
  #|void *objc2_autorelease_ptr(void *obj);
  #|void objc2_block_closure_incref(void *closure);
  #|void objc2_block_closure_decref(void *closure);
  #|int32_t objc2_gil_enter(void);
  #|void objc2_gil_exit_ptr(int32_t *acquired);
  #|void objc2_stash_out_id(int32_t idx, void *obj);
  #|void *objc2_take_out_id(int32_t idx);
  #|double objc2_lane_f64(int32_t idx);
  #|int64_t objc2_lane_i64(int32_t idx);
  #|int32_t objc2_is_main_thread(void);
  #|int32_t objc2_blk_is_any_thread(const void *blk);
  #|void objc2_block_record_main_hop_tag(const char *tag);
  #|void objc2_block_record_affinity_violation(const char *tag);
  #|void objc2_block_main_hop(void *block, void *pkt, void (*run)(void *block, void *pkt));
  #|void *objc2_hop_alloc(int64_t size);
  #|void objc2_hop_free(void *p);
  #|void *objc2_hop_retain(void *obj);
  #|void objc2_hop_release(void *obj);
  #|void *objc2_hop_cf_retain(void *cf);
  #|void objc2_hop_cf_release(void *cf);
  #|void *objc2_hop_strdup(const char *s);
  #|#if defined(__OBJC_BOOL_IS_BOOL) && __OBJC_BOOL_IS_BOOL
  #|#define OBJC2_GEN_SIG_B "B"
  #|#else
  #|#define OBJC2_GEN_SIG_B "c"
  #|#endif

///|
fn gen_block_can_auto_hop(sh : GenShape) -> Bool {
  if sh.main || sh.ret.c_ty != "void" || sh.stop || gen_shape_raises(sh) {
    return false
  }
  for a in sh.args {
    if a.hop == "x" {
      return false
    }
  }
  true
}

///|
fn gen_block_c(sh : GenShape, sym : String) -> String {
  // Main-queue and auto-hopped void variants wrap the inline invoke (`_call`).
  let auto_hop = gen_block_can_auto_hop(sh)
  let needs_hop_wrapper = sh.main || auto_hop
  let fname = if needs_hop_wrapper { "\{sym}_call" } else { "\{sym}_invoke" }
  let params : Array[String] = ["void *objc2_blk"]
  let call_tys : Array[String] = ["void *"]
  let call_args : Array[String] = ["objc2_cl"]
  let raises = gen_shape_raises(sh)
  for i, a in sh.args {
    if a.ffi.is_empty() {
      params.push(
        if a.sig == "^@" {
          "void **objc2_err"
        } else {
          "objc2_BOOL *objc2_stop"
        },
      )
      continue
    }
    params.push("\{a.c_ty} a\{i}")
    for l in a.ffi {
      let (c, _, expr) = l
      call_tys.push(c)
      call_args.push(expr("a\{i}"))
    }
  }
  let ffi_ret = if sh.stop { "int32_t" } else { sh.ret.ffi_c }
  let early = match sh.ret.split {
    Some(_) => " objc2_sr"
    None => if sh.ret.c_ty == "void" { "" } else { " 0" }
  }
  // `BOOL (^)(…, BOOL *stop)`: bit 0 is the result, bit 1 asks to stop.
  let stop_ref = sh.stop && sh.ret.c_ty != "void"
  let buf = StringBuilder()
  buf.write_string("static \{sh.ret.c_ty} \{fname}(\{params.join(", ")}) {\n")
  if !needs_hop_wrapper {
    // Non-hoppable MainOnly Block: check affinity BEFORE objc2_gil_enter() / incref!
    if sh.ret.split is Some(_) {
      buf.write_string(
        "  if (__builtin_expect(objc2_is_main_thread() == 0, 0) && objc2_blk != 0 && !objc2_blk_is_any_thread(objc2_blk)) {\n" +
        "    objc2_block_record_affinity_violation(\"\{sym}\");\n" +
        "    \{sh.ret.c_ty} objc2_zero_ = {0};\n" +
        "    return objc2_zero_;\n" +
        "  }\n",
      )
    } else {
      buf.write_string(
        "  if (__builtin_expect(objc2_is_main_thread() == 0, 0) && objc2_blk != 0 && !objc2_blk_is_any_thread(objc2_blk)) {\n" +
        "    objc2_block_record_affinity_violation(\"\{sym}\");\n" +
        "    return\{early};\n" +
        "  }\n",
      )
    }
  }
  buf.write_string(
    "  int32_t objc2_gil_acq_ __attribute__((cleanup(objc2_gil_exit_ptr), unused)) = objc2_gil_enter();\n",
  )
  buf.write_string(
    "  struct objc2_gen_block *b = (struct objc2_gen_block *)objc2_blk;\n",
  )
  // Acquire load: the shared dispose helper clears `closure` atomically,
  // possibly on another thread (see `objc2_block_dispose_helper`).
  buf.write_string(
    "  void *objc2_cl = b == 0 ? 0 : __atomic_load_n(&b->closure, __ATOMIC_ACQUIRE);\n",
  )
  if sh.ret.split is Some(_) {
    buf.write_string("  \{sh.ret.c_ty} objc2_sr = {0};\n")
  }
  buf.write_string(
    "  if (b == 0 || b->call == 0 || objc2_cl == 0) {\n    return\{early};\n  }\n",
  )
  if ffi_ret != "void" {
    buf.write_string("  \{ffi_ret} objc2_r;\n")
  }
  if sh.ret.sig == "@" {
    buf.write_string("  void *objc2_res = 0;\n")
  }
  if raises {
    buf.write_string("  objc2_stash_out_id(3, 0);\n")
  }
  buf.write_string("  @autoreleasepool {\n")
  buf.write_string("    objc2_block_closure_incref(objc2_cl);\n")
  let lhs = if ffi_ret == "void" { "" } else { "objc2_r = " }
  buf.write_string(
    "    \{lhs}((\{ffi_ret} (*)(\{call_tys.join(", ")}))b->call)(\{call_args.join(", ")});\n",
  )
  match sh.ret.split {
    Some(sp) => buf.write_string(gen_struct_ret_c(sp))
    None => ()
  }
  buf.write_string("    objc2_block_closure_decref(objc2_cl);\n")
  if sh.ret.sig == "@" {
    buf.write_string("    objc2_res = objc2_block_take_result(objc2_r);\n")
  }
  buf.write_string("  }\n")
  if raises {
    // After the pool: the caller's pool owns the autoreleased error.
    buf.write_string(
      "  void *objc2_e = objc2_take_out_id(3);\n  if (objc2_e != 0) {\n    if (objc2_err != 0) {\n      *objc2_err = objc2_autorelease_ptr(objc2_e);\n    } else {\n      objc2_hop_release(objc2_e);\n    }\n  }\n",
    )
  }
  if stop_ref {
    buf.write_string(
      "  if ((objc2_r & 2) != 0 && objc2_stop != 0) {\n    *objc2_stop = 1;\n  }\n  return (objc2_BOOL)((objc2_r & 1) != 0);\n",
    )
  } else if sh.stop {
    buf.write_string(
      "  if (objc2_r != 0 && objc2_stop != 0) {\n    *objc2_stop = 1;\n  }\n",
    )
  } else if sh.ret.c_ty != "void" {
    buf.write_string("  return \{sh.ret.c_ret};\n")
  }
  buf.write_string("}\n\n")
  if needs_hop_wrapper {
    buf.write_string(gen_block_main_c(sh, sym, allow_any_thread=auto_hop))
  }
  buf.write_string(
    "static struct objc2_gen_block_desc \{sym}_desc = {\n  0, sizeof(struct objc2_gen_block), objc2_block_copy_helper,\n  objc2_block_dispose_helper,\n  \{gen_sig_literal(gen_block_signature(sh))}, 0,\n};\n\n",
  )
  buf.write_string(
    "MOONBIT_FFI_EXPORT void *\{sym}(void *call, void *closure) {\n  return objc2_block_from_closure(&\{sym}_desc,\n      (void (*)(void *, ...))\{sym}_invoke, call, closure);\n}\n",
  )
  buf.to_string()
}

///|
/// Main-queue invoke of a completion shape: on the main thread it calls
/// `<sym>_call` directly; elsewhere it copies the arguments into a packet
/// (pure C, no MoonBit lock) and `objc2_block_main_hop` runs `<sym>_run`
/// on the main queue, which calls `<sym>_call` and releases the packet.
fn gen_block_main_c(
  sh : GenShape,
  sym : String,
  allow_any_thread~ : Bool = false,
) -> String {
  let params : Array[String] = ["void *objc2_blk"]
  let fwd : Array[String] = ["objc2_blk"]
  let from_pkt : Array[String] = ["objc2_blk"]
  let members = StringBuilder()
  let packs = StringBuilder()
  let drops = StringBuilder()
  for i, a in sh.args {
    let v = "a\{i}"
    params.push("\{a.c_ty} \{v}")
    fwd.push(v)
    from_pkt.push("k->\{v}")
    members.write_string("  \{a.c_ty} \{v};\n")
    match a.hop {
      "id" => {
        packs.write_string("  k->\{v} = objc2_hop_retain(\{v});\n")
        drops.write_string("  objc2_hop_release(k->\{v});\n")
      }
      "cf" => {
        packs.write_string("  k->\{v} = objc2_hop_cf_retain(\{v});\n")
        drops.write_string("  objc2_hop_cf_release(k->\{v});\n")
      }
      "cstr" => {
        packs.write_string(
          "  k->\{v} = (const char *)objc2_hop_strdup(\{v});\n",
        )
        drops.write_string("  objc2_hop_free((void *)k->\{v});\n")
      }
      _ => packs.write_string("  k->\{v} = \{v};\n")
    }
  }
  if sh.args.is_empty() {
    members.write_string("  char unused;\n")
  }
  let buf = StringBuilder()
  buf.write_string("struct \{sym}_pkt {\n\{members.to_string()}};\n\n")
  buf.write_string("static void \{sym}_run(void *objc2_blk, void *objc2_p) {\n")
  buf.write_string("  struct \{sym}_pkt *k = (struct \{sym}_pkt *)objc2_p;\n")
  buf.write_string(
    "  if (objc2_blk != 0) {\n    \{sym}_call(\{from_pkt.join(", ")});\n  }\n",
  )
  buf.write_string(drops.to_string())
  buf.write_string("  objc2_hop_free(k);\n}\n\n")
  buf.write_string("static void \{sym}_invoke(\{params.join(", ")}) {\n")
  let inline_cond = if allow_any_thread {
    "objc2_is_main_thread() != 0 || (objc2_blk != 0 && objc2_blk_is_any_thread(objc2_blk) != 0)"
  } else {
    "objc2_is_main_thread() != 0"
  }
  buf.write_string(
    "  if (\{inline_cond}) {\n    \{sym}_call(\{fwd.join(", ")});\n    return;\n  }\n",
  )
  buf.write_string("  objc2_block_record_main_hop_tag(\"\{sym}\");\n")
  buf.write_string(
    "  struct \{sym}_pkt *k = (struct \{sym}_pkt *)objc2_hop_alloc((int64_t)sizeof(struct \{sym}_pkt));\n",
  )
  buf.write_string("  if (k == 0) {\n    return;\n  }\n")
  buf.write_string(packs.to_string())
  buf.write_string("  objc2_block_main_hop(objc2_blk, k, \{sym}_run);\n}\n\n")
  buf.to_string()
}

///|
fn gen_block_mbt(sh : GenShape, sym : String) -> String {
  let name = gen_block_fn_name(sh.key)
  let lanes : Array[String] = []
  let ffi_tys : Array[String] = []
  let vars : Array[String] = []
  let lane_exprs : Array[String] = []
  for i, a in sh.args {
    if a.ffi.is_empty() {
      continue
    }
    lanes.push(a.lane_ty)
    let vs : Array[String] = []
    for j, l in a.ffi {
      let (_, t, _) = l
      ffi_tys.push(t)
      let v = if a.ffi.length() == 1 { "x\{i}" } else { "x\{i}_\{j}" }
      vs.push(v)
      vars.push(v)
    }
    lane_exprs.push((a.from_ffi)(vs))
  }
  let stop_ref = sh.stop && sh.ret.c_ty != "void"
  if stop_ref {
    lanes.push("Ref[Bool]")
    lane_exprs.push("objc2_stop")
  }
  let ret_ty = if sh.stop { "Bool" } else { sh.ret.lane_ty }
  let ffi_ret = if sh.stop { "Int" } else { sh.ret.ffi_mbt }
  let raises = gen_shape_raises(sh)
  let closure_ty = "(\{lanes.join(", ")}) -> \{ret_ty}\{if raises { " raise @Objc2Runtime.CocoaError" } else { "" }}"
  let call = "g(\{lane_exprs.join(", ")})"
  let body = if stop_ref {
    "let objc2_stop = Ref(false); let objc2_r = \{call}; (if objc2_r { 1 } else { 0 }) + (if objc2_stop.val { 2 } else { 0 })"
  } else if sh.stop {
    "if \{call} { 1 } else { 0 }"
  } else if raises {
    let zero = gen_ret_zero(gen_ret_lane_of(sh)).unwrap_or("()")
    "try \{call} catch { objc2_e => { @Objc2Runtime.block_error_out(objc2_e); \{zero} } } noraise { objc2_r => \{(sh.ret.to_ffi)("objc2_r")} }"
  } else {
    (sh.ret.to_ffi)(call)
  }
  let fr_params = ["(\{closure_ty})"]
  for t in ffi_tys {
    fr_params.push(t)
  }
  let lam = ["g"]
  for v in vars {
    lam.push(v)
  }
  let buf = StringBuilder()
  buf.write_string("#borrow(closure)\n")
  buf.write_string("extern \"C\" fn \{name}_ffi(\n")
  buf.write_string(
    "  invoke : FuncRef[(\{fr_params.join(", ")}) -> \{ffi_ret}],\n",
  )
  buf.write_string("  closure : \{closure_ty},\n")
  buf.write_string(") -> @Objc2Runtime.NullableObject = \"\{sym}\"\n\n")
  buf.write_string(
    if sh.main {
      "///|\n/// Block builder (generated shape; hops to the main queue when invoked off it).\n"
    } else {
      "///|\n/// Block builder (generated shape; runs on the invoking thread).\n"
    },
  )
  buf.write_string("fn \{name}(f : \{closure_ty}) -> @Objc2Runtime.Block? {\n")
  buf.write_string(
    "  @Objc2Runtime.adopt_block(\{name}_ffi(fn(\{lam.join(", ")}) { \{body} }, f))\n",
  )
  buf.write_string("}\n")
  buf.to_string()
}

///|
/// Whether the shape has an `NSError **` argument (the closure raises).
fn gen_shape_raises(sh : GenShape) -> Bool {
  sh.args.iter().any(fn(a) { a.ffi.is_empty() && a.sig == "^@" })
}

///|
/// Return lane of a shape, from its key (`<ret>_of_<args>`).
fn gen_ret_lane_of(sh : GenShape) -> String {
  let k = if sh.key.has_prefix("main_") {
    sh.key[5:].to_owned()
  } else {
    sh.key
  }
  match k.find("_of_") {
    Some(p) => k[:p].to_owned()
    None => k
  }
}

///|
/// C symbol prefix of a package from its stub file name
/// (`app-kit.generated.m` → `app_kit`).
fn gen_block_pkg_prefix(stub_filename : String) -> String {
  let base = match stub_filename.rev_find("/") {
    Some(p) => stub_filename[p + 1:].to_owned()
    None => stub_filename
  }
  let base = match base.find(".") {
    Some(p) => base[:p].to_owned()
    None => base
  }
  let buf = StringBuilder()
  for c in base {
    buf.write_char(if is_ident_cont(c) { c } else { '_' })
  }
  buf.to_string()
}

///|
/// Every generated-builder shape of the Block parameters in `ir`, in
/// first-seen order, deduplicated by key.
fn gen_block_shapes(
  ir : HeaderIr,
  config : TranslationConfig,
) -> Array[GenShape] {
  let seen : Map[String, Bool] = Map([])
  let out : Array[GenShape] = []
  let visit = fn(ty : TypeIr, completion : Bool) {
    if !is_block_encode(ty.encode) {
      return
    }
    let variants = if completion { [false, true] } else { [false] }
    for main in variants {
      match gen_block_shape(ty.encode, config, main~) {
        Some(sh) if !seen.contains(sh.key) => {
          seen.set(sh.key, true)
          out.push(sh)
        }
        _ => ()
      }
    }
  }
  for c in ir.classes {
    for m in c.methods {
      for i, a in m.args {
        visit(a.ty, method_block_completion(m, i, a))
      }
    }
  }
  for f in ir.functions {
    if f.name.has_prefix("@") {
      continue
    }
    for a in f.args {
      visit(a.ty, false)
    }
  }
  out
}

///|
/// `objc2_blk_…` builder names called in the emitted MoonBit chunks.
fn gen_block_refs(chunks : Array[String]) -> Map[String, Bool] {
  let refs : Map[String, Bool] = Map([])
  let pat = "objc2_blk_"
  for ch in chunks {
    let mut rest = ch[:]
    while rest.find(pat) is Some(p) {
      let after = rest[p:]
      let buf = StringBuilder()
      for c in after {
        if !is_ident_cont(c) {
          break
        }
        buf.write_char(c)
      }
      refs.set(buf.to_string(), true)
      rest = after[pat.length():]
    }
  }
  refs
}

///|
/// Hook of `HeaderIr::emit_with_config`: add the package's generated Block
/// builders. C: every shape of the IR (a C-only union slice emits no
/// MoonBit but must still define what slice A's MoonBit calls); MoonBit:
/// the shapes the emitted chunks call (private, so no unused builders).
fn note_block_builders(
  ir : HeaderIr,
  stub_filename : String,
  config : TranslationConfig,
  extras : Array[String],
  c_fns : Array[String],
  mbt_fns : Array[String],
) -> Unit {
  let shapes = gen_block_shapes(ir, config)
  if shapes.is_empty() {
    return
  }
  let pfx = gen_block_pkg_prefix(stub_filename)
  let refs = if config.emit_mbt { gen_block_refs(mbt_fns) } else { Map([]) }
  push_unique(extras, GEN_BLOCK_C_DECLS)
  for sh in shapes {
    let sym = "objc2_\{pfx}_blk_\{sh.key}"
    for t in sh.typedefs {
      push_unique(extras, t)
    }
    c_fns.push(gen_block_c(sh, sym))
    if refs.contains(gen_block_fn_name(sh.key)) {
      mbt_fns.push(gen_block_mbt(sh, sym))
    }
  }
}

///|
/// Named opaques among a Block parameter's argument types
/// (`void (^)(CMSampleBufferRef)`): the closure names them, so the opaque
/// type must be generated like a method argument's.
fn note_block_opaques(ty : TypeIr, into : Map[String, Bool]) -> Unit {
  if !is_block_encode(ty.encode) {
    return
  }
  match parse_block_sig(ty.encode) {
    None => ()
    Some((_, args)) =>
      for a in args {
        note_opaque_ty(a, into)
      }
  }
  // A named opaque result (`CGColorRef (^)(…)`) is named by the closure too.
  match block_ret_ty(ty.encode) {
    Some(r) => note_opaque_ty(r, into)
    None => ()
  }
}

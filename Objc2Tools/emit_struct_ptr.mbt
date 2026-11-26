///|
/// Struct pointer arguments (`const CGAffineTransform *`, `CGRect *`,
/// `NSRangePointer`) and nullable CF arguments. See TRANSLATOR.md
/// "Struct pointer arguments" / "Nullable CF arguments".
///
/// The pointee must flatten through `type_split` (same rules as by-value
/// structs). The stub always holds the struct in a C local of the packed
/// typedef (byte-identical layout) and passes its address:
///
/// | kind | when | MoonBit | C stub |
/// | --- | --- | --- | --- |
/// | `SpIn` | `const T *` (or Carbon `inX`), not nullable | flattened fields | pack, pass `&s` |
/// | `SpInOpt` | `const T * _Nullable` | `(f0, f1, …)?` | `int32_t s_some` + fields; `NULL` when `None` |
/// | `SpOut` | non-const `T *` | nothing in; fields returned in a tuple | zeroed local, fields to TLS lanes after the call |
/// | `SpInOut` | non-const Carbon `ioX` | fields in, fields returned | pack, lanes after the call |
///
/// Pointers that look like C arrays (`CGPoint buffer[]`, plural names,
/// `…Array` typedefs, a following `count`, Accelerate `__C`) are not
/// struct pointers: they keep the old `CFType` / `Ptr` shape.
#derive(Eq)
priv enum SpKind {
  SpIn
  SpInOpt
  SpOut
  SpInOut
}

///|
priv struct StructPtrArg {
  kind : SpKind
  split : SplitStruct
}

///|
/// TLS lane allocator for struct out-params (`objc2_set_lane_f64` /
/// `objc2_set_lane_i64`, 16 lanes each). C and MoonBit walk the args in the
/// same order with a fresh allocator, so indices agree.
priv struct LaneAlloc {
  mut nf : Int32
  mut ni : Int32
}

///|
fn LaneAlloc::new() -> LaneAlloc {
  { nf: 0, ni: 0, }
}

///|
/// Lanes after a struct return's own fields (`_pack` stores field `k` in
/// lane `k`), so struct out-params can ride along with a struct return.
fn LaneAlloc::starting(n : Int32) -> LaneAlloc {
  { nf: n, ni: n, }
}

///|
fn LaneAlloc::take(self : LaneAlloc, f : SplitField) -> Int32 {
  if f.mbt_ty == "Double" {
    let i = self.nf
    self.nf = i + 1
    i
  } else {
    let i = self.ni
    self.ni = i + 1
    i
  }
}

///|
fn LaneAlloc::fits(self : LaneAlloc) -> Bool {
  self.nf <= 16 && self.ni <= 16
}

///|
/// `const CGAffineTransform * _Nullable` → `CGAffineTransform`.
fn struct_ptr_pointee_spelling(spelling : String) -> String {
  let words : Array[String] = []
  let cur = StringBuilder()
  let flush = fn() {
    let w = cur.to_string()
    cur.reset()
    match w {
      ""
      | "const"
      | "volatile"
      | "_Nullable"
      | "_Nonnull"
      | "__nullable"
      | "__nonnull"
      | "_Null_unspecified"
      | "restrict"
      | "__restrict" => ()
      _ => words.push(w)
    }
  }
  for c in spelling.to_array() {
    if c == ' ' || c == '*' || c == '\t' {
      flush()
    } else {
      cur.write_char(c)
    }
  }
  flush()
  let buf = StringBuilder()
  for i, w in words {
    if i > 0 {
      buf.write_char(' ')
    }
    buf.write_string(w)
  }
  buf.to_string()
}

///|
fn is_int_scalar_encode(encode : String) -> Bool {
  match encode_key(encode) {
    "i" | "I" | "s" | "S" | "q" | "Q" | "l" | "L" => true
    _ => false
  }
}

///|
fn is_count_like_arg(a : ArgIr) -> Bool {
  if !is_int_scalar_encode(a.ty.encode) {
    return false
  }
  let l = a.name.to_lower()
  l == "count" ||
  l.has_suffix("count") ||
  l == "n" ||
  l == "__n" ||
  l == "cnt" ||
  l.has_prefix("num")
}

///|
/// Conservative: a false positive keeps the old untyped shape, a false
/// negative would let C write a whole array into one struct.
fn looks_like_struct_array(args : Array[ArgIr], i : Int32) -> Bool {
  let a = args[i]
  let name = a.name
  let lower = name.to_lower()
  if name.is_empty() || name.has_prefix("_") {
    return true
  }
  if a.ty.spelling.contains("[") || a.ty.spelling.contains("Array") {
    return true
  }
  if lower.contains("buffer") ||
    lower.contains("array") ||
    lower.contains("list") ||
    lower.contains("values") {
    return true
  }
  if lower.length() >= 3 && lower.has_suffix("s") && !lower.has_suffix("ss") {
    return true
  }
  i + 1 < args.length() && is_count_like_arg(args[i + 1])
}

///|
/// `inDesc` / `ioRect`: Carbon direction prefixes on non-const pointers.
fn has_dir_prefix(name : String, prefix : String) -> Bool {
  let chars = name.to_array()
  name.has_prefix(prefix) &&
  chars.length() > prefix.length() &&
  chars[prefix.length()].is_ascii_uppercase()
}

///|
/// `args[i]` as a typed struct pointer, or `None` (opaque, array, pointee
/// that does not flatten).
fn struct_ptr_arg(
  args : Array[ArgIr],
  i : Int32,
  config : TranslationConfig,
) -> StructPtrArg? {
  match scalar_out_split(args, i) {
    Some(split) => return Some({ kind: SpOut, split, })
    None => ()
  }
  let a = args[i]
  let k = encode_key(a.ty.encode)
  if !k.has_prefix("^{") || is_empty_opaque_ptr_encode(a.ty.encode) {
    return None
  }
  if named_opaque_bare(a.ty) is Some(_) || is_out_param(a.ty) {
    return None
  }
  // A pointer typedef without `*` is usually a handle to a record with a
  // dummy body (`ComponentInstance` = `^{ComponentInstanceRecord=[1q]}`,
  // `SndChannelPtr`): passed by value, not a struct to fill. Only
  // `T *` spellings and Foundation `…Pointer` typedefs (`NSRangePointer`).
  if !a.ty.spelling.contains("*") && !a.ty.spelling.has_suffix("Pointer") {
    return None
  }
  if looks_like_struct_array(args, i) {
    return None
  }
  let pointee : TypeIr = {
    spelling: struct_ptr_pointee_spelling(a.ty.spelling),
    encode: k[1:].to_owned(),
    nullability: None,
  }
  let split = match type_split(pointee, config) {
    None => return None
    Some(sp) => sp
  }
  if split.fields.length() == 0 ||
    split.fields.length() > 16 ||
    !split.record_decl.is_empty() ||
    split_has_ptr_field(split) {
    return None
  }
  let is_const = a.ty.encode.has_prefix("r^") ||
    a.ty.spelling.has_prefix("const ")
  let kind = if is_const || has_dir_prefix(a.name, "in") {
    if a.ty.nullability == Some("nullable") {
      SpInOpt
    } else {
      SpIn
    }
  } else if has_dir_prefix(a.name, "io") {
    SpInOut
  } else {
    SpOut
  }
  Some({ kind, split, })
}

///|
/// Scalar out-parameters that are clearly outputs: a non-const `T *` of a
/// C scalar named `outX` (`MIDIClientRef *outClient`), or a trailing
/// bool-like pointer (`bool *isInvertible`, `BOOL *secureBootEnabled`) that
/// is not an `in`/`io` Carbon pointer. Same machinery as `SpOut`
/// structs: a one-field struct local whose value comes back in the result
/// tuple. Other scalar pointers (`UInt32 *ioDataSize`, buffers) stay
/// `Bytes`.
fn scalar_out_split(args : Array[ArgIr], i : Int32) -> SplitStruct? {
  let a = args[i]
  let k = a.ty.encode
  if k.has_prefix("r") ||
    is_const_spelling(a.ty.spelling) ||
    a.ty.spelling.contains("[") ||
    a.ty.spelling.has_suffix("Ref") {
    return None
  }
  let sp = a.ty.spelling
  let boolish = k == "^B" ||
    (
      (k == "^c" || k == "^C") &&
      (
        sp.has_prefix("BOOL") ||
        sp.has_prefix("Boolean") ||
        sp.has_prefix("bool")
      )
    )
  // Index of the last argument that is not a stripped error out.
  let mut last = args.length() - 1
  while last > 0 && (is_error_arg(args[last]) || is_error_like_out(args[last])) {
    last = last - 1
  }
  let lower = a.name.to_lower()
  let named_out = has_dir_prefix(a.name, "out") &&
    !lower.contains("data") &&
    !lower.contains("buf") &&
    !lower.contains("bytes") &&
    !looks_like_struct_array(args, i)
  let trailing_bool = boolish &&
    i == last &&
    !has_dir_prefix(a.name, "in") &&
    !has_dir_prefix(a.name, "io") &&
    !a.name.is_empty() &&
    !looks_like_struct_array(args, i)
  // A trailing run of two or more plain scalar pointers is a set of results
  // (`EAGLGetVersion(unsigned *major, unsigned *minor)`,
  // `getRed:green:blue:alpha:`-style C APIs). Sizes / lengths / counts stay
  // `Bytes`: those are usually in/out (`size_t *size`).
  let plain_out = fn(j : Int32) {
    let b = args[j]
    let bl = b.name.to_lower()
    let bk = b.ty.encode
    !bk.has_prefix("r") &&
    !is_const_spelling(b.ty.spelling) &&
    !b.ty.spelling.contains("[") &&
    !b.ty.spelling.has_suffix("Ref") &&
    (
      bk == "^i" ||
      bk == "^I" ||
      bk == "^s" ||
      bk == "^S" ||
      bk == "^q" ||
      bk == "^Q" ||
      bk == "^d" ||
      bk == "^f" ||
      bk == "^B" ||
      bk == "^l" ||
      bk == "^L" ||
      ((bk == "^c" || bk == "^C") && is_bool_spelling(b.ty.spelling))
    ) &&
    !b.name.is_empty() &&
    !has_dir_prefix(b.name, "in") &&
    !has_dir_prefix(b.name, "io") &&
    !bl.contains("size") &&
    !bl.contains("len") &&
    !bl.contains("count") &&
    !bl.contains("buf") &&
    !bl.contains("data") &&
    !bl.contains("bytes") &&
    !looks_like_struct_array(args, j)
  }
  let mut run_start = last + 1
  while run_start > 0 && plain_out(run_start - 1) {
    run_start = run_start - 1
  }
  let trailing_run = i >= run_start && i <= last && last - run_start >= 1
  if !named_out && !trailing_bool && !trailing_run {
    return None
  }
  let (tag, c_ty, mbt_ty, to_c) = match k {
    "^i" => ("i32", "int32_t", "Int32", "")
    "^I" => ("u32", "uint32_t", "Int32", "")
    "^l" => ("i32", "int32_t", "Int32", "")
    "^L" => ("u32", "uint32_t", "Int32", "")
    "^s" => ("i16", "int32_t", "Int32", "(int16_t)")
    "^S" => ("u16", "int32_t", "Int32", "(uint16_t)")
    "^q" => ("i64", "int64_t", "Int64", "")
    "^Q" => ("u64", "uint64_t", "Int64", "")
    "^d" => ("f64", "double", "Double", "")
    "^f" => ("f32", "double", "Double", "(float)")
    "^B" => ("b", "int32_t", "Bool", "(_Bool)")
    "^c" if boolish => ("bc", "int32_t", "Bool", "(int8_t)")
    "^C" if boolish => ("bu", "int32_t", "Bool", "(uint8_t)")
    // `UInt8 *outData` / `char *` are buffers, not one byte.
    _ => return None
  }
  Some({
    type_name: "scalar_\{tag}",
    fields: [
      {
        name: "value",
        c_ty,
        mbt_ty,
        access: "value",
        to_c,
        from_c: "",
        pub_ty: "",
      },
    ],
    pack_c_ty: None,
    record_decl: "",
  })
}

///|
fn args_have_scalar_out(args : Array[ArgIr]) -> Bool {
  for i in 0..<args.length() {
    if scalar_out_split(args, i) is Some(_) {
      return true
    }
  }
  false
}

///|
fn sp_is_out(sp : StructPtrArg) -> Bool {
  sp.kind == SpOut || sp.kind == SpInOut
}

///|
fn args_have_struct_out(
  args : Array[ArgIr],
  config : TranslationConfig,
) -> Bool {
  for i in 0..<args.length() {
    match struct_ptr_arg(args, i, config) {
      Some(sp) => if sp_is_out(sp) { return true }
      None => ()
    }
  }
  false
}

///|
fn args_have_struct_ptr(
  args : Array[ArgIr],
  config : TranslationConfig,
) -> Bool {
  for i in 0..<args.length() {
    if struct_ptr_arg(args, i, config) is Some(_) {
      return true
    }
  }
  false
}

///|
/// Typedefs + lane prototypes a stub with struct pointers needs.
fn note_struct_ptr_extras(
  args : Array[ArgIr],
  config : TranslationConfig,
  extras : Array[String],
) -> Bool {
  let mut simd = false
  for i in 0..<args.length() {
    match struct_ptr_arg(args, i, config) {
      None => ()
      Some(sp) => {
        if note_split(extras, sp.split) {
          simd = true
        }
        if sp_is_out(sp) {
          push_unique(extras, C_LANE_PROTOS)
        }
      }
    }
  }
  simd
}

///|
fn sp_c_params(sp : StructPtrArg, base : String) -> Array[String] {
  let out : Array[String] = []
  match sp.kind {
    SpOut => ()
    SpInOpt => {
      out.push("int32_t \{base}_some")
      for f in sp.split.fields {
        out.push("\{f.c_ty} \{base}_\{f.name}")
      }
    }
    SpIn | SpInOut =>
      for f in sp.split.fields {
        out.push("\{f.c_ty} \{base}_\{f.name}")
      }
  }
  out
}

///|
fn sp_c_pre(sp : StructPtrArg, base : String) -> String {
  match sp.kind {
    SpOut => {
      let ty = split_pack_ty(sp.split)
      "  \{ty} \{base};\n  __builtin_memset(&\{base}, 0, sizeof(\{base}));\n"
    }
    _ => emit_struct_pack(sp.split, base)
  }
}

///|
fn sp_c_arg(sp : StructPtrArg, base : String) -> String {
  match sp.kind {
    SpInOpt => "(\{base}_some ? (void *)&\{base} : (void *)0)"
    _ => "(void *)&\{base}"
  }
}

///|
/// Lane stores for an out struct (empty for inputs).
fn sp_c_lanes(sp : StructPtrArg, base : String, lanes : LaneAlloc) -> String {
  if !sp_is_out(sp) {
    return ""
  }
  let buf = StringBuilder()
  for f in sp.split.fields {
    let idx = lanes.take(f)
    buf.write_string(field_lane_set_c(f, idx, "\{base}.\{f.access}"))
  }
  buf.to_string()
}

///|
fn sp_tuple_ty(sp : StructPtrArg) -> String {
  split_value_ty(sp.split)
}

///|
fn sp_mbt_lanes_expr(sp : StructPtrArg, lanes : LaneAlloc) -> String {
  let parts : Array[String] = []
  for f in sp.split.fields {
    parts.push(field_lane_get_mbt(f, lanes.take(f)))
  }
  split_build(sp.split, parts)
}

///|
fn mbt_zero_of(mbt_ty : String) -> String {
  match mbt_ty {
    "Double" => "0.0"
    "Int64" => "0L"
    "Bool" => "false"
    _ => "0"
  }
}

///|
/// MoonBit side of one struct pointer: extern params, public params, call
/// args, and the `let` that unpacks an `Option` of a tuple.
fn sp_mbt_in(
  sp : StructPtrArg,
  base : String,
  ffi_params : Array[String],
  pub_params : Array[String],
  call_args : Array[String],
  pre : StringBuilder,
) -> Unit {
  match sp.kind {
    SpOut => ()
    SpIn | SpInOut => {
      for f in sp.split.fields {
        ffi_params.push("\{base}_\{f.name} : \{f.mbt_ty}")
      }
      pub_params.push("\{base} : \{sp_tuple_ty(sp)}")
      for e in split_field_exprs(sp.split, base) {
        call_args.push(e)
      }
    }
    SpInOpt => {
      let some = "objc2_\{base}_some"
      ffi_params.push("\{base}_some : Bool")
      call_args.push(some)
      let locals : Array[String] = [some]
      let zeros : Array[String] = ["false"]
      for f in sp.split.fields {
        let n = "\{base}_\{f.name}"
        ffi_params.push("\{n} : \{f.mbt_ty}")
        call_args.push(n)
        locals.push(n)
        zeros.push(mbt_zero_of(f.mbt_ty))
      }
      pub_params.push("\{base} : \{sp_tuple_ty(sp)}?")
      let reads = split_field_exprs(sp.split, "objc2_s")
      pre.write_string(
        "  let (\{join_comma(locals)}) = match \{base} {\n    Some(objc2_s) => (true, \{join_comma(reads)})\n    None => (\{join_comma(zeros)})\n  }\n",
      )
    }
  }
}

///|
/// `T?` for a nullable CF / named-opaque argument whose FFI type is
/// `ffi_ty`; `None` when the argument is not one.
fn nullable_cf_public_ty(ty : TypeIr, ffi_ty : String) -> String? {
  if ty.nullability != Some("nullable") {
    return None
  }
  if ffi_ty == "CFType" {
    if is_allocator_type(ty) || !ty.spelling.has_suffix("Ref") {
      None
    } else {
      Some("CFType?")
    }
  } else if ffi_ty != "@Objc2Runtime.Ptr" &&
    ffi_ty != "@Objc2Runtime.Block" &&
    qualified_opaque(ffi_ty) is Some(_) {
    Some("\{ffi_ty}?")
  } else {
    None
  }
}

///|
/// Nil sentinel for a nullable CF argument (`@Objc2Runtime.null_cgcolor()`).
fn nullable_cf_null_expr(ffi_ty : String) -> String {
  if ffi_ty == "CFType" {
    "@Objc2Runtime.null_cftype()"
  } else {
    match qualified_opaque(ffi_ty) {
      Some((p, bare)) => "@\{p}.null_\{bare.to_lower()}()"
      None => "@Objc2Runtime.null_cftype()"
    }
  }
}

///|
fn nullable_cf_unwrap_stmt(name : String, ffi_ty : String) -> String {
  "  let objc2_\{name}_raw = match \{name} {\n    Some(v) => v\n    None => \{nullable_cf_null_expr(ffi_ty)}\n  }\n"
}

///|
/// Public result: the base return (unless `Unit`) followed by each struct
/// out tuple.
fn compose_out_result(
  base_ty : String,
  base_expr : String,
  out_tys : Array[String],
  out_exprs : Array[String],
) -> (String, String) {
  if base_ty == "Unit" {
    if out_tys.length() == 1 {
      (out_tys[0], out_exprs[0])
    } else {
      ("(\{join_comma(out_tys)})", "(\{join_comma(out_exprs)})")
    }
  } else {
    let tys = [base_ty]
    let exprs = [base_expr]
    for t in out_tys {
      tys.push(t)
    }
    for e in out_exprs {
      exprs.push(e)
    }
    ("(\{join_comma(tys)})", "(\{join_comma(exprs)})")
  }
}

///|
/// Input C array followed by its element count: flattenable structs
/// (`CGPathAddLines(path, m, const CGPoint *points, size_t count)`,
/// `-[MTLRenderCommandEncoder setViewports:count:]`) or numeric scalars
/// (`CGContextSetLineDash(c, phase, const CGFloat *lengths, size_t count)`).
/// MoonBit takes `Array[(f0, f1, …)]` (one field / scalar: `Array[f0]`).
/// Consecutive arrays sharing one count form a group: a lone array's count
/// is filled from its length; a group keeps the count public and checks
/// every array is at least that long. `const CGFloat *` without a count
/// (`CGColorCreate(space, components)`) is `Array[Double]` too. The stub
/// receives the fields as two flat lanes (`FixedArray[Double]` /
/// `FixedArray[Int64]`, element-major) plus the length (`-1` = NULL) and
/// rebuilds a heap `T[n]` freed on scope exit.
priv struct StructArrayArg {
  split : SplitStruct
  nd : Int32
  ni : Int32
  /// Scalar element: `base[k] = …`, no struct typedef.
  scalar : Bool
  /// Index of the count argument, or -1.
  count_index : Int32
  /// Index of the first array sharing that count.
  group_first : Int32
  /// Number of arrays sharing the count.
  group_size : Int32
  /// `Array[T]?` (None → NULL): nullable arrays without a count or in a
  /// group.
  optional : Bool
  /// `_Nullable`: an empty lone counted array passes NULL.
  nullable : Bool
}

///|
fn scalar_array_leaf(k : String) -> (String, String)? {
  match k {
    "d" => Some(("double", "Double"))
    "f" => Some(("float", "Double"))
    "i" => Some(("int32_t", "Int32"))
    "I" => Some(("uint32_t", "Int32"))
    "s" => Some(("int16_t", "Int32"))
    "S" => Some(("uint16_t", "Int32"))
    "q" | "l" => Some(("int64_t", "Int64"))
    "Q" | "L" => Some(("uint64_t", "Int64"))
    _ => None
  }
}

///|
/// Element shape of a `const T *` argument that can be an input array,
/// ignoring the count.
fn input_array_elem(
  args : Array[ArgIr],
  i : Int32,
  config : TranslationConfig,
) -> StructArrayArg? {
  if i < 0 || i >= args.length() {
    return None
  }
  let a = args[i]
  let k = encode_key(a.ty.encode)
  let is_const = a.ty.encode.has_prefix("r^") ||
    is_const_spelling(a.ty.spelling)
  if !is_const || !k.has_prefix("^") || is_out_param(a.ty) {
    return None
  }
  if named_opaque_bare(a.ty) is Some(_) {
    return None
  }
  if !a.ty.spelling.contains("*") &&
    !a.ty.spelling.contains("[") &&
    !a.ty.spelling.has_suffix("Array") {
    return None
  }
  let inner = k[1:].to_owned()
  match scalar_array_leaf(inner) {
    Some((c_ty, mbt_ty)) => {
      let field : SplitField = {
        name: "v",
        c_ty,
        mbt_ty,
        access: "",
        to_c: "",
        from_c: "",
        pub_ty: "",
      }
      let d = if mbt_ty == "Double" { 1 } else { 0 }
      return Some({
        split: {
          type_name: "",
          fields: [field],
          pack_c_ty: Some(c_ty),
          record_decl: "",
        },
        nd: d,
        ni: 1 - d,
        scalar: true,
        count_index: -1,
        group_first: i,
        group_size: 1,
        optional: false,
        nullable: a.ty.nullability == Some("nullable"),
      })
    }
    None => ()
  }
  if !k.has_prefix("^{") || is_empty_opaque_ptr_encode(a.ty.encode) {
    return None
  }
  let pointee : TypeIr = {
    spelling: struct_ptr_pointee_spelling(a.ty.spelling),
    encode: inner,
    nullability: None,
  }
  let split = match type_split(pointee, config) {
    None => return None
    Some(sp) => sp
  }
  if split.fields.length() == 0 ||
    split.fields.length() > 16 ||
    !split.record_decl.is_empty() ||
    split_has_ptr_field(split) {
    return None
  }
  let mut nd = 0
  let mut ni = 0
  for f in split.fields {
    match f.mbt_ty {
      "Double" => nd = nd + 1
      "Int64" | "Int32" => ni = ni + 1
      _ => return None
    }
  }
  Some({
    split,
    nd,
    ni,
    scalar: false,
    count_index: -1,
    group_first: i,
    group_size: 1,
    optional: false,
    nullable: a.ty.nullability == Some("nullable"),
  })
}

///|
fn struct_array_arg(
  args : Array[ArgIr],
  i : Int32,
  config : TranslationConfig,
) -> StructArrayArg? {
  let el = match input_array_elem(args, i, config) {
    None => return None
    Some(e) => e
  }
  // Group members other than the one right before the count must look like
  // arrays by name (`glyphs[]`, `components`): `const CGAffineTransform *m`
  // before `points, count` is a single struct.
  let in_group = fn(k : Int32) {
    input_array_elem(args, k, config) is Some(_) &&
    k + 1 < args.length() &&
    (is_count_like_arg(args[k + 1]) || looks_like_struct_array(args, k))
  }
  if !in_group(i) {
    // No count: only floating-point component lists (`const CGFloat *`).
    if el.scalar && el.nd == 1 {
      return Some({ ..el, optional: el.nullable, })
    }
    return None
  }
  let mut j = i + 1
  while j < args.length() && in_group(j) {
    j = j + 1
  }
  if j < args.length() && is_count_like_arg(args[j]) {
    let mut first = i
    while first > 0 && in_group(first - 1) {
      first = first - 1
    }
    return Some({
      ..el,
      count_index: j,
      group_first: first,
      group_size: j - first,
      optional: el.nullable && j - first > 1,
    })
  }
  // No count: only floating-point component lists (`const CGFloat *`).
  if el.scalar && el.nd == 1 {
    return Some({ ..el, optional: args[i].ty.nullability == Some("nullable"), })
  }
  None
}

///|
/// The count right after a lone struct / scalar array: its length, filled in.
fn is_struct_array_count(
  args : Array[ArgIr],
  i : Int32,
  config : TranslationConfig,
) -> Bool {
  match struct_array_arg(args, i - 1, config) {
    Some(sa) => sa.count_index == i && sa.group_size == 1
    None => false
  }
}

///|
/// Arrays whose shared count stays public (`(args, index)` of the count →
/// the arrays it guards).
fn group_count_arrays(
  args : Array[ArgIr],
  i : Int32,
  config : TranslationConfig,
) -> Array[Int32] {
  match struct_array_arg(args, i - 1, config) {
    Some(sa) =>
      if sa.count_index == i && sa.group_size > 1 {
        Array::makei(sa.group_size, fn(k) { sa.group_first + k })
      } else {
        []
      }
    None => []
  }
}

///|
fn args_have_struct_array(
  args : Array[ArgIr],
  config : TranslationConfig,
) -> Bool {
  for i in 0..<args.length() {
    if struct_array_arg(args, i, config) is Some(_) {
      return true
    }
  }
  false
}

///|
const C_FREE_CLEANUP : String =
  #|#include <stdlib.h>
  #|static inline void objc2_free_cleanup(void *p) { free(*(void **)p); }

///|
fn sa_c_params(base : String) -> Array[String] {
  ["double *\{base}_d", "int64_t *\{base}_i", "int64_t \{base}_n"]
}

///|
/// Rebuild `T \{base}[n]` on the heap from the two lanes.
fn sa_c_pre(sa : StructArrayArg, base : String) -> String {
  let ty = split_pack_ty(sa.split)
  let buf = StringBuilder()
  buf.write_string(
    "  \{ty} *\{base} __attribute__((cleanup(objc2_free_cleanup))) = \{base}_n < 0 ? NULL : (\{ty} *)calloc((size_t)(\{base}_n > 0 ? \{base}_n : 1), sizeof(\{ty}));\n",
  )
  buf.write_string(
    "  for (int64_t \{base}_k = 0; \{base}_k < \{base}_n; \{base}_k++) {\n",
  )
  let mut jd = 0
  let mut ji = 0
  for f in sa.split.fields {
    let src = if f.mbt_ty == "Double" {
      let s = "\{base}_d[\{base}_k * \{sa.nd} + \{jd}]"
      jd = jd + 1
      s
    } else {
      let s = "\{base}_i[\{base}_k * \{sa.ni} + \{ji}]"
      ji = ji + 1
      s
    }
    let cast = if f.to_c.is_empty() { "(\{f.c_ty})" } else { f.to_c }
    let lhs = if sa.scalar {
      "\{base}[\{base}_k]"
    } else {
      "\{base}[\{base}_k].\{f.access}"
    }
    buf.write_string("    \{lhs} = \{cast}\{src};\n")
  }
  buf.write_string("  }\n")
  buf.to_string()
}

///|
fn note_struct_array_extras(
  args : Array[ArgIr],
  config : TranslationConfig,
  extras : Array[String],
) -> Bool {
  let mut simd = false
  for i in 0..<args.length() {
    match struct_array_arg(args, i, config) {
      None => ()
      Some(sa) => {
        if !sa.scalar && note_split(extras, sa.split) {
          simd = true
        }
        push_unique(extras, C_FREE_CLEANUP)
      }
    }
  }
  simd
}

///|
fn sa_elem_ty(sa : StructArrayArg) -> String {
  split_value_ty(sa.split)
}

///|
/// MoonBit side: public `Array[...]`, flat lane FixedArrays, length.
fn sa_mbt_in(
  sa : StructArrayArg,
  base : String,
  ffi_params : Array[String],
  pub_params : Array[String],
  call_args : Array[String],
  pre : StringBuilder,
) -> Unit {
  ffi_params.push("\{base}_d : FixedArray[Double]")
  ffi_params.push("\{base}_i : FixedArray[Int64]")
  ffi_params.push("\{base}_n : Int64")
  let arr = if sa.optional {
    pub_params.push("\{base} : ArrayView[\{sa_elem_ty(sa)}]?")
    pre.write_string(
      "  let objc2_\{base}_arr = match \{base} {\n    Some(v) => v\n    None => ([][:] : ArrayView[\{sa_elem_ty(sa)}])\n  }\n",
    )
    "objc2_\{base}_arr"
  } else {
    pub_params.push("\{base} : ArrayView[\{sa_elem_ty(sa)}]")
    base
  }
  let d = "objc2_\{base}_d"
  let ii = "objc2_\{base}_i"
  pre.write_string(
    "  let \{d} : FixedArray[Double] = FixedArray::make(\{arr}.length() * \{sa.nd}, 0.0)\n",
  )
  pre.write_string(
    "  let \{ii} : FixedArray[Int64] = FixedArray::make(\{arr}.length() * \{sa.ni}, 0L)\n",
  )
  pre.write_string("  for objc2_k, objc2_el in \{arr} {\n")
  for k, e in split_field_exprs(sa.split, "objc2_el") {
    pre.write_string("    let objc2_e\{k} = \{e}\n")
  }
  let mut jd = 0
  let mut ji = 0
  for k, f in sa.split.fields {
    if f.mbt_ty == "Double" {
      pre.write_string("    \{d}[objc2_k * \{sa.nd} + \{jd}] = objc2_e\{k}\n")
      jd = jd + 1
    } else {
      let v = if f.mbt_ty == "Int32" {
        "objc2_e\{k}.to_int64()"
      } else {
        "objc2_e\{k}"
      }
      pre.write_string("    \{ii}[objc2_k * \{sa.ni} + \{ji}] = \{v}\n")
      ji = ji + 1
    }
  }
  pre.write_string("  }\n")
  call_args.push(d)
  call_args.push(ii)
  if sa.optional {
    call_args.push(
      "(if \{base} is Some(_) { \{arr}.length().to_int64() } else { -1L })",
    )
  } else if sa.nullable {
    call_args.push(
      "(if \{base}.length() == 0 { -1L } else { \{base}.length().to_int64() })",
    )
  } else {
    call_args.push("\{base}.length().to_int64()")
  }
}

///|
/// A count shared by several arrays stays public; each array must hold at
/// least that many elements.
fn sa_group_guard(
  arrays : Array[(String, Bool)],
  count : String,
  count_ty : String,
) -> String {
  // Compare in the count's public type (`size_t` counts are `UInt64`).
  let (len, c) = match count_ty {
    "Int64" => (".length().to_int64()", count)
    "UInt64" => (".length().to_uint64()", count)
    "UInt" => (".length().reinterpret_as_uint()", count)
    _ => (".length().to_int64()", "\{count}.to_int64()")
  }
  let buf = StringBuilder()
  for entry in arrays {
    let (a, optional) = entry
    let cond = if optional {
      "\{a} is Some(objc2_g) && objc2_g\{len} < \{c}"
    } else {
      "\{a}\{len} < \{c}"
    }
    buf.write_string(
      "  if \{cond} {\n    abort(\"\{a}: fewer than \{count} elements\")\n  }\n",
    )
  }
  buf.to_string()
}

///|
fn sa_is_optional(
  args : Array[ArgIr],
  k : Int32,
  config : TranslationConfig,
) -> Bool {
  match struct_array_arg(args, k, config) {
    Some(sa) => sa.optional
    None => false
  }
}

///|
/// Call expression filling a struct array's count argument of FFI type
/// `ffi_ty` from the array named `arr`.
fn sa_count_expr(arr : String, ffi_ty : String) -> String {
  match ffi_ty {
    "Int64" => "\{arr}.length().to_int64()"
    "UInt64" => "\{arr}.length().to_int64().reinterpret_as_uint64()"
    "UInt" => "\{arr}.length().reinterpret_as_uint()"
    _ => "\{arr}.length()"
  }
}

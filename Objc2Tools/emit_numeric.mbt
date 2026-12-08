///|
/// `numeric_buffers = "fixed-array"` (Accelerate): plain-C functions whose
/// arguments are numeric scalars or pointers to numeric scalars bind the
/// Apple symbol directly. `float *` / `const double *` / `int32_t *` …
/// are `FixedArray[Float]` / `FixedArray[Double]` / `FixedArray[Int]`,
/// passed zero-copy (a MoonBit `FixedArray` is the C buffer), so output
/// arrays (`vDSP_vadd`'s `__C`) and strided access work as in C. `float`
/// is MoonBit `Float`, not widened to `Double`.
fn numeric_scalar_mbt(k : String) -> String? {
  match k {
    "f" => Some("Float")
    "d" => Some("Double")
    "i" => Some("Int")
    "I" => Some("UInt")
    "s" => Some("Int16")
    "S" => Some("UInt16")
    "q" | "l" => Some("Int64")
    "Q" | "L" => Some("UInt64")
    _ => None
  }
}

///|
fn numeric_arg_mbt(ty : TypeIr) -> String? {
  if named_opaque_bare(ty) is Some(_) {
    return None
  }
  let k = encode_key(ty.encode)
  let k = if k.has_prefix("r^") { k[1:].to_owned() } else { k }
  if k.has_prefix("^") {
    if !ty.spelling.contains("*") && !ty.spelling.contains("[") {
      return None
    }
    match numeric_scalar_mbt(k[1:].to_owned()) {
      Some(t) => Some("FixedArray[\{t}]")
      None => None
    }
  } else {
    numeric_scalar_mbt(k)
  }
}

///|
fn numeric_ret_mbt(ty : TypeIr) -> String? {
  let k = encode_key(ty.encode)
  if k == "v" {
    Some("Unit")
  } else {
    numeric_scalar_mbt(k)
  }
}

///|
fn TranslationConfig::numeric_buffers(self : TranslationConfig) -> Bool {
  self.unit.get("numeric_buffers") == Some("fixed-array")
}

///|
/// The direct binding, or `None` when `f` takes anything else (structs,
/// objects, `void *`, callbacks), needs a run-time availability guard, or
/// is weak: those keep the regular stub path.
fn emit_mbt_numeric_fn(
  f : FnIr,
  config : TranslationConfig,
  req : AvailReq?,
  taken : Map[String, Bool],
) -> String? {
  if !config.numeric_buffers() ||
    config.weak_fns.contains(f.name) ||
    config.absent_fns.contains(f.name) {
    return None
  }
  if req is Some(r) && r.guarded() {
    return None
  }
  let ret = match numeric_ret_mbt(f.return_ty) {
    Some(t) => t
    None => return None
  }
  let params : Array[String] = []
  let borrows : Array[String] = []
  let seen : Map[String, Bool] = Map([])
  for i, a in f.args {
    let ty = match numeric_arg_mbt(a.ty) {
      Some(t) => t
      None => return None
    }
    let mut base = camel_to_snake(arg_ident(a, i))
    while base.has_prefix("_") {
      base = base[1:].to_owned()
    }
    if base.is_empty() {
      base = "a\{i}"
    }
    let name = take_ident(mbt_safe_ident(base), i, seen)
    params.push("\{name} : \{ty}")
    if ty.has_prefix("FixedArray[") {
      borrows.push(name)
    }
  }
  let snake = uniquify_ident(mbt_safe_ident(camel_to_snake(f.name)), taken)
  let buf = StringBuilder()
  buf.write_string("///|\n")
  if borrows.length() != 0 {
    buf.write_string("#borrow(\{join_comma(borrows)})\n")
  }
  let ret_part = if ret == "Unit" { "" } else { " -> \{ret}" }
  buf.write_string(
    "pub extern \"C\" fn \{snake}(\{join_comma(params)})\{ret_part} = \"\{f.name}\"\n",
  )
  Some(buf.to_string())
}

///|
/// Several data `T **` out-params on a C function whose return is a status
/// (OSStatus / BOOL / void) or an ignored wide int: `CFStreamCreatePairWithSocketToHost`,
/// `SecKeyGeneratePair`, `NSNextMapEnumeratorPair`. The stub returns the
/// first slot and parks the rest in TLS i64 lanes 1..; the MoonBit wrapper
/// returns a tuple. On failure every slot is NULL.
///
/// A raw pointer / CF / opaque result instead of a status
/// (`JSObjectMakeDeferredPromise`) is the tuple's first element: the stub
/// returns it and parks every slot in lanes 1.. (`multi_out_primary_ty`).
fn multi_out_ok(f : FnIr, outs : Array[ArgIr]) -> Result[Unit, String] {
  if outs.length() < 2 || multi_out_lane_end(f, outs) > 16 {
    return Err("multiple out-params on \{f.name}")
  }
  if !is_out_slot_return(f.return_ty.encode) &&
    !is_wide_int_encode(f.return_ty.encode) &&
    multi_out_primary_ty(f) is None {
    return Err("multiple out-params without status return on \{f.name}")
  }
  for o in outs {
    let t = out_slot_mbt_type(o.ty)
    // Only raw pointer slots: an object / C-string pointee would need a
    // wrap the lane cannot carry.
    if t == "Bytes" || t == "Object" || t == "NullableObject" {
      return Err("multiple out-params with \{t} slot on \{f.name}")
    }
  }
  Ok(())
}

///|
/// MoonBit type of a non-status pointer result kept next to several outs.
/// Not an object (it would need a wrap) and not a `Create` / `Copy` result
/// (it would need `CFRetained` adoption).
fn multi_out_primary_ty(f : FnIr) -> String? {
  if is_out_slot_return(f.return_ty.encode) ||
    is_wide_int_encode(f.return_ty.encode) ||
    !is_primary_result_return(f.return_ty) ||
    f.returns_retained ||
    (
      !f.returns_not_retained &&
      (f.name.contains("Create") || f.name.contains("Copy"))
    ) {
    return None
  }
  match fn_mbt_return_type(f.return_ty) {
    Ok(t) if t != "Object" && t != "NullableObject" && t != "Bytes" => Some(t)
    _ => None
  }
}

///|
/// First TLS lane free after the pointer outs of a multi-out C function
/// (struct / scalar outs next to them start here); 0 otherwise.
fn multi_out_lane_end(f : FnIr, outs : Array[ArgIr]) -> Int32 {
  if outs.length() < 2 {
    0
  } else if multi_out_primary_ty(f) is Some(_) {
    outs.length() + 1
  } else {
    outs.length()
  }
}

///|
fn out_slot_names(f : FnIr) -> Array[String] {
  let names : Array[String] = []
  let mut i = 0
  for a in f.args {
    if !is_stripped_out(a) && is_out_param(a.ty) {
      names.push(arg_ident(a, i))
    }
    i = i + 1
  }
  names
}

///|
fn emit_c_multi_out(
  f : FnIr,
  ins : Array[ArgIr],
  params : String,
  config : TranslationConfig,
  sp_lanes~ : String = "",
) -> String {
  let slots = out_slot_names(f)
  let call = "\{f.name}(\{join_comma(apple_call_args_keeping_outs(f, config, true))})"
  let ret_k = encode_key(f.return_ty.encode)
  let buf = StringBuilder()
  buf.write_string("MOONBIT_FFI_EXPORT\n")
  buf.write_string("void *\{c_fn_symbol(f.name)}(\{params}) {\n")
  buf.write_string(flattened_apple_pack_stmts(ins, config))
  buf.write_string(gil_release_stmt(f))
  for s in slots {
    buf.write_string("  void *\{s} = 0;\n")
  }
  if multi_out_primary_ty(f) is Some(_) {
    buf.write_string("  void *objc2_ret = (void *)\{call};\n")
    buf.write_string(sp_lanes)
    for k, s in slots {
      buf.write_string(
        "  objc2_set_lane_i64(\{k + 1}, (int64_t)(intptr_t)\{s});\n",
      )
    }
    buf.write_string("  return objc2_ret;\n}\n")
    return buf.to_string()
  }
  let fail = StringBuilder()
  let mut k = 1
  while k < slots.length() {
    fail.write_string("    objc2_set_lane_i64(\{k}, 0);\n")
    k = k + 1
  }
  fail.write_string("    return 0;\n")
  // Struct / scalar outs publish their lanes right after the call.
  if ret_k == "v" || is_wide_int_encode(f.return_ty.encode) {
    buf.write_string("  (void)\{call};\n")
    buf.write_string(sp_lanes)
  } else if is_bool_encode(ret_k) {
    buf.write_string("  int objc2_ok = \{call} ? 1 : 0;\n")
    buf.write_string(sp_lanes)
    buf.write_string("  if (!objc2_ok) {\n\{fail.to_string()}  }\n")
  } else {
    buf.write_string("  int32_t os_status = \{call};\n")
    buf.write_string(sp_lanes)
    buf.write_string("  objc2_set_last_status(os_status);\n")
    buf.write_string("  if (os_status != 0) {\n\{fail.to_string()}  }\n")
  }
  k = 1
  while k < slots.length() {
    buf.write_string(
      "  objc2_set_lane_i64(\{k}, (int64_t)(intptr_t)\{slots[k]});\n",
    )
    k = k + 1
  }
  buf.write_string("  return \{slots[0]};\n")
  buf.write_string("}\n")
  buf.to_string()
}

///|
fn emit_mbt_multi_out(
  f : FnIr,
  cf_opaques : Map[String, Bool],
  primary : String?,
  sp_out_tys : Array[String],
  sp_out_exprs : Array[String],
  snake : String,
  cname : String,
  outs : Array[ArgIr],
  params : Array[String],
  pub_params : Array[String],
  pre : String,
  arg_names : Array[String],
  borrows : Array[String],
  taken : Map[String, Bool],
) -> String {
  let tys = outs.map(fn(o) { out_slot_mbt_type(o.ty) })
  let adopt : Array[Bool] = outs.map(fn(o) {
    let pt = out_pointee_ty(o.ty)
    let t = out_slot_mbt_type(o.ty)
    is_cf_ref_type(pt) &&
    !pt.spelling.has_prefix("void") &&
    !pt.spelling.has_prefix("const void") &&
    is_owned_cf_return(f, pt) &&
    is_known_cf_opaque_mbt(t, cf_opaques)
  })
  match primary {
    Some(t) => {
      tys.insert(0, t)
      adopt.insert(0, false)
    }
    None => ()
  }
  let first_fn = uniquify_ident("objc2_multi_\{snake}", taken)
  let buf = StringBuilder()
  if borrows.length() != 0 {
    buf.write_string("#borrow(\{join_comma(borrows)})\n")
  }
  buf.write_string(
    "extern \"C\" fn \{first_fn}(\{join_comma(params)}) -> \{tys[0]} = \"\{cname}\"\n\n",
  )
  let lane_fns : Array[String] = []
  let mut k = 1
  while k < tys.length() {
    let lf = uniquify_ident("objc2_lane_\{snake}_\{k}", taken)
    lane_fns.push(lf)
    buf.write_string(
      "extern \"C\" fn \{lf}(idx : Int) -> \{tys[k]} = \"objc2_lane_ptr\"\n\n",
    )
    k = k + 1
  }
  let all_tys : Array[String] = []
  for i, t in tys {
    if adopt[i] {
      all_tys.push("@Objc2Runtime.CFRetained[\{t}]?")
    } else {
      all_tys.push(t)
    }
  }
  for t in sp_out_tys {
    all_tys.push(t)
  }
  buf.write_string(
    "pub fn \{snake}(\{join_comma(pub_params)}) -> (\{join_comma(all_tys)}) {\n",
  )
  buf.write_string(pre)
  buf.write_string("  let r0 = \{first_fn}(\{join_comma(arg_names)})\n")
  let parts = [
    if adopt[0] {
      "@Objc2Runtime.CFRetained::adopt(r0)"
    } else {
      "r0"
    },
  ]
  k = 1
  while k < tys.length() {
    let expr = "\{lane_fns[k - 1]}(\{k})"
    parts.push(
      if adopt[k] {
        "@Objc2Runtime.CFRetained::adopt(\{expr})"
      } else {
        expr
      },
    )
    k = k + 1
  }
  for e in sp_out_exprs {
    parts.push(e)
  }
  buf.write_string("  (\{join_comma(parts)})\n")
  buf.write_string("}\n")
  buf.to_string()
}

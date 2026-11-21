///|
/// A C struct that MoonBit cannot take; split into primitive fields.
/// Homogeneous doubles (`{CGSize=dd}`, nested `{CGRect=…}`) and
/// homogeneous 64-bit ints (`{_NSRange=QQ}`, `{?=qq}` CFRange).
/// Mixed integer layouts (`{?=qiIq}` CMTime) pack in C (24 bytes is not
/// four consecutive GPRs on ARM64). Homogeneous d2/d4/q2 still flatten
/// because that matches HFA / 16-byte integer ABI. SIMD vectors/matrices
/// (`simd_float3`, `simd_float4x4`, `simd_quatf`) pack the Apple type in
/// C; `@encode` is empty/`{?=}`/`{?=[4]}`. Homogeneous float structs
/// (`{CAFrameRateRange=fff}`, `{?=ff}`) pack too (MoonBit `Double`, C
/// `float`). See TRANSLATOR.md.
/// Field names: toml `struct.Name.fields`; 2-int64 defaults to
/// `location`/`length`; `{?=qiIq}` defaults to CMTime names; else `f0`…
priv struct SplitField {
  name : String
  c_ty : String
  mbt_ty : String
  access : String
  to_c : String
  from_c : String
  /// Public type when it differs from the signed FFI `mbt_ty` (`UInt64` for
  /// an `NSUInteger` lane); `""` derives it (`field_pub_ty`).
  pub_ty : String
}

///|
priv struct SplitStruct {
  type_name : String
  fields : Array[SplitField]
  pack_c_ty : String?
  /// C typedef for a record of SIMD fields (`objc2_rec_GKBox`); "" otherwise.
  record_decl : String
}

///|
priv struct ScalarLeaf {
  tag : String
  c_ty : String
  mbt_ty : String
  to_c : String
  from_c : String
  size : Int
  align : Int
}

///|
/// Homogeneous double structs (`{CGSize=dd}`, `{CGRect={CGPoint=dd}{CGSize=dd}}`),
/// homogeneous float structs (`{CAFrameRateRange=fff}`), homogeneous 64-bit
/// integer structs (`{_NSRange=QQ}`), and general scalar structs (`{?=qiIq}`,
/// `{Point=ss}`, `{?=QB}`, `{AVCaptionDimension=dq}`, …) whose flattened C
/// typedef layout matches the original struct byte-for-byte.
fn struct_split(encode : String, config : TranslationConfig) -> SplitStruct? {
  // Field spellings after a tab (`emit_struct_fields.mbt`) are not encode.
  match @Objc2Encode.Encoding::parse(struct_layout_encode(encode_key(encode))) {
    Err(_) => None
    Ok(enc) =>
      match enc {
        Struct(name, _) => {
          let nd = count_doubles(enc)
          if nd > 0 {
            let type_name = c_struct_ident(name, nd, "double")
            return Some(
              {
                type_name,
                fields: uniform_fields(
                  struct_field_names(config, type_name, nd, false),
                  "double",
                  "Double",
                ),
                pack_c_ty: None,
                record_decl: "",
              },
            )
          }
          let nf = count_floats(enc)
          if nf > 0 {
            let type_name = c_struct_ident(name, nf, "float")
            return Some(
              {
                type_name,
                fields: float_fields(
                  struct_field_names_float(config, type_name, nf),
                ),
                pack_c_ty: None,
                record_decl: "",
              },
            )
          }
          match collect_scalar_leaves(enc) {
            None => None
            Some(leaves) => {
              // Up to 32 leaves (`CVTimeStamp` has 17): by-value arguments
              // take one FFI parameter per field; returns wider than the 16
              // TLS lanes publish per-field accessors instead of a tuple.
              if leaves.length() == 0 || leaves.length() > 32 {
                return None
              }
              if !struct_flattens_cleanly(enc, leaves) {
                return None
              }
              if scalar_leaves_are_int64(leaves) {
                let n = leaves.length()
                let type_name = c_struct_ident(name, n, "int64_t")
                Some(
                  {
                    type_name,
                    // `NSUInteger` leaves publish as `UInt64` (`field_pub_ty`).
                    fields: uniform_fields(
                      struct_field_names(config, type_name, n, true),
                      "int64_t",
                      "Int64",
                    ).mapi(fn(k, f) {
                      if leaves[k].c_ty == "uint64_t" {
                        { ..f, pub_ty: "UInt64" }
                      } else {
                        f
                      }
                    }),
                    pack_c_ty: None,
                record_decl: "",
                  },
                )
              } else {
                let tags = scalar_leaf_tags(leaves)
                let type_name = c_struct_ident_mixed(name, tags)
                let n = leaves.length()
                Some(
                  {
                    type_name,
                    fields: zip_scalar_fields(
                      struct_field_names_mixed(config, type_name, tags, n),
                      leaves,
                    ),
                    pack_c_ty: None,
                record_decl: "",
                  },
                )
              }
            }
          }
        }
        _ => None
      }
  }
}

///|
fn count_floats(enc : @Objc2Encode.Encoding) -> Int {
  match enc {
    Float => 1
    Array(n, elem) => {
      let k = count_floats(elem)
      if k < 0 || n == 0UL || n > 16UL { -1 } else { k * n.to_int() }
    }
    Struct(_, fields) => {
      let mut n = 0
      for f in fields {
        let k = count_floats(f)
        if k < 0 {
          return -1
        }
        n = n + k
      }
      n
    }
    _ => -1
  }
}

///|
fn count_doubles(enc : @Objc2Encode.Encoding) -> Int {
  match enc {
    Double => 1
    Array(n, elem) => {
      let k = count_doubles(elem)
      if k < 0 || n == 0UL || n > 16UL { -1 } else { k * n.to_int() }
    }
    Struct(_, fields) => {
      let mut n = 0
      for f in fields {
        let k = count_doubles(f)
        if k < 0 {
          return -1
        }
        n = n + k
      }
      n
    }
    _ => -1
  }
}

///|
/// Primitive scalar leaves (`c`/`C`/`B` 1B, `s`/`S` 2B, `i`/`I`/`f` 4B,
/// `q`/`Q`/`l`/`L`/`d` 8B). Nested structs flatten only when
/// `struct_flattens_cleanly` proves zero layout drift from inner tail padding.
fn collect_scalar_leaves(enc : @Objc2Encode.Encoding) -> Array[ScalarLeaf]? {
  match enc {
    Char =>
      Some(
        [
          {
            tag: "c",
            c_ty: "int32_t",
            mbt_ty: "Int32",
            to_c: "(int8_t)",
            from_c: "(int32_t)",
            size: 1,
            align: 1,
          },
        ],
      )
    UChar =>
      Some(
        [
          {
            tag: "C",
            c_ty: "int32_t",
            mbt_ty: "Int32",
            to_c: "(uint8_t)",
            from_c: "(int32_t)",
            size: 1,
            align: 1,
          },
        ],
      )
    Bool =>
      Some(
        [
          {
            tag: "B",
            c_ty: "int32_t",
            mbt_ty: "Bool",
            to_c: "(_Bool)",
            from_c: "(int32_t)",
            size: 1,
            align: 1,
          },
        ],
      )
    Short =>
      Some(
        [
          {
            tag: "s",
            c_ty: "int32_t",
            mbt_ty: "Int32",
            to_c: "(int16_t)",
            from_c: "(int32_t)",
            size: 2,
            align: 2,
          },
        ],
      )
    UShort =>
      Some(
        [
          {
            tag: "S",
            c_ty: "int32_t",
            mbt_ty: "Int32",
            to_c: "(uint16_t)",
            from_c: "(int32_t)",
            size: 2,
            align: 2,
          },
        ],
      )
    Int =>
      Some(
        [
          {
            tag: "i",
            c_ty: "int32_t",
            mbt_ty: "Int32",
            to_c: "",
            from_c: "",
            size: 4,
            align: 4,
          },
        ],
      )
    UInt =>
      Some(
        [
          {
            tag: "I",
            c_ty: "uint32_t",
            mbt_ty: "Int32",
            to_c: "",
            from_c: "",
            size: 4,
            align: 4,
          },
        ],
      )
    Float =>
      Some(
        [
          {
            tag: "f",
            c_ty: "double",
            mbt_ty: "Double",
            to_c: "(float)",
            from_c: "(double)",
            size: 4,
            align: 4,
          },
        ],
      )
    Long =>
      Some(
        [
          {
            tag: "l",
            c_ty: "int64_t",
            mbt_ty: "Int64",
            to_c: "",
            from_c: "",
            size: 8,
            align: 8,
          },
        ],
      )
    LongLong =>
      Some(
        [
          {
            tag: "q",
            c_ty: "int64_t",
            mbt_ty: "Int64",
            to_c: "",
            from_c: "",
            size: 8,
            align: 8,
          },
        ],
      )
    ULong =>
      Some(
        [
          {
            tag: "L",
            c_ty: "uint64_t",
            mbt_ty: "Int64",
            to_c: "",
            from_c: "",
            size: 8,
            align: 8,
          },
        ],
      )
    ULongLong =>
      Some(
        [
          {
            tag: "Q",
            c_ty: "uint64_t",
            mbt_ty: "Int64",
            to_c: "",
            from_c: "",
            size: 8,
            align: 8,
          },
        ],
      )
    Double =>
      Some(
        [
          {
            tag: "d",
            c_ty: "double",
            mbt_ty: "Double",
            to_c: "",
            from_c: "",
            size: 8,
            align: 8,
          },
        ],
      )
    // Pointer fields (`{?=QQ^v}` NSHashEnumerator, `{?=I^{__CFDictionary}}`
    // CGContentToneMappingInfo) cross as an address in an `Int64` lane and
    // publish as `@Objc2Runtime.Ptr` (`field_from_ffi`).
    Pointer(_) =>
      Some(
        [
          {
            tag: "p",
            c_ty: "int64_t",
            mbt_ty: "Int64",
            to_c: "(void *)(intptr_t)",
            from_c: "(int64_t)(intptr_t)",
            size: 8,
            align: 8,
          },
        ],
      )
    // Fixed C arrays inside a struct (`{?=[16q]}` MPSNDArrayOffsets,
    // `{?=[10f]}`, `{?=[3C]}`): one leaf per element.
    Array(n, elem) => {
      if n == 0UL || n > 16UL {
        return None
      }
      match collect_scalar_leaves(elem) {
        None => None
        Some(xs) => {
          let out : Array[ScalarLeaf] = []
          for _ in 0..<n.to_int() {
            for x in xs {
              out.push(x)
            }
          }
          Some(out)
        }
      }
    }
    Struct(_, fields) => {
      if fields.length() == 0 {
        return None
      }
      let out : Array[ScalarLeaf] = []
      for f in fields {
        match collect_scalar_leaves(f) {
          None => return None
          Some(xs) =>
            for x in xs {
              out.push(x)
            }
        }
      }
      Some(out)
    }
    _ => None
  }
}

///|
fn align_up(offset : Int, align : Int) -> Int {
  let rem = offset % align
  if rem == 0 {
    offset
  } else {
    offset + (align - rem)
  }
}

///|
fn nested_c_layout(enc : @Objc2Encode.Encoding) -> (Int, Int, Array[Int])? {
  match enc {
    Struct(_, fields) => {
      if fields.length() == 0 {
        return None
      }
      let mut off = 0
      let mut max_align = 1
      let offsets : Array[Int] = []
      for f in fields {
        match nested_c_layout(f) {
          None => return None
          Some((fsz, fal, foffs)) => {
            let start = align_up(off, fal)
            for o in foffs {
              offsets.push(start + o)
            }
            off = start + fsz
            if fal > max_align {
              max_align = fal
            }
          }
        }
      }
      Some((align_up(off, max_align), max_align, offsets))
    }
    Array(n, elem) =>
      match nested_c_layout(elem) {
        None => None
        Some((esz, eal, eoffs)) => {
          let offsets : Array[Int] = []
          for i in 0..<n.to_int() {
            for o in eoffs {
              offsets.push(i * esz + o)
            }
          }
          Some((esz * n.to_int(), eal, offsets))
        }
      }
    _ =>
      match collect_scalar_leaves(enc) {
        Some(xs) =>
          if xs.length() == 1 {
            Some((xs[0].size, xs[0].align, [0]))
          } else {
            None
          }
        None => None
      }
  }
}

///|
fn struct_flattens_cleanly(
  enc : @Objc2Encode.Encoding,
  leaves : Array[ScalarLeaf],
) -> Bool {
  match nested_c_layout(enc) {
    None => false
    Some((nsz, nal, noffs)) => {
      let mut off = 0
      let mut max_align = 1
      let foffs : Array[Int] = []
      for leaf in leaves {
        let start = align_up(off, leaf.align)
        foffs.push(start)
        off = start + leaf.size
        if leaf.align > max_align {
          max_align = leaf.align
        }
      }
      let fsz = align_up(off, max_align)
      if nsz != fsz || nal != max_align || noffs.length() != foffs.length() {
        return false
      }
      let mut i = 0
      while i < noffs.length() {
        if noffs[i] != foffs[i] {
          return false
        }
        i = i + 1
      }
      true
    }
  }
}

///|
fn scalar_leaf_tags(leaves : Array[ScalarLeaf]) -> String {
  let buf = StringBuilder()
  for x in leaves {
    buf.write_string(x.tag)
  }
  buf.to_string()
}

///|
/// Homogeneous 64-bit (`qQlL`) keeps the old `anon2q` / NSRange flatten.
/// Signed vs unsigned is the same LP64 register ABI.
fn scalar_leaves_are_int64(leaves : Array[ScalarLeaf]) -> Bool {
  if leaves.length() == 0 {
    return false
  }
  for x in leaves {
    if (x.c_ty != "int64_t" && x.c_ty != "uint64_t") || x.tag == "p" {
      return false
    }
  }
  true
}

///|
fn uniform_fields(
  names : Array[String],
  c_ty : String,
  mbt_ty : String,
) -> Array[SplitField] {
  let out : Array[SplitField] = []
  for n in names {
    out.push({ name: n, c_ty, mbt_ty, access: n, to_c: "", from_c: "", pub_ty: "" })
  }
  out
}

///|
/// FFI is MoonBit `Double`; the C typedef keeps `float` and converts.
fn float_fields(names : Array[String]) -> Array[SplitField] {
  let out : Array[SplitField] = []
  for n in names {
    out.push(
      {
        name: n,
        c_ty: "double",
        mbt_ty: "Double",
        access: n,
        to_c: "(float)",
        from_c: "(double)",
        pub_ty: "",
      },
    )
  }
  out
}

///|
fn zip_scalar_fields(
  names : Array[String],
  leaves : Array[ScalarLeaf],
) -> Array[SplitField] {
  let out : Array[SplitField] = []
  let mut i = 0
  while i < names.length() && i < leaves.length() {
    let leaf = leaves[i]
    out.push(
      {
        name: names[i],
        c_ty: leaf.c_ty,
        mbt_ty: leaf.mbt_ty,
        access: names[i],
        to_c: leaf.to_c,
        from_c: leaf.from_c,
        pub_ty: if leaf.tag == "p" { "@Objc2Runtime.Ptr" } else { "" },
      },
    )
    i = i + 1
  }
  out
}

///|
fn struct_field_names(
  config : TranslationConfig,
  type_name : String,
  n : Int,
  int64s : Bool,
) -> Array[String] {
  match config.struct_fields.get(type_name) {
    Some(fs) => if fs.length() == n { fs } else { numbered_fields(n, int64s) }
    None => numbered_fields(n, int64s)
  }
}

///|
fn struct_field_names_mixed(
  config : TranslationConfig,
  type_name : String,
  tags : String,
  n : Int,
) -> Array[String] {
  match config.struct_fields.get(type_name) {
    Some(fs) => if fs.length() == n { fs } else { mixed_default_names(tags, n) }
    None => mixed_default_names(tags, n)
  }
}

///|
fn struct_field_names_float(
  config : TranslationConfig,
  type_name : String,
  n : Int,
) -> Array[String] {
  match config.struct_fields.get(type_name) {
    Some(fs) => if fs.length() == n { fs } else { float_default_names(type_name, n) }
    None => float_default_names(type_name, n)
  }
}

///|
fn float_default_names(type_name : String, n : Int) -> Array[String] {
  if type_name == "CAFrameRateRange" && n == 3 {
    ["minimum", "maximum", "preferred"]
  } else if type_name == "AVAudio3DPoint" && n == 3 {
    ["x", "y", "z"]
  } else if type_name == "AVAudio3DAngularOrientation" && n == 3 {
    ["yaw", "pitch", "roll"]
  } else if n == 2 {
    ["x", "y"]
  } else {
    numbered_fields(n, false)
  }
}

///|
fn c_struct_ident(name : String, n : Int, c_ty : String) -> String {
  let tag = if c_ty == "int64_t" {
    "q"
  } else if c_ty == "float" {
    "f"
  } else {
    "d"
  }
  if name.is_empty() || name == "?" {
    "anon\{n}\{tag}"
  } else {
    name
  }
}

///|
fn c_struct_ident_mixed(name : String, tags : String) -> String {
  if name.is_empty() || name == "?" {
    "anon_\{tags}"
  } else {
    name
  }
}

///|
fn numbered_fields(n : Int, int64s : Bool) -> Array[String] {
  if int64s && n == 2 {
    ["location", "length"]
  } else {
    let out : Array[String] = []
    let mut i = 0
    while i < n {
      out.push("f\{i}")
      i = i + 1
    }
    out
  }
}

///|
/// CMTime `{?=qiIq}` and CMTimeRange (two CMTimes). Other mixed layouts
/// stay `f0`… unless toml names them.
fn mixed_default_names(tags : String, n : Int) -> Array[String] {
  if tags == "qiIq" && n == 4 {
    ["value", "timescale", "flags", "epoch"]
  } else if tags == "qiIqqiIq" && n == 8 {
    [
      "start_value",
      "start_timescale",
      "start_flags",
      "start_epoch",
      "duration_value",
      "duration_timescale",
      "duration_flags",
      "duration_epoch",
    ]
  } else {
    numbered_fields(n, false)
  }
}

///|
/// Mixed integer structs and homogeneous aggregates exceeding 16 bytes
/// (>2 doubles, >2 int64_t) are passed as structs in C rather than flattened
/// scalars; pack before the Apple call so both ARM64 (HFA) and x86_64
/// (System V AMD64 MEMORY class for >16B structs like `CGRect`) match ABI.
fn struct_needs_pack(split : SplitStruct) -> Bool {
  if split_uses_simd(split) || split_has_converted_lanes(split) {
    return true
  }
  match split_uniform_c_ty(split) {
    Some("double") => split.fields.length() > 2
    Some("int64_t") => split.fields.length() > 2
    _ => true
  }
}

///|
fn split_has_converted_lanes(split : SplitStruct) -> Bool {
  for f in split.fields {
    if !f.to_c.is_empty() {
      return true
    }
  }
  false
}

///|
fn field_member_c_ty(f : SplitField) -> String {
  match f.to_c {
    "(float)" => "float"
    "(int16_t)" => "int16_t"
    "(uint16_t)" => "uint16_t"
    "(int8_t)" => "int8_t"
    "(uint8_t)" => "uint8_t"
    "(_Bool)" => "_Bool"
    "(void *)(intptr_t)" => "void *"
    _ => f.c_ty
  }
}

///|
fn split_uses_simd(split : SplitStruct) -> Bool {
  match split.pack_c_ty {
    None => false
    Some(_) => true
  }
}

///|
fn split_pack_ty(split : SplitStruct) -> String {
  match split.pack_c_ty {
    Some(t) => t
    None => "objc2_struct_\{split.type_name}"
  }
}

///|
fn split_uniform_c_ty(split : SplitStruct) -> String? {
  if split.fields.length() == 0 {
    return None
  }
  let t = split.fields[0].c_ty
  for f in split.fields {
    if f.c_ty != t {
      return None
    }
  }
  Some(t)
}

///|
fn emit_struct_pack(split : SplitStruct, ident : String) -> String {
  let ty = split_pack_ty(split)
  let buf = StringBuilder()
  buf.write_string("  \{ty} \{ident};\n")
  for f in split.fields {
    buf.write_string(
      "  \{ident}.\{f.access} = \{f.to_c}\{ident}_\{f.name};\n",
    )
  }
  buf.to_string()
}

///|
fn meth_split_struct(meth : MethodIr, config : TranslationConfig) -> SplitStruct? {
  if is_struct_getter(meth, config) {
    type_split(meth.return_ty, config)
  } else if is_struct_setter(meth, config) {
    type_split(meth.args[0].ty, config)
  } else {
    None
  }
}

///|
fn is_struct_getter(meth : MethodIr, config : TranslationConfig) -> Bool {
  if meth.args.length() != 0 || meth.class_method {
    false
  } else {
    match type_split(meth.return_ty, config) {
      None => false
      Some(_) => true
    }
  }
}

///|
fn is_struct_setter(meth : MethodIr, config : TranslationConfig) -> Bool {
  if meth.args.length() != 1 || meth.class_method ||
    encode_key(meth.return_ty.encode) != "v" {
    false
  } else {
    match type_split(meth.args[0].ty, config) {
      None => false
      Some(_) => true
    }
  }
}

///|
fn emit_struct_typedef(split : SplitStruct) -> String {
  if !split.record_decl.is_empty() {
    return split.record_decl
  }
  if split_uses_simd(split) {
    return ""
  }
  let ty = "objc2_struct_\{split.type_name}"
  let buf = StringBuilder()
  buf.write_string("typedef struct {\n")
  for f in split.fields {
    buf.write_string("  \{field_member_c_ty(f)} \{f.name};\n")
  }
  buf.write_string("} \{ty};\n")
  buf.to_string()
}

///|
const C_LANE_PROTOS : String =
  #|void objc2_set_lane_f64(int32_t idx, double v);
  #|void objc2_set_lane_i64(int32_t idx, int64_t v);

///|
/// A C value struct with a named MoonBit type, defined in the package of the
/// Apple framework whose header declares it (`value_struct_owner`).
/// `paths` reach each flattened field (C layout order) from a value; `lit`
/// builds one from `$0`…`$n`.
priv struct NamedStruct {
  ty : String
  paths : Array[String]
  lit : String
}

///|
/// Apple typedefs of anonymous structs that have a named MoonBit type.
fn anon_struct_typedef(name : String) -> Bool {
  name == "CFRange" ||
  name == "CMTime" ||
  name == "CMTimeRange" ||
  name == "MTLOrigin" ||
  name == "MTLSize" ||
  name == "MTLRegion" ||
  name == "NSOperatingSystemVersion"
}

///|
fn named_struct(split : SplitStruct) -> NamedStruct? {
  let d = "Double"
  let q = "Int64"
  let i = "Int32"
  let edge = (
    split.type_name,
    [d, d, d, d],
    [".top", ".left", ".bottom", ".right"],
    "{ top: $0, left: $1, bottom: $2, right: $3 }",
  )
  // `CMTimeFlags` is a `uint32_t` option set: `Bitflags[CMTimeFlags]` publicly.
  let cmtime_flags = fn(k : Int) {
    "@Objc2Runtime.Bitflags::from_bits(($\{k}).reinterpret_as_uint().to_uint64().reinterpret_as_int64())"
  }
  let cmtime_lit = "{ value: $0, timescale: $1, flags: \{cmtime_flags(2)}, epoch: $3 }"
  let (name, tys, paths, lit) = match split.type_name {
    "CGPoint" => ("CGPoint", [d, d], [".x", ".y"], "{ x: $0, y: $1 }")
    "CGSize" =>
      ("CGSize", [d, d], [".width", ".height"], "{ width: $0, height: $1 }")
    "CGRect" =>
      (
        "CGRect",
        [d, d, d, d],
        [".origin.x", ".origin.y", ".size.width", ".size.height"],
        "{ origin: { x: $0, y: $1 }, size: { width: $2, height: $3 } }",
      )
    "CGVector" => ("CGVector", [d, d], [".dx", ".dy"], "{ dx: $0, dy: $1 }")
    "CGAffineTransform" =>
      (
        "CGAffineTransform",
        [d, d, d, d, d, d],
        [".a", ".b", ".c", ".d", ".tx", ".ty"],
        "{ a: $0, b: $1, c: $2, d: $3, tx: $4, ty: $5 }",
      )
    "CATransform3D" => {
      let ps : Array[String] = []
      let ls : Array[String] = []
      for r in 1..=4 {
        for c in 1..=4 {
          ps.push(".m\{r}\{c}")
          ls.push("m\{r}\{c}: $\{(r - 1) * 4 + c - 1}")
        }
      }
      ("CATransform3D", Array::make(16, d), ps, "{ \{join_comma(ls)} }")
    }
    // Metal `NSUInteger` triples: `UInt64` publicly, signed lanes in the FFI.
    "MTLOrigin" | "MTLSize" | "MTLRegion" => {
      let ns = match split.type_name {
        "MTLOrigin" => ["x", "y", "z"]
        "MTLSize" => ["width", "height", "depth"]
        _ => ["origin.x", "origin.y", "origin.z", "size.width", "size.height", "size.depth"]
      }
      let lit = match split.type_name {
        "MTLOrigin" => "{ x: $0, y: $1, z: $2 }"
        "MTLSize" => "{ width: $0, height: $1, depth: $2 }"
        _ =>
          "{ origin: { x: $0, y: $1, z: $2 }, size: { width: $3, height: $4, depth: $5 } }"
      }
      let mut lit = lit
      for k in 0..<ns.length() {
        lit = lit.replace(old="$\{k} ", new="($\{k}).reinterpret_as_uint64() ")
        lit = lit.replace(old="$\{k},", new="($\{k}).reinterpret_as_uint64(),")
      }
      (
        split.type_name,
        Array::make(ns.length(), q),
        ns.map(fn(n) { ".\{n}.reinterpret_as_int64()" }),
        lit,
      )
    }
    "NSEdgeInsets" | "UIEdgeInsets" => edge
    "NSDirectionalEdgeInsets" =>
      (
        "NSDirectionalEdgeInsets",
        [d, d, d, d],
        [".top", ".leading", ".bottom", ".trailing"],
        "{ top: $0, leading: $1, bottom: $2, trailing: $3 }",
      )
    "UIOffset" =>
      (
        "UIOffset",
        [d, d],
        [".horizontal", ".vertical"],
        "{ horizontal: $0, vertical: $1 }",
      )
    "CLLocationCoordinate2D" =>
      (
        "CLLocationCoordinate2D",
        [d, d],
        [".latitude", ".longitude"],
        "{ latitude: $0, longitude: $1 }",
      )
    // `NSUInteger` fields: `UInt64` publicly, signed lanes in the FFI.
    "_NSRange" =>
      (
        "NSRange",
        [q, q],
        [".location.reinterpret_as_int64()", ".length.reinterpret_as_int64()"],
        "{ location: ($0).reinterpret_as_uint64(), length: ($1).reinterpret_as_uint64() }",
      )
    "CFRange" =>
      ("CFRange", [q, q], [".location", ".length"], "{ location: $0, length: $1 }")
    "NSOperatingSystemVersion" =>
      (
        "NSOperatingSystemVersion",
        [q, q, q],
        [".major_version", ".minor_version", ".patch_version"],
        "{ major_version: $0, minor_version: $1, patch_version: $2 }",
      )
    // `{?=qiIq}` is CMTime's layout; `{?=qiIqqiIq}` is CMTimeRange's.
    "anon_qiIq" | "CMTime" =>
      (
        "CMTime",
        [q, i, i, q],
        [".value", ".timescale", ".flags.bits().to_int()", ".epoch"],
        cmtime_lit,
      )
    "anon_qiIqqiIq" | "CMTimeRange" =>
      (
        "CMTimeRange",
        [q, i, i, q, q, i, i, q],
        [
          ".start.value", ".start.timescale", ".start.flags.bits().to_int()", ".start.epoch",
          ".duration.value", ".duration.timescale", ".duration.flags.bits().to_int()",
          ".duration.epoch",
        ],
        "{ start: { value: $0, timescale: $1, flags: \{cmtime_flags(2)}, epoch: $3 }, duration: { value: $4, timescale: $5, flags: \{cmtime_flags(6)}, epoch: $7 } }",
      )
    _ => return None
  }
  if split.fields.length() != tys.length() {
    return None
  }
  for k, f in split.fields {
    if f.mbt_ty != tys[k] {
      return None
    }
  }
  let owner = match value_struct_owners(name) {
    [first, ..] => first
    [] => return None
  }
  Some({ ty: "@\{owner}.\{name}", paths, lit })
}

///|
/// Packages that define a named value struct, from the SDK header that
/// declares it; the first is the one generated code names. The CG geometry
/// types live in `CoreFoundation/CFCGTypes.h` (CoreGraphics re-exports them).
/// `NSDirectionalEdgeInsets` is declared by both UIKit and AppKit.
fn value_struct_owners(name : String) -> Array[String] {
  match name {
    "CGPoint" | "CGSize" | "CGRect" | "CGVector" | "CGAffineTransform" | "CFRange" =>
      ["CoreFoundation"]
    "NSRange" | "NSEdgeInsets" | "NSOperatingSystemVersion" => ["Foundation"]
    "CATransform3D" => ["QuartzCore"]
    "UIEdgeInsets" | "UIOffset" => ["UIKit"]
    "NSDirectionalEdgeInsets" => ["UIKit", "AppKit"]
    "CLLocationCoordinate2D" => ["CoreLocation"]
    "CMTime" | "CMTimeRange" => ["CoreMedia"]
    "MTLOrigin" | "MTLSize" | "MTLRegion" => ["Metal"]
    _ => []
  }
}

///|
let value_struct_names : FixedArray[String] = [
  "CGPoint", "CGSize", "CGRect", "CGVector", "CGAffineTransform", "CFRange", "NSRange",
  "NSEdgeInsets", "CATransform3D", "UIEdgeInsets", "UIOffset", "NSDirectionalEdgeInsets",
  "CLLocationCoordinate2D", "CMTime", "CMTimeRange", "MTLOrigin", "MTLSize", "MTLRegion",
  "NSOperatingSystemVersion",
]

///|
/// Generated text for `pkg`: its own types unqualified (`@Foundation.NSRange`
/// → `NSRange` inside Foundation), including a named value struct this
/// package also declares (AppKit's `NSDirectionalEdgeInsets`).
pub fn localize_pkg_refs(pkg : String, text : String) -> String {
  if pkg.is_empty() {
    return text
  }
  let mut out = text.replace_all(old="@\{pkg}.", new="")
  for name in value_struct_names {
    let owners = value_struct_owners(name)
    if owners.length() > 1 && owners[1:].contains(pkg) {
      out = out.replace_all(old="@\{owners[0]}.\{name}", new=name)
    }
  }
  out
}

///|
/// Public type of one flattened field: unsigned C fields (`uint64_t`
/// `NSUInteger`, `uint32_t`, `uint16_t`, `uint8_t`) are `UInt64` / `UInt` /
/// `UInt16` / `Byte`; lanes and FFI stay
/// signed (`field_from_ffi` / `field_to_ffi` reinterpret).
fn field_pub_ty(f : SplitField) -> String {
  if f.pub_ty != "" {
    return f.pub_ty
  }
  match (f.c_ty, f.to_c, f.mbt_ty) {
    ("uint64_t", _, "Int64") => "UInt64"
    ("uint32_t", _, "Int32") => "UInt"
    (_, "(uint16_t)", "Int32") => "UInt16"
    (_, "(uint8_t)", "Int32") => "Byte"
    _ => f.mbt_ty
  }
}

///|
fn field_from_ffi(f : SplitField, e : String) -> String {
  match field_pub_ty(f) {
    "UInt64" => "(\{e}).reinterpret_as_uint64()"
    "UInt" => "(\{e}).reinterpret_as_uint()"
    "UInt16" => "(\{e}).to_uint16()"
    "Byte" => "(\{e}).to_byte()"
    "@Objc2Runtime.Ptr" => "@Objc2Runtime.ptr_from_addr(\{e})"
    _ => typed_field_from_ffi(f, e)
  }
}

///|
fn field_to_ffi(f : SplitField, e : String) -> String {
  match field_pub_ty(f) {
    "UInt64" => "\{e}.reinterpret_as_int64()"
    "UInt" => "\{e}.reinterpret_as_int()"
    "UInt16" | "Byte" => "\{e}.to_int()"
    "@Objc2Runtime.Ptr" => "@Objc2Runtime.ptr_addr(\{e})"
    _ => typed_field_to_ffi(f, e)
  }
}

///|
/// Whether the public value differs from the raw FFI tuple (named struct or
/// an unsigned field), so a trampoline tuple must be rebuilt.
fn split_needs_build(split : SplitStruct) -> Bool {
  named_struct(split) is Some(_) ||
  split.fields.iter().any(fn(f) { field_pub_ty(f) != f.mbt_ty })
}

///|
/// Public MoonBit type of a by-value struct: the named type
/// (`@Objc2Runtime.CGRect`) when there is one, else a tuple of its fields.
fn split_tuple_mbt_type(split : SplitStruct) -> String {
  match named_struct(split) {
    Some(n) => return n.ty
    None => ()
  }
  let tys : Array[String] = []
  for f in split.fields {
    tys.push(field_pub_ty(f))
  }
  "(\{join_comma(tys)})"
}

///|
/// Public type of one struct value (a single-field struct is its field).
fn split_value_ty(split : SplitStruct) -> String {
  if split.fields.length() == 1 {
    field_pub_ty(split.fields[0])
  } else {
    split_tuple_mbt_type(split)
  }
}

///|
/// Expression building the public value from flattened field expressions.
fn split_build(split : SplitStruct, parts : Array[String]) -> String {
  if parts.length() == 1 {
    return field_from_ffi(split.fields[0], parts[0])
  }
  match named_struct(split) {
    Some(n) => {
      let buf = StringBuilder()
      let chars = n.lit.to_array()
      let mut k = 0
      while k < chars.length() {
        if chars[k] == '$' {
          let mut j = k + 1
          let mut idx = 0
          while j < chars.length() && chars[j] >= '0' && chars[j] <= '9' {
            idx = idx * 10 + (chars[j].to_int() - '0'.to_int())
            j = j + 1
          }
          buf.write_string(parts[idx])
          k = j
        } else {
          buf.write_char(chars[k])
          k = k + 1
        }
      }
      "(\{buf.to_string()} : \{n.ty})"
    }
    None =>
      "(\{join_comma(parts.mapi(fn(k, p) { field_from_ffi(split.fields[k], p) }))})"
  }
}

///|
/// Flattened field expressions read from the public value `v`.
fn split_field_exprs(split : SplitStruct, v : String) -> Array[String] {
  if split.fields.length() == 1 {
    return [field_to_ffi(split.fields[0], v)]
  }
  match named_struct(split) {
    Some(n) => n.paths.map(fn(p) { "\{v}\{p}" })
    None => {
      let out : Array[String] = []
      for k in 0..<split.fields.length() {
        out.push(field_to_ffi(split.fields[k], "\{v}.\{k}"))
      }
      out
    }
  }
}

///|
/// Per-field accessors (`frame_x`) are only published for unnamed structs;
/// a named struct is read as `view.frame().size.width`.
fn split_has_field_accessors(split : SplitStruct) -> Bool {
  // ≤16 fields publish the single-call tuple form only; wider structs have
  // no tuple form and keep per-field accessors.
  named_struct(split) is None && split.fields.length() > 16
}

///|
/// One by-value struct argument: public param `base : T` and the flattened
/// call expressions; FFI params keep one scalar per field.
fn split_arg_mbt(
  split : SplitStruct,
  base : String,
  taken : Map[String, Bool],
  ffi_params : Array[String]?,
  pub_params : Array[String],
  call_args : Array[String],
) -> Unit {
  for field in split.fields {
    let n = "\{base}_\{field.name}"
    taken.set(n, true)
    match ffi_params {
      Some(fp) => fp.push("\{n} : \{field.mbt_ty}")
      None => ()
    }
  }
  pub_params.push("\{base} : \{split_value_ty(split)}")
  for e in split_field_exprs(split, base) {
    call_args.push(e)
  }
}

///|
fn field0_c_ret(f : SplitField) -> String {
  match f.mbt_ty {
    "Double" => "double"
    "Int64" => "int64_t"
    _ => "int32_t"
  }
}

///|
fn field0_c_zero(f : SplitField) -> String {
  if f.mbt_ty == "Double" {
    "0.0"
  } else {
    "0"
  }
}

///|
fn field0_c_expr(f : SplitField, val_expr : String) -> String {
  match f.mbt_ty {
    "Double" => "\{f.from_c}\{val_expr}"
    "Bool" => "(\{f.from_c}\{val_expr}) ? 1 : 0"
    "Int32" => "(int32_t)(\{f.from_c}\{val_expr})"
    _ => "(int64_t)(\{f.from_c}\{val_expr})"
  }
}

///|
fn field_lane_clear_c(f : SplitField, idx : Int) -> String {
  if f.mbt_ty == "Double" {
    "  objc2_set_lane_f64(\{idx}, 0.0);\n"
  } else {
    "  objc2_set_lane_i64(\{idx}, 0);\n"
  }
}

///|
fn field_lane_set_c(f : SplitField, idx : Int, val_expr : String) -> String {
  match f.mbt_ty {
    "Double" => "  objc2_set_lane_f64(\{idx}, \{f.from_c}\{val_expr});\n"
    "Bool" =>
      "  objc2_set_lane_i64(\{idx}, (\{f.from_c}\{val_expr}) ? 1 : 0);\n"
    "Int32" =>
      "  objc2_set_lane_i64(\{idx}, (int64_t)(int32_t)(\{f.from_c}\{val_expr}));\n"
    _ => "  objc2_set_lane_i64(\{idx}, (int64_t)(\{f.from_c}\{val_expr}));\n"
  }
}

///|
fn field_lane_get_mbt(f : SplitField, idx : Int) -> String {
  match f.mbt_ty {
    "Double" => "@Objc2Runtime.lane_f64(\{idx})"
    "Bool" => "@Objc2Runtime.lane_bool(\{idx})"
    "Int32" => "@Objc2Runtime.lane_i32(\{idx})"
    _ => "@Objc2Runtime.lane_i64(\{idx})"
  }
}

///|
fn emit_mbt_tuple_body(
  call_expr : String,
  split : SplitStruct,
) -> String {
  let parts : Array[String] = ["objc2_v0"]
  let mut k = 1
  while k < split.fields.length() {
    parts.push(field_lane_get_mbt(split.fields[k], k))
    k = k + 1
  }
  "  let objc2_v0 = \{call_expr}\n  \{split_build(split, parts)}\n"
}

///|
/// Struct return read from `_pack` + lanes, then the struct outs (later
/// lanes): `((f0, …), out0, …)`.
fn emit_mbt_tuple_ret_with_outs(
  call_expr : String,
  split : SplitStruct,
  out_exprs : Array[String],
) -> String {
  let parts : Array[String] = ["objc2_v0"]
  let mut k = 1
  while k < split.fields.length() {
    parts.push(field_lane_get_mbt(split.fields[k], k))
    k = k + 1
  }
  "  let objc2_v0 = \{call_expr}\n  let objc2_ret = \{split_build(split, parts)}\n  (objc2_ret, \{join_comma(out_exprs)})\n"
}

///|
fn emit_struct_c_helpers(split : SplitStruct) -> String {
  let ty = split_pack_ty(split)
  let send = "objc2_send_struct_\{split.type_name}"
  let send_void = "objc2_send_void_struct_\{split.type_name}"
  let buf = StringBuilder()
  buf.write_string("static \{ty} \{send}(void *obj, const char *sel) {\n")
  buf.write_string("  OBJC2_TRY\n")
  buf.write_string("  typedef \{ty} (*Send)(void *, void *);\n")
  buf.write_string(
    "  return ((Send)objc_msgSend)(objc2_unwrap(obj), sel_registerName(sel));\n",
  )
  buf.write_string("  OBJC2_END_CATCH_ZERO(\{ty})\n")
  buf.write_string("}\n\n")
  let params : Array[String] = ["void *obj", "const char *sel"]
  let assigns = StringBuilder()
  for f in split.fields {
    params.push("\{f.c_ty} \{f.name}")
    assigns.write_string("  s.\{f.access} = \{f.to_c}\{f.name};\n")
  }
  buf.write_string("static void \{send_void}(\{join_comma(params)}) {\n")
  buf.write_string("  \{ty} s;\n")
  buf.write_string(assigns.to_string())
  buf.write_string("  OBJC2_TRY\n")
  buf.write_string("  typedef void (*Send)(void *, void *, \{ty});\n")
  buf.write_string(
    "  ((Send)objc_msgSend)(objc2_unwrap(obj), sel_registerName(sel), s);\n",
  )
  buf.write_string("  OBJC2_END_CATCH_VOID\n")
  buf.write_string("}\n")
  buf.to_string()
}

///|
fn emit_c_struct_get(
  class_name : String,
  meth : MethodIr,
  split : SplitStruct,
) -> String {
  let base = c_symbol(class_name, meth.selector)
  let sel = c_string_literal(meth.selector)
  let send = "objc2_send_struct_\{split.type_name}"
  let ty = split_pack_ty(split)
  let buf = StringBuilder()
  let mut i = 0
  for f in split.fields {
    if i > 0 {
      buf.write_string("\n")
    }
    buf.write_string("MOONBIT_FFI_EXPORT\n")
    buf.write_string("\{f.c_ty} \{base}_\{f.name}(void *obj) {\n")
    buf.write_string("  return \{f.from_c}\{send}(obj, \{sel}).\{f.access};\n")
    buf.write_string("}\n")
    i = i + 1
  }
  if split.fields.length() >= 2 && split.fields.length() <= 16 {
    let f0 = split.fields[0]
    buf.write_string("\nMOONBIT_FFI_EXPORT\n")
    buf.write_string("\{field0_c_ret(f0)} \{base}_pack(void *obj) {\n")
    let mut k = 1
    while k < split.fields.length() {
      buf.write_string(field_lane_clear_c(split.fields[k], k))
      k = k + 1
    }
    buf.write_string("  \{ty} s = \{send}(obj, \{sel});\n")
    k = 1
    while k < split.fields.length() {
      let fk = split.fields[k]
      buf.write_string(field_lane_set_c(fk, k, "s.\{fk.access}"))
      k = k + 1
    }
    buf.write_string("  return \{field0_c_expr(f0, "s.\{f0.access}")};\n")
    buf.write_string("}\n")
  }
  buf.to_string()
}

///|
fn emit_c_struct_ret(
  class_name : String,
  meth : MethodIr,
  cls_suffix : Bool,
  split : SplitStruct,
  params : String,
  send_tys : Array[String],
  send_args : Array[String],
  pack_stmts : String,
  post? : String = "",
  stash? : String = "",
) -> String {
  let base = c_symbol_ex(class_name, meth.selector, cls_suffix)
  let ty = split_pack_ty(split)
  let invoke = "((Send)objc_msgSend)(\{join_comma(send_args)})"
  let buf = StringBuilder()
  let mut i = 0
  for f in split.fields {
    if i > 0 {
      buf.write_string("\n")
    }
    let zero = if f.c_ty == "double" { "0.0" } else { "0" }
    buf.write_string("MOONBIT_FFI_EXPORT\n")
    buf.write_string("\{f.c_ty} \{base}_\{f.name}(\{params}) {\n")
    buf.write_string(pack_stmts)
    buf.write_string("  OBJC2_TRY\n")
    buf.write_string("  typedef \{ty} (*Send)(\{join_comma(send_tys)});\n")
    buf.write_string("  return \{f.from_c}\{invoke}.\{f.access};\n")
    buf.write_string("  OBJC2_END_CATCH_RET(\{zero})\n")
    buf.write_string("}\n")
    i = i + 1
  }
  if split.fields.length() >= 2 && split.fields.length() <= 16 {
    let f0 = split.fields[0]
    buf.write_string("\nMOONBIT_FFI_EXPORT\n")
    buf.write_string("\{field0_c_ret(f0)} \{base}_pack(\{params}) {\n")
    buf.write_string(pack_stmts)
    let mut k = 1
    while k < split.fields.length() {
      buf.write_string(field_lane_clear_c(split.fields[k], k))
      k = k + 1
    }
    // Initial out values first, so an exception leaves defined lanes.
    buf.write_string(post)
    buf.write_string("  OBJC2_TRY\n")
    buf.write_string("  typedef \{ty} (*Send)(\{join_comma(send_tys)});\n")
    buf.write_string("  \{ty} s = \{invoke};\n")
    k = 1
    while k < split.fields.length() {
      let fk = split.fields[k]
      buf.write_string(field_lane_set_c(fk, k, "s.\{fk.access}"))
      k = k + 1
    }
    // Struct out-params, in the lanes after the return's fields.
    buf.write_string(post)
    buf.write_string(stash)
    buf.write_string("  return \{field0_c_expr(f0, "s.\{f0.access}")};\n")
    buf.write_string("  OBJC2_END_CATCH_RET(\{field0_c_zero(f0)})\n")
    buf.write_string("}\n")
  }
  buf.to_string()
}

///|
fn emit_mbt_struct_ret(
  class_name : String,
  meth : MethodIr,
  stub : String,
  meth_name : String,
  cls_suffix : Bool,
  split : SplitStruct,
  names : Map[String, Bool],
  config : TranslationConfig,
  used_meth : Map[String, Bool],
) -> Result[String, String] {
  let c_base = c_symbol_ex(class_name, meth.selector, cls_suffix)
  let stub_params : Array[String] = []
  let stub_borrows : Array[String] = []
  let meth_params : Array[String] = []
  let call_args : Array[String] = []
  let taken : Map[String, Bool] = Map([])
  if !meth.class_method {
    stub_params.push("obj : Object")
    stub_borrows.push("obj")
    meth_params.push("self : \{class_name}")
    call_args.push("self.as_object()")
    taken.set("obj", true)
    taken.set("self", true)
  }
  let pre = StringBuilder()
  let mut i = 0
  let mut last_sa = ""
  let sa_names : Map[Int, String] = Map([])
  let out_lanes = LaneAlloc::starting(split.fields.length())
  let out_tys : Array[String] = []
  let out_exprs : Array[String] = []
  // `id *` outs (`details:(NSArray **)`): `Out[T]`, filled after `_pack`.
  let id_post = StringBuilder()
  let mut out_idx = 0
  for a in meth.args {
    if is_id_out_arg(a) {
      let name = arg_ident_taken(a, i, taken)
      let in_var = "objc2_in_\{out_idx}"
      stub_params.push("\{name} : Object")
      stub_borrows.push(name)
      call_args.push(in_var)
      match named_objc_class(out_pointee_ty(a.ty), class_name, names, config.root_class_name()) {
        Some(c) => {
          let qc = config.qualify(c)
          meth_params.push("\{name} : @Objc2Runtime.Out[\{qc}]")
          pre.write_string(
            "  let \{in_var} = match \{name}.val {\n    Some(v) => v.as_object()\n    None => @Objc2Runtime.object_or_none(None)\n  }\n",
          )
          id_post.write_string(
            "  \{name}.val = \{qc}::adopt(@Objc2Runtime.take_out_id(\{out_idx}))\n",
          )
        }
        None => {
          meth_params.push("\{name} : @Objc2Runtime.Out[Object]")
          pre.write_string("  let \{in_var} = @Objc2Runtime.object_or_none(\{name}.val)\n")
          id_post.write_string(
            "  \{name}.val = @Objc2Runtime.adopt_object(@Objc2Runtime.take_out_id(\{out_idx}))\n",
          )
        }
      }
      out_idx = out_idx + 1
      i = i + 1
      continue
    }
    if struct_array_arg(meth.args, i, config) is Some(sa) {
      let base = arg_ident_taken(a, i, taken)
      sa_mbt_in(sa, base, stub_params, meth_params, call_args, pre)
      stub_borrows.push("\{base}_d")
      stub_borrows.push("\{base}_i")
      last_sa = base
      sa_names.set(i, base)
      i = i + 1
      continue
    }
    let guarded = group_count_arrays(meth.args, i, config)
    if guarded.length() != 0 {
      let cname = arg_ident_taken(a, i, taken)
      taken.remove(cname)
      match mbt_arg_type(a.ty) {
        Err(e) => return Err(e)
        Ok(t) =>
          pre.write_string(
            sa_group_guard(
              guarded.map(fn(k) {
                (sa_names.get(k).unwrap_or(""), sa_is_optional(meth.args, k, config))
              }),
              cname,
              unsigned_pub_ty(a.ty, t).unwrap_or(t),
            ),
          )
      }
    }
    if is_struct_array_count(meth.args, i, config) && !last_sa.is_empty() {
      let name = arg_ident_taken(a, i, taken)
      match mbt_arg_type(a.ty) {
        Err(e) => return Err(e)
        Ok(t) => {
          stub_params.push("\{name} : \{t}")
          call_args.push(sa_count_expr(last_sa, t))
        }
      }
      i = i + 1
      continue
    }
    match struct_ptr_arg(meth.args, i, config) {
      Some(spa) => {
        let base = arg_ident_taken(a, i, taken)
        sp_mbt_in(spa, base, stub_params, meth_params, call_args, pre)
        if sp_is_out(spa) {
          out_tys.push(sp_tuple_ty(spa))
          out_exprs.push(sp_mbt_lanes_expr(spa, out_lanes))
        }
        i = i + 1
        continue
      }
      None => ()
    }
    match type_split(a.ty, config) {
      Some(sp) => {
        let base = arg_ident_taken(a, i, taken)
        split_arg_mbt(sp, base, taken, Some(stub_params), meth_params, call_args)
      }
      None => {
        let name = arg_ident_taken(a, i, taken)
        let ffi_ty = match meth_arg_mbt_type(a.ty) {
          Err(e) => return Err(e)
          Ok(t) => t
        }
        // A nullable `id` crosses the stub as `Object` (nil sentinel from
        // `object_or_none`); the public parameter is `T?`.
        stub_params.push(
          "\{name} : \{if ffi_ty == "NullableObject" { "Object" } else { ffi_ty }}",
        )
        if is_borrowable(ffi_ty) {
          stub_borrows.push(name)
        }
        let class_arg = match named_objc_class(
          a.ty,
          class_name,
          names,
          config.root_class_name(),
        ) {
          None => None
          Some(c) => Some(config.qualify(c))
        }
        match class_arg {
          Some(c) =>
            if ffi_ty == "Object" {
              meth_params.push("\{name} : \{c}")
              call_args.push("\{name}.as_object()")
            } else if ffi_ty == "NullableObject" {
              meth_params.push("\{name} : \{c}?")
              call_args.push(trampoline_id_arg(name, ffi_ty, true))
            } else {
              let (p, c) = scalar_pub_arg(a.ty, name, ffi_ty)
              meth_params.push(p)
              call_args.push(c)
            }
          None =>
            if ffi_ty == "NullableObject" {
              meth_params.push("\{name} : Object?")
              call_args.push(trampoline_id_arg(name, ffi_ty, false))
            } else {
              match nullable_cf_public_ty(a.ty, ffi_ty) {
                Some(pt) => {
                  meth_params.push("\{name} : \{pt}")
                  pre.write_string(nullable_cf_unwrap_stmt(name, ffi_ty))
                  call_args.push("objc2_\{name}_raw")
                }
                None => {
                  let (p, c) = scalar_pub_arg(a.ty, name, ffi_ty)
                  meth_params.push(p)
                  call_args.push(c)
                }
              }
            }
        }
      }
    }
    i = i + 1
  }
  let pre = pre.to_string()
  if out_tys.length() != 0 &&
    (split.fields.length() < 2 || !out_lanes.fits()) {
    return Err("struct return with struct * out-params on \{class_name} \{meth.selector}: lanes")
  }
  let buf = StringBuilder()
  // With struct outs only the tuple form is published (per-field accessors
  // would drop the outs).
  let id_post = id_post.to_string()
  if !id_post.is_empty() && split.fields.length() < 2 {
    return Err("struct return with id * out-param on \{class_name} \{meth.selector}")
  }
  // The `(ret, outs)` body; `id *` outs are stored after it runs.
  let finish = fn(body : String) -> String {
    if id_post.is_empty() {
      body
    } else {
      "  let objc2_res = {\n\{body}  }\n\{id_post}  objc2_res\n"
    }
  }
  for f in (if out_tys.length() == 0 && id_post.is_empty() && split_has_field_accessors(split) { split.fields } else { [] }) {
    let field_meth = uniquify_ident("\{meth_name}_\{f.name}", used_meth)
    if stub_borrows.length() != 0 {
      buf.write_string("#borrow(\{join_comma(stub_borrows)})\n")
    }
    buf.write_string(
      "extern \"C\" fn \{stub}_\{f.name}(\{join_comma(stub_params)}) -> \{f.mbt_ty} = \"\{c_base}_\{f.name}\"\n",
    )
    buf.write_string("\n")
    buf.write_string(
      "pub fn \{class_name}::\{field_meth}(\{join_comma(meth_params)}) -> \{field_pub_ty(f)} {\n",
    )
    buf.write_string(pre)
    buf.write_string(
      "  \{field_from_ffi(f, "\{stub}_\{f.name}(\{join_comma(call_args)})")}\n",
    )
    buf.write_string("}\n\n")
  }
  if split.fields.length() >= 2 && split.fields.length() <= 16 {
    let f0 = split.fields[0]
    if stub_borrows.length() != 0 {
      buf.write_string("#borrow(\{join_comma(stub_borrows)})\n")
    }
    buf.write_string(
      "extern \"C\" fn \{stub}_pack(\{join_comma(stub_params)}) -> \{f0.mbt_ty} = \"\{c_base}_pack\"\n\n",
    )
    if out_tys.length() == 0 {
      buf.write_string(
        "pub fn \{class_name}::\{meth_name}(\{join_comma(meth_params)}) -> \{split_tuple_mbt_type(split)} {\n",
      )
      buf.write_string(pre)
      buf.write_string(
        finish(emit_mbt_tuple_body("\{stub}_pack(\{join_comma(call_args)})", split)),
      )
    } else {
      // `-glyphRangeForCharacterRange:actualCharacterRange:` → (ret, out…).
      buf.write_string(
        "pub fn \{class_name}::\{meth_name}(\{join_comma(meth_params)}) -> (\{split_tuple_mbt_type(split)}, \{join_comma(out_tys)}) {\n",
      )
      buf.write_string(pre)
      buf.write_string(
        finish(
          emit_mbt_tuple_ret_with_outs(
            "\{stub}_pack(\{join_comma(call_args)})",
            split,
            out_exprs,
          ),
        ),
      )
    }
    buf.write_string("}\n")
  }
  Ok(buf.to_string())
}

///|
fn emit_c_struct_set(
  class_name : String,
  meth : MethodIr,
  split : SplitStruct,
) -> String {
  let sym = c_symbol(class_name, meth.selector)
  let sel = c_string_literal(meth.selector)
  let send_void = "objc2_send_void_struct_\{split.type_name}"
  let params : Array[String] = ["void *obj"]
  let args : Array[String] = ["obj", sel]
  for f in split.fields {
    params.push("\{f.c_ty} \{f.name}")
    args.push(f.name)
  }
  let buf = StringBuilder()
  buf.write_string("MOONBIT_FFI_EXPORT\n")
  buf.write_string("void \{sym}(\{join_comma(params)}) {\n")
  buf.write_string("  \{send_void}(\{join_comma(args)});\n")
  buf.write_string("}\n")
  buf.to_string()
}

///|
fn struct_kind_slot(encode : String) -> String? {
  match struct_split(encode, TranslationConfig::empty()) {
    None => None
    Some(sp) => struct_tramp_kind(sp)
  }
}

///|
fn struct_tramp_kind(split : SplitStruct) -> String? {
  if split_uses_simd(split) || split_has_converted_lanes(split) {
    return None
  }
  let n = split.fields.length()
  match split_uniform_c_ty(split) {
    None => None
    Some("double") =>
      match n {
        2 => Some("d2")
        3 => Some("d3")
        4 => Some("d4")
        6 => Some("d6")
        _ => None
      }
    Some("int64_t") =>
      match n {
        2 => Some("q2")
        3 => Some("q3")
        _ => None
      }
    Some(_) => None
  }
}

///|
fn emit_mbt_struct_tramp(
  class_name : String,
  meth : MethodIr,
  meth_name : String,
  split : SplitStruct,
  used_meth : Map[String, Bool],
) -> String? {
  let kind = match struct_tramp_kind(split) {
    None => return None
    Some(k) => k
  }
  let sel = "@Objc2Runtime.sel_register(b\"\{meth.selector}\")"
  let recv = "self.as_object()"
  if meth.args.length() == 0 {
    let field_fn = "@Objc2Runtime.msg_send_\{kind}_field"
    let tuple_fn = "@Objc2Runtime.msg_send_\{kind}_tuple"
    let buf = StringBuilder()
    let mut i = 0
    for f in (if split_has_field_accessors(split) { split.fields } else { [] }) {
      let field_meth = uniquify_ident("\{meth_name}_\{f.name}", used_meth)
      buf.write_string(
        "pub fn \{class_name}::\{field_meth}(self : \{class_name}) -> \{field_pub_ty(f)} {\n",
      )
      buf.write_string(
        "  \{field_from_ffi(f, "\{field_fn}(\{recv}, \{sel}, (\{i} : Int32))")}\n",
      )
      buf.write_string("}\n\n")
      i = i + 1
    }
    buf.write_string(
      "pub fn \{class_name}::\{meth_name}(self : \{class_name}) -> \{split_tuple_mbt_type(split)} {\n",
    )
    match split_needs_build(split) {
      false => buf.write_string("  \{tuple_fn}(\{recv}, \{sel})\n")
      true => {
        let binds = split.fields.mapi(fn(k, _) { "objc2_v\{k}" })
        buf.write_string(
          "  let (\{join_comma(binds)}) = \{tuple_fn}(\{recv}, \{sel})\n",
        )
        buf.write_string("  \{split_build(split, binds)}\n")
      }
    }
    buf.write_string("}\n")
    return Some(buf.to_string())
  }
  let args : Array[String] = [recv, sel]
  let params : Array[String] = ["self : \{class_name}"]
  let value = setter_value_name(meth)
  params.push("\{value} : \{split_value_ty(split)}")
  for e in split_field_exprs(split, value) {
    args.push(e)
  }
  let buf = StringBuilder()
  buf.write_string(
    "pub fn \{class_name}::\{meth_name}(\{join_comma(params)}) -> Unit {\n",
  )
  buf.write_string(
    "  @Objc2Runtime.msg_send_void_\{kind}(\{join_comma(args)})\n",
  )
  buf.write_string("}\n")
  Some(buf.to_string())
}

///|
/// Public parameter name of a struct setter (`setFrame:(NSRect)frame` →
/// `frame`); `value` when the header has none.
fn setter_value_name(meth : MethodIr) -> String {
  let n = arg_ident(meth.args[0], 0)
  if n == "self" || n.has_prefix("a0") { "value" } else { n }
}

///|
fn emit_mbt_struct_get(
  class_name : String,
  stub : String,
  meth_name : String,
  c_base : String,
  split : SplitStruct,
  used_meth : Map[String, Bool],
) -> String {
  let buf = StringBuilder()
  for f in (if split_has_field_accessors(split) || split.fields.length() < 2 { split.fields } else { [] }) {
    let field_meth = uniquify_ident("\{meth_name}_\{f.name}", used_meth)
    buf.write_string("#borrow(obj)\n")
    buf.write_string(
      "extern \"C\" fn \{stub}_\{f.name}(obj : Object) -> \{f.mbt_ty} = \"\{c_base}_\{f.name}\"\n",
    )
    buf.write_string("\n")
    buf.write_string(
      "pub fn \{class_name}::\{field_meth}(self : \{class_name}) -> \{field_pub_ty(f)} {\n",
    )
    buf.write_string("  \{field_from_ffi(f, "\{stub}_\{f.name}(self.as_object())")}\n")
    buf.write_string("}\n\n")
  }
  if split.fields.length() >= 2 && split.fields.length() <= 16 {
    let f0 = split.fields[0]
    buf.write_string("#borrow(obj)\n")
    buf.write_string(
      "extern \"C\" fn \{stub}_pack(obj : Object) -> \{f0.mbt_ty} = \"\{c_base}_pack\"\n\n",
    )
    buf.write_string(
      "pub fn \{class_name}::\{meth_name}(self : \{class_name}) -> \{split_tuple_mbt_type(split)} {\n",
    )
    buf.write_string(emit_mbt_tuple_body("\{stub}_pack(self.as_object())", split))
    buf.write_string("}\n")
  }
  buf.to_string()
}

///|
fn emit_mbt_struct_set(
  class_name : String,
  stub : String,
  meth_name : String,
  cname : String,
  split : SplitStruct,
  value? : String = "value",
) -> String {
  let stub_params : Array[String] = ["obj : Object"]
  let meth_params : Array[String] = ["self : \{class_name}"]
  let call_args : Array[String] = ["self.as_object()"]
  for f in split.fields {
    stub_params.push("\{f.name} : \{f.mbt_ty}")
  }
  meth_params.push("\{value} : \{split_value_ty(split)}")
  for e in split_field_exprs(split, value) {
    call_args.push(e)
  }
  let buf = StringBuilder()
  buf.write_string("#borrow(obj)\n")
  buf.write_string(
    "extern \"C\" fn \{stub}(\{join_comma(stub_params)}) -> Unit = \"\{cname}\"\n",
  )
  buf.write_string("\n")
  buf.write_string(
    "pub fn \{class_name}::\{meth_name}(\{join_comma(meth_params)}) -> Unit {\n",
  )
  buf.write_string("  \{stub}(\{join_comma(call_args)})\n")
  buf.write_string("}\n")
  buf.to_string()
}
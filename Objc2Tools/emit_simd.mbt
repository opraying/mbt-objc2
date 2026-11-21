///|
/// SIMD / matrix types have empty or incomplete `@encode` (`""`, `{?=}`,
/// `{?=[4]}`). Detect them from clang spelling (`simd_float3`) and pack
/// the Apple vector/matrix type in C. MoonBit sees flattened Doubles
/// (float / `_Float16` lanes) or Int32 (int lanes). `simd_half*` and
/// `simd_packed_float*` pack the Apple type; `MTLPackedFloat3` is three
/// floats (union encode is ignored). See TRANSLATOR.md.

///|
fn type_split(ty : TypeIr, config : TranslationConfig) -> SplitStruct? {
  let k = encode_key(ty.encode)
  if k.has_prefix("^") || k.has_prefix("[") {
    return None
  }
  match simd_split(ty.spelling) {
    Some(sp) => Some(sp)
    None =>
      if k.has_prefix("{") && k.contains("\t") {
        match record_split(k, ty.spelling) {
          Some(sp) => Some(sp)
          None => typed_struct_split(ty, config)
        }
      } else {
        match struct_split(ty.encode, config) {
          // Anonymous typedefs (`typedef struct {…} CFRange`) take their
          // typedef name, so they map to a named MoonBit struct.
          Some(sp) => {
            let sp = if sp.type_name.has_prefix("anon") &&
              anon_struct_typedef(last_c_ident(ty.spelling)) {
              { ..sp, type_name: last_c_ident(ty.spelling) }
            } else {
              sp
            }
            Some(
              if active_struct_tails.val.length() > 0 && k.has_prefix("{") {
                type_struct_fields(sp, k)
              } else {
                sp
              },
            )
          }
          None => None
        }
      }
  }
}

///|
fn simd_split(spelling : String) -> SplitStruct? {
  if spelling.contains("*") || spelling.contains("[") {
    return None
  }
  let name = last_c_ident(spelling)
  match name {
    "simd_float2" | "vector_float2" => Some(simd_vec("simd_float2", 2, "float"))
    "simd_float3" | "vector_float3" => Some(simd_vec("simd_float3", 3, "float"))
    "simd_float4" | "vector_float4" => Some(simd_vec("simd_float4", 4, "float"))
    "simd_float8" | "vector_float8" => Some(simd_vec("simd_float8", 8, "float"))
    "simd_float16" | "vector_float16" =>
      Some(simd_vec("simd_float16", 16, "float"))
    "simd_double2" | "vector_double2" =>
      Some(simd_vec("simd_double2", 2, "double"))
    "simd_double3" | "vector_double3" =>
      Some(simd_vec("simd_double3", 3, "double"))
    "simd_double4" | "vector_double4" =>
      Some(simd_vec("simd_double4", 4, "double"))
    "simd_double8" | "vector_double8" =>
      Some(simd_vec("simd_double8", 8, "double"))
    "simd_char2" | "vector_char2" => Some(simd_vec("simd_char2", 2, "char"))
    "simd_char3" | "vector_char3" => Some(simd_vec("simd_char3", 3, "char"))
    "simd_char4" | "vector_char4" => Some(simd_vec("simd_char4", 4, "char"))
    "simd_char8" | "vector_char8" => Some(simd_vec("simd_char8", 8, "char"))
    "simd_char16" | "vector_char16" =>
      Some(simd_vec("simd_char16", 16, "char"))
    "simd_uchar2" | "vector_uchar2" =>
      Some(simd_vec("simd_uchar2", 2, "uchar"))
    "simd_uchar3" | "vector_uchar3" =>
      Some(simd_vec("simd_uchar3", 3, "uchar"))
    "simd_uchar4" | "vector_uchar4" =>
      Some(simd_vec("simd_uchar4", 4, "uchar"))
    "simd_uchar8" | "vector_uchar8" =>
      Some(simd_vec("simd_uchar8", 8, "uchar"))
    "simd_uchar16" | "vector_uchar16" =>
      Some(simd_vec("simd_uchar16", 16, "uchar"))
    "simd_short2" | "vector_short2" =>
      Some(simd_vec("simd_short2", 2, "short"))
    "simd_short3" | "vector_short3" =>
      Some(simd_vec("simd_short3", 3, "short"))
    "simd_short4" | "vector_short4" =>
      Some(simd_vec("simd_short4", 4, "short"))
    "simd_short8" | "vector_short8" =>
      Some(simd_vec("simd_short8", 8, "short"))
    "simd_short16" | "vector_short16" =>
      Some(simd_vec("simd_short16", 16, "short"))
    "simd_ushort2" | "vector_ushort2" =>
      Some(simd_vec("simd_ushort2", 2, "ushort"))
    "simd_ushort3" | "vector_ushort3" =>
      Some(simd_vec("simd_ushort3", 3, "ushort"))
    "simd_ushort4" | "vector_ushort4" =>
      Some(simd_vec("simd_ushort4", 4, "ushort"))
    "simd_ushort8" | "vector_ushort8" =>
      Some(simd_vec("simd_ushort8", 8, "ushort"))
    "simd_ushort16" | "vector_ushort16" =>
      Some(simd_vec("simd_ushort16", 16, "ushort"))
    "simd_int2" | "vector_int2" => Some(simd_vec("simd_int2", 2, "int"))
    "simd_int3" | "vector_int3" => Some(simd_vec("simd_int3", 3, "int"))
    "simd_int4" | "vector_int4" | "MDLVoxelIndex" =>
      Some(simd_vec("simd_int4", 4, "int"))
    "simd_int8" | "vector_int8" => Some(simd_vec("simd_int8", 8, "int"))
    "simd_int16" | "vector_int16" => Some(simd_vec("simd_int16", 16, "int"))
    "simd_uint2" | "vector_uint2" => Some(simd_vec("simd_uint2", 2, "uint"))
    "simd_uint3" | "vector_uint3" => Some(simd_vec("simd_uint3", 3, "uint"))
    "simd_uint4" | "vector_uint4" => Some(simd_vec("simd_uint4", 4, "uint"))
    "simd_uint8" | "vector_uint8" => Some(simd_vec("simd_uint8", 8, "uint"))
    "simd_uint16" | "vector_uint16" =>
      Some(simd_vec("simd_uint16", 16, "uint"))
    "simd_long2" | "vector_long2" => Some(simd_vec("simd_long2", 2, "long"))
    "simd_long3" | "vector_long3" => Some(simd_vec("simd_long3", 3, "long"))
    "simd_long4" | "vector_long4" => Some(simd_vec("simd_long4", 4, "long"))
    "simd_long8" | "vector_long8" => Some(simd_vec("simd_long8", 8, "long"))
    "simd_ulong2" | "vector_ulong2" =>
      Some(simd_vec("simd_ulong2", 2, "ulong"))
    "simd_ulong3" | "vector_ulong3" =>
      Some(simd_vec("simd_ulong3", 3, "ulong"))
    "simd_ulong4" | "vector_ulong4" =>
      Some(simd_vec("simd_ulong4", 4, "ulong"))
    "simd_ulong8" | "vector_ulong8" =>
      Some(simd_vec("simd_ulong8", 8, "ulong"))
    "simd_half2" | "vector_half2" => Some(simd_vec("simd_half2", 2, "half"))
    "simd_half3" | "vector_half3" => Some(simd_vec("simd_half3", 3, "half"))
    "simd_half4" | "vector_half4" => Some(simd_vec("simd_half4", 4, "half"))
    "simd_half8" | "vector_half8" => Some(simd_vec("simd_half8", 8, "half"))
    "simd_half16" | "vector_half16" =>
      Some(simd_vec("simd_half16", 16, "half"))
    "simd_packed_float2" | "packed_float2" =>
      Some(simd_vec("simd_packed_float2", 2, "float"))
    "simd_packed_float4" | "packed_float4" =>
      Some(simd_vec("simd_packed_float4", 4, "float"))
    "simd_packed_half2" | "packed_half2" =>
      Some(simd_vec("simd_packed_half2", 2, "half"))
    "simd_packed_half4" | "packed_half4" =>
      Some(simd_vec("simd_packed_half4", 4, "half"))
    "MTLPackedFloat3" =>
      Some(
        {
          type_name: "MTLPackedFloat3",
          fields: float_fields(["x", "y", "z"]),
          pack_c_ty: None,
                record_decl: "",
        },
      )
    "GLKVector2" | "_GLKVector2" =>
      Some(
        {
          type_name: "GLKVector2",
          fields: float_fields(["x", "y"]),
          pack_c_ty: None,
                record_decl: "",
        },
      )
    "GLKVector3" | "_GLKVector3" =>
      Some(
        {
          type_name: "GLKVector3",
          fields: float_fields(["x", "y", "z"]),
          pack_c_ty: None,
                record_decl: "",
        },
      )
    "GLKVector4" | "_GLKVector4" =>
      Some(
        {
          type_name: "GLKVector4",
          fields: float_fields(["x", "y", "z", "w"]),
          pack_c_ty: None,
                record_decl: "",
        },
      )
    "GLKQuaternion" | "_GLKQuaternion" =>
      Some(
        {
          type_name: "GLKQuaternion",
          fields: float_fields(["x", "y", "z", "w"]),
          pack_c_ty: None,
                record_decl: "",
        },
      )
    "GLKMatrix2" | "_GLKMatrix2" =>
      Some(
        {
          type_name: "GLKMatrix2",
          fields: float_fields(numbered_fields(4, false)),
          pack_c_ty: None,
                record_decl: "",
        },
      )
    "GLKMatrix3" | "_GLKMatrix3" =>
      Some(
        {
          type_name: "GLKMatrix3",
          fields: float_fields(numbered_fields(9, false)),
          pack_c_ty: None,
                record_decl: "",
        },
      )
    "GLKMatrix4" | "_GLKMatrix4" =>
      Some(
        {
          type_name: "GLKMatrix4",
          fields: float_fields(numbered_fields(16, false)),
          pack_c_ty: None,
                record_decl: "",
        },
      )
    "simd_quatf" => Some(simd_quat("simd_quatf", "float"))
    "simd_quatd" => Some(simd_quat("simd_quatd", "double"))
    "simd_quath" => Some(simd_quat("simd_quath", "half"))
    "simd_float2x2" | "matrix_float2x2" =>
      Some(simd_mat("simd_float2x2", 2, 2, "float"))
    "simd_float2x3" | "matrix_float2x3" =>
      Some(simd_mat("simd_float2x3", 2, 3, "float"))
    "simd_float2x4" | "matrix_float2x4" =>
      Some(simd_mat("simd_float2x4", 2, 4, "float"))
    "simd_float3x2" | "matrix_float3x2" =>
      Some(simd_mat("simd_float3x2", 3, 2, "float"))
    "simd_float3x3" | "matrix_float3x3" =>
      Some(simd_mat("simd_float3x3", 3, 3, "float"))
    "simd_float3x4" | "matrix_float3x4" =>
      Some(simd_mat("simd_float3x4", 3, 4, "float"))
    "simd_float4x2" | "matrix_float4x2" =>
      Some(simd_mat("simd_float4x2", 4, 2, "float"))
    "simd_float4x3" | "matrix_float4x3" =>
      Some(simd_mat("simd_float4x3", 4, 3, "float"))
    "simd_float4x4" | "matrix_float4x4" =>
      Some(simd_mat("simd_float4x4", 4, 4, "float"))
    "simd_double2x2" | "matrix_double2x2" =>
      Some(simd_mat("simd_double2x2", 2, 2, "double"))
    "simd_double2x3" | "matrix_double2x3" =>
      Some(simd_mat("simd_double2x3", 2, 3, "double"))
    "simd_double2x4" | "matrix_double2x4" =>
      Some(simd_mat("simd_double2x4", 2, 4, "double"))
    "simd_double3x2" | "matrix_double3x2" =>
      Some(simd_mat("simd_double3x2", 3, 2, "double"))
    "simd_double3x3" | "matrix_double3x3" =>
      Some(simd_mat("simd_double3x3", 3, 3, "double"))
    "simd_double3x4" | "matrix_double3x4" =>
      Some(simd_mat("simd_double3x4", 3, 4, "double"))
    "simd_double4x2" | "matrix_double4x2" =>
      Some(simd_mat("simd_double4x2", 4, 2, "double"))
    "simd_double4x3" | "matrix_double4x3" =>
      Some(simd_mat("simd_double4x3", 4, 3, "double"))
    "simd_double4x4" | "matrix_double4x4" =>
      Some(simd_mat("simd_double4x4", 4, 4, "double"))
    "simd_half2x2" | "matrix_half2x2" =>
      Some(simd_mat("simd_half2x2", 2, 2, "half"))
    "simd_half2x3" | "matrix_half2x3" =>
      Some(simd_mat("simd_half2x3", 2, 3, "half"))
    "simd_half2x4" | "matrix_half2x4" =>
      Some(simd_mat("simd_half2x4", 2, 4, "half"))
    "simd_half3x2" | "matrix_half3x2" =>
      Some(simd_mat("simd_half3x2", 3, 2, "half"))
    "simd_half3x3" | "matrix_half3x3" =>
      Some(simd_mat("simd_half3x3", 3, 3, "half"))
    "simd_half3x4" | "matrix_half3x4" =>
      Some(simd_mat("simd_half3x4", 3, 4, "half"))
    "simd_half4x2" | "matrix_half4x2" =>
      Some(simd_mat("simd_half4x2", 4, 2, "half"))
    "simd_half4x3" | "matrix_half4x3" =>
      Some(simd_mat("simd_half4x3", 4, 3, "half"))
    "simd_half4x4" | "matrix_half4x4" =>
      Some(simd_mat("simd_half4x4", 4, 4, "half"))
    _ => None
  }
}

///|
fn last_c_ident(s : String) -> String {
  let chars = s.to_array()
  let mut end = chars.length()
  while end > 0 {
    if is_c_ident_char(chars[end - 1]) {
      break
    }
    end = end - 1
  }
  let mut start = end
  while start > 0 && is_c_ident_char(chars[start - 1]) {
    start = start - 1
  }
  if start >= end {
    ""
  } else {
    String::from_array(chars[start:end])
  }
}

///|
fn is_c_ident_char(c : Char) -> Bool {
  c == '_' || (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') ||
  (c >= 'a' && c <= 'z')
}

///|
fn simd_axis(i : Int) -> String {
  match i {
    0 => "x"
    1 => "y"
    2 => "z"
    _ => "w"
  }
}

///|
fn simd_lane_name(i : Int, n : Int) -> String {
  if n <= 4 {
    simd_axis(i)
  } else {
    match i {
      0 => "s0"
      1 => "s1"
      2 => "s2"
      3 => "s3"
      4 => "s4"
      5 => "s5"
      6 => "s6"
      7 => "s7"
      8 => "s8"
      9 => "s9"
      10 => "sa"
      11 => "sb"
      12 => "sc"
      13 => "sd"
      14 => "se"
      _ => "sf"
    }
  }
}

///|
fn simd_elem(elem : String) -> (String, String, String, String) {
  match elem {
    "float" => ("double", "Double", "(float)", "(double)")
    "half" => ("double", "Double", "(_Float16)", "(double)")
    "double" => ("double", "Double", "", "")
    "char" => ("int32_t", "Int32", "(char)", "(int32_t)")
    "uchar" => ("int32_t", "Int32", "(uint8_t)", "(int32_t)")
    "short" => ("int32_t", "Int32", "(int16_t)", "(int32_t)")
    "ushort" => ("int32_t", "Int32", "(uint16_t)", "(int32_t)")
    "long" => ("int64_t", "Int64", "", "")
    "ulong" => ("int64_t", "Int64", "(uint64_t)", "(int64_t)")
    "uint" => ("uint32_t", "Int32", "", "")
    _ => ("int32_t", "Int32", "", "")
  }
}

///|
fn simd_vec(c_ty : String, n : Int, elem : String) -> SplitStruct {
  let conv = simd_elem(elem)
  let fields : Array[SplitField] = []
  let mut i = 0
  while i < n {
    let lane = simd_lane_name(i, n)
    fields.push(
      {
        name: lane,
        c_ty: conv.0,
        mbt_ty: conv.1,
        access: lane,
        to_c: conv.2,
        from_c: conv.3,
        pub_ty: if elem == "ulong" { "UInt64" } else { "" },
      },
    )
    i = i + 1
  }
  { type_name: c_ty, fields, pack_c_ty: Some(c_ty), record_decl: "" }
}

///|
fn simd_quat(c_ty : String, elem : String) -> SplitStruct {
  let conv = simd_elem(elem)
  let fields : Array[SplitField] = []
  let mut i = 0
  while i < 4 {
    let axis = simd_axis(i)
    fields.push(
      {
        name: axis,
        c_ty: conv.0,
        mbt_ty: conv.1,
        access: "vector.\{axis}",
        to_c: conv.2,
        from_c: conv.3,
        pub_ty: if elem == "ulong" { "UInt64" } else { "" },
      },
    )
    i = i + 1
  }
  { type_name: c_ty, fields, pack_c_ty: Some(c_ty), record_decl: "" }
}

///|
fn simd_mat(c_ty : String, cols : Int, rows : Int, elem : String) -> SplitStruct {
  let conv = simd_elem(elem)
  let fields : Array[SplitField] = []
  let mut c = 0
  while c < cols {
    let mut r = 0
    while r < rows {
      let axis = simd_axis(r)
      let name = "c\{c}\{axis}"
      fields.push(
        {
          name,
          c_ty: conv.0,
          mbt_ty: conv.1,
          access: "columns[\{c}].\{axis}",
          to_c: conv.2,
          from_c: conv.3,
          pub_ty: if elem == "ulong" { "UInt64" } else { "" },
        },
      )
      r = r + 1
    }
    c = c + 1
  }
  { type_name: c_ty, fields, pack_c_ty: Some(c_ty), record_decl: "" }
}
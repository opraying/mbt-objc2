///|
/// Struct of SIMD fields whose `@encode` body is empty. clang_ir.c appends
/// `\t<type spelling>|<field>` per field (`{GKBox=}\tvector_float3|boxMin\t…`).
/// The C side declares the real layout (`objc2_rec_GKBox`) and passes it by
/// value, so the ABI (HVA in vector registers, or memory) is the compiler's.
/// Fixed arrays of vectors (`vector_float3 points[3]`) expand per element.
/// At most 16 scalar lanes.
fn record_split(encode : String, spelling : String) -> SplitStruct? {
  let parts = encode.split("\t").map(fn(v) { v.to_owned() }).collect()
  if parts.length() < 2 {
    return None
  }
  let head = parts[0]
  let eq = match head.find("=") {
    Some(i) => i
    None => return None
  }
  let raw_name = head[1:eq].to_owned()
  let name = if raw_name == "?" || raw_name.is_empty() {
    last_c_ident(spelling)
  } else {
    raw_name
  }
  if name.is_empty() {
    return None
  }
  let c_ty = "objc2_rec_\{name}"
  let fields : Array[SplitField] = []
  let decl = StringBuilder()
  decl.write_string("typedef struct {\n")
  for i in 1..<parts.length() {
    let p = parts[i]
    let bar = match p.rev_find("|") {
      Some(b) => b
      None => return None
    }
    let fty = p[:bar].trim(chars=" ").to_owned()
    let fname = p[bar + 1:].to_owned()
    // `vector_float3[3]` → base + count
    let (base, count) = match fty.find("[") {
      None => (fty, 0)
      Some(lb) => {
        let mut n = 0
        for c in fty[lb + 1:fty.length() - 1] {
          if c < '0' || c > '9' {
            return None
          }
          n = n * 10 + (c.to_int() - '0'.to_int())
        }
        (fty[:lb].trim(chars=" ").to_owned(), n)
      }
    }
    let sp = match simd_split(base) {
      Some(s) => s
      None => return None
    }
    // Declare members with the canonical `<simd/simd.h>` type: framework
    // aliases (`MDLVoxelIndex`) are not visible without the SDK header.
    let base = match sp.pack_c_ty {
      Some(t) => t
      None => return None
    }
    if count == 0 {
      decl.write_string("  \{base} \{fname};\n")
      for f in sp.fields {
        fields.push({
          ..f,
          name: "\{fname}_\{f.name}",
          access: "\{fname}.\{f.access}",
        })
      }
    } else {
      decl.write_string("  \{base} \{fname}[\{count}];\n")
      for j in 0..<count {
        for f in sp.fields {
          fields.push({
            ..f,
            name: "\{fname}\{j}_\{f.name}",
            access: "\{fname}[\{j}].\{f.access}",
          })
        }
      }
    }
  }
  if fields.length() == 0 || fields.length() > 16 {
    return None
  }
  decl.write_string("} \{c_ty};\n")
  Some({
    type_name: "rec_\{name}",
    fields,
    pack_c_ty: Some(c_ty),
    record_decl: decl.to_string(),
  })
}

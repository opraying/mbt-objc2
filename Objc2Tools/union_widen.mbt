///|
fn same_width_int(a : String, b : String) -> Bool {
  match (a, b) {
    ("q", "Q")
    | ("Q", "q")
    | ("l", "L")
    | ("L", "l")
    | ("i", "I")
    | ("I", "i") => true
    _ => false
  }
}

///|
/// `(?=QQ)` → `Q` wherever every union member is the same scalar letter.
fn collapse_scalar_unions(enc : String) -> String {
  let chars = enc.to_array()
  let out = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '(' {
      // find '=' and the matching ')' with no nesting inside
      let mut j = i + 1
      while j < chars.length() && chars[j] != '=' && chars[j] != ')' {
        j = j + 1
      }
      if j < chars.length() && chars[j] == '=' {
        let start = j + 1
        let mut k = start
        while k < chars.length() &&
              chars[k] != ')' &&
              chars[k] != '(' &&
              chars[k] != '{' {
          k = k + 1
        }
        if k < chars.length() && chars[k] == ')' && k > start {
          let c = chars[start]
          let mut same = "qQiIlLsScCdfB".contains_char(c)
          for m in start..<k {
            if chars[m] != c {
              same = false
            }
          }
          if same {
            out.write_char(c)
            i = k + 1
            continue
          }
        }
      }
    }
    out.write_char(chars[i])
    i = i + 1
  }
  out.to_string()
}

///|
/// Block encodes (`@?\tret\t<enc>\t<spelling>…[\t<ret spelling>]`) with identical encodings whose
/// `@` / `@?` parameter spellings differ: object parameters become `id`.
fn widen_block_encode(a : String, b : String) -> String? {
  let pa = a.split("\t").map(fn(v) { v.to_owned() }).collect()
  let pb = b.split("\t").map(fn(v) { v.to_owned() }).collect()
  if pa.length() != pb.length() ||
    pa.length() < 2 ||
    pa[0] != pb[0] ||
    pa[1] != pb[1] {
    return None
  }
  let out = [pa[0], pa[1]]
  let mut i = 2
  while i + 1 < pa.length() {
    let enc = pa[i]
    if enc != pb[i] {
      return None
    }
    out.push(enc)
    if pa[i + 1] == pb[i + 1] {
      out.push(pa[i + 1])
    } else if enc == "@" {
      out.push("id")
    } else if enc.has_prefix("@?") {
      out.push(pa[i + 1])
    } else {
      return None
    }
    i = i + 2
  }
  // Odd trailing segment: the Block's return spelling (`clang_ir.c`); kept
  // when both slices agree.
  if i == pa.length() - 1 {
    if pa[i] == pb[i] {
      out.push(pa[i])
    }
    i = i + 1
  }
  if i != pa.length() {
    return None
  }
  Some(out.join("\t"))
}

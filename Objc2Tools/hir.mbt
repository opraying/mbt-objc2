///|
/// Compact binary `HeaderIr` cache (`.hir`). Hot path does not use JSON.
///
/// Layout (little-endian):
///   magic "HIR4"
///   u32 n_classes | classes…
///   u32 n_functions | functions…
///   u32 n_constants | constants…
///   u32 n_docs | (key, text)…
/// String: u32 utf8_len, utf8 bytes
/// TypeIr: spelling, encode, nullability (empty = None)
/// Method: u8 class_method, selector, return TypeIr, u32 n_args, args…
/// Arg / Fn / Const: as in `ir.mbt`
#borrow(path)
extern "C" fn objc2_read_bytes_file(path : String) -> Bytes = "objc2_read_bytes_file"

///|
#borrow(path, contents)
extern "C" fn objc2_write_bytes_file(path : String, contents : Bytes) -> Int32 = "objc2_write_bytes_file"

///|
pub fn read_bytes_file(path : String) -> Bytes? {
  if !file_exists_nonempty(path) {
    return None
  }
  Some(objc2_read_bytes_file(path))
}

///|
pub fn write_bytes_file(
  path : String,
  contents : Bytes,
) -> Result[Unit, String] {
  if objc2_write_bytes_file(path, contents) != 0 {
    Err("write_bytes_file failed: \{path}")
  } else {
    Ok(())
  }
}

///|
struct HirBuf {
  bytes : Array[Byte]
}

///|
fn HirBuf::new() -> HirBuf {
  { bytes: [], }
}

///|
fn HirBuf::put_u8(self : HirBuf, v : Int32) -> Unit {
  self.bytes.push((v & 0xff).to_byte())
}

///|
fn HirBuf::put_u32(self : HirBuf, v : Int32) -> Unit {
  let x = v.reinterpret_as_uint()
  self.put_u8((x & 255U).reinterpret_as_int())
  self.put_u8(((x >> 8) & 255U).reinterpret_as_int())
  self.put_u8(((x >> 16) & 255U).reinterpret_as_int())
  self.put_u8(((x >> 24) & 255U).reinterpret_as_int())
}

///|
fn HirBuf::put_i64(self : HirBuf, v : Int64) -> Unit {
  let x = v.reinterpret_as_uint64()
  let mut i = 0
  while i < 8 {
    let shift = i * 8
    self.put_u8(((x >> shift) & 255UL).reinterpret_as_int64().to_int())
    i = i + 1
  }
}

///|
fn HirBuf::put_str(self : HirBuf, s : String) -> Unit {
  let b = @utf8.encode(s)
  self.put_u32(b.length())
  let mut i = 0
  while i < b.length() {
    self.put_u8(b[i].to_int())
    i = i + 1
  }
}

///|
fn HirBuf::put_type(self : HirBuf, ty : TypeIr) -> Unit {
  self.put_str(ty.spelling)
  self.put_str(ty.encode)
  match ty.nullability {
    None => self.put_str("")
    Some(n) => self.put_str(n)
  }
}

///|
fn HirBuf::put_arg(self : HirBuf, a : ArgIr) -> Unit {
  self.put_str(a.name)
  self.put_type(a.ty)
}

///|
fn HirBuf::put_method(self : HirBuf, m : MethodIr) -> Unit {
  self.put_u8(if m.class_method { 1 } else { 0 })
  self.put_str(m.selector)
  self.put_type(m.return_ty)
  self.put_u32(m.args.length())
  for a in m.args {
    self.put_arg(a)
  }
}

///|
fn HirBuf::put_class(self : HirBuf, c : ClassIr) -> Unit {
  self.put_str(c.name)
  match c.super_name {
    None => self.put_str("")
    Some(s) => self.put_str(s)
  }
  self.put_str(c.framework)
  self.put_u32(c.methods.length())
  for m in c.methods {
    self.put_method(m)
  }
}

///|
fn HirBuf::put_fn(self : HirBuf, f : FnIr) -> Unit {
  self.put_str(f.name)
  self.put_str(f.framework)
  self.put_type(f.return_ty)
  let flags = (if f.returns_retained { 1 } else { 0 }) |
    (if f.returns_not_retained { 2 } else { 0 })
  self.put_u8(flags)
  self.put_u32(f.args.length())
  for a in f.args {
    self.put_arg(a)
  }
}

///|
fn HirBuf::put_const(self : HirBuf, c : ConstIr) -> Unit {
  self.put_str(c.name)
  self.put_i64(c.value)
  self.put_str(c.framework)
  self.put_str(c.encode)
  self.put_str(c.group)
  self.put_u8(if c.options { 1 } else { 0 })
  self.put_str(c.text)
}

///|
pub fn HeaderIr::to_hir_bytes(self : HeaderIr) -> Bytes {
  let w = HirBuf::new()
  w.put_u8('H'.to_int())
  w.put_u8('I'.to_int())
  w.put_u8('R'.to_int())
  w.put_u8('4'.to_int())
  w.put_u32(self.classes.length())
  for c in self.classes {
    w.put_class(c)
  }
  w.put_u32(self.functions.length())
  for f in self.functions {
    w.put_fn(f)
  }
  w.put_u32(self.constants.length())
  for c in self.constants {
    w.put_const(c)
  }
  w.put_u32(self.docs.length())
  for k, v in self.docs {
    w.put_str(k)
    w.put_str(v)
  }
  Bytes::from_array(w.bytes[:])
}

///|
struct HirReader {
  data : Bytes
  mut i : Int32
}

///|
fn HirReader::u8(self : HirReader) -> Result[Int32, String] {
  if self.i + 1 > self.data.length() {
    return Err("hir truncated at \{self.i}")
  }
  let b = self.data[self.i].to_int()
  self.i = self.i + 1
  Ok(b)
}

///|
fn HirReader::u32(self : HirReader) -> Result[Int32, String] {
  if self.i + 4 > self.data.length() {
    return Err("hir truncated at \{self.i}")
  }
  let b0 = self.data[self.i].to_int()
  let b1 = self.data[self.i + 1].to_int()
  let b2 = self.data[self.i + 2].to_int()
  let b3 = self.data[self.i + 3].to_int()
  self.i = self.i + 4
  Ok(b0 | (b1 << 8) | (b2 << 16) | (b3 << 24))
}

///|
fn HirReader::i64(self : HirReader) -> Result[Int64, String] {
  if self.i + 8 > self.data.length() {
    return Err("hir truncated at \{self.i}")
  }
  let mut x : UInt64 = 0UL
  let mut k = 0
  while k < 8 {
    let b = self.data[self.i + k].to_int().reinterpret_as_uint().to_uint64()
    x = x | (b << (k * 8))
    k = k + 1
  }
  self.i = self.i + 8
  Ok(x.reinterpret_as_int64())
}

///|
fn HirReader::str(self : HirReader) -> Result[String, String] {
  match self.u32() {
    Err(e) => Err(e)
    Ok(n) => {
      if n < 0 || n > 50_000_000 {
        return Err("hir string length \{n}")
      }
      if self.i + n > self.data.length() {
        return Err("hir string truncated at \{self.i}")
      }
      let view = self.data[self.i:self.i + n]
      self.i = self.i + n
      Ok(@utf8.decode_lossy(view))
    }
  }
}

///|
fn HirReader::ty(self : HirReader) -> Result[TypeIr, String] {
  match self.str() {
    Err(e) => Err(e)
    Ok(spelling) =>
      match self.str() {
        Err(e) => Err(e)
        Ok(encode) =>
          match self.str() {
            Err(e) => Err(e)
            Ok(null_s) => {
              let nullability : String? = if null_s.is_empty() {
                None
              } else {
                Some(null_s)
              }
              Ok({ spelling, encode, nullability, })
            }
          }
      }
  }
}

///|
fn HirReader::arg(self : HirReader) -> Result[ArgIr, String] {
  match self.str() {
    Err(e) => Err(e)
    Ok(name) =>
      match self.ty() {
        Err(e) => Err(e)
        Ok(ty) => Ok({ name, ty, })
      }
  }
}

///|
fn HirReader::read_method(self : HirReader) -> Result[MethodIr, String] {
  match self.u8() {
    Err(e) => Err(e)
    Ok(cm) =>
      match self.str() {
        Err(e) => Err(e)
        Ok(selector) =>
          match self.ty() {
            Err(e) => Err(e)
            Ok(return_ty) =>
              match self.u32() {
                Err(e) => Err(e)
                Ok(n) => {
                  let args : Array[ArgIr] = []
                  let mut k = 0
                  while k < n {
                    match self.arg() {
                      Err(e) => return Err(e)
                      Ok(a) => args.push(a)
                    }
                    k = k + 1
                  }
                  Ok({ class_method: cm != 0, selector, return_ty, args, })
                }
              }
          }
      }
  }
}

///|
fn HirReader::class_(self : HirReader) -> Result[ClassIr, String] {
  match self.str() {
    Err(e) => Err(e)
    Ok(name) =>
      match self.str() {
        Err(e) => Err(e)
        Ok(super_s) =>
          match self.str() {
            Err(e) => Err(e)
            Ok(framework) =>
              match self.u32() {
                Err(e) => Err(e)
                Ok(n) => {
                  let methods : Array[MethodIr] = []
                  let mut k = 0
                  while k < n {
                    match self.read_method() {
                      Err(e) => return Err(e)
                      Ok(m) => methods.push(m)
                    }
                    k = k + 1
                  }
                  Ok({
                    name,
                    super_name: if super_s.is_empty() {
                      None
                    } else {
                      Some(super_s)
                    },
                    framework,
                    methods,
                  })
                }
              }
          }
      }
  }
}

///|
fn HirReader::fn_(self : HirReader) -> Result[FnIr, String] {
  match self.str() {
    Err(e) => Err(e)
    Ok(name) =>
      match self.str() {
        Err(e) => Err(e)
        Ok(framework) =>
          match self.ty() {
            Err(e) => Err(e)
            Ok(return_ty) =>
              match self.u8() {
                Err(e) => Err(e)
                Ok(flags) =>
                  match self.u32() {
                    Err(e) => Err(e)
                    Ok(n) => {
                      let args : Array[ArgIr] = []
                      let mut k = 0
                      while k < n {
                        match self.arg() {
                          Err(e) => return Err(e)
                          Ok(a) => args.push(a)
                        }
                        k = k + 1
                      }
                      Ok({
                        name,
                        framework,
                        return_ty,
                        args,
                        returns_retained: (flags & 1) != 0,
                        returns_not_retained: (flags & 2) != 0,
                      })
                    }
                  }
              }
          }
      }
  }
}

///|
fn HirReader::const_(self : HirReader) -> Result[ConstIr, String] {
  match self.str() {
    Err(e) => Err(e)
    Ok(name) =>
      match self.i64() {
        Err(e) => Err(e)
        Ok(value) =>
          match self.str() {
            Err(e) => Err(e)
            Ok(framework) =>
              match self.str() {
                Err(e) => Err(e)
                Ok(encode) =>
                  match self.str() {
                    Err(e) => Err(e)
                    Ok(group) =>
                      match self.u8() {
                        Err(e) => Err(e)
                        Ok(flag) =>
                          match self.str() {
                            Err(e) => Err(e)
                            Ok(text) =>
                              Ok({
                                name,
                                value,
                                framework,
                                encode,
                                group,
                                options: flag != 0,
                                text,
                              })
                          }
                      }
                  }
              }
          }
      }
  }
}

///|
pub fn HeaderIr::from_hir_bytes(data : Bytes) -> Result[HeaderIr, String] {
  let r : HirReader = { data, i: 0, }
  match r.u8() {
    Err(e) => return Err(e)
    Ok(b0) =>
      match r.u8() {
        Err(e) => return Err(e)
        Ok(b1) =>
          match r.u8() {
            Err(e) => return Err(e)
            Ok(b2) =>
              match r.u8() {
                Err(e) => return Err(e)
                Ok(b3) =>
                  if !(b0 == 'H'.to_int() &&
                    b1 == 'I'.to_int() &&
                    b2 == 'R'.to_int() &&
                    b3 == '4'.to_int()) {
                    return Err("bad hir magic")
                  }
              }
          }
      }
  }
  let classes : Array[ClassIr] = []
  match r.u32() {
    Err(e) => return Err(e)
    Ok(nc) => {
      let mut i = 0
      while i < nc {
        match r.class_() {
          Err(e) => return Err(e)
          Ok(c) => classes.push(c)
        }
        i = i + 1
      }
    }
  }
  let functions : Array[FnIr] = []
  match r.u32() {
    Err(e) => return Err(e)
    Ok(nf) => {
      let mut i = 0
      while i < nf {
        match r.fn_() {
          Err(e) => return Err(e)
          Ok(f) => functions.push(f)
        }
        i = i + 1
      }
    }
  }
  let constants : Array[ConstIr] = []
  match r.u32() {
    Err(e) => return Err(e)
    Ok(nk) => {
      let mut i = 0
      while i < nk {
        match r.const_() {
          Err(e) => return Err(e)
          Ok(c) => constants.push(c)
        }
        i = i + 1
      }
    }
  }
  let docs : Map[String, String] = Map([])
  match r.u32() {
    Err(e) => return Err(e)
    Ok(nd) => {
      let mut i = 0
      while i < nd {
        let k = match r.str() {
          Err(e) => return Err(e)
          Ok(s) => s
        }
        let v = match r.str() {
          Err(e) => return Err(e)
          Ok(s) => s
        }
        docs.set(k, v)
        i = i + 1
      }
    }
  }
  Ok({ classes, functions, constants, docs, })
}

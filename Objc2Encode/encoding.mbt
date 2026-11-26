///|
/// Apple `@encode` type encoding.
///
/// Round-trip subset: primitives, `*` (C string), `@` (object), `{Name=...}`
/// structs, `(Name=...)` unions, `^type` pointers and `[Ntype]` arrays. Grammar follows Apple's type encodings,
/// not the Objc2Encode crate.
#derive(Eq)
pub enum Encoding {
  Char
  Short
  Int
  Long
  LongLong
  UChar
  UShort
  UInt
  ULong
  ULongLong
  Float
  Double
  Bool
  Void
  CString
  Object
  Class
  Sel
  Array(UInt64, Encoding)
  Struct(String, Array[Encoding])
  Union(String, Array[Encoding])
  Pointer(Encoding)
}

///|
pub extend Encoding with Eq::{equal, not_equal}

///|
/// Parse a complete `@encode` string.
pub fn Encoding::parse(s : String) -> Result[Encoding, String] {
  let chars = s.to_array()
  match parse_one(chars, 0) {
    Err(err) => Err(err)
    Ok((enc, pos)) =>
      if pos == chars.length() {
        Ok(enc)
      } else {
        Err("remaining contents after parsing")
      }
  }
}

///|
/// Format as the `@encode` string Apple would produce for this subset.
pub fn Encoding::to_encode(self : Encoding) -> String {
  let buf = StringBuilder()
  write_encode(self, buf)
  buf.to_string()
}

///|
fn write_encode(enc : Encoding, buf : StringBuilder) -> Unit {
  match enc {
    Char => buf.write_char('c')
    Short => buf.write_char('s')
    Int => buf.write_char('i')
    Long => buf.write_char('l')
    LongLong => buf.write_char('q')
    UChar => buf.write_char('C')
    UShort => buf.write_char('S')
    UInt => buf.write_char('I')
    ULong => buf.write_char('L')
    ULongLong => buf.write_char('Q')
    Float => buf.write_char('f')
    Double => buf.write_char('d')
    Bool => buf.write_char('B')
    Void => buf.write_char('v')
    CString => buf.write_char('*')
    Object => buf.write_char('@')
    Class => buf.write_char('#')
    Sel => buf.write_char(':')
    Array(count, elem) => {
      buf.write_char('[')
      buf.write_string(count.to_string())
      write_encode(elem, buf)
      buf.write_char(']')
    }
    Struct(name, fields) => {
      buf.write_char('{')
      buf.write_string(name)
      buf.write_char('=')
      for field in fields {
        write_encode(field, buf)
      }
      buf.write_char('}')
    }
    Union(name, fields) => {
      buf.write_char('(')
      buf.write_string(name)
      buf.write_char('=')
      for field in fields {
        write_encode(field, buf)
      }
      buf.write_char(')')
    }
    Pointer(target) => {
      buf.write_char('^')
      write_encode(target, buf)
    }
  }
}

///|
fn parse_one(
  chars : Array[Char],
  pos : Int32,
) -> Result[(Encoding, Int32), String] {
  if pos >= chars.length() {
    return Err("unexpected end")
  }
  let next = pos + 1
  match chars[pos] {
    'c' => Ok((Char, next))
    's' => Ok((Short, next))
    'i' => Ok((Int, next))
    'l' => Ok((Long, next))
    'q' => Ok((LongLong, next))
    'C' => Ok((UChar, next))
    'S' => Ok((UShort, next))
    'I' => Ok((UInt, next))
    'L' => Ok((ULong, next))
    'Q' => Ok((ULongLong, next))
    'f' => Ok((Float, next))
    'd' => Ok((Double, next))
    'B' => Ok((Bool, next))
    'v' => Ok((Void, next))
    '*' => Ok((CString, next))
    '@' => Ok((Object, next))
    '#' => Ok((Class, next))
    ':' => Ok((Sel, next))
    '[' => parse_array(chars, next)
    '{' => parse_record(chars, next, '}')
    '(' => parse_record(chars, next, ')')
    '^' =>
      match parse_one(chars, next) {
        Ok((target, after)) => Ok((Pointer(target), after))
        Err(err) => Err(err)
      }
    c => Err("unknown encoding character \{c}")
  }
}

///|
fn parse_array(
  chars : Array[Char],
  pos : Int32,
) -> Result[(Encoding, Int32), String] {
  match parse_u64(chars, pos) {
    Err(err) => Err(err)
    Ok((count, after_count)) =>
      match parse_one(chars, after_count) {
        Err(err) => Err(err)
        Ok((elem, after_elem)) =>
          if after_elem >= chars.length() || chars[after_elem] != ']' {
            Err("expected array to be closed")
          } else {
            Ok((Array(count, elem), after_elem + 1))
          }
      }
  }
}

///|
fn parse_record(
  chars : Array[Char],
  pos : Int32,
  close : Char,
) -> Result[(Encoding, Int32), String] {
  let mut i = pos
  while i < chars.length() {
    let c = chars[i]
    if c == '=' || c == close {
      break
    }
    i = i + 1
  }
  if i >= chars.length() {
    return Err("expected struct to be closed")
  }
  let name = String::from_array(chars[pos:i])
  if !valid_struct_name(name) {
    return Err("got invalid identifier in struct")
  }
  if chars[i] != '=' {
    return Err("expected '=' after struct name")
  }
  i = i + 1
  let fields : Array[Encoding] = []
  while i < chars.length() {
    if chars[i] == close {
      let rec = if close == '}' {
        Struct(name, fields)
      } else {
        Union(name, fields)
      }
      return Ok((rec, i + 1))
    }
    match parse_one(chars, i) {
      Err(err) => return Err(err)
      Ok((field, next)) => {
        fields.push(field)
        i = next
      }
    }
  }
  Err("expected struct to be closed")
}

///|
fn parse_u64(
  chars : Array[Char],
  pos : Int32,
) -> Result[(UInt64, Int32), String] {
  if pos >= chars.length() || !chars[pos].is_ascii_digit() {
    return Err("expected integer")
  }
  let mut n : UInt64 = 0UL
  let mut i = pos
  while i < chars.length() && chars[i].is_ascii_digit() {
    let digit = (chars[i].to_int() - '0'.to_int()).to_uint64()
    if n > (18446744073709551615UL - digit) / 10UL {
      return Err("integer too large")
    }
    n = n * 10UL + digit
    i = i + 1
  }
  Ok((n, i))
}

///|
fn valid_struct_name(name : String) -> Bool {
  if name == "?" {
    true
  } else if name == "" {
    false
  } else {
    name.all(c => c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_')
  }
}

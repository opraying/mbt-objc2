///|
/// Typed enums and option sets beyond by-value arguments of the declaring
/// package (`TRANSLATOR.md` § Typed enums):
///
/// - cross-package option sets: `NS_OPTIONS` groups enter the `known` map
///   under `options:<Group>` (`own_emitted_classes`, and the `pub enum
///   <Group> {}` phantom scan of `generated_owned_classes`), so a dependency's
///   group reaches `config.external_class` and is spelled
///   `@Objc2Runtime.Bitflags[@Foundation.NSFoo]`;
/// - Block closure parameters whose spelling names an enum / options group;
/// - in/out scalar pointers (`Ref[T]`) to an enum / options group.

///|
let options_known_prefix : String = "options:"

///|
/// `known` / `external_class` key of an `NS_OPTIONS` group (distinct from
/// class and enum-newtype names, which share that map).
fn options_known_key(group : String) -> String {
  "\{options_known_prefix}\{group}"
}

///|
/// Option groups of dependency packages: spelling → qualified phantom type.
fn external_option_groups(config : TranslationConfig) -> Map[String, String] {
  let out : Map[String, String] = Map([])
  for k, pkg in config.external_class {
    if k.has_prefix(options_known_prefix) {
      let g = k[options_known_prefix.length():].to_owned()
      out.set(g, "@\{pkg}.\{g}")
    }
  }
  out
}

///|
/// Strip `const ` / `enum ` and a pointer's ` *` + nullability:
/// `CVAttachmentMode * _Nullable` → `CVAttachmentMode`.
fn pointee_spelling(spelling : String) -> String? {
  let mut s = spelling.trim().to_owned()
  for
    q in [
      "_Nullable", "_Nonnull", "_Null_unspecified", "__restrict", "restrict",
    ] {
    if s.has_suffix(q) {
      s = s[:s.length() - q.length()].trim().to_owned()
    }
  }
  if !s.has_suffix("*") {
    return None
  }
  s = s[:s.length() - 1].trim().to_owned()
  if s.contains("*") {
    return None
  }
  if s.has_prefix("const ") {
    s = s[6:].to_owned()
  }
  Some(s)
}

///|
/// A scalar typed as an enum newtype or option set.
priv enum TypedScalar {
  /// Qualified `CEnum` newtype.
  Enum(String)
  /// Qualified option group (`Bitflags[group]`).
  Options(String)
}

///|
fn TypedScalar::pub_ty(self : TypedScalar) -> String {
  match self {
    Enum(t) => t
    Options(g) => "@Objc2Runtime.Bitflags[\{g}]"
  }
}

///|
/// Enum / options type of an integer value whose C spelling is `spelling`
/// and `@encode` is `encode`.
fn typed_scalar_of(encode : String, spelling : String) -> TypedScalar? {
  let ffi = match encode_key(encode) {
    "q" | "Q" | "l" | "L" => "Int64"
    "i" | "I" | "s" | "S" => "Int32"
    _ => return None
  }
  let ty : TypeIr = { encode, spelling, nullability: None, }
  match options_type_name(ty) {
    Some(g) => Some(Options(g))
    None =>
      match enum_type_name(ty, ffi) {
        Some((t, _)) => Some(Enum(t))
        None => None
      }
  }
}

///|
/// `Int64` expression `raw` → the typed value.
fn TypedScalar::from_i64(self : TypedScalar, raw : String) -> String {
  match self {
    Enum(t) => "(@Objc2Runtime.enum_from_i64(\{raw}) : \{t})"
    Options(_) => "@Objc2Runtime.Bitflags::from_bits(\{raw})"
  }
}

///|
/// Typed value `v` → `Int64`.
fn TypedScalar::to_i64(self : TypedScalar, v : String) -> String {
  match self {
    Enum(_) => "@Objc2Runtime.enum_to_i64(\{v})"
    Options(_) => "\{v}.bits()"
  }
}

///|
/// Lane value of MoonBit type `lane` → `Int64` (unsigned lanes zero-extend).
fn lane_to_i64(v : String, lane : String) -> String {
  match lane {
    "UInt64" => "\{v}.reinterpret_as_int64()"
    "Int" => "\{v}.to_int64()"
    "UInt" => "\{v}.to_uint64().reinterpret_as_int64()"
    "UInt16" => "\{v}.to_int().to_int64()"
    _ => v
  }
}

///|
/// `Int64` → lane value of MoonBit type `lane`.
fn lane_from_i64(v : String, lane : String) -> String {
  match lane {
    "UInt64" => "(\{v}).reinterpret_as_uint64()"
    "Int" => "(\{v}).to_int()"
    "UInt" => "(\{v}).to_int().reinterpret_as_uint()"
    "UInt16" => "(\{v}).to_int().to_uint16()"
    _ => v
  }
}

///|
/// Block closure slot for an integer Block argument spelled with an enum /
/// options group. `slot` / `lane`: the builder lane and the MoonBit type
/// it hands over (`u64` lanes arrive as `Int64` except on the native
/// `UInt64` builders, see `block_closure_plan`).
fn typed_block_slot(ty : TypeIr) -> BlockSlot? {
  let (slot, lane) = match encode_key(ty.encode) {
    "q" | "l" => ("i64", "Int64")
    "Q" | "L" => ("u64", "Int64")
    "i" => ("i32", "Int")
    "I" => ("u32", "UInt")
    _ => return None
  }
  match typed_scalar_of(ty.encode, ty.spelling) {
    None => None
    Some(ts) =>
      Some({
        slot,
        pub_ty: ts.pub_ty(),
        conv: fn(v) { ts.from_i64(lane_to_i64(v, lane)) },
      })
  }
}

///|
/// `(public param, call arg, pre statements)` of an in/out scalar pointer
/// whose pointee is an enum / options group: `Ref[CVAttachmentMode]`. The
/// wrapper copies through a raw `Ref[lane]` around the `ref_<k>` helpers;
/// `None` when the pointee is a plain integer.
fn typed_inout_ref(
  ty : TypeIr,
  name : String,
  k : String,
  lane : String,
  opt : Bool,
) -> (String, String, String)? {
  if ty.encode.length() != 2 {
    return None
  }
  let pointee = match pointee_spelling(ty.spelling) {
    None => return None
    Some(s) => s
  }
  let ts = match typed_scalar_of(ty.encode[1:].to_owned(), pointee) {
    None => return None
    Some(t) => t
  }
  let t = ts.pub_ty()
  let raw = "objc2_\{name}_raw"
  let buf = "objc2_\{name}_buf"
  let to_lane = fn(v : String) { lane_from_i64(ts.to_i64(v), lane) }
  let back = fn(v : String) { ts.from_i64(lane_to_i64(v, lane)) }
  if opt {
    let pre = "  let \{raw} = \{name}.map(fn(r) { Ref(\{to_lane("r.val")}) })\n" +
      "  let \{buf} = @Objc2Runtime.ref_opt_\{k}_buf(\{raw})\n" +
      "  defer (match (\{name}, \{raw}) { (Some(r), Some(w)) => r.val = \{back("w.val")}; _ => () })\n" +
      "  defer @Objc2Runtime.ref_opt_\{k}_back(\{buf}, \{raw})\n"
    Some(("\{name} : Ref[\{t}]?", buf, pre))
  } else {
    let pre = "  let \{raw} = Ref(\{to_lane("\{name}.val")})\n" +
      "  let \{buf} = @Objc2Runtime.ref_\{k}_buf(\{raw})\n" +
      "  defer { \{name}.val = \{back("\{raw}.val")} }\n" +
      "  defer @Objc2Runtime.ref_\{k}_back(\{buf}, \{raw})\n"
    Some(("\{name} : Ref[\{t}]", buf, pre))
  }
}

///|
/// ObjC method shape that has a typed trampoline.
///
/// The variant is the contract. `encoding` is the canonical `@encode`
/// passed to `class_addMethod` for methods we declare ourselves.
/// `from_encoding` asks the same C matcher `class_addMethod` uses, so a
/// protocol's `v24@0:8@16` and a handwritten `v@:@` are one shape.
/// Tag numbers match `objc2_imp_tag` in `runtime.m`.
#derive(Eq)
pub(all) enum ImpSig {
  Void
  VoidId
  VoidIdId
  VoidIdIdId
  VoidIdI64
  VoidIdIdI64
  VoidIdIdIdI64
  VoidIdF64
  VoidRect
  VoidIdRect
  Bool
  BoolId
  BoolIdId
  Id
  IdZone
  IdId
  IdIdId
  IdIdI64
  IdIdIdI64
  I64
  I64Id
  I64IdI64
  F64IdI64
  VoidSize
  VoidIdSize
}

///|
pub extend ImpSig with Eq::{equal, not_equal}

///|
/// Human-readable shape (`"void(id, int)"`) for diagnostics.
pub fn ImpSig::label(self : ImpSig) -> String {
  match self {
    Void => "void"
    VoidId => "void(id)"
    VoidIdId => "void(id, id)"
    VoidIdIdId => "void(id, id, id)"
    VoidIdI64 => "void(id, int)"
    VoidIdIdI64 => "void(id, id, int)"
    VoidIdIdIdI64 => "void(id, id, id, int)"
    VoidIdF64 => "void(id, float)"
    VoidRect => "void(rect)"
    VoidIdRect => "void(id, rect)"
    Bool => "bool"
    BoolId => "bool(id)"
    BoolIdId => "bool(id, id)"
    Id => "id"
    IdZone => "id(zone)"
    IdId => "id(id)"
    IdIdId => "id(id, id)"
    IdIdI64 => "id(id, int)"
    IdIdIdI64 => "id(id, id, int)"
    I64 => "int"
    I64Id => "int(id)"
    I64IdI64 => "int(id, int)"
    F64IdI64 => "float(id, int)"
    VoidSize => "void(size)"
    VoidIdSize => "void(id, size)"
  }
}

///|
#borrow(types)
extern "C" fn objc2_encoding_sig(types : Bytes) -> Int32 = "objc2_encoding_sig"

///|
#borrow(proto, sel)
extern "C" fn objc2_protocol_instance_encoding(
  proto : Protocol,
  sel : Sel,
) -> Bytes = "objc2_protocol_instance_encoding"

///|
#borrow(symbol)
extern "C" fn objc2_cfstring_symbol(symbol : Bytes) -> NullableObject = "objc2_cfstring_symbol"

///|
fn sel_named(name : String) -> Sel {
  sel_register(cstring(name))
}

///|
fn encoding_text(types : Bytes) -> String {
  let buf = StringBuilder()
  for i in 0..<types.length() {
    match types[i].to_int().to_char() {
      Some(c) => buf.write_char(c)
      None => ()
    }
  }
  buf.to_string()
}

///|
/// Canonical `@encode` type string passed to `class_addMethod` for methods
/// declared from MoonBit (`v@:@` for `VoidId`).
pub fn ImpSig::encoding(self : ImpSig) -> Bytes {
  match self {
    Void => b"v@:"
    VoidId => b"v@:@"
    VoidIdId => b"v@:@@"
    VoidIdIdId => b"v@:@@@"
    VoidIdI64 => b"v@:@q"
    VoidIdIdI64 => b"v@:@@q"
    VoidIdIdIdI64 => b"v@:@@@q"
    VoidIdF64 => b"v@:@d"
    VoidRect => b"v@:dddd"
    VoidIdRect => b"v@:@dddd"
    Bool => b"B@:"
    BoolId => b"B@:@"
    BoolIdId => b"B@:@@"
    Id => b"@@:"
    IdZone => b"@@:^{_NSZone=}"
    IdId => b"@@:@"
    IdIdId => b"@@:@@"
    IdIdI64 => b"@@:@q"
    IdIdIdI64 => b"@@:@@q"
    I64 => b"q@:"
    I64Id => b"q@:@"
    I64IdI64 => b"q@:@q"
    F64IdI64 => b"d@:@q"
    VoidSize => b"v@:dd"
    VoidIdSize => b"v@:@dd"
  }
}

///|
/// Inverse of the C `objc2_imp_tag` numbering (`None` for an unknown tag).
pub fn ImpSig::from_tag(tag : Int32) -> ImpSig? {
  match tag {
    1 => Some(Void)
    2 => Some(VoidId)
    3 => Some(VoidIdId)
    4 => Some(VoidIdIdId)
    5 => Some(VoidIdI64)
    6 => Some(VoidIdIdI64)
    7 => Some(VoidIdIdIdI64)
    8 => Some(VoidIdF64)
    9 => Some(VoidRect)
    10 => Some(VoidIdRect)
    11 => Some(Bool)
    12 => Some(BoolId)
    13 => Some(BoolIdId)
    14 => Some(Id)
    15 => Some(IdZone)
    16 => Some(IdId)
    17 => Some(IdIdId)
    18 => Some(IdIdI64)
    19 => Some(IdIdIdI64)
    20 => Some(I64)
    21 => Some(I64Id)
    22 => Some(I64IdI64)
    23 => Some(F64IdI64)
    24 => Some(VoidSize)
    25 => Some(VoidIdSize)
    _ => None
  }
}

///|
/// Map an `@encode` (raw, with offsets, or already normalized) to the
/// trampoline that would actually be installed.
pub fn ImpSig::from_encoding(types : Bytes) -> ImpSig? {
  ImpSig::from_tag(objc2_encoding_sig(types))
}

///|
/// `class_addMethod` using `sig.encoding()`. `name` is a selector
/// (`"tick:"`), not an `@encode` string.
pub fn class_add_imp(cls : Class, name : String, sig : ImpSig) -> Bool {
  class_add_method(cls, sel_named(name), sig.encoding())
}

///|
/// Instance-method `@encode` from `protocol_getMethodDescription`
/// (required, then optional). `None` if the protocol has no such method.
pub fn protocol_instance_encoding(proto : Protocol, name : String) -> Bytes? {
  let types = objc2_protocol_instance_encoding(proto, sel_named(name))
  if types.length() == 0 {
    None
  } else {
    Some(types)
  }
}

///|
/// Exported `CFStringRef` data symbol (`kCFRunLoopCommonModes`, …).
/// The symbol's value is retained. Callers do not retype the string.
pub fn cfstring_symbol(symbol : String) -> Object? {
  adopt_object(objc2_cfstring_symbol(cstring(symbol)))
}

///|
struct SlotUnit {
  sel : Sel
  types : Bytes
  f : (Object) -> Unit
}

///|
struct SlotVoidId {
  sel : Sel
  types : Bytes
  f : (Object, Object?) -> Unit
}

///|
struct SlotVoidIdId {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Object?) -> Unit
}

///|
struct SlotVoidIdIdId {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Object?, Object?) -> Unit
}

///|
struct SlotVoidIdI64 {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Int64) -> Unit
}

///|
struct SlotVoidIdIdI64 {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Object?, Int64) -> Unit
}

///|
struct SlotVoidIdIdIdI64 {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Object?, Object?, Int64) -> Unit
}

///|
struct SlotVoidIdF64 {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Double) -> Unit
}

///|
struct SlotVoidRect {
  sel : Sel
  types : Bytes
  f : (Object, Double, Double, Double, Double) -> Unit
}

///|
struct SlotVoidIdRect {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Double, Double, Double, Double) -> Unit
}

///|
struct SlotBool {
  sel : Sel
  types : Bytes
  f : (Object) -> Bool
}

///|
struct SlotBoolId {
  sel : Sel
  types : Bytes
  f : (Object, Object?) -> Bool
}

///|
struct SlotBoolIdId {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Object?) -> Bool
}

///|
struct SlotId {
  sel : Sel
  types : Bytes
  f : (Object) -> Object?
}

///|
struct SlotIdId {
  sel : Sel
  types : Bytes
  f : (Object, Object?) -> Object?
}

///|
struct SlotIdIdId {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Object?) -> Object?
}

///|
struct SlotIdIdI64 {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Int64) -> Object?
}

///|
struct SlotIdIdIdI64 {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Object?, Int64) -> Object?
}

///|
struct SlotI64 {
  sel : Sel
  types : Bytes
  f : (Object) -> Int64
}

///|
struct SlotI64Id {
  sel : Sel
  types : Bytes
  f : (Object, Object?) -> Int64
}

///|
struct SlotI64IdI64 {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Int64) -> Int64
}

///|
struct SlotF64IdI64 {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Int64) -> Double
}

///|
struct SlotVoidSize {
  sel : Sel
  types : Bytes
  f : (Object, Double, Double) -> Unit
}

///|
struct SlotVoidIdSize {
  sel : Sel
  types : Bytes
  f : (Object, Object?, Double, Double) -> Unit
}

///|
struct SlotInvocation {
  sel : Sel
  types : Bytes
  f : (Object, Invocation) -> Unit
}

///|
fn[T] snoc(items : Array[T], item : T) -> Array[T] {
  let out = []
  for it in items {
    out.push(it)
  }
  out.push(item)
  out
}

///|
/// Methods of one `define_class`, each tied to the trampoline its
/// MoonBit callback actually is. `install` registers them; `host` is the
/// per-instance dispatcher. Two `void_id` methods do not share a hand-written
/// `sel == ...` switch.
pub struct Methods {
  v0 : Array[SlotUnit]
  v_id : Array[SlotVoidId]
  v_id_id : Array[SlotVoidIdId]
  v_id_id_id : Array[SlotVoidIdIdId]
  v_id_i64 : Array[SlotVoidIdI64]
  v_id_id_i64 : Array[SlotVoidIdIdI64]
  v_id_id_id_i64 : Array[SlotVoidIdIdIdI64]
  v_id_f64 : Array[SlotVoidIdF64]
  v_rect : Array[SlotVoidRect]
  v_id_rect : Array[SlotVoidIdRect]
  b0 : Array[SlotBool]
  b_id : Array[SlotBoolId]
  b_id_id : Array[SlotBoolIdId]
  i0 : Array[SlotId]
  i_id : Array[SlotIdId]
  i_id_id : Array[SlotIdIdId]
  i_id_i64 : Array[SlotIdIdI64]
  i_id_id_i64 : Array[SlotIdIdIdI64]
  n0 : Array[SlotI64]
  n_id : Array[SlotI64Id]
  n_id_i64 : Array[SlotI64IdI64]
  d_id_i64 : Array[SlotF64IdI64]
  v_size : Array[SlotVoidSize]
  v_id_size : Array[SlotVoidIdSize]
  inv : Array[SlotInvocation]
}

///|
/// Empty method table; add methods with the `add_*` builders, then install
/// it on a class and use `host()` as the per-instance dispatcher.
pub fn Methods::new() -> Methods {
  {
    v0: [],
    v_id: [],
    v_id_id: [],
    v_id_id_id: [],
    v_id_i64: [],
    v_id_id_i64: [],
    v_id_id_id_i64: [],
    v_id_f64: [],
    v_rect: [],
    v_id_rect: [],
    b0: [],
    b_id: [],
    b_id_id: [],
    i0: [],
    i_id: [],
    i_id_id: [],
    i_id_i64: [],
    i_id_id_i64: [],
    n0: [],
    n_id: [],
    n_id_i64: [],
    d_id_i64: [],
    v_size: [],
    v_id_size: [],
    inv: [],
  }
}

///|
/// Apple's encoding for `name` must normalize to `sig`. The raw encoding
/// (not a retyped canonical string) is what `class_addMethod` records.
pub fn Methods::protocol_types(
  self : Methods,
  proto : Protocol,
  name : String,
  sig : ImpSig,
) -> Result[Bytes, String] {
  ignore(self)
  match protocol_instance_encoding(proto, name) {
    None => Err("\{name} is not an instance method on this protocol")
    Some(types) =>
      match ImpSig::from_encoding(types) {
        None =>
          Err(
            "\{name} encoding \{encoding_text(types)} has no MoonBit trampoline",
          )
        Some(got) =>
          if got == sig {
            Ok(types)
          } else {
            Err(
              "\{name} is \{got.label()}, not \{sig.label()} (\{encoding_text(types)})",
            )
          }
      }
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void` IMP shape; `f` is `(Object) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void(
  self : Methods,
  name : String,
  f : (Object) -> Unit,
) -> Methods {
  {
    ..self,
    v0: snoc(self.v0, {
      sel: sel_named(name),
      types: ImpSig::Void.encoding(),
      f,
    }),
  }
}

///|
/// Like `add_void`, but the type encoding comes from `proto`'s
/// declaration of `name`. `Err` if `name` is not an instance method of
/// `proto` or its encoding is not the `void` shape.
pub fn Methods::add_protocol_void(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object) -> Unit,
) -> Result[Methods, String] {
  match self.protocol_types(proto, name, Void) {
    Err(e) => Err(e)
    Ok(types) =>
      Ok({ ..self, v0: snoc(self.v0, { sel: sel_named(name), types, f, }), })
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id` IMP shape; `f` is `(Object, Object?) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id(
  self : Methods,
  name : String,
  f : (Object, Object?) -> Unit,
) -> Methods {
  {
    ..self,
    v_id: snoc(self.v_id, {
      sel: sel_named(name),
      types: ImpSig::VoidId.encoding(),
      f,
    }),
  }
}

///|
/// Like `add_void_id`, but the type encoding comes from `proto`'s
/// declaration of `name`. `Err` if `name` is not an instance method of
/// `proto` or its encoding is not the `void_id` shape.
pub fn Methods::add_protocol_void_id(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?) -> Unit,
) -> Result[Methods, String] {
  match self.protocol_types(proto, name, VoidId) {
    Err(e) => Err(e)
    Ok(types) =>
      Ok({ ..self, v_id: snoc(self.v_id, { sel: sel_named(name), types, f, }), })
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id_id` IMP shape; `f` is `(Object, Object?, Object?) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id_id(
  self : Methods,
  name : String,
  f : (Object, Object?, Object?) -> Unit,
) -> Methods {
  {
    ..self,
    v_id_id: snoc(self.v_id_id, {
      sel: sel_named(name),
      types: ImpSig::VoidIdId.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id_id_id` IMP shape; `f` is `(Object, Object?, Object?, Object?) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id_id_id(
  self : Methods,
  name : String,
  f : (Object, Object?, Object?, Object?) -> Unit,
) -> Methods {
  {
    ..self,
    v_id_id_id: snoc(self.v_id_id_id, {
      sel: sel_named(name),
      types: ImpSig::VoidIdIdId.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id_i64` IMP shape; `f` is `(Object, Object?, Int64) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id_i64(
  self : Methods,
  name : String,
  f : (Object, Object?, Int64) -> Unit,
) -> Methods {
  {
    ..self,
    v_id_i64: snoc(self.v_id_i64, {
      sel: sel_named(name),
      types: ImpSig::VoidIdI64.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id_id_i64` IMP shape; `f` is `(Object, Object?, Object?, Int64) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id_id_i64(
  self : Methods,
  name : String,
  f : (Object, Object?, Object?, Int64) -> Unit,
) -> Methods {
  {
    ..self,
    v_id_id_i64: snoc(self.v_id_id_i64, {
      sel: sel_named(name),
      types: ImpSig::VoidIdIdI64.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id_id_id_i64` IMP shape; `f` is `(Object, Object?, Object?, Object?, Int64) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id_id_id_i64(
  self : Methods,
  name : String,
  f : (Object, Object?, Object?, Object?, Int64) -> Unit,
) -> Methods {
  {
    ..self,
    v_id_id_id_i64: snoc(self.v_id_id_id_i64, {
      sel: sel_named(name),
      types: ImpSig::VoidIdIdIdI64.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id_f64` IMP shape; `f` is `(Object, Object?, Double) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id_f64(
  self : Methods,
  name : String,
  f : (Object, Object?, Double) -> Unit,
) -> Methods {
  {
    ..self,
    v_id_f64: snoc(self.v_id_f64, {
      sel: sel_named(name),
      types: ImpSig::VoidIdF64.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_rect` IMP shape; `f` is `(Object, Double, Double, Double, Double) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_rect(
  self : Methods,
  name : String,
  f : (Object, Double, Double, Double, Double) -> Unit,
) -> Methods {
  {
    ..self,
    v_rect: snoc(self.v_rect, {
      sel: sel_named(name),
      types: ImpSig::VoidRect.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id_rect` IMP shape; `f` is `(Object, Object?, Double, Double, Double, Double) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id_rect(
  self : Methods,
  name : String,
  f : (Object, Object?, Double, Double, Double, Double) -> Unit,
) -> Methods {
  {
    ..self,
    v_id_rect: snoc(self.v_id_rect, {
      sel: sel_named(name),
      types: ImpSig::VoidIdRect.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `bool` IMP shape; `f` is `(Object) -> Bool` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_bool(
  self : Methods,
  name : String,
  f : (Object) -> Bool,
) -> Methods {
  {
    ..self,
    b0: snoc(self.b0, {
      sel: sel_named(name),
      types: ImpSig::Bool.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `bool_id` IMP shape; `f` is `(Object, Object?) -> Bool` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_bool_id(
  self : Methods,
  name : String,
  f : (Object, Object?) -> Bool,
) -> Methods {
  {
    ..self,
    b_id: snoc(self.b_id, {
      sel: sel_named(name),
      types: ImpSig::BoolId.encoding(),
      f,
    }),
  }
}

///|
/// Like `add_bool_id`, but the type encoding comes from `proto`'s
/// declaration of `name`. `Err` if `name` is not an instance method of
/// `proto` or its encoding is not the `bool_id` shape.
pub fn Methods::add_protocol_bool_id(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?) -> Bool,
) -> Result[Methods, String] {
  match self.protocol_types(proto, name, BoolId) {
    Err(e) => Err(e)
    Ok(types) =>
      Ok({ ..self, b_id: snoc(self.b_id, { sel: sel_named(name), types, f, }), })
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `bool_id_id` IMP shape; `f` is `(Object, Object?, Object?) -> Bool` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_bool_id_id(
  self : Methods,
  name : String,
  f : (Object, Object?, Object?) -> Bool,
) -> Methods {
  {
    ..self,
    b_id_id: snoc(self.b_id_id, {
      sel: sel_named(name),
      types: ImpSig::BoolIdId.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `id` IMP shape; `f` is `(Object) -> Object?` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_id(
  self : Methods,
  name : String,
  f : (Object) -> Object?,
) -> Methods {
  {
    ..self,
    i0: snoc(self.i0, { sel: sel_named(name), types: ImpSig::Id.encoding(), f, }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `id_zone` IMP shape; `f` is `(Object) -> Object?` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_id_zone(
  self : Methods,
  name : String,
  f : (Object) -> Object?,
) -> Methods {
  {
    ..self,
    i0: snoc(self.i0, {
      sel: sel_named(name),
      types: ImpSig::IdZone.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `id_id` IMP shape; `f` is `(Object, Object?) -> Object?` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_id_id(
  self : Methods,
  name : String,
  f : (Object, Object?) -> Object?,
) -> Methods {
  {
    ..self,
    i_id: snoc(self.i_id, {
      sel: sel_named(name),
      types: ImpSig::IdId.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `id_id_id` IMP shape; `f` is `(Object, Object?, Object?) -> Object?` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_id_id_id(
  self : Methods,
  name : String,
  f : (Object, Object?, Object?) -> Object?,
) -> Methods {
  {
    ..self,
    i_id_id: snoc(self.i_id_id, {
      sel: sel_named(name),
      types: ImpSig::IdIdId.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `id_id_i64` IMP shape; `f` is `(Object, Object?, Int64) -> Object?` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_id_id_i64(
  self : Methods,
  name : String,
  f : (Object, Object?, Int64) -> Object?,
) -> Methods {
  {
    ..self,
    i_id_i64: snoc(self.i_id_i64, {
      sel: sel_named(name),
      types: ImpSig::IdIdI64.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `id_id_id_i64` IMP shape; `f` is `(Object, Object?, Object?, Int64) -> Object?` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_id_id_id_i64(
  self : Methods,
  name : String,
  f : (Object, Object?, Object?, Int64) -> Object?,
) -> Methods {
  {
    ..self,
    i_id_id_i64: snoc(self.i_id_id_i64, {
      sel: sel_named(name),
      types: ImpSig::IdIdIdI64.encoding(),
      f,
    }),
  }
}

///|
/// Like `add_id_id_id_i64`, but the type encoding comes from `proto`'s
/// declaration of `name`. `Err` if `name` is not an instance method of
/// `proto` or its encoding is not the `id_id_id_i64` shape.
pub fn Methods::add_protocol_id_id_id_i64(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?, Object?, Int64) -> Object?,
) -> Result[Methods, String] {
  match self.protocol_types(proto, name, IdIdIdI64) {
    Err(e) => Err(e)
    Ok(types) =>
      Ok({
        ..self,
        i_id_id_i64: snoc(self.i_id_id_i64, { sel: sel_named(name), types, f, }),
      })
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `i64` IMP shape; `f` is `(Object) -> Int64` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_i64(
  self : Methods,
  name : String,
  f : (Object) -> Int64,
) -> Methods {
  {
    ..self,
    n0: snoc(self.n0, {
      sel: sel_named(name),
      types: ImpSig::I64.encoding(),
      f,
    }),
  }
}

///|
/// Like `add_i64`, but the type encoding comes from `proto`'s
/// declaration of `name`. `Err` if `name` is not an instance method of
/// `proto` or its encoding is not the `i64` shape.
pub fn Methods::add_protocol_i64(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object) -> Int64,
) -> Result[Methods, String] {
  match self.protocol_types(proto, name, I64) {
    Err(e) => Err(e)
    Ok(types) =>
      Ok({ ..self, n0: snoc(self.n0, { sel: sel_named(name), types, f, }), })
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `i64_id` IMP shape; `f` is `(Object, Object?) -> Int64` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_i64_id(
  self : Methods,
  name : String,
  f : (Object, Object?) -> Int64,
) -> Methods {
  {
    ..self,
    n_id: snoc(self.n_id, {
      sel: sel_named(name),
      types: ImpSig::I64Id.encoding(),
      f,
    }),
  }
}

///|
/// Like `add_i64_id`, but the type encoding comes from `proto`'s
/// declaration of `name`. `Err` if `name` is not an instance method of
/// `proto` or its encoding is not the `i64_id` shape.
pub fn Methods::add_protocol_i64_id(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?) -> Int64,
) -> Result[Methods, String] {
  match self.protocol_types(proto, name, I64Id) {
    Err(e) => Err(e)
    Ok(types) =>
      Ok({ ..self, n_id: snoc(self.n_id, { sel: sel_named(name), types, f, }), })
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `i64_id_i64` IMP shape; `f` is `(Object, Object?, Int64) -> Int64` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_i64_id_i64(
  self : Methods,
  name : String,
  f : (Object, Object?, Int64) -> Int64,
) -> Methods {
  {
    ..self,
    n_id_i64: snoc(self.n_id_i64, {
      sel: sel_named(name),
      types: ImpSig::I64IdI64.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_size` IMP shape; `f` is `(Object, Double, Double) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_size(
  self : Methods,
  name : String,
  f : (Object, Double, Double) -> Unit,
) -> Methods {
  {
    ..self,
    v_size: snoc(self.v_size, {
      sel: sel_named(name),
      types: ImpSig::VoidSize.encoding(),
      f,
    }),
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `void_id_size` IMP shape; `f` is `(Object, Object?, Double, Double) -> Unit` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_void_id_size(
  self : Methods,
  name : String,
  f : (Object, Object?, Double, Double) -> Unit,
) -> Methods {
  {
    ..self,
    v_id_size: snoc(self.v_id_size, {
      sel: sel_named(name),
      types: ImpSig::VoidIdSize.encoding(),
      f,
    }),
  }
}

///|
/// Like `add_void_id_size`, but the type encoding comes from `proto`'s
/// declaration of `name`. `Err` if `name` is not an instance method of
/// `proto` or its encoding is not the `void_id_size` shape.
pub fn Methods::add_protocol_void_id_size(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?, Double, Double) -> Unit,
) -> Result[Methods, String] {
  match self.protocol_types(proto, name, VoidIdSize) {
    Err(e) => Err(e)
    Ok(types) =>
      Ok({
        ..self,
        v_id_size: snoc(self.v_id_size, { sel: sel_named(name), types, f, }),
      })
  }
}

///|
/// Add instance method `name` (selector spelling, e.g. `"setTitle:"`) with
/// the `f64_id_i64` IMP shape; `f` is `(Object, Object?, Int64) -> Double` (receiver first). Returns the
/// extended table (builder style; `self` is unchanged).
pub fn Methods::add_f64_id_i64(
  self : Methods,
  name : String,
  f : (Object, Object?, Int64) -> Double,
) -> Methods {
  {
    ..self,
    d_id_i64: snoc(self.d_id_i64, {
      sel: sel_named(name),
      types: ImpSig::F64IdI64.encoding(),
      f,
    }),
  }
}

///|
/// `class_addMethod` for every registered selector. Call before
/// `register_class_pair`. `false` if any shape was rejected.
#inline(never)
pub fn Methods::install(self : Methods, cls : Class) -> Bool {
  bind_class_imps()
  let mut ok = true
  for s in self.v0 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id_id {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id_id_id {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id_i64 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id_id_i64 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id_id_id_i64 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id_f64 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_rect {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id_rect {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.b0 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.b_id {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.b_id_id {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.i0 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.i_id {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.i_id_id {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.i_id_i64 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.i_id_id_i64 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.n0 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.n_id {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.n_id_i64 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.d_id_i64 {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_size {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  for s in self.v_id_size {
    if !objc2_class_add_method(cls, s.sel, s.types) {
      ok = false
    }
  }
  if !self.inv.is_empty() {
    // One -forwardInvocation: (void_id IMP) routes every invocation method;
    // it may already exist on a reused class.
    ignore(
      class_add_method(
        cls,
        sel_named("forwardInvocation:"),
        ImpSig::VoidId.encoding(),
      ),
    )
    for s in self.inv {
      // `false` when a reused class already has it.
      ignore(objc2_class_add_forwarded(cls, s.sel, s.types))
    }
  }
  ok
}

///|
#inline(never)
fn push_slot_sig(out : Array[String], sel : Sel, types : Bytes) -> Unit {
  let name = encoding_text(sel.name())
  let enc = encoding_text(types)
  out.push("\{name}=\{enc}")
}

///|
/// Deterministic sorted fingerprint of every selector and `@encode` registered
/// in this method table (used by `ClassDecl::anonymous` to reuse one canonical
/// Objective-C class per exact method set).
#inline(never)
pub fn Methods::signature_key(self : Methods) -> String {
  let parts : Array[String] = []
  for s in self.v0 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id_id {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id_id_id {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id_i64 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id_id_i64 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id_id_id_i64 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id_f64 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_rect {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id_rect {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.b0 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.b_id {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.b_id_id {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.i0 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.i_id {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.i_id_id {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.i_id_i64 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.i_id_id_i64 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.n0 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.n_id {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.n_id_i64 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.d_id_i64 {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_size {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.v_id_size {
    push_slot_sig(parts, s.sel, s.types)
  }
  for s in self.inv {
    let name = encoding_text(s.sel.name())
    let enc = encoding_text(s.types)
    parts.push("inv:\{name}=\{enc}")
  }
  parts.sort()
  parts.join(";")
}

///|
#borrow(cls, sel, types)
extern "C" fn objc2_class_add_forwarded(
  cls : Class,
  sel : Sel,
  types : Bytes,
) -> Bool = "objc2_class_add_forwarded"

///|
/// Add instance method `name` of any shape: `types` is its full `@encode`
/// (`"v@:@@?"`, generated from the SDK), `f` gets the receiver and the
/// `Invocation` (typed argument getters, `set_return_*`). Installed with the
/// forwarding IMP plus one shared `-forwardInvocation:`; slower than the
/// fixed shapes (an `NSInvocation` per call), fine for delegate callbacks.
pub fn Methods::add_invocation(
  self : Methods,
  name : String,
  types : Bytes,
  f : (Object, Invocation) -> Unit,
) -> Methods {
  { ..self, inv: snoc(self.inv, { sel: sel_named(name), types, f, }), }
}

///|
fn find_invocation(
  items : Array[SlotInvocation],
  sel : Sel,
) -> ((Object, Invocation) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_unit(items : Array[SlotUnit], sel : Sel) -> ((Object) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id(
  items : Array[SlotVoidId],
  sel : Sel,
) -> ((Object, Object?) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id_id(
  items : Array[SlotVoidIdId],
  sel : Sel,
) -> ((Object, Object?, Object?) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id_id_id(
  items : Array[SlotVoidIdIdId],
  sel : Sel,
) -> ((Object, Object?, Object?, Object?) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id_i64(
  items : Array[SlotVoidIdI64],
  sel : Sel,
) -> ((Object, Object?, Int64) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id_id_i64(
  items : Array[SlotVoidIdIdI64],
  sel : Sel,
) -> ((Object, Object?, Object?, Int64) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id_id_id_i64(
  items : Array[SlotVoidIdIdIdI64],
  sel : Sel,
) -> ((Object, Object?, Object?, Object?, Int64) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id_f64(
  items : Array[SlotVoidIdF64],
  sel : Sel,
) -> ((Object, Object?, Double) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_rect(
  items : Array[SlotVoidRect],
  sel : Sel,
) -> ((Object, Double, Double, Double, Double) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id_rect(
  items : Array[SlotVoidIdRect],
  sel : Sel,
) -> ((Object, Object?, Double, Double, Double, Double) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_bool(items : Array[SlotBool], sel : Sel) -> ((Object) -> Bool)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_bool_id(
  items : Array[SlotBoolId],
  sel : Sel,
) -> ((Object, Object?) -> Bool)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_bool_id_id(
  items : Array[SlotBoolIdId],
  sel : Sel,
) -> ((Object, Object?, Object?) -> Bool)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_id(items : Array[SlotId], sel : Sel) -> ((Object) -> Object?)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_id_id(
  items : Array[SlotIdId],
  sel : Sel,
) -> ((Object, Object?) -> Object?)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_id_id_id(
  items : Array[SlotIdIdId],
  sel : Sel,
) -> ((Object, Object?, Object?) -> Object?)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_id_id_i64(
  items : Array[SlotIdIdI64],
  sel : Sel,
) -> ((Object, Object?, Int64) -> Object?)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_id_id_id_i64(
  items : Array[SlotIdIdIdI64],
  sel : Sel,
) -> ((Object, Object?, Object?, Int64) -> Object?)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_i64(items : Array[SlotI64], sel : Sel) -> ((Object) -> Int64)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_i64_id(
  items : Array[SlotI64Id],
  sel : Sel,
) -> ((Object, Object?) -> Int64)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_i64_id_i64(
  items : Array[SlotI64IdI64],
  sel : Sel,
) -> ((Object, Object?, Int64) -> Int64)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_f64_id_i64(
  items : Array[SlotF64IdI64],
  sel : Sel,
) -> ((Object, Object?, Int64) -> Double)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_size(
  items : Array[SlotVoidSize],
  sel : Sel,
) -> ((Object, Double, Double) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
fn find_void_id_size(
  items : Array[SlotVoidIdSize],
  sel : Sel,
) -> ((Object, Object?, Double, Double) -> Unit)? {
  for item in items {
    if item.sel == sel {
      return Some(item.f)
    }
  }
  None
}

///|
/// Per-instance `ClassHost`. Closures are the ones registered above;
/// the selector switch is not the caller's.
test "ImpSig tags follow the C trampoline matcher" {
  assert_true(ImpSig::from_encoding(b"v@:") == Some(Void))
  assert_true(ImpSig::from_encoding(b"v@:@") == Some(VoidId))
  assert_true(ImpSig::from_encoding(b"q24@0:8@16") == Some(I64Id))
  assert_true(ImpSig::from_encoding(b"v@:@{CGSize=dd}") == Some(VoidIdSize))
  assert_true(ImpSig::from_encoding(b"v@:{CGPoint=dd}") == Some(VoidSize))
  let proto = match protocol_get(b"NSObject") {
    Some(p) => p
    None => abort("NSObject protocol")
  }
  match protocol_instance_encoding(proto, "isEqual:") {
    None => abort("isEqual:")
    Some(enc) => assert_true(ImpSig::from_encoding(enc) == Some(BoolId))
  }
  match Methods::new().protocol_types(proto, "isEqual:", VoidId) {
    Err(_) => ()
    Ok(_) => abort("isEqual: is not void(id)")
  }
}

///|
/// Per-instance `ClassHost` that dispatches every registered selector to its
/// MoonBit handler (unregistered selectors fall back to the no-op defaults).
#inline(never)
pub fn Methods::host(self : Methods) -> ClassHost {
  self.methods_build_host(ClassHost::empty())
}

///|
#inline(never)
fn Methods::methods_build_host(self : Methods, empty : ClassHost) -> ClassHost {
  let v0 = self.v0
  let v_id = self.v_id
  let v_id_id = self.v_id_id
  let v_id_id_id = self.v_id_id_id
  let v_id_i64 = self.v_id_i64
  let v_id_id_i64 = self.v_id_id_i64
  let v_id_id_id_i64 = self.v_id_id_id_i64
  let v_id_f64 = self.v_id_f64
  let v_rect = self.v_rect
  let v_id_rect = self.v_id_rect
  let b0 = self.b0
  let b_id = self.b_id
  let b_id_id = self.b_id_id
  let i0 = self.i0
  let i_id = self.i_id
  let i_id_id = self.i_id_id
  let i_id_i64 = self.i_id_i64
  let i_id_id_i64 = self.i_id_id_i64
  let n0 = self.n0
  let n_id = self.n_id
  let n_id_i64 = self.n_id_i64
  let d_id_i64 = self.d_id_i64
  let v_size = self.v_size
  let v_id_size = self.v_id_size
  let inv = self.inv
  let handle_void_id = if v_id.is_empty() && inv.is_empty() {
    empty.handle_void_id
  } else {
    let forward_sel = sel_named("forwardInvocation:")
    fn(me, sel, arg) {
      match find_void_id(v_id, sel) {
        Some(f) => f(me, arg)
        None =>
          if sel == forward_sel && !inv.is_empty() {
            if arg is Some(obj) {
              let invocation = Invocation::from_object(obj)
              if find_invocation(inv, invocation.selector()) is Some(f) {
                f(me, invocation)
              }
            }
          }
      }
    }
  }
  {
    handle_void: empty.handle_void,
    handle_id: empty.handle_id,
    handle_bool: empty.handle_bool,
    handle_void_self: if v0.is_empty() {
      None
    } else {
      Some(fn(me, sel) { if find_unit(v0, sel) is Some(f) { f(me) } })
    },
    handle_void_id,
    handle_void_id_id: if v_id_id.is_empty() {
      empty.handle_void_id_id
    } else {
      fn(me, sel, a, b) {
        if find_void_id_id(v_id_id, sel) is Some(f) {
          f(me, a, b)
        }
      }
    },
    handle_void_id_id_id: if v_id_id_id.is_empty() {
      empty.handle_void_id_id_id
    } else {
      fn(me, sel, a, b, c) {
        if find_void_id_id_id(v_id_id_id, sel) is Some(f) {
          f(me, a, b, c)
        }
      }
    },
    handle_void_id_i64: if v_id_i64.is_empty() {
      empty.handle_void_id_i64
    } else {
      fn(me, sel, arg, x) {
        if find_void_id_i64(v_id_i64, sel) is Some(f) {
          f(me, arg, x)
        }
      }
    },
    handle_void_id_id_i64: if v_id_id_i64.is_empty() {
      empty.handle_void_id_id_i64
    } else {
      fn(me, sel, a, b, x) {
        if find_void_id_id_i64(v_id_id_i64, sel) is Some(f) {
          f(me, a, b, x)
        }
      }
    },
    handle_void_id_id_id_i64: if v_id_id_id_i64.is_empty() {
      empty.handle_void_id_id_id_i64
    } else {
      fn(me, sel, a, b, c, x) {
        if find_void_id_id_id_i64(v_id_id_id_i64, sel) is Some(f) {
          f(me, a, b, c, x)
        }
      }
    },
    handle_void_id_f64: if v_id_f64.is_empty() {
      empty.handle_void_id_f64
    } else {
      fn(me, sel, arg, x) {
        if find_void_id_f64(v_id_f64, sel) is Some(f) {
          f(me, arg, x)
        }
      }
    },
    handle_void_d4: if v_rect.is_empty() {
      empty.handle_void_d4
    } else {
      fn(me, sel, a, b, c, d) {
        if find_void_rect(v_rect, sel) is Some(f) {
          f(me, a, b, c, d)
        }
      }
    },
    handle_void_id_d4: if v_id_rect.is_empty() {
      empty.handle_void_id_d4
    } else {
      fn(me, sel, arg, a, b, c, d) {
        if find_void_id_rect(v_id_rect, sel) is Some(f) {
          f(me, arg, a, b, c, d)
        }
      }
    },
    handle_void_d2: if v_size.is_empty() {
      empty.handle_void_d2
    } else {
      fn(me, sel, a, b) {
        if find_void_size(v_size, sel) is Some(f) {
          f(me, a, b)
        }
      }
    },
    handle_void_id_d2: if v_id_size.is_empty() {
      empty.handle_void_id_d2
    } else {
      fn(me, sel, arg, a, b) {
        if find_void_id_size(v_id_size, sel) is Some(f) {
          f(me, arg, a, b)
        }
      }
    },
    handle_id_self: if i0.is_empty() {
      None
    } else {
      Some(fn(me, sel) {
        match find_id(i0, sel) {
          Some(f) => f(me)
          None => None
        }
      })
    },
    handle_id_id: if i_id.is_empty() {
      empty.handle_id_id
    } else {
      fn(me, sel, arg) {
        match find_id_id(i_id, sel) {
          Some(f) => f(me, arg)
          None => None
        }
      }
    },
    handle_id_id_id: if i_id_id.is_empty() {
      empty.handle_id_id_id
    } else {
      fn(me, sel, a, b) {
        match find_id_id_id(i_id_id, sel) {
          Some(f) => f(me, a, b)
          None => None
        }
      }
    },
    handle_id_id_i64: if i_id_i64.is_empty() {
      empty.handle_id_id_i64
    } else {
      fn(me, sel, arg, x) {
        match find_id_id_i64(i_id_i64, sel) {
          Some(f) => f(me, arg, x)
          None => None
        }
      }
    },
    handle_id_id_id_i64: if i_id_id_i64.is_empty() {
      empty.handle_id_id_id_i64
    } else {
      fn(me, sel, a, b, x) {
        match find_id_id_id_i64(i_id_id_i64, sel) {
          Some(f) => f(me, a, b, x)
          None => None
        }
      }
    },
    handle_bool_self: if b0.is_empty() {
      None
    } else {
      Some(fn(me, sel) {
        match find_bool(b0, sel) {
          Some(f) => f(me)
          None => false
        }
      })
    },
    handle_bool_id: if b_id.is_empty() {
      empty.handle_bool_id
    } else {
      fn(me, sel, arg) {
        match find_bool_id(b_id, sel) {
          Some(f) => f(me, arg)
          None => false
        }
      }
    },
    handle_bool_id_id: if b_id_id.is_empty() {
      empty.handle_bool_id_id
    } else {
      fn(me, sel, a, b) {
        match find_bool_id_id(b_id_id, sel) {
          Some(f) => f(me, a, b)
          None => false
        }
      }
    },
    handle_i64: if n0.is_empty() {
      empty.handle_i64
    } else {
      fn(me, sel) {
        match find_i64(n0, sel) {
          Some(f) => f(me)
          None => 0L
        }
      }
    },
    handle_i64_id: if n_id.is_empty() {
      empty.handle_i64_id
    } else {
      fn(me, sel, arg) {
        match find_i64_id(n_id, sel) {
          Some(f) => f(me, arg)
          None => 0L
        }
      }
    },
    handle_i64_id_i64: if n_id_i64.is_empty() {
      empty.handle_i64_id_i64
    } else {
      fn(me, sel, arg, x) {
        match find_i64_id_i64(n_id_i64, sel) {
          Some(f) => f(me, arg, x)
          None => 0L
        }
      }
    },
    handle_f64_id_i64: if d_id_i64.is_empty() {
      empty.handle_f64_id_i64
    } else {
      fn(me, sel, arg, x) {
        match find_f64_id_i64(d_id_i64, sel) {
          Some(f) => f(me, arg, x)
          None => 0.0
        }
      }
    },
  }
}

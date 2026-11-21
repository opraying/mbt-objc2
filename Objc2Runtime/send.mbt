///|
/// Extra typed sends. Generated facades call these instead of a
/// per-selector C stub when the ABI matches.

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_void_id(
  receiver : Object,
  sel : Sel,
  arg : Object,
) -> Unit = "objc2_msg_send_void_id"

///|
pub fn msg_send_void_id(receiver : Object, sel : Sel, arg : Object) -> Unit {
  objc2_msg_send_void_id(receiver, sel, arg)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_void_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
) -> Unit = "objc2_msg_send_void_id_id"

///|
pub fn msg_send_void_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
) -> Unit {
  objc2_msg_send_void_id_id(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_void_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
) -> Unit = "objc2_msg_send_void_id_id_id"

///|
pub fn msg_send_void_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
) -> Unit {
  objc2_msg_send_void_id_id_id(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_i64(
  receiver : Object,
  sel : Sel,
  x : Int64,
) -> Unit = "objc2_msg_send_void_i64"

///|
pub fn msg_send_void_i64(receiver : Object, sel : Sel, x : Int64) -> Unit {
  objc2_msg_send_void_i64(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_i32(
  receiver : Object,
  sel : Sel,
  x : Int32,
) -> Unit = "objc2_msg_send_void_i32"

///|
pub fn msg_send_void_i32(receiver : Object, sel : Sel, x : Int32) -> Unit {
  objc2_msg_send_void_i32(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_bool(
  receiver : Object,
  sel : Sel,
  x : Bool,
) -> Unit = "objc2_msg_send_void_bool"

///|
pub fn msg_send_void_bool(receiver : Object, sel : Sel, x : Bool) -> Unit {
  objc2_msg_send_void_bool(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i32_i32(
  receiver : Object,
  sel : Sel,
  x : Int32,
) -> Int32 = "objc2_msg_send_i32_i32"

///|
pub fn msg_send_i32_i32(receiver : Object, sel : Sel, x : Int32) -> Int32 {
  objc2_msg_send_i32_i32(receiver, sel, x)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_i32_id(
  receiver : Object,
  sel : Sel,
  arg : Object,
) -> Int32 = "objc2_msg_send_i32_id"

///|
pub fn msg_send_i32_id(receiver : Object, sel : Sel, arg : Object) -> Int32 {
  objc2_msg_send_i32_id(receiver, sel, arg)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_i64_id(
  receiver : Object,
  sel : Sel,
  arg : Object,
) -> Int64 = "objc2_msg_send_i64_id"

///|
pub fn msg_send_i64_id(receiver : Object, sel : Sel, arg : Object) -> Int64 {
  objc2_msg_send_i64_id(receiver, sel, arg)
}

///|
#borrow(receiver, sel, cls)
extern "C" fn objc2_msg_send_bool_cls(
  receiver : Object,
  sel : Sel,
  cls : Class,
) -> Bool = "objc2_msg_send_bool_cls"

///|
pub fn msg_send_bool_cls(receiver : Object, sel : Sel, cls : Class) -> Bool {
  objc2_msg_send_bool_cls(receiver, sel, cls)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_bool_sel(
  receiver : Object,
  sel : Sel,
  arg : Sel,
) -> Bool = "objc2_msg_send_bool_sel"

///|
pub fn msg_send_bool_sel(receiver : Object, sel : Sel, arg : Sel) -> Bool {
  objc2_msg_send_bool_sel(receiver, sel, arg)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_class(receiver : Object, sel : Sel) -> Class = "objc2_msg_send_class"

///|
pub fn msg_send_class(receiver : Object, sel : Sel) -> Class {
  objc2_msg_send_class(receiver, sel)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id"

///|
pub fn msg_send_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_class"

///|
pub fn msg_send_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_class(
  receiver : Class,
  sel : Sel,
  x : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_class"

///|
pub fn msg_send_id_i64_class(
  receiver : Class,
  sel : Sel,
  x : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_class(receiver, sel, x, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i32_class(receiver : Class, sel : Sel) -> Int32 = "objc2_msg_send_i32_class"

///|
pub fn msg_send_i32_class(receiver : Class, sel : Sel) -> Int32 {
  objc2_msg_send_i32_class(receiver, sel)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_class(receiver : Class, sel : Sel) -> Unit = "objc2_msg_send_void_class"

///|
pub fn msg_send_void_class(receiver : Class, sel : Sel) -> Unit {
  objc2_msg_send_void_class(receiver, sel)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_f64_id(
  receiver : Object,
  sel : Sel,
  arg : Object,
) -> Double = "objc2_msg_send_f64_id"

///|
pub fn msg_send_f64_id(receiver : Object, sel : Sel, arg : Object) -> Double {
  objc2_msg_send_f64_id(receiver, sel, arg)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_i64(
  receiver : Object,
  sel : Sel,
  x : Int64,
) -> Bool = "objc2_msg_send_bool_i64"

///|
pub fn msg_send_bool_i64(receiver : Object, sel : Sel, x : Int64) -> Bool {
  objc2_msg_send_bool_i64(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_f64(
  receiver : Object,
  sel : Sel,
  x : Double,
) -> Unit = "objc2_msg_send_void_f64"

///|
pub fn msg_send_void_f64(receiver : Object, sel : Sel, x : Double) -> Unit {
  objc2_msg_send_void_f64(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_f32(
  receiver : Object,
  sel : Sel,
  x : Double,
) -> Unit = "objc2_msg_send_void_f32"

///|
pub fn msg_send_void_f32(receiver : Object, sel : Sel, x : Double) -> Unit {
  objc2_msg_send_void_f32(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_class(receiver : Class, sel : Sel) -> Bool = "objc2_msg_send_bool_class"

///|
pub fn msg_send_bool_class(receiver : Class, sel : Sel) -> Bool {
  objc2_msg_send_bool_class(receiver, sel)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i64_class(receiver : Class, sel : Sel) -> Int64 = "objc2_msg_send_i64_class"

///|
pub fn msg_send_i64_class(receiver : Class, sel : Sel) -> Int64 {
  objc2_msg_send_i64_class(receiver, sel)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_cls_class(receiver : Class, sel : Sel) -> Class = "objc2_msg_send_cls_class"

///|
pub fn msg_send_cls_class(receiver : Class, sel : Sel) -> Class {
  objc2_msg_send_cls_class(receiver, sel)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_bool_sel_class(
  receiver : Class,
  sel : Sel,
  arg : Sel,
) -> Bool = "objc2_msg_send_bool_sel_class"

///|
pub fn msg_send_bool_sel_class(receiver : Class, sel : Sel, arg : Sel) -> Bool {
  objc2_msg_send_bool_sel_class(receiver, sel, arg)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_bool_id_class(
  receiver : Class,
  sel : Sel,
  arg : Object,
) -> Bool = "objc2_msg_send_bool_id_class"

///|
pub fn msg_send_bool_id_class(receiver : Class, sel : Sel, arg : Object) -> Bool {
  objc2_msg_send_bool_id_class(receiver, sel, arg)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_bool_cls_class(
  receiver : Class,
  sel : Sel,
  arg : Class,
) -> Bool = "objc2_msg_send_bool_cls_class"

///|
pub fn msg_send_bool_cls_class(receiver : Class, sel : Sel, arg : Class) -> Bool {
  objc2_msg_send_bool_cls_class(receiver, sel, arg)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_void_id_class(
  receiver : Class,
  sel : Sel,
  arg : Object,
) -> Unit = "objc2_msg_send_void_id_class"

///|
pub fn msg_send_void_id_class(receiver : Class, sel : Sel, arg : Object) -> Unit {
  objc2_msg_send_void_id_class(receiver, sel, arg)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_i64_class(
  receiver : Class,
  sel : Sel,
  x : Int64,
) -> Unit = "objc2_msg_send_void_i64_class"

///|
pub fn msg_send_void_i64_class(receiver : Class, sel : Sel, x : Int64) -> Unit {
  objc2_msg_send_void_i64_class(receiver, sel, x)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_void_cls_class(
  receiver : Class,
  sel : Sel,
  arg : Class,
) -> Unit = "objc2_msg_send_void_cls_class"

///|
pub fn msg_send_void_cls_class(receiver : Class, sel : Sel, arg : Class) -> Unit {
  objc2_msg_send_void_cls_class(receiver, sel, arg)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_void_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
) -> Unit = "objc2_msg_send_void_id_id_class"

///|
pub fn msg_send_void_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
) -> Unit {
  objc2_msg_send_void_id_id_class(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_void_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
) -> Unit = "objc2_msg_send_void_id_id_id_class"

///|
pub fn msg_send_void_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
) -> Unit {
  objc2_msg_send_void_id_id_id_class(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_void_id_sel_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Sel,
  c : Object,
) -> Unit = "objc2_msg_send_void_id_sel_id_class"

///|
pub fn msg_send_void_id_sel_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Sel,
  c : Object,
) -> Unit {
  objc2_msg_send_void_id_sel_id_class(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_id_sel_class(
  receiver : Class,
  sel : Sel,
  arg : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_sel_class"

///|
pub fn msg_send_id_sel_class(
  receiver : Class,
  sel : Sel,
  arg : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_sel_class(receiver, sel, arg, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  x : Int64,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_id_class"

///|
pub fn msg_send_id_id_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  x : Int64,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_id_class(receiver, sel, a, x, b, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  x : Int64,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_id"

///|
pub fn msg_send_id_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  x : Int64,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_id(receiver, sel, a, x, b, family))
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_void_id_i64(
  receiver : Object,
  sel : Sel,
  arg : Object,
  x : Int64,
) -> Unit = "objc2_msg_send_void_id_i64"

///|
pub fn msg_send_void_id_i64(
  receiver : Object,
  sel : Sel,
  arg : Object,
  x : Int64,
) -> Unit {
  objc2_msg_send_void_id_i64(receiver, sel, arg, x)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_void_id_i64_i64(
  receiver : Object,
  sel : Sel,
  arg : Object,
  a : Int64,
  b : Int64,
) -> Unit = "objc2_msg_send_void_id_i64_i64"

///|
pub fn msg_send_void_id_i64_i64(
  receiver : Object,
  sel : Sel,
  arg : Object,
  a : Int64,
  b : Int64,
) -> Unit {
  objc2_msg_send_void_id_i64_i64(receiver, sel, arg, a, b)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_bool_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
) -> Bool = "objc2_msg_send_bool_id_id"

///|
pub fn msg_send_bool_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
) -> Bool {
  objc2_msg_send_bool_id_id(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i64_i64(
  receiver : Object,
  sel : Sel,
  x : Int64,
) -> Int64 = "objc2_msg_send_i64_i64"

///|
pub fn msg_send_i64_i64(receiver : Object, sel : Sel, x : Int64) -> Int64 {
  objc2_msg_send_i64_i64(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
) -> Unit = "objc2_msg_send_void_i64_i64"

///|
pub fn msg_send_void_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
) -> Unit {
  objc2_msg_send_void_i64_i64(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
) -> Unit = "objc2_msg_send_void_i64_i64_i64"

///|
pub fn msg_send_void_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
) -> Unit {
  objc2_msg_send_void_i64_i64_i64(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_void_id_bool(
  receiver : Object,
  sel : Sel,
  arg : Object,
  x : Bool,
) -> Unit = "objc2_msg_send_void_id_bool"

///|
pub fn msg_send_void_id_bool(
  receiver : Object,
  sel : Sel,
  arg : Object,
  x : Bool,
) -> Unit {
  objc2_msg_send_void_id_bool(receiver, sel, arg, x)
}

///|
#borrow(receiver, sel, p)
extern "C" fn objc2_msg_send_void_ptr(
  receiver : Object,
  sel : Sel,
  p : Bytes,
) -> Unit = "objc2_msg_send_void_ptr"

///|
pub fn msg_send_void_ptr(receiver : Object, sel : Sel, p : Bytes) -> Unit {
  objc2_msg_send_void_ptr(receiver, sel, p)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_bool_class(
  receiver : Class,
  sel : Sel,
  x : Bool,
) -> Unit = "objc2_msg_send_void_bool_class"

///|
pub fn msg_send_void_bool_class(receiver : Class, sel : Sel, x : Bool) -> Unit {
  objc2_msg_send_void_bool_class(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f64_class(
  receiver : Class,
  sel : Sel,
  x : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f64_class"

///|
pub fn msg_send_id_f64_class(
  receiver : Class,
  sel : Sel,
  x : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f64_class(receiver, sel, x, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f32_class(
  receiver : Class,
  sel : Sel,
  x : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f32_class"

///|
pub fn msg_send_id_f32_class(
  receiver : Class,
  sel : Sel,
  x : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f32_class(receiver, sel, x, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_bool_class(
  receiver : Class,
  sel : Sel,
  x : Bool,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_bool_class"

///|
pub fn msg_send_id_bool_class(
  receiver : Class,
  sel : Sel,
  x : Bool,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_bool_class(receiver, sel, x, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_f64_class(receiver : Class, sel : Sel) -> Double = "objc2_msg_send_f64_class"

///|
pub fn msg_send_f64_class(receiver : Class, sel : Sel) -> Double {
  objc2_msg_send_f64_class(receiver, sel)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_f32_class(receiver : Class, sel : Sel) -> Double = "objc2_msg_send_f32_class"

///|
pub fn msg_send_f32_class(receiver : Class, sel : Sel) -> Double {
  objc2_msg_send_f32_class(receiver, sel)
}

///|
#borrow(receiver, sel, bytes)
extern "C" fn objc2_msg_send_bool_bytes_class(
  receiver : Class,
  sel : Sel,
  bytes : Bytes,
) -> Bool = "objc2_msg_send_bool_bytes_class"

///|
pub fn msg_send_bool_bytes_class(
  receiver : Class,
  sel : Sel,
  bytes : Bytes,
) -> Bool {
  objc2_msg_send_bool_bytes_class(receiver, sel, bytes)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d2_field(
  receiver : Object,
  sel : Sel,
  i : Int32,
) -> Double = "objc2_msg_send_d2_field"

///|
pub fn msg_send_d2_field(receiver : Object, sel : Sel, i : Int32) -> Double {
  objc2_msg_send_d2_field(receiver, sel, i)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d3_field(
  receiver : Object,
  sel : Sel,
  i : Int32,
) -> Double = "objc2_msg_send_d3_field"

///|
pub fn msg_send_d3_field(receiver : Object, sel : Sel, i : Int32) -> Double {
  objc2_msg_send_d3_field(receiver, sel, i)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d4_field(
  receiver : Object,
  sel : Sel,
  i : Int32,
) -> Double = "objc2_msg_send_d4_field"

///|
pub fn msg_send_d4_field(receiver : Object, sel : Sel, i : Int32) -> Double {
  objc2_msg_send_d4_field(receiver, sel, i)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d6_field(
  receiver : Object,
  sel : Sel,
  i : Int32,
) -> Double = "objc2_msg_send_d6_field"

///|
pub fn msg_send_d6_field(receiver : Object, sel : Sel, i : Int32) -> Double {
  objc2_msg_send_d6_field(receiver, sel, i)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_q2_field(
  receiver : Object,
  sel : Sel,
  i : Int32,
) -> Int64 = "objc2_msg_send_q2_field"

///|
pub fn msg_send_q2_field(receiver : Object, sel : Sel, i : Int32) -> Int64 {
  objc2_msg_send_q2_field(receiver, sel, i)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_q3_field(
  receiver : Object,
  sel : Sel,
  i : Int32,
) -> Int64 = "objc2_msg_send_q3_field"

///|
pub fn msg_send_q3_field(receiver : Object, sel : Sel, i : Int32) -> Int64 {
  objc2_msg_send_q3_field(receiver, sel, i)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d2_pack(receiver : Object, sel : Sel) -> Double = "objc2_msg_send_d2_pack"

///|
pub fn msg_send_d2_tuple(receiver : Object, sel : Sel) -> (Double, Double) {
  let f0 = objc2_msg_send_d2_pack(receiver, sel)
  (f0, lane_f64(1))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d3_pack(receiver : Object, sel : Sel) -> Double = "objc2_msg_send_d3_pack"

///|
pub fn msg_send_d3_tuple(
  receiver : Object,
  sel : Sel,
) -> (Double, Double, Double) {
  let f0 = objc2_msg_send_d3_pack(receiver, sel)
  (f0, lane_f64(1), lane_f64(2))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d4_pack(receiver : Object, sel : Sel) -> Double = "objc2_msg_send_d4_pack"

///|
pub fn msg_send_d4_tuple(
  receiver : Object,
  sel : Sel,
) -> (Double, Double, Double, Double) {
  let f0 = objc2_msg_send_d4_pack(receiver, sel)
  (f0, lane_f64(1), lane_f64(2), lane_f64(3))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d6_pack(receiver : Object, sel : Sel) -> Double = "objc2_msg_send_d6_pack"

///|
pub fn msg_send_d6_tuple(
  receiver : Object,
  sel : Sel,
) -> (Double, Double, Double, Double, Double, Double) {
  let f0 = objc2_msg_send_d6_pack(receiver, sel)
  (f0, lane_f64(1), lane_f64(2), lane_f64(3), lane_f64(4), lane_f64(5))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_q2_pack(receiver : Object, sel : Sel) -> Int64 = "objc2_msg_send_q2_pack"

///|
pub fn msg_send_q2_tuple(receiver : Object, sel : Sel) -> (Int64, Int64) {
  let f0 = objc2_msg_send_q2_pack(receiver, sel)
  (f0, lane_i64(1))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_q3_pack(receiver : Object, sel : Sel) -> Int64 = "objc2_msg_send_q3_pack"

///|
pub fn msg_send_q3_tuple(
  receiver : Object,
  sel : Sel,
) -> (Int64, Int64, Int64) {
  let f0 = objc2_msg_send_q3_pack(receiver, sel)
  (f0, lane_i64(1), lane_i64(2))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Unit = "objc2_msg_send_void_d2"

///|
pub fn msg_send_void_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Unit {
  objc2_msg_send_void_d2(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_d3(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
) -> Unit = "objc2_msg_send_void_d3"

///|
pub fn msg_send_void_d3(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
) -> Unit {
  objc2_msg_send_void_d3(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_d4(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Unit = "objc2_msg_send_void_d4"

///|
pub fn msg_send_void_d4(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Unit {
  objc2_msg_send_void_d4(receiver, sel, a, b, c, d)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_d6(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
  f : Double,
) -> Unit = "objc2_msg_send_void_d6"

///|
pub fn msg_send_void_d6(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
  f : Double,
) -> Unit {
  objc2_msg_send_void_d6(receiver, sel, a, b, c, d, e, f)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_q2(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
) -> Unit = "objc2_msg_send_void_q2"

///|
pub fn msg_send_void_q2(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
) -> Unit {
  objc2_msg_send_void_q2(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_q3(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
) -> Unit = "objc2_msg_send_void_q3"

///|
pub fn msg_send_void_q3(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
) -> Unit {
  objc2_msg_send_void_q3(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id"

///|
pub fn msg_send_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_id_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_class"

///|
pub fn msg_send_id_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, b, c)
extern "C" fn objc2_msg_send_id_i64_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_id_id_class"

///|
pub fn msg_send_id_i64_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_id_id_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_class"

///|
pub fn msg_send_id_id_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64"

///|
pub fn msg_send_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, b)
extern "C" fn objc2_msg_send_id_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_id_class"

///|
pub fn msg_send_id_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_id_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, b)
extern "C" fn objc2_msg_send_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_id"

///|
pub fn msg_send_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_id(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i32(
  receiver : Object,
  sel : Sel,
  a : Int32,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i32"

///|
pub fn msg_send_id_i32(
  receiver : Object,
  sel : Sel,
  a : Int32,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i32(receiver, sel, a, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i32_class(
  receiver : Class,
  sel : Sel,
  a : Int32,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i32_class"

///|
pub fn msg_send_id_i32_class(
  receiver : Class,
  sel : Sel,
  a : Int32,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i32_class(receiver, sel, a, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_i64_class"

///|
pub fn msg_send_id_i64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_i64_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_i64"

///|
pub fn msg_send_id_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_i64(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_i64_class"

///|
pub fn msg_send_id_id_id_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_i64_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f64_f64_class"

///|
pub fn msg_send_id_f64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f64_f64_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_bool(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_bool"

///|
pub fn msg_send_id_id_bool(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_bool(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f64_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f64_f64"

///|
pub fn msg_send_id_f64_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f64_f64(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f64"

///|
pub fn msg_send_id_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f64(receiver, sel, a, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f32(
  receiver : Object,
  sel : Sel,
  a : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f32"

///|
pub fn msg_send_id_f32(
  receiver : Object,
  sel : Sel,
  a : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f32(receiver, sel, a, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_sel(
  receiver : Object,
  sel : Sel,
  a : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_sel"

///|
pub fn msg_send_id_sel(
  receiver : Object,
  sel : Sel,
  a : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_sel(receiver, sel, a, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_sel_id(
  receiver : Object,
  sel : Sel,
  a : Sel,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_sel_id"

///|
pub fn msg_send_id_sel_id(
  receiver : Object,
  sel : Sel,
  a : Sel,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_sel_id(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_id_sel_id_id(
  receiver : Object,
  sel : Sel,
  a : Sel,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_sel_id_id"

///|
pub fn msg_send_id_sel_id_id(
  receiver : Object,
  sel : Sel,
  a : Sel,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_sel_id_id(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_sel(
  receiver : Object,
  sel : Sel,
  a : Sel,
) -> Unit = "objc2_msg_send_void_sel"

///|
pub fn msg_send_void_sel(
  receiver : Object,
  sel : Sel,
  a : Sel,
) -> Unit {
  objc2_msg_send_void_sel(receiver, sel, a)
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_bool_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
) -> Bool = "objc2_msg_send_bool_id_id_id"

///|
pub fn msg_send_bool_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
) -> Bool {
  objc2_msg_send_bool_id_id_id(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_i64"

///|
pub fn msg_send_id_id_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_i64(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a, b, c, d)
extern "C" fn objc2_msg_send_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_id"

///|
pub fn msg_send_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_id(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel, a, b, c, d)
extern "C" fn objc2_msg_send_void_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
) -> Unit = "objc2_msg_send_void_id_id_id_id"

///|
pub fn msg_send_void_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
) -> Unit {
  objc2_msg_send_void_id_id_id_id(receiver, sel, a, b, c, d)
}

///|
#borrow(receiver, sel, a, b, c, d, e)
extern "C" fn objc2_msg_send_id_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_id_id"

///|
pub fn msg_send_id_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_id_id(receiver, sel, a, b, c, d, e, family))
}

///|
#borrow(receiver, sel, a, b, c, d, e)
extern "C" fn objc2_msg_send_void_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
) -> Unit = "objc2_msg_send_void_id_id_id_id_id"

///|
pub fn msg_send_void_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
) -> Unit {
  objc2_msg_send_void_id_id_id_id_id(receiver, sel, a, b, c, d, e)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_f64_class"

///|
pub fn msg_send_id_i64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_f64_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_cls_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
) -> Class = "objc2_msg_send_cls_id_class"

///|
pub fn msg_send_cls_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
) -> Class {
  objc2_msg_send_cls_id_class(receiver, sel, a)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_i64"

///|
pub fn msg_send_id_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_i64(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_void_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
) -> Unit = "objc2_msg_send_void_id_id_i64"

///|
pub fn msg_send_void_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
) -> Unit {
  objc2_msg_send_void_id_id_i64(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, b)
extern "C" fn objc2_msg_send_bool_i32_id_class(
  receiver : Class,
  sel : Sel,
  a : Int32,
  b : Object,
) -> Bool = "objc2_msg_send_bool_i32_id_class"

///|
pub fn msg_send_bool_i32_id_class(
  receiver : Class,
  sel : Sel,
  a : Int32,
  b : Object,
) -> Bool {
  objc2_msg_send_bool_i32_id_class(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i32_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int32,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i32_class"

///|
pub fn msg_send_id_id_i32_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int32,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i32_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
) -> Int64 = "objc2_msg_send_i64_id_class"

///|
pub fn msg_send_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
) -> Int64 {
  objc2_msg_send_i64_id_class(receiver, sel, a)
}

///|
#borrow(receiver, sel, b)
extern "C" fn objc2_msg_send_void_i64_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
) -> Unit = "objc2_msg_send_void_i64_id"

///|
pub fn msg_send_void_i64_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
) -> Unit {
  objc2_msg_send_void_i64_id(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_i64_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
) -> Int64 = "objc2_msg_send_i64_id_id"

///|
pub fn msg_send_i64_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
) -> Int64 {
  objc2_msg_send_i64_id_id(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_sel(
  receiver : Object,
  sel : Sel,
) -> Sel = "objc2_msg_send_sel"

///|
pub fn msg_send_sel(
  receiver : Object,
  sel : Sel,
) -> Sel {
  objc2_msg_send_sel(receiver, sel)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_f64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_f64_class"

///|
pub fn msg_send_id_id_f64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_f64_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b, c, d)
extern "C" fn objc2_msg_send_id_id_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_id_class"

///|
pub fn msg_send_id_id_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_id_class(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_id_id_id_sel_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_sel_class"

///|
pub fn msg_send_id_id_id_sel_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_sel_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_id_i32(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int32,
) -> Unit = "objc2_msg_send_void_id_i32"

///|
pub fn msg_send_void_id_i32(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int32,
) -> Unit {
  objc2_msg_send_void_id_i32(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_f64_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
) -> Double = "objc2_msg_send_f64_id_class"

///|
pub fn msg_send_f64_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
) -> Double {
  objc2_msg_send_f64_id_class(receiver, sel, a)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_f64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_f64"

///|
pub fn msg_send_id_id_f64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_f64(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_void_id_id_bool(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Bool,
) -> Unit = "objc2_msg_send_void_id_id_bool"

///|
pub fn msg_send_void_id_id_bool(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Bool,
) -> Unit {
  objc2_msg_send_void_id_id_bool(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_bool_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
) -> Bool = "objc2_msg_send_bool_id_i64"

///|
pub fn msg_send_bool_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
) -> Bool {
  objc2_msg_send_bool_id_i64(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_bool_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Bool,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_bool_class"

///|
pub fn msg_send_id_id_bool_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Bool,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_bool_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, b)
extern "C" fn objc2_msg_send_id_i32_id_class(
  receiver : Class,
  sel : Sel,
  a : Int32,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i32_id_class"

///|
pub fn msg_send_id_i32_id_class(
  receiver : Class,
  sel : Sel,
  a : Int32,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i32_id_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_id_f64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Double,
) -> Unit = "objc2_msg_send_void_id_f64"

///|
pub fn msg_send_void_id_f64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Double,
) -> Unit {
  objc2_msg_send_void_id_f64(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f64_i64_class"

///|
pub fn msg_send_id_f64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f64_i64_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b, c, d, e, f)
extern "C" fn objc2_msg_send_id_id_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
  f : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_id_id_id"

///|
pub fn msg_send_id_id_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
  f : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_id_id_id(receiver, sel, a, b, c, d, e, f, family))
}

///|
#borrow(receiver, sel, b)
extern "C" fn objc2_msg_send_void_f64_id(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Object,
) -> Unit = "objc2_msg_send_void_f64_id"

///|
pub fn msg_send_void_f64_id(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Object,
) -> Unit {
  objc2_msg_send_void_f64_id(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_f64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
) -> Double = "objc2_msg_send_f64_i64"

///|
pub fn msg_send_f64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
) -> Double {
  objc2_msg_send_f64_i64(receiver, sel, a)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_f64_id_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
) -> Double = "objc2_msg_send_f64_id_i64_class"

///|
pub fn msg_send_f64_id_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
) -> Double {
  objc2_msg_send_f64_id_i64_class(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b, d)
extern "C" fn objc2_msg_send_id_id_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  d : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_i64_id"

///|
pub fn msg_send_id_id_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  d : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_i64_id(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_bool(
  receiver : Object,
  sel : Sel,
  a : Bool,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_bool"

///|
pub fn msg_send_id_bool(
  receiver : Object,
  sel : Sel,
  a : Bool,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_bool(receiver, sel, a, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_bool_id_bool(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
) -> Bool = "objc2_msg_send_bool_id_bool"

///|
pub fn msg_send_bool_id_bool(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
) -> Bool {
  objc2_msg_send_bool_id_bool(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_id_id_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_i64"

///|
pub fn msg_send_id_id_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_i64(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel, a, c)
extern "C" fn objc2_msg_send_void_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Object,
) -> Unit = "objc2_msg_send_void_id_i64_id"

///|
pub fn msg_send_void_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Object,
) -> Unit {
  objc2_msg_send_void_id_i64_id(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f64_f64_f64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f64_f64_f64_f64_class"

///|
pub fn msg_send_id_f64_f64_f64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f64_f64_f64_f64_class(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel, a, b, c, d, e, f)
extern "C" fn objc2_msg_send_void_id_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
  f : Object,
) -> Unit = "objc2_msg_send_void_id_id_id_id_id_id"

///|
pub fn msg_send_void_id_id_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
  f : Object,
) -> Unit {
  objc2_msg_send_void_id_id_id_id_id_id(receiver, sel, a, b, c, d, e, f)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id_bool(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Bool,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_bool"

///|
pub fn msg_send_id_id_id_bool(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Bool,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_bool(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a, c)
extern "C" fn objc2_msg_send_id_id_i32_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int32,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i32_id"

///|
pub fn msg_send_id_id_i32_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int32,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i32_id(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  d : Int64,
  e : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_i64_i64_i64"

///|
pub fn msg_send_id_id_i64_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  d : Int64,
  e : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_i64_i64_i64(receiver, sel, a, b, c, d, e, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_bool_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
) -> Bool = "objc2_msg_send_bool_id_id_i64"

///|
pub fn msg_send_bool_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
) -> Bool {
  objc2_msg_send_bool_id_id_i64(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, b)
extern "C" fn objc2_msg_send_void_bool_id(
  receiver : Object,
  sel : Sel,
  a : Bool,
  b : Object,
) -> Unit = "objc2_msg_send_void_bool_id"

///|
pub fn msg_send_void_bool_id(
  receiver : Object,
  sel : Sel,
  a : Bool,
  b : Object,
) -> Unit {
  objc2_msg_send_void_bool_id(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_cstr_i64_class(
  receiver : Class,
  sel : Sel,
  a : Bytes,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_cstr_i64_class"

///|
pub fn msg_send_id_cstr_i64_class(
  receiver : Class,
  sel : Sel,
  a : Bytes,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_cstr_i64_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, b)
extern "C" fn objc2_msg_send_void_i32_id(
  receiver : Object,
  sel : Sel,
  a : Int32,
  b : Object,
) -> Unit = "objc2_msg_send_void_i32_id"

///|
pub fn msg_send_void_i32_id(
  receiver : Object,
  sel : Sel,
  a : Int32,
  b : Object,
) -> Unit {
  objc2_msg_send_void_i32_id(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_f64_f64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_f64_f64_f64_class"

///|
pub fn msg_send_id_f64_f64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_f64_f64_f64_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_f64_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
) -> Double = "objc2_msg_send_f64_f64"

///|
pub fn msg_send_f64_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
) -> Double {
  objc2_msg_send_f64_f64(receiver, sel, a)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_i64_class"

///|
pub fn msg_send_id_id_i64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_i64_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a, b, c, d, e)
extern "C" fn objc2_msg_send_id_id_id_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_id_id_class"

///|
pub fn msg_send_id_id_id_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_id_id_class(receiver, sel, a, b, c, d, e, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_f64_i64(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Int64,
) -> Unit = "objc2_msg_send_void_f64_i64"

///|
pub fn msg_send_void_f64_i64(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Int64,
) -> Unit {
  objc2_msg_send_void_f64_i64(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_cls(
  receiver : Object,
  sel : Sel,
  a : Class,
) -> Unit = "objc2_msg_send_void_cls"

///|
pub fn msg_send_void_cls(
  receiver : Object,
  sel : Sel,
  a : Class,
) -> Unit {
  objc2_msg_send_void_cls(receiver, sel, a)
}

///|
#borrow(receiver, sel, a, b, c, d, f)
extern "C" fn objc2_msg_send_id_id_id_id_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Int64,
  f : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_id_i64_id"

///|
pub fn msg_send_id_id_id_id_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  e : Int64,
  f : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_id_i64_id(receiver, sel, a, b, c, d, e, f, family))
}

///|
#borrow(receiver, sel, a, b, c, d, e)
extern "C" fn objc2_msg_send_void_id_id_id_sel_ptr(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Sel,
  e : Bytes,
) -> Unit = "objc2_msg_send_void_id_id_id_sel_ptr"

///|
pub fn msg_send_void_id_id_id_sel_ptr(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Sel,
  e : Bytes,
) -> Unit {
  objc2_msg_send_void_id_id_id_sel_ptr(receiver, sel, a, b, c, d, e)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_i64_i64"

///|
pub fn msg_send_id_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_i64_i64(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, b, c)
extern "C" fn objc2_msg_send_id_i64_id_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_id_id"

///|
pub fn msg_send_id_i64_id_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_id_id(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_i64_i64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
  d : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_i64_i64_i64_class"

///|
pub fn msg_send_id_i64_i64_i64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
  d : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_i64_i64_i64_class(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_bool_i64(
  receiver : Object,
  sel : Sel,
  a : Bool,
  b : Int64,
) -> Unit = "objc2_msg_send_void_bool_i64"

///|
pub fn msg_send_void_bool_i64(
  receiver : Object,
  sel : Sel,
  a : Bool,
  b : Int64,
) -> Unit {
  objc2_msg_send_void_bool_i64(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b, c, d)
extern "C" fn objc2_msg_send_void_id_id_sel_ptr(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Sel,
  d : Bytes,
) -> Unit = "objc2_msg_send_void_id_id_sel_ptr"

///|
pub fn msg_send_void_id_id_sel_ptr(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Sel,
  d : Bytes,
) -> Unit {
  objc2_msg_send_void_id_id_sel_ptr(receiver, sel, a, b, c, d)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i32_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
) -> Int32 = "objc2_msg_send_i32_i64"

///|
pub fn msg_send_i32_i64(
  receiver : Object,
  sel : Sel,
  a : Int64,
) -> Int32 {
  objc2_msg_send_i32_i64(receiver, sel, a)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_f64_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Unit = "objc2_msg_send_void_f64_f64"

///|
pub fn msg_send_void_f64_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Unit {
  objc2_msg_send_void_f64_f64(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b, c, d)
extern "C" fn objc2_msg_send_id_id_id_id_sel_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_sel_class"

///|
pub fn msg_send_id_id_id_id_sel_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_sel_class(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel, a, b, c, f)
extern "C" fn objc2_msg_send_id_id_id_id_i64_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Int64,
  e : Int64,
  f : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_i64_i64_id"

///|
pub fn msg_send_id_id_id_id_i64_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Int64,
  e : Int64,
  f : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_i64_i64_id(receiver, sel, a, b, c, d, e, f, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_ptr_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Bytes,
  b : Int64,
  c : Int64,
) -> Unit = "objc2_msg_send_void_ptr_i64_i64"

///|
pub fn msg_send_void_ptr_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Bytes,
  b : Int64,
  c : Int64,
) -> Unit {
  objc2_msg_send_void_ptr_i64_i64(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_ptr_i64(
  receiver : Object,
  sel : Sel,
  a : Bytes,
  b : Int64,
) -> Unit = "objc2_msg_send_void_ptr_i64"

///|
pub fn msg_send_void_ptr_i64(
  receiver : Object,
  sel : Sel,
  a : Bytes,
  b : Int64,
) -> Unit {
  objc2_msg_send_void_ptr_i64(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_i64_bool(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Bool,
) -> Unit = "objc2_msg_send_void_i64_bool"

///|
pub fn msg_send_void_i64_bool(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Bool,
) -> Unit {
  objc2_msg_send_void_i64_bool(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_void_id_sel_ptr(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Sel,
  c : Bytes,
) -> Unit = "objc2_msg_send_void_id_sel_ptr"

///|
pub fn msg_send_void_id_sel_ptr(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Sel,
  c : Bytes,
) -> Unit {
  objc2_msg_send_void_id_sel_ptr(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, b, c)
extern "C" fn objc2_msg_send_void_i64_id_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
) -> Unit = "objc2_msg_send_void_i64_id_id"

///|
pub fn msg_send_void_i64_id_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
) -> Unit {
  objc2_msg_send_void_i64_id_id(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i32_i32(
  receiver : Object,
  sel : Sel,
  a : Int32,
  b : Int32,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i32_i32"

///|
pub fn msg_send_id_i32_i32(
  receiver : Object,
  sel : Sel,
  a : Int32,
  b : Int32,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i32_i32(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_cls(
  receiver : Object,
  sel : Sel,
  a : Class,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_cls"

///|
pub fn msg_send_id_cls(
  receiver : Object,
  sel : Sel,
  a : Class,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_cls(receiver, sel, a, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  d : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_i64_i64"

///|
pub fn msg_send_id_id_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  d : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_i64_i64(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel, a, b, e)
extern "C" fn objc2_msg_send_id_id_id_i64_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  d : Int64,
  e : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_i64_i64_id"

///|
pub fn msg_send_id_id_id_i64_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  d : Int64,
  e : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_i64_i64_id(receiver, sel, a, b, c, d, e, family))
}

///|
#borrow(receiver, sel, c)
extern "C" fn objc2_msg_send_id_i64_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_i64_id_class"

///|
pub fn msg_send_id_i64_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_i64_id_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a, b, c, d)
extern "C" fn objc2_msg_send_bool_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
) -> Bool = "objc2_msg_send_bool_id_id_id_id"

///|
pub fn msg_send_bool_id_id_id_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
) -> Bool {
  objc2_msg_send_bool_id_id_id_id(receiver, sel, a, b, c, d)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_d2"

///|
pub fn msg_send_id_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_d2(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_q2(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_q2"

///|
pub fn msg_send_id_q2(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_q2(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_d4(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_d4"

///|
pub fn msg_send_id_d4(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_d4(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel, e)
extern "C" fn objc2_msg_send_id_d4_id(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_d4_id"

///|
pub fn msg_send_id_d4_id(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_d4_id(receiver, sel, a, b, c, d, e, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_d4_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_d4_f64"

///|
pub fn msg_send_id_d4_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_d4_f64(receiver, sel, a, b, c, d, e, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_id_q2(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
) -> Unit = "objc2_msg_send_void_id_q2"

///|
pub fn msg_send_void_id_q2(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
) -> Unit {
  objc2_msg_send_void_id_q2(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_id_d4(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
) -> Unit = "objc2_msg_send_void_id_d4"

///|
pub fn msg_send_void_id_d4(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
) -> Unit {
  objc2_msg_send_void_id_d4(receiver, sel, a, b, c, d, e)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_void_id_d2(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Double,
  c : Double,
) -> Unit = "objc2_msg_send_void_id_d2"

///|
pub fn msg_send_void_id_d2(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Double,
  c : Double,
) -> Unit {
  objc2_msg_send_void_id_d2(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_f64_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
) -> Unit = "objc2_msg_send_void_f64_d2"

///|
pub fn msg_send_void_f64_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
) -> Unit {
  objc2_msg_send_void_f64_d2(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, c)
extern "C" fn objc2_msg_send_void_d2_id(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Object,
) -> Unit = "objc2_msg_send_void_d2_id"

///|
pub fn msg_send_void_d2_id(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Object,
) -> Unit {
  objc2_msg_send_void_d2_id(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, c)
extern "C" fn objc2_msg_send_void_q2_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
) -> Unit = "objc2_msg_send_void_q2_id"

///|
pub fn msg_send_void_q2_id(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
) -> Unit {
  objc2_msg_send_void_q2_id(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_d2_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_d2_class"

///|
pub fn msg_send_id_d2_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_d2_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_d4_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_d4_class"

///|
pub fn msg_send_id_d4_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_d4_class(receiver, sel, a, b, c, d, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_q2_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_q2_class"

///|
pub fn msg_send_id_q2_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_q2_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, c)
extern "C" fn objc2_msg_send_id_d2_id_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_d2_id_class"

///|
pub fn msg_send_id_d2_id_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_d2_id_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, e)
extern "C" fn objc2_msg_send_id_d4_id_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_d4_id_class"

///|
pub fn msg_send_id_d4_id_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_d4_id_class(receiver, sel, a, b, c, d, e, family))
}

///|
#borrow(receiver, sel, c)
extern "C" fn objc2_msg_send_id_q2_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_q2_id_class"

///|
pub fn msg_send_id_q2_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_q2_id_class(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i64_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Int64 = "objc2_msg_send_i64_d2"

///|
pub fn msg_send_i64_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Int64 {
  objc2_msg_send_i64_d2(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i32_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Int32 = "objc2_msg_send_i32_d2"

///|
pub fn msg_send_i32_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Int32 {
  objc2_msg_send_i32_d2(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Bool = "objc2_msg_send_bool_d2"

///|
pub fn msg_send_bool_d2(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Bool {
  objc2_msg_send_bool_d2(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_d4(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Bool = "objc2_msg_send_bool_d4"

///|
pub fn msg_send_bool_d4(
  receiver : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Bool {
  objc2_msg_send_bool_d4(receiver, sel, a, b, c, d)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_d4_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Unit = "objc2_msg_send_void_d4_class"

///|
pub fn msg_send_void_d4_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Unit {
  objc2_msg_send_void_d4_class(receiver, sel, a, b, c, d)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_error(
  receiver : Object,
  sel : Sel,
) -> Bool = "objc2_msg_send_bool_error"

///|
pub fn msg_send_bool_error(
  receiver : Object,
  sel : Sel,
) -> Bool {
  objc2_msg_send_bool_error(receiver, sel)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_bool_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
) -> Bool = "objc2_msg_send_bool_id_error"

///|
pub fn msg_send_bool_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
) -> Bool {
  objc2_msg_send_bool_id_error(receiver, sel, a)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_bool_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
) -> Bool = "objc2_msg_send_bool_id_id_error"

///|
pub fn msg_send_bool_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
) -> Bool {
  objc2_msg_send_bool_id_id_error(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_bool_id_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
) -> Bool = "objc2_msg_send_bool_id_id_id_error"

///|
pub fn msg_send_bool_id_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
) -> Bool {
  objc2_msg_send_bool_id_id_id_error(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_bool_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
) -> Bool = "objc2_msg_send_bool_id_i64_error"

///|
pub fn msg_send_bool_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
) -> Bool {
  objc2_msg_send_bool_id_i64_error(receiver, sel, a, b)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_bool_id_bool_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
) -> Bool = "objc2_msg_send_bool_id_bool_error"

///|
pub fn msg_send_bool_id_bool_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
) -> Bool {
  objc2_msg_send_bool_id_bool_error(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_i64_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
) -> Bool = "objc2_msg_send_bool_i64_error"

///|
pub fn msg_send_bool_i64_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
) -> Bool {
  objc2_msg_send_bool_i64_error(receiver, sel, a)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_bool_error(
  receiver : Object,
  sel : Sel,
  a : Bool,
) -> Bool = "objc2_msg_send_bool_bool_error"

///|
pub fn msg_send_bool_bool_error(
  receiver : Object,
  sel : Sel,
  a : Bool,
) -> Bool {
  objc2_msg_send_bool_bool_error(receiver, sel, a)
}

///|
#borrow(receiver, sel, a, c)
extern "C" fn objc2_msg_send_bool_id_bool_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
  c : Object,
) -> Bool = "objc2_msg_send_bool_id_bool_id_error"

///|
pub fn msg_send_bool_id_bool_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
  c : Object,
) -> Bool {
  objc2_msg_send_bool_id_bool_id_error(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_bool_id_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
) -> Bool = "objc2_msg_send_bool_id_id_i64_error"

///|
pub fn msg_send_bool_id_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
) -> Bool {
  objc2_msg_send_bool_id_id_i64_error(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_bool_id_bool_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
  c : Int64,
) -> Bool = "objc2_msg_send_bool_id_bool_i64_error"

///|
pub fn msg_send_bool_id_bool_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Bool,
  c : Int64,
) -> Bool {
  objc2_msg_send_bool_id_bool_i64_error(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_error_class(
  receiver : Class,
  sel : Sel,
) -> Bool = "objc2_msg_send_bool_error_class"

///|
pub fn msg_send_bool_error_class(
  receiver : Class,
  sel : Sel,
) -> Bool {
  objc2_msg_send_bool_error_class(receiver, sel)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_bool_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
) -> Bool = "objc2_msg_send_bool_id_error_class"

///|
pub fn msg_send_bool_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
) -> Bool {
  objc2_msg_send_bool_id_error_class(receiver, sel, a)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_bool_id_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
) -> Bool = "objc2_msg_send_bool_id_id_error_class"

///|
pub fn msg_send_bool_id_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
) -> Bool {
  objc2_msg_send_bool_id_id_error_class(receiver, sel, a, b)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_object_error(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_object_error"

///|
pub fn msg_send_id_object_error(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_object_error(receiver, sel, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_error"

///|
pub fn msg_send_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_error(receiver, sel, a, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_error"

///|
pub fn msg_send_id_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_error(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_id_id_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_error"

///|
pub fn msg_send_id_id_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_id_error(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_error"

///|
pub fn msg_send_id_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_error(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_error"

///|
pub fn msg_send_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_error(receiver, sel, a, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_cls_id_error(
  receiver : Object,
  sel : Sel,
  a : Class,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_cls_id_error"

///|
pub fn msg_send_id_cls_id_error(
  receiver : Object,
  sel : Sel,
  a : Class,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_cls_id_error(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_i64_error"

///|
pub fn msg_send_id_id_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_i64_error(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_object_error_class(
  receiver : Class,
  sel : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_object_error_class"

///|
pub fn msg_send_id_object_error_class(
  receiver : Class,
  sel : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_object_error_class(receiver, sel, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_error_class"

///|
pub fn msg_send_id_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_error_class(receiver, sel, a, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_error_class"

///|
pub fn msg_send_id_id_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_id_error_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_error_class"

///|
pub fn msg_send_id_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_i64_error_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, b, c)
extern "C" fn objc2_msg_send_id_i64_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_id_id_error"

///|
pub fn msg_send_id_i64_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_id_id_error(receiver, sel, a, b, c, family))
}

///|
#borrow(receiver, sel, c)
extern "C" fn objc2_msg_send_id_i64_i64_id_bool_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
  d : Bool,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_i64_id_bool_error"

///|
pub fn msg_send_id_i64_i64_id_bool_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
  d : Bool,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_i64_i64_id_bool_error(receiver, sel, a, b, c, d, family),
  )
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_f64_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_f64_error"

///|
pub fn msg_send_id_i64_f64_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_f64_error(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, b, c)
extern "C" fn objc2_msg_send_bool_bool_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Bool,
  b : Object,
  c : Object,
) -> Bool = "objc2_msg_send_bool_bool_id_id_error"

///|
pub fn msg_send_bool_bool_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Bool,
  b : Object,
  c : Object,
) -> Bool {
  objc2_msg_send_bool_bool_id_id_error(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a, c)
extern "C" fn objc2_msg_send_bool_id_i64_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Object,
) -> Bool = "objc2_msg_send_bool_id_i64_id_error"

///|
pub fn msg_send_bool_id_i64_id_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Object,
) -> Bool {
  objc2_msg_send_bool_id_i64_id_error(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_bool_id_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
) -> Bool = "objc2_msg_send_bool_id_id_i64_error_class"

///|
pub fn msg_send_bool_id_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
) -> Bool {
  objc2_msg_send_bool_id_id_i64_error_class(receiver, sel, a, b, c)
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_i64_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_i64_i64_error_class"

///|
pub fn msg_send_id_id_i64_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_i64_i64_error_class(receiver, sel, a, b, c, family),
  )
}

///|
#borrow(receiver, sel, a)
extern "C" fn objc2_msg_send_id_id_bool_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Bool,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_bool_error_class"

///|
pub fn msg_send_id_id_bool_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Bool,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_bool_error_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_cls_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Class,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_cls_id_error_class"

///|
pub fn msg_send_id_cls_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Class,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_cls_id_error_class(receiver, sel, a, b, family))
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_id_cls_cls_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Class,
  b : Class,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_cls_cls_id_error_class"

///|
pub fn msg_send_id_cls_cls_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Class,
  b : Class,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_cls_cls_id_error_class(receiver, sel, a, b, c, family),
  )
}

///|
#borrow(receiver, sel, a, b, c)
extern "C" fn objc2_msg_send_id_id_id_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_id_error_class"

///|
pub fn msg_send_id_id_id_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_id_error_class(receiver, sel, a, b, c, family),
  )
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_i64_error_class"

///|
pub fn msg_send_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_i64_error_class(receiver, sel, a, family))
}

///|
#borrow(receiver, sel, a, b)
extern "C" fn objc2_msg_send_id_id_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_id_i64_error_class"

///|
pub fn msg_send_id_id_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_i64_error_class(receiver, sel, a, b, c, family),
  )
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_block(
  receiver : Object,
  sel : Sel,
) -> NullableObject = "objc2_msg_send_block"

///|
pub fn msg_send_block(receiver : Object, sel : Sel) -> Block? {
  adopt_block(objc2_msg_send_block(receiver, sel))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_block_class(
  receiver : Class,
  sel : Sel,
) -> NullableObject = "objc2_msg_send_block_class"

///|
pub fn msg_send_block_class(receiver : Class, sel : Sel) -> Block? {
  adopt_block(objc2_msg_send_block_class(receiver, sel))
}

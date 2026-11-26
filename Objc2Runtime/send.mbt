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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bool`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Int32`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`) -> `Int32`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`) -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Class`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Sel`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_sel(receiver : Object, sel : Sel, arg : Sel) -> Bool {
  objc2_msg_send_bool_sel(receiver, sel, arg)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_class(receiver : Object, sel : Sel) -> Class = "objc2_msg_send_class"

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Class`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Int32`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_i32_class(receiver : Class, sel : Sel) -> Int32 {
  objc2_msg_send_i32_class(receiver, sel)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void_class(receiver : Class, sel : Sel) -> Unit = "objc2_msg_send_void_class"

///|
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_void_f32(receiver : Object, sel : Sel, x : Double) -> Unit {
  objc2_msg_send_void_f32(receiver, sel, x)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool_class(receiver : Class, sel : Sel) -> Bool = "objc2_msg_send_bool_class"

///|
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_class(receiver : Class, sel : Sel) -> Bool {
  objc2_msg_send_bool_class(receiver, sel)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i64_class(receiver : Class, sel : Sel) -> Int64 = "objc2_msg_send_i64_class"

///|
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_i64_class(receiver : Class, sel : Sel) -> Int64 {
  objc2_msg_send_i64_class(receiver, sel)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_cls_class(receiver : Class, sel : Sel) -> Class = "objc2_msg_send_cls_class"

///|
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Class`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Sel`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_id_class(
  receiver : Class,
  sel : Sel,
  arg : Object,
) -> Bool {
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Class`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_cls_class(
  receiver : Class,
  sel : Sel,
  arg : Class,
) -> Bool {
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_void_id_class(
  receiver : Class,
  sel : Sel,
  arg : Object,
) -> Unit {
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Class`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_void_cls_class(
  receiver : Class,
  sel : Sel,
  arg : Class,
) -> Unit {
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Sel`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Sel`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  x : Int64,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_i64_id_class(receiver, sel, a, x, b, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`) -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Bool`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bytes`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Bool`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Bool`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_f64_class(receiver : Class, sel : Sel) -> Double {
  objc2_msg_send_f64_class(receiver, sel)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_f32_class(receiver : Class, sel : Sel) -> Double = "objc2_msg_send_f32_class"

///|
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Bytes`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_q3_field(receiver : Object, sel : Sel, i : Int32) -> Int64 {
  objc2_msg_send_q3_field(receiver, sel, i)
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d2_pack(receiver : Object, sel : Sel) -> Double = "objc2_msg_send_d2_pack"

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_d2_tuple(receiver : Object, sel : Sel) -> (Double, Double) {
  let f0 = objc2_msg_send_d2_pack(receiver, sel)
  (f0, lane_f64(1))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_d3_pack(receiver : Object, sel : Sel) -> Double = "objc2_msg_send_d3_pack"

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_q2_tuple(receiver : Object, sel : Sel) -> (Int64, Int64) {
  let f0 = objc2_msg_send_q2_pack(receiver, sel)
  (f0, lane_i64(1))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_q3_pack(receiver : Object, sel : Sel) -> Int64 = "objc2_msg_send_q3_pack"

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_q3_tuple(receiver : Object, sel : Sel) -> (Int64, Int64, Int64) {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`, `Double`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_i64_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_i64_id_id_class(receiver, sel, a, b, c, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int32`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_id_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_i64_class(receiver, sel, a, b, c, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Bool`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Sel`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Sel`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Sel`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Sel`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_void_sel(receiver : Object, sel : Sel, a : Sel) -> Unit {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
  adopt_object(
    objc2_msg_send_id_id_id_id_id_id(receiver, sel, a, b, c, d, e, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Object`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`) -> `Class`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_cls_id_class(receiver : Class, sel : Sel, a : Object) -> Class {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int32`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Int32`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`) -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_i64_id_class(receiver : Class, sel : Sel, a : Object) -> Int64 {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`) -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
extern "C" fn objc2_msg_send_sel(receiver : Object, sel : Sel) -> Sel = "objc2_msg_send_sel"

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Sel`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_sel(receiver : Object, sel : Sel) -> Sel {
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_id_id_id_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_id_id_class(receiver, sel, a, b, c, d, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Sel`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_id_sel_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_sel_class(receiver, sel, a, b, c, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int32`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_f64_id_class(receiver : Class, sel : Sel, a : Object) -> Double {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Bool`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Bool`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int32`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
  adopt_object(
    objc2_msg_send_id_id_id_id_id_id_id(receiver, sel, a, b, c, d, e, f, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_f64_i64(receiver : Object, sel : Sel, a : Int64) -> Double {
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Int64`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_id_i64_id(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  d : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_i64_id(receiver, sel, a, b, c, d, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bool`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Bool`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_id_id_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_id_i64(receiver, sel, a, b, c, d, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Double`, `Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_f64_f64_f64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_f64_f64_f64_f64_class(receiver, sel, a, b, c, d, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Object`, `Object`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Bool`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int32`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`, `Int64`, `Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
  adopt_object(
    objc2_msg_send_id_id_i64_i64_i64_i64(receiver, sel, a, b, c, d, e, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Int64`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bool`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Bytes`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_f64_f64_f64_class(
  receiver : Class,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_f64_f64_f64_class(receiver, sel, a, b, c, family),
  )
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_f64_f64(
  receiver : Object,
  sel : Sel,
  a : Double,
) -> Double = "objc2_msg_send_f64_f64"

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`) -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_f64_f64(receiver : Object, sel : Sel, a : Double) -> Double {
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_i64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_i64_i64_class(receiver, sel, a, b, c, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
  adopt_object(
    objc2_msg_send_id_id_id_id_id_id_class(receiver, sel, a, b, c, d, e, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Class`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_void_cls(receiver : Object, sel : Sel, a : Class) -> Unit {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Object`, `Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
  adopt_object(
    objc2_msg_send_id_id_id_id_id_i64_id(
      receiver, sel, a, b, c, d, e, f, family,
    ),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Sel`, `Bytes`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`, `Int64`, `Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_i64_i64_i64_i64_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Int64,
  d : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_i64_i64_i64_i64_class(receiver, sel, a, b, c, d, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bool`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Sel`, `Bytes`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`) -> `Int32`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_i32_i64(receiver : Object, sel : Sel, a : Int64) -> Int32 {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Object`, `Sel`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_id_id_sel_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Object,
  c : Object,
  d : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_id_sel_class(receiver, sel, a, b, c, d, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Int64`, `Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
  adopt_object(
    objc2_msg_send_id_id_id_id_i64_i64_id(
      receiver, sel, a, b, c, d, e, f, family,
    ),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bytes`, `Int64`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bytes`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Bool`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Sel`, `Bytes`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Object`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int32`, `Int32`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Class`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`, `Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_i64_i64_i64(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Int64,
  c : Int64,
  d : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_i64_i64_i64(receiver, sel, a, b, c, d, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Int64`, `Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
  adopt_object(
    objc2_msg_send_id_id_id_i64_i64_id(receiver, sel, a, b, c, d, e, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`, `Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_i64_i64_id_class(
  receiver : Class,
  sel : Sel,
  a : Int64,
  b : Int64,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_i64_i64_id_class(receiver, sel, a, b, c, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`, `Double`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`, `Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`, `Int64`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Double`, `Double`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`, `Object`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Double`, `Double`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Double`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Double`, `Double`, `Double`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
  adopt_object(
    objc2_msg_send_id_d4_id_class(receiver, sel, a, b, c, d, e, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`, `Int64`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`) -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`) -> `Int32`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Double`, `Double`, `Double`, `Double`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Double`, `Double`, `Double`, `Double`) -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
extern "C" fn objc2_msg_send_bool_error(receiver : Object, sel : Sel) -> Bool = "objc2_msg_send_bool_error"

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_error(receiver : Object, sel : Sel) -> Bool {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_id_error(receiver : Object, sel : Sel, a : Object) -> Bool {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Bool`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_i64_error(receiver : Object, sel : Sel, a : Int64) -> Bool {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bool`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_bool_error(receiver : Object, sel : Sel, a : Bool) -> Bool {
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Bool`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Int64`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Bool`, `Int64`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool_error_class(receiver : Class, sel : Sel) -> Bool {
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Class`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_id_i64_error(
  receiver : Object,
  sel : Sel,
  a : Object,
  b : Object,
  c : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_id_i64_error(receiver, sel, a, b, c, family),
  )
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_object_error_class(
  receiver : Class,
  sel : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_object_error_class"

///|
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_i64_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_i64_error_class(receiver, sel, a, b, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_i64_id_id_error(
  receiver : Object,
  sel : Sel,
  a : Int64,
  b : Object,
  c : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_i64_id_id_error(receiver, sel, a, b, c, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Int64`, `Object`, `Bool`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Int64`, `Double`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Bool`, `Object`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`, `Int64`, `Object`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Int64`) -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Int64`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Bool`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id_bool_error_class(
  receiver : Class,
  sel : Sel,
  a : Object,
  b : Bool,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_id_bool_error_class(receiver, sel, a, b, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Class`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_cls_id_error_class(
  receiver : Class,
  sel : Sel,
  a : Class,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_id_cls_id_error_class(receiver, sel, a, b, family),
  )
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Class`, `Class`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// (`Object`, `Object`, `Int64`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Block?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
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
/// Typed `objc_msgSend` `[receiver sel …]` to a `Class` receiver (class method):
/// no arguments -> `Block?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_block_class(receiver : Class, sel : Sel) -> Block? {
  adopt_block(objc2_msg_send_block_class(receiver, sel))
}

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_str(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> NullableString = "objc2_msg_send_str"

///|
/// Fast-path 0-arg `NSString*` instance getter -> `String?`.
/// Bypasses intermediate `Object` wrapping and `.map(nsstring_to_string)`.
pub fn msg_send_str(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> String? {
  adopt_string(objc2_msg_send_str(receiver, sel, family))
}

///|
/// Fast-path nonnull 0-arg `NSString*` instance getter -> `String`.
/// Aborts with "`what` returned nil" (or caught ObjC exception) if nil.
pub fn msg_send_str_nonnull(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
  what : String,
) -> String {
  nonnull_string(objc2_msg_send_str(receiver, sel, family), what)
}

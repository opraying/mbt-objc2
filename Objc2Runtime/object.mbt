///|
/// GC-tracked ObjC object. Finalizer calls `objc_release`.
/// Not `#external`: the pointer is a MoonBit external-object payload.
pub type Object

///|
/// FFI stand-in for a nullable wrapped `Object`. `Object?` has no C ABI
/// (Option of a GC type); C returns NULL or the `moonbit_make_external_object`
/// pointer as this `#external` type. `adopt_object` turns it into `Object?`.
#external
pub type NullableObject

///|
#borrow(p)
extern "C" fn objc2_is_null(p : NullableObject) -> Bool = "objc2_is_null"

///|
#borrow(p)
extern "C" fn objc2_assume_object(p : NullableObject) -> Object = "objc2_assume_object"

///|
#borrow(p)
extern "C" fn objc2_assume_exception(p : NullableObject) -> Exception = "objc2_assume_object"

///|
#borrow(p)
extern "C" fn objc2_assume_nserror(p : NullableObject) -> NSError = "objc2_assume_object"

///|
/// NULL → `None`. Non-NULL is a wrapped `Object` (rc 1 from C).
pub fn adopt_object(p : NullableObject) -> Object? {
  if objc2_is_null(p) {
    None
  } else {
    Some(objc2_assume_object(p))
  }
}

///|
/// Immortal `Object` whose inner `id` is nil. Trampoline args are `Object`
/// (GC); `Object?` has no C ABI, so `None` becomes this sentinel and
/// `objc2_unwrap` yields NULL.
extern "C" fn objc2_null_sentinel() -> Object = "objc2_null_sentinel"

///|
/// `Object?` → the `Object` a trampoline expects: `None` becomes the immortal
/// nil sentinel (C sees `nil`).
pub fn object_or_none(o : Object?) -> Object {
  match o {
    Some(x) => x
    None => objc2_null_sentinel()
  }
}

///|
extern "C" fn objc2_null_object() -> NullableObject = "objc2_null_object"

///|
/// Non-null object result: the object, or abort with "`what` returned nil"
/// (Swift's trap for a nil `_Nonnull` result). Generated code calls it for
/// every `nonnull` object result (`what` = `"NSURLSession::sharedSession"`).
pub fn nonnull_object(p : NullableObject, what : String) -> Object {
  if objc2_is_null(p) {
    nil_result_abort(what)
  } else {
    objc2_assume_object(p)
  }
}

///|
/// Abort for a nil non-null result, naming the Objective-C exception that
/// the trampoline caught when there is one.
fn[T] nil_result_abort(what : String) -> T {
  match take_exception() {
    Some(exc) =>
      abort("\{what} raised \{runtime_utf8_to_string(exception_message(exc))}")
    None => abort("\{what} returned nil")
  }
}

///|
/// `x` unwrapped, or abort with "`what` returned nil". The checked bridge
/// from an optional result the platform documents as non-null to `T`.
pub fn[T] nonnull_result(x : T?, what : String) -> T {
  match x {
    Some(v) => v
    None => nil_result_abort(what)
  }
}

///|
/// FFI stand-in for a nullable `String` (`moonbit_string_t`). `String?` has no
/// C ABI; C returns NULL or a `moonbit_string_t` as this `#external` type.
#external
pub type NullableString

///|
#borrow(p)
extern "C" fn objc2_string_is_null(p : NullableString) -> Bool = "objc2_is_null"

///|
#borrow(p)
extern "C" fn objc2_assume_string(p : NullableString) -> String = "objc2_assume_object"

///|
/// NULL -> `None`. Non-NULL is an owned `String` from C.
pub fn adopt_string(p : NullableString) -> String? {
  if objc2_string_is_null(p) {
    None
  } else {
    Some(objc2_assume_string(p))
  }
}

///|
/// Non-null string result: the string, or abort with "`what` returned nil".
pub fn nonnull_string(p : NullableString, what : String) -> String {
  if objc2_string_is_null(p) {
    nil_result_abort(what)
  } else {
    objc2_assume_string(p)
  }
}

///|
/// The NULL `NullableObject` (`adopt_object(null_object())` is `None`).
pub fn null_object() -> NullableObject {
  objc2_null_object()
}

///|
/// `NullableObject` → `Exception?` (NULL is `None`); takes ownership.
pub fn adopt_exception(p : NullableObject) -> Exception? {
  if objc2_is_null(p) {
    None
  } else {
    Some(objc2_assume_exception(p))
  }
}

///|
/// `NullableObject` → `NSError?` (NULL is `None`); takes ownership.
pub fn adopt_nserror(p : NullableObject) -> NSError? {
  if objc2_is_null(p) {
    None
  } else {
    Some(objc2_assume_nserror(p))
  }
}

///|
/// Drain the TLS slot filled by `objc2_stash_nserror_failed` / error sends.
pub fn take_nserror() -> NSError? {
  adopt_nserror(objc2_take_nserror())
}

///|
/// Drain the TLS exception slot filled by `@try/@catch` trampolines.
pub fn take_exception() -> Exception? {
  adopt_exception(objc2_take_exception())
}

///|
#borrow(p)
extern "C" fn objc2_class_is_null(p : Class) -> Bool = "objc2_is_null"

///|
/// `Class` → `Class?` (`Nil` is `None`).
pub fn adopt_class(p : Class) -> Class? {
  if objc2_class_is_null(p) {
    None
  } else {
    Some(p)
  }
}

///|
#borrow(obj, cls)
extern "C" fn objc2_object_set_class(obj : Object, cls : Class) -> Class = "objc2_object_set_class"

///|
/// Dynamically change `obj`'s Objective-C class (`object_setClass`), returning
/// the previous `Class` (or `None` if `Nil`).
pub fn object_set_class(obj : Object, cls : Class) -> Class? {
  adopt_class(objc2_object_set_class(obj, cls))
}

///|
#borrow(obj, sel)
extern "C" fn objc2_object_set_nil_override(
  obj : Object,
  sel : Sel,
  on : Int32,
) -> Int32 = "objc2_object_set_nil_override"

///|
/// Per-instance switch that makes `obj` answer the object-returning selector
/// `name` with `nil` (`"hitTest:"` -> pointer events pass through the view).
/// The object is isa-swapped to an ivar-free subclass of its class whose
/// `name` is a constant C IMP (no MoonBit call, no per-instance host);
/// `on=false` restores the original class. Returns `false` when the object
/// cannot be switched (already isa-swizzled, e.g. a KVO subject, or `name` does
/// not return an object). Main thread only.
pub fn object_set_nil_override(obj : Object, name : String, on : Bool) -> Bool {
  objc2_object_set_nil_override(obj, sel_named(name), if on { 1 } else { 0 }) !=
  0
}

///|
/// Interned selector. Runtime-owned; do not release.
#external
pub type Sel

///|
/// ObjC class object. Immortal for registered classes.
#external
pub type Class

///|
#borrow(a, b)
extern "C" fn objc2_sel_eq(a : Sel, b : Sel) -> Bool = "objc2_ptr_eq"

///|
#borrow(a, b)
extern "C" fn objc2_class_eq(a : Class, b : Class) -> Bool = "objc2_ptr_eq"

///|
/// `sel_getName(sel)` as NUL-free UTF-8 bytes (`b"length"`).
#borrow(sel)
pub extern "C" fn sel_name(sel : Sel) -> Bytes = "objc2_sel_name"

///|
/// `class_getName(cls)` as NUL-free UTF-8 bytes (`b"NSObject"`).
#borrow(cls)
pub extern "C" fn class_name(cls : Class) -> Bytes = "objc2_class_name"

///|
pub impl Eq for Sel with fn equal(self, other) {
  objc2_sel_eq(self, other)
}

///|
pub extend Sel with Eq::{equal, not_equal}

///|
pub impl Eq for Class with fn equal(self, other) {
  objc2_class_eq(self, other)
}

///|
pub extend Class with Eq::{equal, not_equal}

///|
/// Cocoa ARC method family. Constant enum; FFI as `Int32`.
/// `Alloc` / `New` / `Copy` / `MutableCopy` / `Init` are +1 (wrap as-is).
/// `Other` is +0; C retains before wrap. Nil returns `None`, never wrapped.
pub(all) enum RetainFamily {
  Alloc = 0
  New = 1
  Copy = 2
  MutableCopy = 3
  Init = 4
  Other = 5
}

///|
/// Caught `NSException`. Same GC wrap as `Object` (+1).
/// C `@try/@catch` turns a throw into this value; it is not a MoonBit panic.
pub type Exception

///|
/// Cocoa `NSError` from an `NSError **` out-param. Same wrap as `Object`.
pub type NSError

///|
/// Every Objective-C failure surfaced to MoonBit is raised as `CocoaError`:
///
/// - `Failed(NSError)`: an `NSError **` out-param (or a completion
///   handler's `NSError *`) was filled. Generated `…_error` methods raise it.
/// - `Thrown(Exception)`: an `NSException` was caught by `@try` (for
///   example the send that should have scheduled a completion Block threw).
///
/// `Show` prints the reason: `NSCocoaErrorDomain(260): The file “x”
/// couldn’t be opened…` / `NSInvalidArgumentException: reason`.
pub(all) suberror CocoaError {
  Failed(NSError)
  Thrown(Exception)
}

///|
#borrow(err)
extern "C" fn objc2_nserror_domain_str(err : NSError) -> String = "objc2_nserror_domain_str"

///|
#borrow(err)
extern "C" fn objc2_nserror_message_str(err : NSError) -> String = "objc2_nserror_message_str"

///|
#borrow(err)
extern "C" fn objc2_nserror_code64(err : NSError) -> Int64 = "objc2_nserror_code64"

///|
#borrow(exc)
extern "C" fn objc2_exception_name_str(exc : Exception) -> String = "objc2_exception_name_str"

///|
#borrow(exc)
extern "C" fn objc2_exception_reason_str(exc : Exception) -> String = "objc2_exception_reason_str"

///|
/// `NSError.domain`, or the exception name for `Thrown`.
pub fn CocoaError::domain(self : CocoaError) -> String {
  match self {
    Failed(e) => objc2_nserror_domain_str(e)
    Thrown(e) => objc2_exception_name_str(e)
  }
}

///|
/// `NSError.code` (`NSInteger`); `0` for `Thrown`.
pub fn CocoaError::code(self : CocoaError) -> Int64 {
  match self {
    Failed(e) => objc2_nserror_code64(e)
    Thrown(_) => 0
  }
}

///|
/// `localizedDescription`, or the exception reason for `Thrown`.
pub fn CocoaError::message(self : CocoaError) -> String {
  match self {
    Failed(e) => objc2_nserror_message_str(e)
    Thrown(e) => objc2_exception_reason_str(e)
  }
}

///|
/// The `NSError` of a `Failed`, `None` for `Thrown`.
pub fn CocoaError::ns_error(self : CocoaError) -> NSError? {
  match self {
    Failed(e) => Some(e)
    Thrown(_) => None
  }
}

///|
/// The `NSException` of a `Thrown`, `None` for `Failed`.
pub fn CocoaError::exception(self : CocoaError) -> Exception? {
  match self {
    Failed(_) => None
    Thrown(e) => Some(e)
  }
}

///|
pub impl Show for CocoaError with fn output(self, logger) {
  match self {
    Failed(_) => {
      logger.write_string(self.domain())
      logger.write_string("(")
      logger.write_string(self.code().to_string())
      logger.write_string("): ")
      logger.write_string(self.message())
    }
    Thrown(_) => {
      logger.write_string(self.domain())
      logger.write_string(": ")
      logger.write_string(self.message())
    }
  }
}

///|
pub extend CocoaError with Show::{output, to_string}

///|
/// Raise the `NSError` a send just parked (`NSError **` slot), if any.
/// Generated `…_error` methods call this right after the send.
pub fn check_nserror() -> Unit raise CocoaError {
  match take_nserror() {
    Some(err) => raise Failed(err)
    None => ()
  }
}

///|
extern "C" fn objc2_missing_nserror() -> NullableObject = "objc2_missing_nserror"

///|
/// The result of a Cocoa `…error:` method that returns an object, after
/// `check_nserror()`: `nil` means failure (Swift's `null_result`
/// convention), so generated methods return `T raise CocoaError` rather than
/// `T? raise`. A `nil` with no `NSError` raises `__objc2.missingError`.
pub fn[T] nil_result(value : T?) -> T raise CocoaError {
  match value {
    Some(v) => v
    None => raise Failed(adopt_nserror(objc2_missing_nserror()).unwrap())
  }
}

///|
/// `objc_getClass(name)` through a lock-free lookup cache. `name` is the
/// class name as bytes (`b"NSString"`); a missing class is a NULL `Class`
/// (use `adopt_class`).
#borrow(name)
pub extern "C" fn class_get(name : Bytes) -> Class = "objc2_class_get"

///|
/// `sel_registerName(name)` through a lock-free lookup cache (`b"length"`).
#borrow(name)
pub extern "C" fn sel_register(name : Bytes) -> Sel = "objc2_sel_register"

///|
/// Method form of `sel_register` (`Sel::register(b"length")`).
pub fn Sel::register(name : Bytes) -> Sel {
  sel_register(name)
}

///|
/// Method form of `sel_name`.
pub fn Sel::name(self : Sel) -> Bytes {
  sel_name(self)
}

///|
/// `objc_getClass` as an option: `None` when no class has that name.
/// `class_get` returns a NULL `Class` sentinel instead.
pub fn Class::lookup(name : Bytes) -> Class? {
  adopt_class(class_get(name))
}

///|
/// Method form of `class_name` (empty for a NULL `Class`).
pub fn Class::name(self : Class) -> Bytes {
  class_name(self)
}

///|
/// Class-receiver `id` send. `#external` `Class` is already `id`.
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id(
  receiver : Class,
  sel : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id"

///|
/// Instance-receiver `id` send. Unwraps the GC payload to `id`.
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_object(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_object"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_void(receiver : Object, sel : Sel) -> Unit = "objc2_msg_send_void"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_bool(receiver : Object, sel : Sel) -> Bool = "objc2_msg_send_bool"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i32(receiver : Object, sel : Sel) -> Int32 = "objc2_msg_send_i32"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_i64(receiver : Object, sel : Sel) -> Int64 = "objc2_msg_send_i64"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_f64(receiver : Object, sel : Sel) -> Double = "objc2_msg_send_f64"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_f32(receiver : Object, sel : Sel) -> Double = "objc2_msg_send_f32"

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_id_id(
  receiver : Object,
  sel : Sel,
  arg : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id"

///|
/// Interior pointer (`NSData.bytes`). Not an `Object`; do not release.
#external
pub type Ptr

///|
/// The NULL `Ptr`.
pub extern "C" fn null_ptr() -> Ptr = "objc2_null_object"

///|
/// `true` if `p` is NULL.
#borrow(p)
pub extern "C" fn ptr_is_null(p : Ptr) -> Bool = "objc2_is_null"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_bytes(p : Ptr, len : Int32) -> Bytes = "objc2_ptr_read_bytes"

///|
#borrow(dst, src)
extern "C" fn objc2_ptr_write_bytes(dst : Ptr, src : Bytes) -> Unit = "objc2_ptr_write_bytes"

///|
#borrow(dst, src)
extern "C" fn objc2_ptr_write_bytes_slice(
  dst : Ptr,
  src : Bytes,
  offset : Int32,
  len : Int32,
) -> Unit = "objc2_ptr_write_bytes_slice"

///|
/// Copy `len` bytes from an interior pointer into fresh MoonBit `Bytes`.
/// Returns empty `Bytes` if `p` is NULL or `len <= 0`.
pub fn ptr_read_bytes(p : Ptr, len : Int32) -> Bytes {
  objc2_ptr_read_bytes(p, len)
}

///|
/// `((void **)p)[index]`: one element of a C array of pointers
/// (`AVAudioPCMBuffer.floatChannelData` channel pointers). NULL when `p` is.
#borrow(p)
pub extern "C" fn ptr_read_ptr(p : Ptr, index : Int64) -> Ptr = "objc2_ptr_read_ptr"

///|
/// `(char *)p + bytes` (NULL stays NULL).
#borrow(p)
pub extern "C" fn ptr_offset(p : Ptr, bytes : Int64) -> Ptr = "objc2_ptr_offset"

///|
/// The pointer whose address is `addr` (`(void *)(intptr_t)addr`; 0 is NULL).
/// Struct fields and in/out slots of pointer type cross the FFI as addresses.
pub extern "C" fn ptr_from_addr(addr : Int64) -> Ptr = "objc2_ptr_from_addr"

///|
/// Address of `p` (`(int64_t)(intptr_t)p`; NULL is 0).
#borrow(p)
pub extern "C" fn ptr_addr(p : Ptr) -> Int64 = "objc2_ptr_addr"

///|
#borrow(a, b)
extern "C" fn objc2_ptr_eq(a : Ptr, b : Ptr) -> Bool = "objc2_ptr_eq"

///|
pub impl Eq for Ptr with fn equal(self, other) {
  objc2_ptr_eq(self, other)
}

///|
pub extend Ptr with Eq::{equal, not_equal}

///|
/// Copy `src` bytes into a mutable interior pointer (`NSMutableData.mutableBytes`,
/// `MTLBuffer.contents`, etc.). No-op if `dst` is NULL or `src` is empty.
pub fn ptr_write_bytes(dst : Ptr, src : Bytes) -> Unit {
  objc2_ptr_write_bytes(dst, src)
}

///|
/// Copy `src` slice directly into a mutable interior pointer with zero
/// intermediate `Bytes` allocation. No-op if `dst` is NULL or `src` is empty.
pub fn ptr_write_bytes_view(dst : Ptr, src : BytesView) -> Unit {
  let raw = src.data()
  defer keep_alive_bytes(raw)
  objc2_ptr_write_bytes_slice(dst, raw, src.start_offset(), src.length())
}

///|
/// The NULL `Ptr` (same as `null_ptr()`).
pub fn Ptr::null() -> Ptr {
  null_ptr()
}

///|
/// Method form of `ptr_is_null`.
pub fn Ptr::is_null(self : Ptr) -> Bool {
  ptr_is_null(self)
}

///|
/// Method form of `ptr_read_bytes`: copy `len` bytes out of `self`.
/// Empty `Bytes` for NULL or `len <= 0`.
pub fn Ptr::read_bytes(self : Ptr, len : Int32) -> Bytes {
  ptr_read_bytes(self, len)
}

///|
/// Method form of `ptr_write_bytes`. No-op for NULL or empty `src`.
pub fn Ptr::write_bytes(self : Ptr, src : Bytes) -> Unit {
  ptr_write_bytes(self, src)
}

///|
/// Method form of `ptr_write_bytes_view`. No-op for NULL or empty `src`.
pub fn Ptr::write_bytes_view(self : Ptr, src : BytesView) -> Unit {
  ptr_write_bytes_view(self, src)
}

///|
/// Method form of `ptr_read_ptr`: `((void **)self)[index]`.
pub fn Ptr::read_ptr(self : Ptr, index : Int64) -> Ptr {
  ptr_read_ptr(self, index)
}

///|
/// Method form of `ptr_offset`: `(char *)self + bytes` (NULL stays NULL).
pub fn Ptr::offset(self : Ptr, bytes : Int64) -> Ptr {
  ptr_offset(self, bytes)
}

///|
/// Same as `ptr_from_addr`.
pub fn Ptr::from_addr(addr : Int64) -> Ptr {
  ptr_from_addr(addr)
}

///|
/// Method form of `ptr_addr`.
pub fn Ptr::addr(self : Ptr) -> Int64 {
  ptr_addr(self)
}

///|
/// Spine CF opaque pointers. Same C ABI as `CFType` / `Ptr` (raw
/// `void *`). Distinct so `CGColorCreate` and `CALayer.backgroundColor`
/// match. Create/Copy are +1; wrap in `CFRetained[T]` for GC + idempotent
/// `release_now`. Generate writes the rest of the SDK names to
/// `opaques.generated.mbt`.
#external
pub type CFType

///|
/// The NULL `CFType`.
pub extern "C" fn null_cftype() -> CFType = "objc2_null_object"

///|
#borrow(p)
extern "C" fn objc2_ffi_cftype_is_null(p : CFType) -> Bool = "objc2_is_null"

///|
/// `true` if `p` is NULL.
pub fn[C : IsCFType] cftype_is_null(p : C) -> Bool {
  objc2_ffi_cftype_is_null(p.as_cftype())
}

///|
#borrow(p)
extern "C" fn objc2_ffi_cftype_as_ptr(p : CFType) -> Ptr = "objc2_assume_object"

///|
/// Reinterpret a `CFType` as a raw `Ptr` (no retain).
pub fn[C : IsCFType] cftype_as_ptr(p : C) -> Ptr {
  objc2_ffi_cftype_as_ptr(p.as_cftype())
}

///|
/// Reinterpret a raw `Ptr` as a `CFType` (no retain).
#borrow(p)
pub extern "C" fn cftype_from_ptr(p : Ptr) -> CFType = "objc2_assume_object"

///|
/// Method form of `cftype_as_ptr`.
pub fn CFType::as_ptr(self : CFType) -> Ptr {
  cftype_as_ptr(self)
}

///|
/// Method form of `cftype_from_ptr`.
pub fn CFType::from_ptr(p : Ptr) -> CFType {
  cftype_from_ptr(p)
}

///|
/// `CFType` → `CFType?` (NULL is `None`). Does not retain; wrap +1 results
/// in `CFRetained::adopt` instead to have them released.
pub fn adopt_cftype(p : CFType) -> CFType? {
  if cftype_is_null(p) {
    None
  } else {
    Some(p)
  }
}

///|
#borrow(a, b)
extern "C" fn objc2_ffi_cf_equal(a : CFType, b : CFType) -> Bool = "objc2_cf_equal"

///|
/// CoreFoundation `CFEqual(a, b)`. Null-safe: two NULLs are equal, NULL and
/// non-NULL are not. Runs with the MoonBit lock released.
pub fn[C : IsCFType, C2 : IsCFType] cf_equal(a : C, b : C2) -> Bool {
  objc2_ffi_cf_equal(a.as_cftype(), b.as_cftype())
}

///|
#borrow(cf)
extern "C" fn objc2_ffi_cf_hash(cf : CFType) -> UInt64 = "objc2_cf_hash"

///|
/// CoreFoundation `CFHash(cf)` (`0` for NULL). Consistent with `cf_equal`:
/// values that are `CFEqual` hash the same.
pub fn[C : IsCFType] cf_hash(cf : C) -> UInt64 {
  objc2_ffi_cf_hash(cf.as_cftype())
}

///|
#borrow(cf)
extern "C" fn objc2_ffi_cf_description(cf : CFType) -> String = "objc2_cf_description"

///|
/// CoreFoundation `CFCopyDescription(cf)` converted to a MoonBit `String`
/// (empty for NULL), e.g. `<CFString 0x… [0x…]>{contents = "abc"}`.
pub fn[C : IsCFType] cf_description(cf : C) -> String {
  objc2_ffi_cf_description(cf.as_cftype())
}

///|
/// `CFRelease(cf)` (no-op for NULL). Prefer `CFRetained[T]`, which releases
/// on drop or `release_now()`.
#borrow(cf)
pub extern "C" fn cf_raw_release(cf : CFType) -> Unit = "objc2_cf_raw_release"

///|
pub impl Eq for CFType with fn equal(self, other) {
  cf_equal(self, other)
}

///|
pub extend CFType with Eq::{equal, not_equal}

///|
/// Open trait implemented by genuine CoreFoundation / Toll-Free-Bridged
/// opaque pointer types (`CFType`, `CGColor`, `CGPath`, `CVBuffer`, …).
/// Plain C handles (`AudioComponent`, `Icon`, `MIDIClient`) do NOT
/// implement `IsCFType` because `CFRelease` would crash on them.
pub(open) trait IsCFType {
  fn as_cftype(Self) -> CFType
  fn from_cftype(CFType) -> Self
}

///|
pub impl IsCFType for CFType with fn as_cftype(self) {
  self
}

///|
pub impl IsCFType for CFType with fn from_cftype(cf) {
  cf
}

///|
pub extend CFType with IsCFType::{as_cftype, from_cftype}

///|
/// GC-tracked CoreFoundation box (`CFRelease` on finalization, or earlier
/// via idempotent `release_now`).
pub type CFBox

///|
/// NULL-able `CFBox` across the FFI (C returns NULL for a NULL `CFType`).
#external
pub type NullableCFBox

///|
#borrow(p)
extern "C" fn objc2_cfbox_is_null(p : NullableCFBox) -> Bool = "objc2_is_null"

///|
#borrow(p)
extern "C" fn objc2_assume_cfbox(p : NullableCFBox) -> CFBox = "objc2_assume_object"

///|
#borrow(cf)
extern "C" fn objc2_cf_box_adopt(cf : CFType) -> NullableCFBox = "objc2_cf_box_adopt"

///|
#borrow(cf)
extern "C" fn objc2_cf_box_retain(cf : CFType) -> NullableCFBox = "objc2_cf_box_retain"

///|
fn[T] cf_retained_erase(r : CFRetained[T]) -> CFRetained[CFType] = "%identity"

///|
#borrow(outer, box)
extern "C" fn objc2_cf_retained_raw(
  outer : CFRetained[CFType],
  box : CFBox,
) -> CFType = "objc2_cf_retained_raw"

///|
/// Inner pointer without the autorelease lifetime extension of
/// `objc2_cf_box_raw`. Only for callers that keep `box` alive themselves.
#borrow(box)
extern "C" fn objc2_cf_box_peek(box : CFBox) -> CFType = "objc2_cf_box_peek"

///|
#borrow(box)
extern "C" fn objc2_cf_box_release_now(box : CFBox) -> Unit = "objc2_cf_box_release_now"

///|
#borrow(box)
extern "C" fn objc2_cf_box_keep_alive(box : CFBox) -> Unit = "objc2_keep_alive"

///|
/// Dual-mode owned CoreFoundation reference:
/// - Automatically calls `CFRelease` when collected by MoonBit GC.
/// - Supports deterministic early release via `release_now()` (idempotent;
///   clears the inner pointer so GC finalization will never double-free).
pub struct CFRetained[T] {
  priv box : CFBox
  priv raw_ty : T
}

///|
/// Take ownership of a `+1` CoreFoundation reference (`Create` / `Copy`).
/// Returns `None` if `raw` is NULL.
pub fn[T : IsCFType] CFRetained::adopt(raw : T) -> CFRetained[T]? {
  let b = objc2_cf_box_adopt(raw.as_cftype())
  if objc2_cfbox_is_null(b) {
    None
  } else {
    Some({ box: objc2_assume_cfbox(b), raw_ty: raw, })
  }
}

///|
/// Retain a `+0` CoreFoundation reference (`Get` rule) into an owned box.
/// Returns `None` if `raw` is NULL.
pub fn[T : IsCFType] CFRetained::retain(raw : T) -> CFRetained[T]? {
  let b = objc2_cf_box_retain(raw.as_cftype())
  if objc2_cfbox_is_null(b) {
    None
  } else {
    Some({ box: objc2_assume_cfbox(b), raw_ty: raw, })
  }
}

///|
/// Borrow the underlying raw CoreFoundation handle (`NULL` if `release_now`
/// was already called). Safe even at the last syntactic use of `self`.
///
/// **Autorelease note**: When called at the last syntactic use of a uniquely
/// owned `CFRetained[T]`, lifetime extension uses `CFAutorelease`. Prefer
/// `CFRetained::with_raw` inside tight loops or background threads without an
/// active `@autoreleasepool` to avoid autorelease-pool accumulation.
pub fn[T : IsCFType] CFRetained::raw(self : CFRetained[T]) -> T {
  ignore(self.raw_ty)
  T::from_cftype(objc2_cf_retained_raw(cf_retained_erase(self), self.box))
}

///|
/// Scoped borrow of the raw CoreFoundation handle that keeps `self` alive
/// across `f` without touching the autorelease pool.
pub fn[T : IsCFType, R] CFRetained::with_raw(
  self : CFRetained[T],
  f : (T) -> R raise?,
) -> R raise? {
  let raw = T::from_cftype(objc2_cf_box_peek(self.box))
  defer objc2_cf_box_keep_alive(self.box)
  f(raw)
}

///|
/// Borrow the underlying raw `CFType` handle (`NULL` if `release_now` was
/// already called). Prefer `CFRetained::with_raw` in loops or threads without
/// an active `@autoreleasepool`.
pub fn[T] CFRetained::as_cftype(self : CFRetained[T]) -> CFType {
  objc2_cf_retained_raw(cf_retained_erase(self), self.box)
}

///|
/// The same owned reference viewed as another CF type, without a check
/// (`CFRetained[CFMutableString]` → `CFRetained[CFString]`,
/// `CFRetained[CFType]` → `CFRetained[CFString]` for a known string).
/// objc2 `CFRetained::cast_unchecked`. Use `try_from_cftype` on the raw
/// handle for a checked view.
pub fn[T, U : IsCFType] CFRetained::cast_unchecked(
  self : CFRetained[T],
) -> CFRetained[U] {
  { box: self.box, raw_ty: U::from_cftype(objc2_cf_box_peek(self.box)), }
}

///|
/// Deterministically `CFRelease` the inner reference immediately.
/// Safe to call multiple times; subsequent GC finalization becomes a no-op.
pub fn[T] CFRetained::release(self : CFRetained[T]) -> Unit {
  objc2_cf_box_release_now(self.box)
}

///|
/// Deprecated alias for `CFRetained::release`.
#deprecated("Use `CFRetained::release` instead.")
pub fn[T] CFRetained::release_now(self : CFRetained[T]) -> Unit {
  self.release()
}

///|
#borrow(box)
extern "C" fn objc2_cf_box_take(box : CFBox) -> CFType = "objc2_cf_box_take"

///|
/// Give up ownership: the caller now owns the `+1` reference and must
/// `CFRelease` it (or adopt it again). The box no longer releases it.
pub fn[T : IsCFType] CFRetained::into_raw(self : CFRetained[T]) -> T {
  ignore(self.raw_ty)
  T::from_cftype(objc2_cf_box_take(self.box))
}

///|
/// `true` if `release_now()` or `into_raw()` has already cleared the handle.
pub fn[T] CFRetained::is_released(self : CFRetained[T]) -> Bool {
  cftype_is_null(objc2_cf_box_peek(self.box))
}

///|
/// `CFEqual` on the two inner references (two released handles are equal).
/// Reads the pointers with `objc2_cf_box_peek` + `keep_alive` rather than
/// `as_cftype`, which would push a retain into the autorelease pool.
pub impl[T] Eq for CFRetained[T] with fn equal(self, other) {
  let r = cf_equal(objc2_cf_box_peek(self.box), objc2_cf_box_peek(other.box))
  objc2_cf_box_keep_alive(self.box)
  objc2_cf_box_keep_alive(other.box)
  r
}

///|
pub extend CFRetained with Eq::{equal, not_equal}

///|
/// `CFHash` of the inner reference, so `CFRetained[T]` works as a `Map` /
/// `HashSet` key with `CFEqual` semantics.
pub impl[T] Hash for CFRetained[T] with fn hash_combine(self, hasher) {
  let h = cf_hash(objc2_cf_box_peek(self.box))
  objc2_cf_box_keep_alive(self.box)
  hasher.combine_uint64(h)
}

///|
pub extend CFRetained with Hash::{hash_combine, hash}

///|
/// `CFCopyDescription` of the inner reference (`"\{s}"`, `println`,
/// `inspect`). A released handle prints `<released CFRetained>`.
pub impl[T] Show for CFRetained[T] with fn output(self, logger) {
  let p = objc2_cf_box_peek(self.box)
  let d = if cftype_is_null(p) {
    "<released CFRetained>"
  } else {
    cf_description(p)
  }
  objc2_cf_box_keep_alive(self.box)
  logger.write_string(d)
}

///|
pub extend CFRetained with Show::{output, to_string}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_bool_id(
  receiver : Object,
  sel : Sel,
  arg : Object,
) -> Bool = "objc2_msg_send_bool_id"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_cstr(receiver : Object, sel : Sel) -> Bytes = "objc2_msg_send_cstr"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_ptr(receiver : Object, sel : Sel) -> Ptr = "objc2_msg_send_ptr"

///|
#borrow(receiver, sel, bytes)
extern "C" fn objc2_msg_send_id_cstr(
  receiver : Class,
  sel : Sel,
  bytes : Bytes,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_cstr"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_u64(
  receiver : Object,
  sel : Sel,
  index : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_u64"

///|
#borrow(receiver, sel, bytes)
extern "C" fn objc2_msg_send_id_ptr_u64(
  receiver : Class,
  sel : Sel,
  bytes : Bytes,
  len : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_ptr_u64"

///|
/// `objc_msgSend` returning `id`. Nil is `None`; never wrapped.
pub fn msg_send_id(
  receiver : Class,
  sel : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id(receiver, sel, family))
}

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_object(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_object(receiver, sel, family))
}

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Unit`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_void(receiver : Object, sel : Sel) -> Unit {
  objc2_msg_send_void(receiver, sel)
}

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Bool`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_bool(receiver : Object, sel : Sel) -> Bool {
  objc2_msg_send_bool(receiver, sel)
}

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Int32`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_i32(receiver : Object, sel : Sel) -> Int32 {
  objc2_msg_send_i32(receiver, sel)
}

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Int64`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_i64(receiver : Object, sel : Sel) -> Int64 {
  objc2_msg_send_i64(receiver, sel)
}

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_f64(receiver : Object, sel : Sel) -> Double {
  objc2_msg_send_f64(receiver, sel)
}

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// no arguments -> `Double`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_f32(receiver : Object, sel : Sel) -> Double {
  objc2_msg_send_f32(receiver, sel)
}

///|
/// Typed `objc_msgSend` `[receiver sel …]`:
/// (`Object`) -> `Object?`. Generated facades call this instead of a
/// per-selector C stub when the ABI matches. `family` is the ARC family
/// of `sel` (`alloc`/`new`/`copy`/`init` return +1; `Other` is retained).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_id_id(
  receiver : Object,
  sel : Sel,
  arg : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id(receiver, sel, arg, family))
}

///|
#borrow(receiver, sel, arg)
extern "C" fn objc2_msg_send_id_id_class(
  receiver : Class,
  sel : Sel,
  arg : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_id_class"

///|
/// Class `id` send with one object argument (`+[NSArray arrayWithObject:]`).
pub fn msg_send_id_id_class(
  receiver : Class,
  sel : Sel,
  arg : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_id_class(receiver, sel, arg, family))
}

///|
/// Instance `-isEqual:`.
pub fn msg_send_bool_id(receiver : Object, sel : Sel, arg : Object) -> Bool {
  objc2_msg_send_bool_id(receiver, sel, arg)
}

///|
/// Instance C-string return, copied into `Bytes` (`-UTF8String`).
pub fn msg_send_cstr(receiver : Object, sel : Sel) -> Bytes {
  objc2_msg_send_cstr(receiver, sel)
}

///|
/// Instance interior pointer (`-bytes`). Not retained.
pub fn msg_send_ptr(receiver : Object, sel : Sel) -> Ptr {
  objc2_msg_send_ptr(receiver, sel)
}

///|
/// Class `id` send with one C-string/`Bytes` argument
/// (`+stringWithUTF8String:`).
pub fn msg_send_id_cstr(
  receiver : Class,
  sel : Sel,
  bytes : Bytes,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_cstr(receiver, sel, bytes, family))
}

///|
/// Instance `id` send with one `NSUInteger` (`-objectAtIndex:`).
pub fn msg_send_id_u64(
  receiver : Object,
  sel : Sel,
  index : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_u64(receiver, sel, index, family))
}

///|
/// Class `id` send with a buffer + length (`+dataWithBytes:length:`).
pub fn msg_send_id_ptr_u64(
  receiver : Class,
  sel : Sel,
  bytes : Bytes,
  len : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_id_ptr_u64(receiver, sel, bytes, len, family))
}

///|
/// `NSString` (+1, owned) from UTF-8 bytes. Prefer `nsstring_from_string`
/// for MoonBit `String`s (no transcoding).
#borrow(utf8)
pub extern "C" fn nsstring_from_utf8(utf8 : Bytes) -> Object = "objc2_nsstring_from_utf8"

///|
/// `-[NSString length]` (UTF-16 code units).
#borrow(obj)
pub extern "C" fn nsstring_length(obj : Object) -> Int32 = "objc2_nsstring_length"

///|
#borrow(receiver, sel)
extern "C" fn objc2_try_msg_send_void(
  receiver : Object,
  sel : Sel,
) -> NullableObject = "objc2_try_msg_send_void"

///|
#borrow(receiver, sel)
extern "C" fn objc2_try_msg_send_id_object(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_try_msg_send_id_object"

///|
extern "C" fn objc2_take_exception() -> NullableObject = "objc2_take_exception"

///|
#borrow(receiver, sel)
extern "C" fn objc2_msg_send_id_error(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_id_error"

///|
extern "C" fn objc2_take_nserror() -> NullableObject = "objc2_take_nserror"

///|
#borrow(exc)
extern "C" fn objc2_exception_code(exc : Exception) -> Int32 = "objc2_exception_code"

///|
#borrow(exc)
extern "C" fn objc2_exception_message(exc : Exception) -> Bytes = "objc2_exception_message"

///|
#borrow(err)
extern "C" fn objc2_nserror_code(err : NSError) -> Int32 = "objc2_nserror_code"

///|
#borrow(err)
extern "C" fn objc2_nserror_domain(err : NSError) -> Bytes = "objc2_nserror_domain"

///|
#borrow(err)
extern "C" fn objc2_nserror_message(err : NSError) -> Bytes = "objc2_nserror_message"

///|
/// Void send inside `objc2_try`. `None` = success; `Some` = caught exception.
pub fn try_msg_send_void(receiver : Object, sel : Sel) -> Exception? {
  adopt_exception(objc2_try_msg_send_void(receiver, sel))
}

///|
/// Instance `id` send inside `objc2_try`: the wrapped result (`None` if
/// the method returned nil), or `Thrown` for a caught `NSException`.
pub fn try_msg_send_id_object(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> Object? raise CocoaError {
  let value = adopt_object(objc2_try_msg_send_id_object(receiver, sel, family))
  match adopt_exception(objc2_take_exception()) {
    Some(exc) => raise Thrown(exc)
    None => value
  }
}

///|
/// Instance `id` send with a C `NSError **` stack slot as the last argument.
/// Raises `Failed` if Cocoa filled the slot, `Thrown` if `@try` caught an
/// exception.
pub fn msg_send_id_error(
  receiver : Object,
  sel : Sel,
  family : RetainFamily,
) -> Object? raise CocoaError {
  let value = adopt_object(objc2_msg_send_id_error(receiver, sel, family))
  match adopt_exception(objc2_take_exception()) {
    Some(exc) => raise Thrown(exc)
    None =>
      match adopt_nserror(objc2_take_nserror()) {
        Some(err) => raise Failed(err)
        None => value
      }
  }
}

///|
/// `NSException` has no `code`; always `0`. Message is `name: reason` Bytes.
pub fn exception_code(exc : Exception) -> Int32 {
  objc2_exception_code(exc)
}

///|
/// `name: reason` of an `NSException` as UTF-8 bytes.
pub fn exception_message(exc : Exception) -> Bytes {
  objc2_exception_message(exc)
}

///|
/// `-[NSError code]` (truncated to `Int32`).
pub fn nserror_code(err : NSError) -> Int32 {
  objc2_nserror_code(err)
}

///|
/// `-[NSError domain]` as UTF-8 bytes.
pub fn nserror_domain(err : NSError) -> Bytes {
  objc2_nserror_domain(err)
}

///|
/// `-[NSError localizedDescription]` as UTF-8 bytes.
pub fn nserror_message(err : NSError) -> Bytes {
  objc2_nserror_message(err)
}

///|
/// Heap ObjC Block (`_Block_copy`). Finalizer `_Block_release`.
/// Same payload layout as `Object` so C can `objc2_unwrap`.
pub type Block

///|
/// Cloned `Object` handle to the same heap `Block` (`moonbit_incref`).
/// Trampolines that take `id` also take Blocks (`@?` shares the unwrap ABI).
#borrow(block)
extern "C" fn objc2_block_as_object(block : Block) -> Object = "objc2_clone_gc_handle"

///|
/// The Block as an `Object` (same heap object, shared handle) so it can be
/// passed to `id` trampolines (`@?` shares the `id` ABI).
pub fn block_as_object(block : Block) -> Object {
  objc2_block_as_object(block)
}

///|
#borrow(p)
extern "C" fn objc2_assume_block(p : NullableObject) -> Block = "objc2_assume_object"

///|
/// `NullableObject` → `Block?` (NULL is `None`); takes ownership of a
/// copied (heap) Block.
pub fn adopt_block(p : NullableObject) -> Block? {
  if objc2_is_null(p) {
    None
  } else {
    Some(objc2_assume_block(p))
  }
}

///|
/// `void (^)(void)`. FuncRef cannot capture; C trampoline holds `f`
/// with `moonbit_incref` for the Block lifetime.
#borrow(closure)
extern "C" fn objc2_block_void(
  invoke : FuncRef[(() -> Unit) -> Unit],
  closure : () -> Unit,
) -> NullableObject = "objc2_block_void"

///|
/// `void (^)(id)`. Nil argument is `None` (`NullableObject` across FFI).
#borrow(closure)
extern "C" fn objc2_block_id(
  invoke : FuncRef[((Object?) -> Unit, NullableObject) -> Unit],
  closure : (Object?) -> Unit,
) -> NullableObject = "objc2_block_id"

///|
/// `void (^)(id, id)`. Nil arguments are `None`.
#borrow(closure)
extern "C" fn objc2_block_id_id(
  invoke : FuncRef[
    ((Object?, Object?) -> Unit, NullableObject, NullableObject) -> Unit,
  ],
  closure : (Object?, Object?) -> Unit,
) -> NullableObject = "objc2_block_id_id"

///|
/// `void (^)(BOOL, id)`. Common Cocoa `(BOOL, NSError *)` completion signature.
#borrow(closure)
extern "C" fn objc2_block_bool_id(
  invoke : FuncRef[((Bool, Object?) -> Unit, Int32, NullableObject) -> Unit],
  closure : (Bool, Object?) -> Unit,
) -> NullableObject = "objc2_block_bool_id"

///|
#borrow(block)
extern "C" fn objc2_block_copy(block : Block) -> NullableObject = "objc2_block_copy"

///|
#borrow(receiver, sel, block)
extern "C" fn objc2_msg_send_void_block(
  receiver : Object,
  sel : Sel,
  block : Block,
) -> Unit = "objc2_msg_send_void_block"

///|
extern "C" fn objc2_block_noop_void() -> NullableObject = "objc2_block_noop_void"

///|
extern "C" fn objc2_block_noop_id() -> NullableObject = "objc2_block_noop_id"

///|
extern "C" fn objc2_block_noop_bool() -> NullableObject = "objc2_block_noop_bool"

///|
extern "C" fn objc2_block_noop_bool_id() -> NullableObject = "objc2_block_noop_bool_id"

///|
/// Zero-allocation static `_NSConcreteGlobalBlock` `void (^)(void)` no-op.
/// Never allocates via `_Block_copy`, never enables multi-threaded GIL mode,
/// and never acquires the MoonBit GIL on invoke (safe on Mach real-time threads).
pub fn block_noop_void() -> Block {
  nonnull_result(adopt_block(objc2_block_noop_void()), "block_noop_void")
}

///|
/// Zero-allocation static `_NSConcreteGlobalBlock` `void (^)(id)` no-op.
pub fn block_noop_id() -> Block {
  nonnull_result(adopt_block(objc2_block_noop_id()), "block_noop_id")
}

///|
/// Zero-allocation static `_NSConcreteGlobalBlock` `void (^)(BOOL)` no-op.
pub fn block_noop_bool() -> Block {
  nonnull_result(adopt_block(objc2_block_noop_bool()), "block_noop_bool")
}

///|
/// Zero-allocation static `_NSConcreteGlobalBlock` `void (^)(BOOL, id)` no-op.
pub fn block_noop_bool_id() -> Block {
  nonnull_result(adopt_block(objc2_block_noop_bool_id()), "block_noop_bool_id")
}

///|
/// Heap ObjC Block `void (^)(void)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_void(f : () -> Unit) -> Block? {
  adopt_block(objc2_block_void(fn(g) { g() }, f))
}

///|
/// Heap ObjC Block `void (^)(id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id(f : (Object?) -> Unit) -> Block? {
  adopt_block(objc2_block_id(fn(g, x) { g(adopt_object(x)) }, f))
}

///|
/// Heap ObjC Block `void (^)(id, id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_id(f : (Object?, Object?) -> Unit) -> Block? {
  adopt_block(
    objc2_block_id_id(fn(g, a, b) { g(adopt_object(a), adopt_object(b)) }, f),
  )
}

///|
/// Heap ObjC Block `void (^)(BOOL, id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_bool_id(f : (Bool, Object?) -> Unit) -> Block? {
  adopt_block(
    objc2_block_bool_id(
      fn(g, ok, err) { g(ok != (0 : Int32), adopt_object(err)) },
      f,
    ),
  )
}

///|
/// `void (^)(NSInteger, id)`: `(NSInteger, NSError *)` completions and
/// `(NSURLSessionAuthChallengeDisposition, NSURLCredential *)`.
#borrow(closure)
extern "C" fn objc2_block_i64_id(
  invoke : FuncRef[((Int64, Object?) -> Unit, Int64, NullableObject) -> Unit],
  closure : (Int64, Object?) -> Unit,
) -> NullableObject = "objc2_block_i64_id"

///|
/// Heap ObjC Block `void (^)(NSInteger, id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_i64_id(f : (Int64, Object?) -> Unit) -> Block? {
  adopt_block(objc2_block_i64_id(fn(g, v, x) { g(v, adopt_object(x)) }, f))
}

///|
/// `void (^)(id, NSUInteger, BOOL *)`. Return `true` to stop.
#borrow(closure)
extern "C" fn objc2_block_id_idx_stop(
  invoke : FuncRef[((Object?, Int64) -> Bool, NullableObject, Int64) -> Int32],
  closure : (Object?, Int64) -> Bool,
) -> NullableObject = "objc2_block_id_idx_stop"

///|
/// Heap ObjC Block `void (^)(id, NSUInteger, BOOL *stop)` that calls `f`;
/// `f` returns `true` to set `*stop`. The closure is retained for the Block's
/// lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_idx_stop(f : (Object?, UInt64) -> Bool) -> Block? {
  adopt_block(
    objc2_block_id_idx_stop(
      fn(g, x, i) {
        if g(adopt_object(x), i) {
          (1 : Int32)
        } else {
          (0 : Int32)
        }
      },
      fn(o, i) { f(o, i.reinterpret_as_uint64()) },
    ),
  )
}

///|
/// `void (^)(BOOL)`. Simple boolean completion callback.
#borrow(closure)
extern "C" fn objc2_block_bool(
  invoke : FuncRef[((Bool) -> Unit, Int32) -> Unit],
  closure : (Bool) -> Unit,
) -> NullableObject = "objc2_block_bool"

///|
/// Heap ObjC Block `void (^)(BOOL)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_bool(f : (Bool) -> Unit) -> Block? {
  adopt_block(objc2_block_bool(fn(g, v) { g(v != (0 : Int32)) }, f))
}

///|
/// `void (^)(NSInteger)`. Integer status / index callback.
#borrow(closure)
extern "C" fn objc2_block_i64(
  invoke : FuncRef[((Int64) -> Unit, Int64) -> Unit],
  closure : (Int64) -> Unit,
) -> NullableObject = "objc2_block_i64"

///|
/// Heap ObjC Block `void (^)(NSInteger)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_i64(f : (Int64) -> Unit) -> Block? {
  adopt_block(objc2_block_i64(fn(g, v) { g(v) }, f))
}

///|
/// `void (^)(NSUInteger)` (same ABI as `block_i64`).
pub fn block_u64(f : (UInt64) -> Unit) -> Block? {
  adopt_block(
    objc2_block_i64(fn(g, v) { g(v) }, fn(v) { f(v.reinterpret_as_uint64()) }),
  )
}

///|
/// `void (^)(id, id, id)`. 3-arg completion (`NSURLSession` data/response/error).
#borrow(closure)
extern "C" fn objc2_block_id_id_id(
  invoke : FuncRef[
    (
      (Object?, Object?, Object?) -> Unit,
      NullableObject,
      NullableObject,
      NullableObject,
    ) -> Unit,
  ],
  closure : (Object?, Object?, Object?) -> Unit,
) -> NullableObject = "objc2_block_id_id_id"

///|
/// Heap ObjC Block `void (^)(id, id, id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_id_id(f : (Object?, Object?, Object?) -> Unit) -> Block? {
  adopt_block(
    objc2_block_id_id_id(
      fn(g, a, b, c) { g(adopt_object(a), adopt_object(b), adopt_object(c)) },
      f,
    ),
  )
}

///|
/// `NSComparisonResult (^)(id, id)` (`NSComparator`). Returns `-1L`, `0L`, `1L`.
#borrow(closure)
extern "C" fn objc2_block_comparator(
  invoke : FuncRef[
    ((Object?, Object?) -> Int64, NullableObject, NullableObject) -> Int64,
  ],
  closure : (Object?, Object?) -> Int64,
) -> NullableObject = "objc2_block_comparator"

///|
/// Heap ObjC Block `NSComparisonResult (^)(id, id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_comparator(f : (Object?, Object?) -> Int64) -> Block? {
  adopt_block(
    objc2_block_comparator(
      fn(g, a, b) { g(adopt_object(a), adopt_object(b)) },
      f,
    ),
  )
}

///|
/// `BOOL (^)(id)`. Predicate Block returning `Bool`.
#borrow(closure)
extern "C" fn objc2_block_predicate(
  invoke : FuncRef[((Object?) -> Bool, NullableObject) -> Int32],
  closure : (Object?) -> Bool,
) -> NullableObject = "objc2_block_predicate"

///|
/// Heap ObjC Block `BOOL (^)(id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_predicate(f : (Object?) -> Bool) -> Block? {
  adopt_block(
    objc2_block_predicate(
      fn(g, x) { if g(adopt_object(x)) { (1 : Int32) } else { (0 : Int32) } },
      f,
    ),
  )
}

///|
/// `void (^)(id, BOOL)`. Object + boolean flag completion callback.
#borrow(closure)
extern "C" fn objc2_block_id_bool(
  invoke : FuncRef[((Object?, Bool) -> Unit, NullableObject, Int32) -> Unit],
  closure : (Object?, Bool) -> Unit,
) -> NullableObject = "objc2_block_id_bool"

///|
/// Heap ObjC Block `void (^)(id, BOOL)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_bool(f : (Object?, Bool) -> Unit) -> Block? {
  adopt_block(
    objc2_block_id_bool(
      fn(g, x, flag) { g(adopt_object(x), flag != (0 : Int32)) },
      f,
    ),
  )
}

///|
/// `void (^)(id, id, BOOL *)` (`NSDictionary` `enumerateKeysAndObjectsUsingBlock:`).
/// Return `true` to stop enumeration.
#borrow(closure)
extern "C" fn objc2_block_id_id_stop(
  invoke : FuncRef[
    ((Object?, Object?) -> Bool, NullableObject, NullableObject) -> Int32,
  ],
  closure : (Object?, Object?) -> Bool,
) -> NullableObject = "objc2_block_id_id_stop"

///|
/// Heap ObjC Block `void (^)(id, id, BOOL *stop)` that calls `f`;
/// `f` returns `true` to set `*stop`. The closure is retained for the Block's
/// lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_id_stop(f : (Object?, Object?) -> Bool) -> Block? {
  adopt_block(
    objc2_block_id_id_stop(
      fn(g, k, v) {
        if g(adopt_object(k), adopt_object(v)) {
          (1 : Int32)
        } else {
          (0 : Int32)
        }
      },
      f,
    ),
  )
}

///|
/// `void (^)(double)`.
#borrow(closure)
extern "C" fn objc2_block_f64(
  invoke : FuncRef[((Double) -> Unit, Double) -> Unit],
  closure : (Double) -> Unit,
) -> NullableObject = "objc2_block_f64"

///|
/// Heap ObjC Block `void (^)(double)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_f64(f : (Double) -> Unit) -> Block? {
  adopt_block(objc2_block_f64(fn(g, v) { g(v) }, f))
}

///|
/// `void (^)(int32_t)`.
#borrow(closure)
extern "C" fn objc2_block_i32(
  invoke : FuncRef[((Int32) -> Unit, Int32) -> Unit],
  closure : (Int32) -> Unit,
) -> NullableObject = "objc2_block_i32"

///|
/// Heap ObjC Block `void (^)(int)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_i32(f : (Int32) -> Unit) -> Block? {
  adopt_block(objc2_block_i32(fn(g, v) { g(v) }, f))
}

///|
/// `void (^)(uint32_t)` (`PGDeviceDescriptor.raiseInterrupt`).
#borrow(closure)
extern "C" fn objc2_block_u32(
  invoke : FuncRef[((UInt32) -> Unit, UInt32) -> Unit],
  closure : (UInt32) -> Unit,
) -> NullableObject = "objc2_block_u32"

///|
/// Heap ObjC Block `void (^)(uint32_t)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_u32(f : (UInt32) -> Unit) -> Block? {
  adopt_block(objc2_block_u32(fn(g, v) { g(v) }, f))
}

///|
/// `void (^)(id, double)`.
#borrow(closure)
extern "C" fn objc2_block_id_f64(
  invoke : FuncRef[((Object?, Double) -> Unit, NullableObject, Double) -> Unit],
  closure : (Object?, Double) -> Unit,
) -> NullableObject = "objc2_block_id_f64"

///|
/// Heap ObjC Block `void (^)(id, double)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_f64(f : (Object?, Double) -> Unit) -> Block? {
  adopt_block(objc2_block_id_f64(fn(g, x, v) { g(adopt_object(x), v) }, f))
}

///|
/// `id (^)(void)`. The Block returns `+0` (autoreleased) like clang Blocks.
#borrow(closure)
extern "C" fn objc2_block_ret_id(
  invoke : FuncRef[(() -> Object?) -> Object],
  closure : () -> Object?,
) -> NullableObject = "objc2_block_ret_id"

///|
/// Heap ObjC Block `id (^)(void)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_ret_id(f : () -> Object?) -> Block? {
  adopt_block(objc2_block_ret_id(fn(g) { object_or_none(g()) }, f))
}

///|
/// `id (^)(id)`.
#borrow(closure)
extern "C" fn objc2_block_id_ret_id(
  invoke : FuncRef[((Object?) -> Object?, NullableObject) -> Object],
  closure : (Object?) -> Object?,
) -> NullableObject = "objc2_block_id_ret_id"

///|
/// Heap ObjC Block `id (^)(id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_ret_id(f : (Object?) -> Object?) -> Block? {
  adopt_block(
    objc2_block_id_ret_id(fn(g, x) { object_or_none(g(adopt_object(x))) }, f),
  )
}

///|
/// `id (^)(double)` (`AXNumericDataAxisDescriptor.valueDescriptionProvider`:
/// `NSString *(^)(double)`).
#borrow(closure)
extern "C" fn objc2_block_f64_ret_id(
  invoke : FuncRef[((Double) -> Object?, Double) -> Object],
  closure : (Double) -> Object?,
) -> NullableObject = "objc2_block_f64_ret_id"

///|
/// Heap ObjC Block `id (^)(double)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_f64_ret_id(f : (Double) -> Object?) -> Block? {
  adopt_block(objc2_block_f64_ret_id(fn(g, v) { object_or_none(g(v)) }, f))
}

///|
/// `id (^)(NSInteger)`.
#borrow(closure)
extern "C" fn objc2_block_i64_ret_id(
  invoke : FuncRef[((Int64) -> Object?, Int64) -> Object],
  closure : (Int64) -> Object?,
) -> NullableObject = "objc2_block_i64_ret_id"

///|
/// Heap ObjC Block `id (^)(NSInteger)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_i64_ret_id(f : (Int64) -> Object?) -> Block? {
  adopt_block(objc2_block_i64_ret_id(fn(g, v) { object_or_none(g(v)) }, f))
}

///|
/// `BOOL (^)(void)`.
#borrow(closure)
extern "C" fn objc2_block_ret_bool(
  invoke : FuncRef[(() -> Bool) -> Int32],
  closure : () -> Bool,
) -> NullableObject = "objc2_block_ret_bool"

///|
/// Heap ObjC Block `BOOL (^)(void)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_ret_bool(f : () -> Bool) -> Block? {
  adopt_block(objc2_block_ret_bool(fn(g) { if g() { 1 } else { 0 } }, f))
}

///|
/// `NSInteger (^)(void)`.
#borrow(closure)
extern "C" fn objc2_block_ret_i64(
  invoke : FuncRef[(() -> Int64) -> Int64],
  closure : () -> Int64,
) -> NullableObject = "objc2_block_ret_i64"

///|
/// Heap ObjC Block `NSInteger (^)(void)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_ret_i64(f : () -> Int64) -> Block? {
  adopt_block(objc2_block_ret_i64(fn(g) { g() }, f))
}

///|
/// `NSInteger (^)(id)`.
#borrow(closure)
extern "C" fn objc2_block_id_ret_i64(
  invoke : FuncRef[((Object?) -> Int64, NullableObject) -> Int64],
  closure : (Object?) -> Int64,
) -> NullableObject = "objc2_block_id_ret_i64"

///|
/// Heap ObjC Block `NSInteger (^)(id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_ret_i64(f : (Object?) -> Int64) -> Block? {
  adopt_block(objc2_block_id_ret_i64(fn(g, x) { g(adopt_object(x)) }, f))
}

///|
/// `double (^)(void)`.
#borrow(closure)
extern "C" fn objc2_block_ret_f64(
  invoke : FuncRef[(() -> Double) -> Double],
  closure : () -> Double,
) -> NullableObject = "objc2_block_ret_f64"

///|
/// Heap ObjC Block `double (^)(void)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_ret_f64(f : () -> Double) -> Block? {
  adopt_block(objc2_block_ret_f64(fn(g) { g() }, f))
}

///|
/// `double (^)(id)`.
#borrow(closure)
extern "C" fn objc2_block_id_ret_f64(
  invoke : FuncRef[((Object?) -> Double, NullableObject) -> Double],
  closure : (Object?) -> Double,
) -> NullableObject = "objc2_block_id_ret_f64"

///|
/// Heap ObjC Block `double (^)(id)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_id_ret_f64(f : (Object?) -> Double) -> Block? {
  adopt_block(objc2_block_id_ret_f64(fn(g, x) { g(adopt_object(x)) }, f))
}

///|
/// `double (^)(double)`.
#borrow(closure)
extern "C" fn objc2_block_f64_ret_f64(
  invoke : FuncRef[((Double) -> Double, Double) -> Double],
  closure : (Double) -> Double,
) -> NullableObject = "objc2_block_f64_ret_f64"

///|
/// Heap ObjC Block `double (^)(double)` that calls `f`. The closure is retained for
/// the Block's lifetime and runs with the MoonBit lock held on whichever
/// thread invokes the Block. `None` only if the Block cannot be allocated.
pub fn block_f64_ret_f64(f : (Double) -> Double) -> Block? {
  adopt_block(objc2_block_f64_ret_f64(fn(g, v) { g(v) }, f))
}

///|
#borrow(block)
extern "C" fn objc2_block_signature(block : Block) -> Bytes = "objc2_block_signature"

///|
/// The Block's extended type signature (`_Block_signature`, e.g.
/// `v16@?0@8`), or `""` if it has none. Every runtime-built Block has one
/// (XPC rejects Blocks without it).
pub fn block_signature(block : Block) -> Bytes {
  objc2_block_signature(block)
}

///|
#borrow(block)
extern "C" fn objc2_block_signature_nargs(block : Block) -> Int32 = "objc2_block_signature_nargs"

///|
/// `[NSMethodSignature signatureWithObjCTypes:_Block_signature(b)].numberOfArguments`
/// (the Block itself counts as argument 0); `-1` without a signature.
pub fn block_signature_nargs(block : Block) -> Int32 {
  objc2_block_signature_nargs(block)
}

///|
#borrow(block)
extern "C" fn objc2_block_call_f64(block : Block, v : Double) -> Unit = "objc2_block_call_f64"

///|
/// Invoke `block` as `void (^)(double)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_f64(block : Block, v : Double) -> Unit {
  objc2_block_call_f64(block, v)
}

///|
#borrow(block)
extern "C" fn objc2_block_call_i32(block : Block, v : Int32) -> Unit = "objc2_block_call_i32"

///|
/// Invoke `block` as `void (^)(int)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_i32(block : Block, v : Int32) -> Unit {
  objc2_block_call_i32(block, v)
}

///|
#borrow(block)
extern "C" fn objc2_block_call_u32(block : Block, v : UInt32) -> Unit = "objc2_block_call_u32"

///|
/// Invoke `block` as `void (^)(uint32_t)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_u32(block : Block, v : UInt32) -> Unit {
  objc2_block_call_u32(block, v)
}

///|
#borrow(block, arg)
extern "C" fn objc2_block_call_id_f64(
  block : Block,
  arg : Object,
  v : Double,
) -> Unit = "objc2_block_call_id_f64"

///|
/// Invoke `block` as `void (^)(id, double)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_id_f64(block : Block, arg : Object?, v : Double) -> Unit {
  objc2_block_call_id_f64(block, object_or_none(arg), v)
}

///|
#borrow(block)
extern "C" fn objc2_block_call_ret_id(block : Block) -> NullableObject = "objc2_block_call_ret_id"

///|
/// Invoke `block` as `id (^)(void)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_ret_id(block : Block) -> Object? {
  adopt_object(objc2_block_call_ret_id(block))
}

///|
#borrow(block, arg)
extern "C" fn objc2_block_call_id_ret_id(
  block : Block,
  arg : Object,
) -> NullableObject = "objc2_block_call_id_ret_id"

///|
/// Invoke `block` as `id (^)(id)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_id_ret_id(block : Block, arg : Object?) -> Object? {
  adopt_object(objc2_block_call_id_ret_id(block, object_or_none(arg)))
}

///|
#borrow(block)
extern "C" fn objc2_block_call_f64_ret_id(
  block : Block,
  v : Double,
) -> NullableObject = "objc2_block_call_f64_ret_id"

///|
/// Invoke `block` as `id (^)(double)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_f64_ret_id(block : Block, v : Double) -> Object? {
  adopt_object(objc2_block_call_f64_ret_id(block, v))
}

///|
#borrow(block)
extern "C" fn objc2_block_call_i64_ret_id(
  block : Block,
  v : Int64,
) -> NullableObject = "objc2_block_call_i64_ret_id"

///|
/// Invoke `block` as `id (^)(NSInteger)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_i64_ret_id(block : Block, v : Int64) -> Object? {
  adopt_object(objc2_block_call_i64_ret_id(block, v))
}

///|
#borrow(block)
extern "C" fn objc2_block_call_ret_bool(block : Block) -> Int32 = "objc2_block_call_ret_bool"

///|
/// Invoke `block` as `BOOL (^)(void)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_ret_bool(block : Block) -> Bool {
  objc2_block_call_ret_bool(block) != 0
}

///|
#borrow(block)
extern "C" fn objc2_block_call_ret_i64(block : Block) -> Int64 = "objc2_block_call_ret_i64"

///|
/// Invoke `block` as `NSInteger (^)(void)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_ret_i64(block : Block) -> Int64 {
  objc2_block_call_ret_i64(block)
}

///|
#borrow(block, arg)
extern "C" fn objc2_block_call_id_ret_i64(block : Block, arg : Object) -> Int64 = "objc2_block_call_id_ret_i64"

///|
/// Invoke `block` as `NSInteger (^)(id)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_id_ret_i64(block : Block, arg : Object?) -> Int64 {
  objc2_block_call_id_ret_i64(block, object_or_none(arg))
}

///|
#borrow(block)
extern "C" fn objc2_block_call_ret_f64(block : Block) -> Double = "objc2_block_call_ret_f64"

///|
/// Invoke `block` as `double (^)(void)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_ret_f64(block : Block) -> Double {
  objc2_block_call_ret_f64(block)
}

///|
#borrow(block, arg)
extern "C" fn objc2_block_call_id_ret_f64(
  block : Block,
  arg : Object,
) -> Double = "objc2_block_call_id_ret_f64"

///|
/// Invoke `block` as `double (^)(id)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_id_ret_f64(block : Block, arg : Object?) -> Double {
  objc2_block_call_id_ret_f64(block, object_or_none(arg))
}

///|
#borrow(block)
extern "C" fn objc2_block_call_f64_ret_f64(block : Block, v : Double) -> Double = "objc2_block_call_f64_ret_f64"

///|
/// Invoke `block` as `double (^)(double)` from MoonBit and return its result
/// (calling a Block handed to MoonBit by an API, or testing one built here).
pub fn block_call_f64_ret_f64(block : Block, v : Double) -> Double {
  objc2_block_call_f64_ret_f64(block, v)
}

///|
#borrow(err)
extern "C" fn objc2_stash_nserror_failed_object(
  err : Object,
  failed : Int32,
) -> Unit = "objc2_stash_nserror_failed_object"

///|
/// Cocoa `NSError **` convention for handwritten sends: the return value
/// decides (`failed`); `err` is kept only on failure (a missing error on
/// failure becomes `__objc2.missingError`). Read back with `take_nserror`.
pub fn stash_nserror_failed(err : Object?, failed : Bool) -> Unit {
  objc2_stash_nserror_failed_object(
    object_or_none(err),
    if failed {
      1
    } else {
      0
    },
  )
}

///|
extern "C" fn objc2_clear_exception() -> Unit = "objc2_clear_exception"

///|
/// Drop a stale exception left in the TLS slot by an earlier send.
pub fn clear_exception() -> Unit {
  objc2_clear_exception()
}

///|
extern "C" fn objc2_last_status() -> Int32 = "objc2_last_status"

///|
/// errno-style status of the last generated C function whose status return
/// (`OSStatus`, `CGLError`, …) was folded into an out-param result
/// (`cgl_choose_pixel_format` → `CGLPixelFormatObj`). `0` on success; the
/// result is NULL/None when this is non-zero.
pub fn last_status() -> Int32 {
  objc2_last_status()
}

///|
/// `extern const unsigned char X[]` (`FSKitVersionString`) via `dlsym`;
/// empty when the symbol is missing.
#borrow(name)
pub extern "C" fn symbol_cstr(name : Bytes) -> Bytes = "objc2_symbol_cstr"

///|
/// `extern const char *const X` via `dlsym` (dereferenced); empty when missing.
#borrow(name)
pub extern "C" fn symbol_cstr_ptr(name : Bytes) -> Bytes = "objc2_symbol_cstr_ptr"

///|
/// Extra `_Block_copy` (+1). `None` if the Block is nil.
pub fn block_copy(block : Block) -> Block? {
  adopt_block(objc2_block_copy(block))
}

///|
/// Void send with one Block argument (completion handler, etc.).
pub fn msg_send_void_block(receiver : Object, sel : Sel, block : Block) -> Unit {
  objc2_msg_send_void_block(receiver, sel, block)
}

///|
#borrow(block)
extern "C" fn objc2_block_call_void(block : Block) -> Unit = "objc2_block_call_void"

///|
#borrow(block, arg)
extern "C" fn objc2_block_call_id(block : Block, arg : Object) -> Unit = "objc2_block_call_id"

///|
#borrow(block, a, b)
extern "C" fn objc2_block_call_id_id(
  block : Block,
  a : Object,
  b : Object,
) -> Unit = "objc2_block_call_id_id"

///|
#borrow(block, err)
extern "C" fn objc2_block_call_bool_id(
  block : Block,
  ok : Int32,
  err : Object,
) -> Unit = "objc2_block_call_bool_id"

///|
#borrow(block)
extern "C" fn objc2_block_call_bool(block : Block, v : Int32) -> Unit = "objc2_block_call_bool"

///|
#borrow(block)
extern "C" fn objc2_block_call_i64(block : Block, v : Int64) -> Unit = "objc2_block_call_i64"

///|
#borrow(block, a, b, c)
extern "C" fn objc2_block_call_id_id_id(
  block : Block,
  a : Object,
  b : Object,
  c : Object,
) -> Unit = "objc2_block_call_id_id_id"

///|
#borrow(block, a, b)
extern "C" fn objc2_block_call_comparator(
  block : Block,
  a : Object,
  b : Object,
) -> Int64 = "objc2_block_call_comparator"

///|
#borrow(block, arg)
extern "C" fn objc2_block_call_predicate(block : Block, arg : Object) -> Bool = "objc2_block_call_predicate"

///|
#borrow(block, arg)
extern "C" fn objc2_block_call_id_bool(
  block : Block,
  arg : Object,
  flag : Int32,
) -> Unit = "objc2_block_call_id_bool"

///|
#borrow(block, k, v)
extern "C" fn objc2_block_call_id_id_stop(
  block : Block,
  k : Object,
  v : Object,
) -> Bool = "objc2_block_call_id_id_stop"

///|
/// Invoke a `void (^)(void)` Block from MoonBit.
pub fn block_call_void(block : Block) -> Unit {
  objc2_block_call_void(block)
}

///|
/// Invoke a `void (^)(id)` Block from MoonBit.
pub fn block_call_id(block : Block, arg : Object?) -> Unit {
  objc2_block_call_id(block, object_or_none(arg))
}

///|
/// Invoke a `void (^)(id, id)` Block from MoonBit.
pub fn block_call_id_id(block : Block, a : Object?, b : Object?) -> Unit {
  objc2_block_call_id_id(block, object_or_none(a), object_or_none(b))
}

///|
/// Invoke a `void (^)(BOOL, id)` Block from MoonBit.
pub fn block_call_bool_id(block : Block, ok : Bool, err : Object?) -> Unit {
  objc2_block_call_bool_id(
    block,
    if ok {
      (1 : Int32)
    } else {
      (0 : Int32)
    },
    object_or_none(err),
  )
}

///|
#borrow(block, obj)
extern "C" fn objc2_block_call_i64_id(
  block : Block,
  v : Int64,
  obj : Object,
) -> Unit = "objc2_block_call_i64_id"

///|
/// Invoke a `void (^)(NSInteger, id)` Block from MoonBit.
pub fn block_call_i64_id(block : Block, v : Int64, obj : Object?) -> Unit {
  objc2_block_call_i64_id(block, v, object_or_none(obj))
}

///|
/// Invoke a `void (^)(BOOL)` Block from MoonBit.
pub fn block_call_bool(block : Block, v : Bool) -> Unit {
  objc2_block_call_bool(block, if v { (1 : Int32) } else { (0 : Int32) })
}

///|
/// Invoke a `void (^)(NSInteger)` Block from MoonBit.
pub fn block_call_i64(block : Block, v : Int64) -> Unit {
  objc2_block_call_i64(block, v)
}

///|
/// Invoke a `void (^)(id, id, id)` Block from MoonBit.
pub fn block_call_id_id_id(
  block : Block,
  a : Object?,
  b : Object?,
  c : Object?,
) -> Unit {
  objc2_block_call_id_id_id(
    block,
    object_or_none(a),
    object_or_none(b),
    object_or_none(c),
  )
}

///|
/// Invoke an `NSComparisonResult (^)(id, id)` Block from MoonBit.
pub fn block_call_comparator(block : Block, a : Object?, b : Object?) -> Int64 {
  objc2_block_call_comparator(block, object_or_none(a), object_or_none(b))
}

///|
/// Invoke a `BOOL (^)(id)` Block from MoonBit.
pub fn block_call_predicate(block : Block, arg : Object?) -> Bool {
  objc2_block_call_predicate(block, object_or_none(arg))
}

///|
/// Invoke a `void (^)(id, BOOL)` Block from MoonBit.
pub fn block_call_id_bool(block : Block, arg : Object?, flag : Bool) -> Unit {
  objc2_block_call_id_bool(
    block,
    object_or_none(arg),
    if flag {
      (1 : Int32)
    } else {
      (0 : Int32)
    },
  )
}

///|
/// Invoke a `void (^)(id, id, BOOL *)` Block from MoonBit, returning `stop`.
pub fn block_call_id_id_stop(block : Block, k : Object?, v : Object?) -> Bool {
  objc2_block_call_id_id_stop(block, object_or_none(k), object_or_none(v))
}

///|
/// ObjC runtime `Protocol *`. Immortal once registered.
#external
pub type Protocol

///|
#borrow(a, b)
extern "C" fn objc2_protocol_eq(a : Protocol, b : Protocol) -> Bool = "objc2_ptr_eq"

///|
pub impl Eq for Protocol with fn equal(self, other) {
  objc2_protocol_eq(self, other)
}

///|
pub extend Protocol with Eq::{equal, not_equal}

///|
#borrow(p)
extern "C" fn objc2_protocol_is_null(p : Protocol) -> Bool = "objc2_is_null"

///|
#borrow(name)
extern "C" fn objc2_protocol_get(name : Bytes) -> Protocol = "objc2_protocol_get"

///|
#borrow(cls, proto)
extern "C" fn objc2_class_add_protocol(cls : Class, proto : Protocol) -> Bool = "objc2_class_add_protocol"

///|
#borrow(cls, proto)
extern "C" fn objc2_class_conforms_to_protocol(
  cls : Class,
  proto : Protocol,
) -> Bool = "objc2_class_conforms_to_protocol"

///|
/// Look up a registered Objective-C protocol by name (`b"NSCopying"`, etc.).
pub fn protocol_get(name : Bytes) -> Protocol? {
  let p = objc2_protocol_get(name)
  if objc2_protocol_is_null(p) {
    None
  } else {
    Some(p)
  }
}

///|
/// `class_addProtocol`. Call before `register_class_pair`.
pub fn class_add_protocol(cls : Class, proto : Protocol) -> Bool {
  objc2_class_add_protocol(cls, proto)
}

///|
/// `class_conformsToProtocol`.
pub fn class_conforms_to_protocol(cls : Class, proto : Protocol) -> Bool {
  objc2_class_conforms_to_protocol(cls, proto)
}

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_void(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Unit = "objc2_msg_send_super_void"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_super_id"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_bool(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Bool = "objc2_msg_send_super_bool"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_i64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Int64 = "objc2_msg_send_super_i64"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_void_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Unit = "objc2_msg_send_super_void_id"

///|
#borrow(receiver, superclass, sel, a, b)
extern "C" fn objc2_msg_send_super_void_id_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  a : Object,
  b : Object,
) -> Unit = "objc2_msg_send_super_void_id_id"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_void_bool(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  v : Bool,
) -> Unit = "objc2_msg_send_super_void_bool"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_void_i64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  x : Int64,
) -> Unit = "objc2_msg_send_super_void_i64"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_void_f64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  x : Double,
) -> Unit = "objc2_msg_send_super_void_f64"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_void_d2(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
) -> Unit = "objc2_msg_send_super_void_d2"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_void_d4(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
) -> Unit = "objc2_msg_send_super_void_d4"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_void_id_bool(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
  v : Bool,
) -> Unit = "objc2_msg_send_super_void_id_bool"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_void_d4_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
  arg : Object,
) -> Unit = "objc2_msg_send_super_void_d4_id"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_id_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_super_id_id"

///|
#borrow(receiver, superclass, sel, a, b)
extern "C" fn objc2_msg_send_super_id_id_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_super_id_id_id"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_id_d2(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_super_id_d2"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_id_d4(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_super_id_d4"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_id_d2_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  arg : Object,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_super_id_d2_id"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_id_i64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  x : Int64,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_super_id_i64"

///|
#borrow(receiver, superclass, sel, arg, sel_arg)
extern "C" fn objc2_msg_send_super_id_id_sel(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
  sel_arg : Sel,
  family : RetainFamily,
) -> NullableObject = "objc2_msg_send_super_id_id_sel"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_bool_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Bool = "objc2_msg_send_super_bool_id"

///|
#borrow(receiver, superclass, sel, sel_arg)
extern "C" fn objc2_msg_send_super_bool_sel(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  sel_arg : Sel,
) -> Bool = "objc2_msg_send_super_bool_sel"

///|
#borrow(receiver, superclass, sel, sel_arg, arg)
extern "C" fn objc2_msg_send_super_bool_sel_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  sel_arg : Sel,
  arg : Object,
) -> Bool = "objc2_msg_send_super_bool_sel_id"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_bool_d2_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  arg : Object,
) -> Bool = "objc2_msg_send_super_bool_d2_id"

///|
#borrow(receiver, superclass, sel, a, b)
extern "C" fn objc2_msg_send_super_bool_id_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  a : Object,
  b : Object,
) -> Bool = "objc2_msg_send_super_bool_id_id"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_bool_i64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  x : Int64,
) -> Bool = "objc2_msg_send_super_bool_i64"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_i64_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Int64 = "objc2_msg_send_super_i64_id"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_f64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Double = "objc2_msg_send_super_f64"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_f64_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Double = "objc2_msg_send_super_f64_id"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_d2_pack(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Double = "objc2_msg_send_super_d2_pack"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_d2_id_pack(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Double = "objc2_msg_send_super_d2_id_pack"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_d4_pack(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Double = "objc2_msg_send_super_d4_pack"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_d4_id_pack(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Double = "objc2_msg_send_super_d4_id_pack"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_d4_d4_pack(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
) -> Double = "objc2_msg_send_super_d4_d4_pack"

///|
#borrow(receiver, superclass, sel)
extern "C" fn objc2_msg_send_super_q2_pack(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Int64 = "objc2_msg_send_super_q2_pack"

///|
#borrow(receiver, superclass, sel, arg)
extern "C" fn objc2_msg_send_super_q2_id_pack(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Int64 = "objc2_msg_send_super_q2_id_pack"

///|
/// `objc_msgSendSuper`: call `superclass`'s implementation of `sel` on
/// `receiver`, returning `Unit` (`define_class`
/// overrides that chain to `super`).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_super_void(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Unit {
  objc2_msg_send_super_void(receiver, superclass, sel)
}

///|
/// `objc_msgSendSuper`: call `superclass`'s implementation of `sel` on
/// `receiver`, returning `Object?` (`define_class`
/// overrides that chain to `super`). `family` is the ARC family of `sel`.
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_super_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(objc2_msg_send_super_id(receiver, superclass, sel, family))
}

///|
/// `objc_msgSendSuper`: call `superclass`'s implementation of `sel` on
/// `receiver`, returning `Bool` (`define_class`
/// overrides that chain to `super`).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_super_bool(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Bool {
  objc2_msg_send_super_bool(receiver, superclass, sel)
}

///|
/// `objc_msgSendSuper`: call `superclass`'s implementation of `sel` on
/// `receiver`, returning `Int64` (`define_class`
/// overrides that chain to `super`).
/// Runs with the MoonBit lock released inside `@try`: an ObjC exception is
/// stashed for `take_exception` and a zero / `None` result is returned.
pub fn msg_send_super_i64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Int64 {
  objc2_msg_send_super_i64(receiver, superclass, sel)
}

///|
pub fn msg_send_super_void_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Unit {
  objc2_msg_send_super_void_id(receiver, superclass, sel, arg)
}

///|
pub fn msg_send_super_void_id_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  a : Object,
  b : Object,
) -> Unit {
  objc2_msg_send_super_void_id_id(receiver, superclass, sel, a, b)
}

///|
pub fn msg_send_super_void_bool(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  v : Bool,
) -> Unit {
  objc2_msg_send_super_void_bool(receiver, superclass, sel, v)
}

///|
pub fn msg_send_super_void_i64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  x : Int64,
) -> Unit {
  objc2_msg_send_super_void_i64(receiver, superclass, sel, x)
}

///|
pub fn msg_send_super_void_f64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  x : Double,
) -> Unit {
  objc2_msg_send_super_void_f64(receiver, superclass, sel, x)
}

///|
pub fn msg_send_super_void_d2(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
) -> Unit {
  objc2_msg_send_super_void_d2(receiver, superclass, sel, d0, d1)
}

///|
pub fn msg_send_super_void_d4(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
) -> Unit {
  objc2_msg_send_super_void_d4(receiver, superclass, sel, d0, d1, d2, d3)
}

///|
pub fn msg_send_super_void_id_bool(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
  v : Bool,
) -> Unit {
  objc2_msg_send_super_void_id_bool(receiver, superclass, sel, arg, v)
}

///|
pub fn msg_send_super_void_d4_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
  arg : Object,
) -> Unit {
  objc2_msg_send_super_void_d4_id(
    receiver, superclass, sel, d0, d1, d2, d3, arg,
  )
}

///|
pub fn msg_send_super_id_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_super_id_id(receiver, superclass, sel, arg, family),
  )
}

///|
pub fn msg_send_super_id_id_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  a : Object,
  b : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_super_id_id_id(receiver, superclass, sel, a, b, family),
  )
}

///|
pub fn msg_send_super_id_d2(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_super_id_d2(receiver, superclass, sel, d0, d1, family),
  )
}

///|
pub fn msg_send_super_id_d4(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_super_id_d4(
      receiver, superclass, sel, d0, d1, d2, d3, family,
    ),
  )
}

///|
pub fn msg_send_super_id_d2_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  arg : Object,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_super_id_d2_id(
      receiver, superclass, sel, d0, d1, arg, family,
    ),
  )
}

///|
pub fn msg_send_super_id_i64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  x : Int64,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_super_id_i64(receiver, superclass, sel, x, family),
  )
}

///|
pub fn msg_send_super_id_id_sel(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
  sel_arg : Sel,
  family : RetainFamily,
) -> Object? {
  adopt_object(
    objc2_msg_send_super_id_id_sel(
      receiver, superclass, sel, arg, sel_arg, family,
    ),
  )
}

///|
pub fn msg_send_super_bool_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Bool {
  objc2_msg_send_super_bool_id(receiver, superclass, sel, arg)
}

///|
pub fn msg_send_super_bool_sel(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  sel_arg : Sel,
) -> Bool {
  objc2_msg_send_super_bool_sel(receiver, superclass, sel, sel_arg)
}

///|
pub fn msg_send_super_bool_sel_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  sel_arg : Sel,
  arg : Object,
) -> Bool {
  objc2_msg_send_super_bool_sel_id(receiver, superclass, sel, sel_arg, arg)
}

///|
pub fn msg_send_super_bool_d2_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  arg : Object,
) -> Bool {
  objc2_msg_send_super_bool_d2_id(receiver, superclass, sel, d0, d1, arg)
}

///|
pub fn msg_send_super_bool_id_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  a : Object,
  b : Object,
) -> Bool {
  objc2_msg_send_super_bool_id_id(receiver, superclass, sel, a, b)
}

///|
pub fn msg_send_super_bool_i64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  x : Int64,
) -> Bool {
  objc2_msg_send_super_bool_i64(receiver, superclass, sel, x)
}

///|
pub fn msg_send_super_i64_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Int64 {
  objc2_msg_send_super_i64_id(receiver, superclass, sel, arg)
}

///|
pub fn msg_send_super_f64(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> Double {
  objc2_msg_send_super_f64(receiver, superclass, sel)
}

///|
pub fn msg_send_super_f64_id(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> Double {
  objc2_msg_send_super_f64_id(receiver, superclass, sel, arg)
}

///|
pub fn msg_send_super_d2_tuple(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> (Double, Double) {
  let f0 = objc2_msg_send_super_d2_pack(receiver, superclass, sel)
  (f0, lane_f64(1))
}

///|
pub fn msg_send_super_d2_id_tuple(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> (Double, Double) {
  let f0 = objc2_msg_send_super_d2_id_pack(receiver, superclass, sel, arg)
  (f0, lane_f64(1))
}

///|
pub fn msg_send_super_d4_tuple(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> (Double, Double, Double, Double) {
  let f0 = objc2_msg_send_super_d4_pack(receiver, superclass, sel)
  (f0, lane_f64(1), lane_f64(2), lane_f64(3))
}

///|
pub fn msg_send_super_d4_id_tuple(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> (Double, Double, Double, Double) {
  let f0 = objc2_msg_send_super_d4_id_pack(receiver, superclass, sel, arg)
  (f0, lane_f64(1), lane_f64(2), lane_f64(3))
}

///|
pub fn msg_send_super_d4_d4_tuple(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
) -> (Double, Double, Double, Double) {
  let f0 = objc2_msg_send_super_d4_d4_pack(
    receiver, superclass, sel, d0, d1, d2, d3,
  )
  (f0, lane_f64(1), lane_f64(2), lane_f64(3))
}

///|
pub fn msg_send_super_q2_tuple(
  receiver : Object,
  superclass : Class,
  sel : Sel,
) -> (Int64, Int64) {
  let f0 = objc2_msg_send_super_q2_pack(receiver, superclass, sel)
  (f0, lane_i64(1))
}

///|
pub fn msg_send_super_q2_id_tuple(
  receiver : Object,
  superclass : Class,
  sel : Sel,
  arg : Object,
) -> (Int64, Int64) {
  let f0 = objc2_msg_send_super_q2_id_pack(receiver, superclass, sel, arg)
  (f0, lane_i64(1))
}

///|
/// MoonBit object stored in a defined class's `_mbt` ivar (`incref`).
pub(all) struct ClassHost {
  handle_void : (Sel) -> Unit
  handle_id : (Sel) -> Object?
  handle_bool : (Sel) -> Bool
  handle_void_self : ((Object, Sel) -> Unit)?
  handle_void_id : (Object, Sel, Object?) -> Unit
  handle_void_id_id : (Object, Sel, Object?, Object?) -> Unit
  handle_void_id_id_id : (Object, Sel, Object?, Object?, Object?) -> Unit
  handle_void_id_i64 : (Object, Sel, Object?, Int64) -> Unit
  handle_void_id_id_i64 : (Object, Sel, Object?, Object?, Int64) -> Unit
  handle_void_id_id_id_i64 : (Object, Sel, Object?, Object?, Object?, Int64) -> Unit
  handle_void_id_f64 : (Object, Sel, Object?, Double) -> Unit
  handle_void_d4 : (Object, Sel, Double, Double, Double, Double) -> Unit
  handle_void_id_d4 : (Object, Sel, Object?, Double, Double, Double, Double) -> Unit
  handle_void_d2 : (Object, Sel, Double, Double) -> Unit
  handle_void_id_d2 : (Object, Sel, Object?, Double, Double) -> Unit
  handle_id_self : ((Object, Sel) -> Object?)?
  handle_id_id : (Object, Sel, Object?) -> Object?
  handle_id_id_id : (Object, Sel, Object?, Object?) -> Object?
  handle_id_id_i64 : (Object, Sel, Object?, Int64) -> Object?
  handle_id_id_id_i64 : (Object, Sel, Object?, Object?, Int64) -> Object?
  handle_bool_self : ((Object, Sel) -> Bool)?
  handle_bool_id : (Object, Sel, Object?) -> Bool
  handle_bool_id_id : (Object, Sel, Object?, Object?) -> Bool
  handle_i64 : (Object, Sel) -> Int64
  handle_i64_id : (Object, Sel, Object?) -> Int64
  handle_i64_id_i64 : (Object, Sel, Object?, Int64) -> Int64
  handle_f64_id_i64 : (Object, Sel, Object?, Int64) -> Double
}

///|
/// `ClassHost` with the three legacy selector-only handlers; every typed IMP
/// shape starts as a no-op. Chain `on_*` to install typed handlers.
pub fn class_host(
  handle_void : (Sel) -> Unit,
  handle_id : (Sel) -> Object?,
  handle_bool : (Sel) -> Bool,
) -> ClassHost {
  {
    handle_void,
    handle_id,
    handle_bool,
    handle_void_self: None,
    handle_void_id: fn(_me, _sel, _arg) { () },
    handle_void_id_id: fn(_me, _sel, _a, _b) { () },
    handle_void_id_id_id: fn(_me, _sel, _a, _b, _c) { () },
    handle_void_id_i64: fn(_me, _sel, _arg, _x) { () },
    handle_void_id_id_i64: fn(_me, _sel, _a, _b, _x) { () },
    handle_void_id_id_id_i64: fn(_me, _sel, _a, _b, _c, _x) { () },
    handle_void_id_f64: fn(_me, _sel, _arg, _x) { () },
    handle_void_d4: fn(_me, _sel, _a, _b, _c, _d) { () },
    handle_void_id_d4: fn(_me, _sel, _arg, _a, _b, _c, _d) { () },
    handle_void_d2: fn(_me, _sel, _a, _b) { () },
    handle_void_id_d2: fn(_me, _sel, _arg, _a, _b) { () },
    handle_id_self: None,
    handle_id_id: fn(_me, _sel, _arg) { None },
    handle_id_id_id: fn(_me, _sel, _a, _b) { None },
    handle_id_id_i64: fn(_me, _sel, _arg, _x) { None },
    handle_id_id_id_i64: fn(_me, _sel, _a, _b, _x) { None },
    handle_bool_self: None,
    handle_bool_id: fn(_me, _sel, _arg) { false },
    handle_bool_id_id: fn(_me, _sel, _a, _b) { false },
    handle_i64: fn(_me, _sel) { 0L },
    handle_i64_id: fn(_me, _sel, _arg) { 0L },
    handle_i64_id_i64: fn(_me, _sel, _arg, _x) { 0L },
    handle_f64_id_i64: fn(_me, _sel, _arg, _x) { 0.0 },
  }
}

///|
/// `ClassHost` whose handlers all do nothing (return `None` / `false` / 0).
pub fn ClassHost::empty() -> ClassHost {
  class_host(fn(_sel) { () }, fn(_sel) { None }, fn(_sel) { false })
}

///|
/// Copy of `self` whose `void_self` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_self(
  self : ClassHost,
  f : (Object, Sel) -> Unit,
) -> ClassHost {
  { ..self, handle_void_self: Some(f), }
}

///|
/// Copy of `self` whose `void_id` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id(
  self : ClassHost,
  f : (Object, Sel, Object?) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id: f, }
}

///|
/// Copy of `self` whose `void_id_id` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id_id(
  self : ClassHost,
  f : (Object, Sel, Object?, Object?) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id_id: f, }
}

///|
/// Copy of `self` whose `void_id_id_id` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id_id_id(
  self : ClassHost,
  f : (Object, Sel, Object?, Object?, Object?) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id_id_id: f, }
}

///|
/// Copy of `self` whose `void_id_i64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id_i64(
  self : ClassHost,
  f : (Object, Sel, Object?, Int64) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id_i64: f, }
}

///|
/// Copy of `self` whose `void_id_id_i64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id_id_i64(
  self : ClassHost,
  f : (Object, Sel, Object?, Object?, Int64) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id_id_i64: f, }
}

///|
/// Copy of `self` whose `void_id_id_id_i64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id_id_id_i64(
  self : ClassHost,
  f : (Object, Sel, Object?, Object?, Object?, Int64) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id_id_id_i64: f, }
}

///|
/// Copy of `self` whose `void_id_f64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id_f64(
  self : ClassHost,
  f : (Object, Sel, Object?, Double) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id_f64: f, }
}

///|
/// Copy of `self` whose `void_d4` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_d4(
  self : ClassHost,
  f : (Object, Sel, Double, Double, Double, Double) -> Unit,
) -> ClassHost {
  { ..self, handle_void_d4: f, }
}

///|
/// Copy of `self` whose `void_id_d4` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id_d4(
  self : ClassHost,
  f : (Object, Sel, Object?, Double, Double, Double, Double) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id_d4: f, }
}

///|
/// Copy of `self` whose `void_d2` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_d2(
  self : ClassHost,
  f : (Object, Sel, Double, Double) -> Unit,
) -> ClassHost {
  { ..self, handle_void_d2: f, }
}

///|
/// Copy of `self` whose `void_id_d2` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_void_id_d2(
  self : ClassHost,
  f : (Object, Sel, Object?, Double, Double) -> Unit,
) -> ClassHost {
  { ..self, handle_void_id_d2: f, }
}

///|
/// Copy of `self` whose `id_self` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_id_self(
  self : ClassHost,
  f : (Object, Sel) -> Object?,
) -> ClassHost {
  { ..self, handle_id_self: Some(f), }
}

///|
/// Copy of `self` whose `id_id` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_id_id(
  self : ClassHost,
  f : (Object, Sel, Object?) -> Object?,
) -> ClassHost {
  { ..self, handle_id_id: f, }
}

///|
/// Copy of `self` whose `id_id_id` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_id_id_id(
  self : ClassHost,
  f : (Object, Sel, Object?, Object?) -> Object?,
) -> ClassHost {
  { ..self, handle_id_id_id: f, }
}

///|
/// Copy of `self` whose `id_id_i64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_id_id_i64(
  self : ClassHost,
  f : (Object, Sel, Object?, Int64) -> Object?,
) -> ClassHost {
  { ..self, handle_id_id_i64: f, }
}

///|
/// Copy of `self` whose `id_id_id_i64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_id_id_id_i64(
  self : ClassHost,
  f : (Object, Sel, Object?, Object?, Int64) -> Object?,
) -> ClassHost {
  { ..self, handle_id_id_id_i64: f, }
}

///|
/// Copy of `self` whose `bool_self` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_bool_self(
  self : ClassHost,
  f : (Object, Sel) -> Bool,
) -> ClassHost {
  { ..self, handle_bool_self: Some(f), }
}

///|
/// Copy of `self` whose `bool_id` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_bool_id(
  self : ClassHost,
  f : (Object, Sel, Object?) -> Bool,
) -> ClassHost {
  { ..self, handle_bool_id: f, }
}

///|
/// Copy of `self` whose `bool_id_id` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_bool_id_id(
  self : ClassHost,
  f : (Object, Sel, Object?, Object?) -> Bool,
) -> ClassHost {
  { ..self, handle_bool_id_id: f, }
}

///|
/// Copy of `self` whose `i64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_i64(
  self : ClassHost,
  f : (Object, Sel) -> Int64,
) -> ClassHost {
  { ..self, handle_i64: f, }
}

///|
/// Copy of `self` whose `i64_id` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_i64_id(
  self : ClassHost,
  f : (Object, Sel, Object?) -> Int64,
) -> ClassHost {
  { ..self, handle_i64_id: f, }
}

///|
/// Copy of `self` whose `i64_id_i64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_i64_id_i64(
  self : ClassHost,
  f : (Object, Sel, Object?, Int64) -> Int64,
) -> ClassHost {
  { ..self, handle_i64_id_i64: f, }
}

///|
/// Copy of `self` whose `f64_id_i64` IMP dispatcher is `f` (called with the
/// instance, the selector, and the IMP arguments).
pub fn ClassHost::on_f64_id_i64(
  self : ClassHost,
  f : (Object, Sel, Object?, Int64) -> Double,
) -> ClassHost {
  { ..self, handle_f64_id_i64: f, }
}

///|
/// C IMP jump targets. Return `Object` (via `object_or_none`) and accept
/// `NullableObject` (via `adopt_object`) so `Option[Object]` never crosses C.
fn objc2_mbt_imp_void(host : ClassHost, me : Object, sel : Sel) -> Unit {
  match host.handle_void_self {
    Some(f) => f(me, sel)
    None => {
      let f = host.handle_void
      f(sel)
    }
  }
}

///|
fn objc2_mbt_imp_void_id(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
) -> Unit {
  let f = host.handle_void_id
  f(me, sel, adopt_object(arg))
}

///|
fn objc2_mbt_imp_void_id_id(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : NullableObject,
  b : NullableObject,
) -> Unit {
  let f = host.handle_void_id_id
  f(me, sel, adopt_object(a), adopt_object(b))
}

///|
fn objc2_mbt_imp_void_id_id_id(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : NullableObject,
  b : NullableObject,
  c : NullableObject,
) -> Unit {
  let f = host.handle_void_id_id_id
  f(me, sel, adopt_object(a), adopt_object(b), adopt_object(c))
}

///|
fn objc2_mbt_imp_void_id_i64(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
  x : Int64,
) -> Unit {
  let f = host.handle_void_id_i64
  f(me, sel, adopt_object(arg), x)
}

///|
fn objc2_mbt_imp_void_id_id_i64(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : NullableObject,
  b : NullableObject,
  x : Int64,
) -> Unit {
  let f = host.handle_void_id_id_i64
  f(me, sel, adopt_object(a), adopt_object(b), x)
}

///|
fn objc2_mbt_imp_void_id_id_id_i64(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : NullableObject,
  b : NullableObject,
  c : NullableObject,
  x : Int64,
) -> Unit {
  let f = host.handle_void_id_id_id_i64
  f(me, sel, adopt_object(a), adopt_object(b), adopt_object(c), x)
}

///|
fn objc2_mbt_imp_void_id_f64(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
  x : Double,
) -> Unit {
  let f = host.handle_void_id_f64
  f(me, sel, adopt_object(arg), x)
}

///|
fn objc2_mbt_imp_void_d4(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Unit {
  let f = host.handle_void_d4
  f(me, sel, a, b, c, d)
}

///|
fn objc2_mbt_imp_void_id_d4(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Unit {
  let f = host.handle_void_id_d4
  f(me, sel, adopt_object(arg), a, b, c, d)
}

///|
fn objc2_mbt_imp_void_d2(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : Double,
  b : Double,
) -> Unit {
  let f = host.handle_void_d2
  f(me, sel, a, b)
}

///|
fn objc2_mbt_imp_void_id_d2(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
  a : Double,
  b : Double,
) -> Unit {
  let f = host.handle_void_id_d2
  f(me, sel, adopt_object(arg), a, b)
}

///|
fn objc2_mbt_imp_id(host : ClassHost, me : Object, sel : Sel) -> Object {
  let r = match host.handle_id_self {
    Some(f) => f(me, sel)
    None => {
      let f = host.handle_id
      f(sel)
    }
  }
  object_or_none(r)
}

///|
fn objc2_mbt_imp_id_id(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
) -> Object {
  let f = host.handle_id_id
  object_or_none(f(me, sel, adopt_object(arg)))
}

///|
fn objc2_mbt_imp_id_id_id(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : NullableObject,
  b : NullableObject,
) -> Object {
  let f = host.handle_id_id_id
  object_or_none(f(me, sel, adopt_object(a), adopt_object(b)))
}

///|
fn objc2_mbt_imp_id_id_i64(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
  x : Int64,
) -> Object {
  let f = host.handle_id_id_i64
  object_or_none(f(me, sel, adopt_object(arg), x))
}

///|
fn objc2_mbt_imp_id_id_id_i64(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : NullableObject,
  b : NullableObject,
  x : Int64,
) -> Object {
  let f = host.handle_id_id_id_i64
  object_or_none(f(me, sel, adopt_object(a), adopt_object(b), x))
}

///|
fn objc2_mbt_imp_bool(host : ClassHost, me : Object, sel : Sel) -> Bool {
  match host.handle_bool_self {
    Some(f) => f(me, sel)
    None => {
      let f = host.handle_bool
      f(sel)
    }
  }
}

///|
fn objc2_mbt_imp_bool_id(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
) -> Bool {
  let f = host.handle_bool_id
  f(me, sel, adopt_object(arg))
}

///|
fn objc2_mbt_imp_bool_id_id(
  host : ClassHost,
  me : Object,
  sel : Sel,
  a : NullableObject,
  b : NullableObject,
) -> Bool {
  let f = host.handle_bool_id_id
  f(me, sel, adopt_object(a), adopt_object(b))
}

///|
fn objc2_mbt_imp_i64(host : ClassHost, me : Object, sel : Sel) -> Int64 {
  let f = host.handle_i64
  f(me, sel)
}

///|
fn objc2_mbt_imp_i64_id(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
) -> Int64 {
  let f = host.handle_i64_id
  f(me, sel, adopt_object(arg))
}

///|
fn objc2_mbt_imp_i64_id_i64(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
  x : Int64,
) -> Int64 {
  let f = host.handle_i64_id_i64
  f(me, sel, adopt_object(arg), x)
}

///|
fn objc2_mbt_imp_f64_id_i64(
  host : ClassHost,
  me : Object,
  sel : Sel,
  arg : NullableObject,
  x : Int64,
) -> Double {
  let f = host.handle_f64_id_i64
  f(me, sel, adopt_object(arg), x)
}

///|
extern "C" fn objc2_class_bind_imps_ext(
  v : FuncRef[(ClassHost, Object, Sel) -> Unit],
  v_id : FuncRef[(ClassHost, Object, Sel, NullableObject) -> Unit],
  v_id_id : FuncRef[
    (ClassHost, Object, Sel, NullableObject, NullableObject) -> Unit,
  ],
  i : FuncRef[(ClassHost, Object, Sel) -> Object],
  i_id : FuncRef[(ClassHost, Object, Sel, NullableObject) -> Object],
  b : FuncRef[(ClassHost, Object, Sel) -> Bool],
  b_id : FuncRef[(ClassHost, Object, Sel, NullableObject) -> Bool],
  q : FuncRef[(ClassHost, Object, Sel) -> Int64],
  q_id : FuncRef[(ClassHost, Object, Sel, NullableObject) -> Int64],
) -> Unit = "objc2_class_bind_imps_ext"

///|
extern "C" fn objc2_class_bind_imps_ext3(
  v_d2 : FuncRef[(ClassHost, Object, Sel, Double, Double) -> Unit],
  v_id_d2 : FuncRef[
    (ClassHost, Object, Sel, NullableObject, Double, Double) -> Unit,
  ],
) -> Unit = "objc2_class_bind_imps_ext3"

///|
extern "C" fn objc2_class_bind_imps_ext2(
  v_id_id_id : FuncRef[
    (ClassHost, Object, Sel, NullableObject, NullableObject, NullableObject) -> Unit,
  ],
  v_id_i64 : FuncRef[(ClassHost, Object, Sel, NullableObject, Int64) -> Unit],
  v_id_id_i64 : FuncRef[
    (ClassHost, Object, Sel, NullableObject, NullableObject, Int64) -> Unit,
  ],
  v_id_id_id_i64 : FuncRef[
    (
      ClassHost,
      Object,
      Sel,
      NullableObject,
      NullableObject,
      NullableObject,
      Int64,
    ) -> Unit,
  ],
  v_id_f64 : FuncRef[(ClassHost, Object, Sel, NullableObject, Double) -> Unit],
  v_d4 : FuncRef[
    (ClassHost, Object, Sel, Double, Double, Double, Double) -> Unit,
  ],
  v_id_d4 : FuncRef[
    (ClassHost, Object, Sel, NullableObject, Double, Double, Double, Double) -> Unit,
  ],
  i_id_id : FuncRef[
    (ClassHost, Object, Sel, NullableObject, NullableObject) -> Object,
  ],
  i_id_i64 : FuncRef[(ClassHost, Object, Sel, NullableObject, Int64) -> Object],
  i_id_id_i64 : FuncRef[
    (ClassHost, Object, Sel, NullableObject, NullableObject, Int64) -> Object,
  ],
  b_id_id : FuncRef[
    (ClassHost, Object, Sel, NullableObject, NullableObject) -> Bool,
  ],
  q_id_i64 : FuncRef[(ClassHost, Object, Sel, NullableObject, Int64) -> Int64],
  d_id_i64 : FuncRef[(ClassHost, Object, Sel, NullableObject, Int64) -> Double],
) -> Unit = "objc2_class_bind_imps_ext2"

///|
fn bind_class_imps() -> Unit {
  objc2_class_bind_imps_ext(
    fn(host, me, sel) { objc2_mbt_imp_void(host, me, sel) },
    fn(host, me, sel, arg) { objc2_mbt_imp_void_id(host, me, sel, arg) },
    fn(host, me, sel, a, b) { objc2_mbt_imp_void_id_id(host, me, sel, a, b) },
    fn(host, me, sel) { objc2_mbt_imp_id(host, me, sel) },
    fn(host, me, sel, arg) { objc2_mbt_imp_id_id(host, me, sel, arg) },
    fn(host, me, sel) { objc2_mbt_imp_bool(host, me, sel) },
    fn(host, me, sel, arg) { objc2_mbt_imp_bool_id(host, me, sel, arg) },
    fn(host, me, sel) { objc2_mbt_imp_i64(host, me, sel) },
    fn(host, me, sel, arg) { objc2_mbt_imp_i64_id(host, me, sel, arg) },
  )
  objc2_class_bind_imps_ext2(
    fn(host, me, sel, a, b, c) {
      objc2_mbt_imp_void_id_id_id(host, me, sel, a, b, c)
    },
    fn(host, me, sel, arg, x) {
      objc2_mbt_imp_void_id_i64(host, me, sel, arg, x)
    },
    fn(host, me, sel, a, b, x) {
      objc2_mbt_imp_void_id_id_i64(host, me, sel, a, b, x)
    },
    fn(host, me, sel, a, b, c, x) {
      objc2_mbt_imp_void_id_id_id_i64(host, me, sel, a, b, c, x)
    },
    fn(host, me, sel, arg, x) {
      objc2_mbt_imp_void_id_f64(host, me, sel, arg, x)
    },
    fn(host, me, sel, a, b, c, d) {
      objc2_mbt_imp_void_d4(host, me, sel, a, b, c, d)
    },
    fn(host, me, sel, arg, a, b, c, d) {
      objc2_mbt_imp_void_id_d4(host, me, sel, arg, a, b, c, d)
    },
    fn(host, me, sel, a, b) { objc2_mbt_imp_id_id_id(host, me, sel, a, b) },
    fn(host, me, sel, arg, x) { objc2_mbt_imp_id_id_i64(host, me, sel, arg, x) },
    fn(host, me, sel, a, b, x) {
      objc2_mbt_imp_id_id_id_i64(host, me, sel, a, b, x)
    },
    fn(host, me, sel, a, b) { objc2_mbt_imp_bool_id_id(host, me, sel, a, b) },
    fn(host, me, sel, arg, x) {
      objc2_mbt_imp_i64_id_i64(host, me, sel, arg, x)
    },
    fn(host, me, sel, arg, x) {
      objc2_mbt_imp_f64_id_i64(host, me, sel, arg, x)
    },
  )
  objc2_class_bind_imps_ext3(
    fn(host, me, sel, a, b) { objc2_mbt_imp_void_d2(host, me, sel, a, b) },
    fn(host, me, sel, arg, a, b) {
      objc2_mbt_imp_void_id_d2(host, me, sel, arg, a, b)
    },
  )
  objc2_class_bind_factory_ext(fn(f, me) { (f.call)(me) })
}

///|
priv struct ClassFactory {
  call : (Object) -> ClassHost
}

///|
extern "C" fn objc2_class_bind_factory_ext(
  invoke : FuncRef[(ClassFactory, Object) -> ClassHost],
) -> Unit = "objc2_class_bind_factory_ext"

///|
#borrow(cls, host)
extern "C" fn objc2_class_register_default(
  cls : Class,
  host : ClassHost,
  overwrite : Int32,
) -> Unit = "objc2_class_register_default"

///|
#borrow(cls, factory)
extern "C" fn objc2_class_set_factory(
  cls : Class,
  factory : ClassFactory,
) -> Unit = "objc2_class_set_factory"

///|
#borrow(name, superclass)
extern "C" fn objc2_define_class(name : Bytes, superclass : Class) -> Class = "objc2_define_class"

///|
#borrow(cls, sel, types)
extern "C" fn objc2_class_add_method(
  cls : Class,
  sel : Sel,
  types : Bytes,
) -> Bool = "objc2_class_add_method"

///|
#borrow(cls)
extern "C" fn objc2_register_class_pair(cls : Class) -> Unit = "objc2_register_class_pair"

///|
#borrow(cls, host)
extern "C" fn objc2_class_new(cls : Class, host : ClassHost) -> NullableObject = "objc2_class_new"

///|
/// `objc_allocateClassPair` plus `_mbt` ivar and a `dealloc` that
/// `moonbit_decref`s the host. Call `class_add_method` / `class_add_protocol`
/// then `register_class_pair`.
pub fn define_class(name : Bytes, superclass : Class) -> Class? {
  bind_class_imps()
  adopt_class(objc2_define_class(name, superclass))
}

///|
/// `class_addMethod`. IMP is a C trampoline into `objc2_mbt_imp_*`.
/// Prefer `class_add_imp` / `Methods`: those pick the encoding from an
/// `ImpSig` (or from the protocol's own method description) so callers
/// do not hand-write `@encode` strings.
///
/// Supported shapes, offsets and qualifiers stripped:
/// `v@:`, `v@:@`, `v@:@@`, `v@:@@@`, `v@:@q`, `v@:@@q`, `v@:@@@q`, `v@:@d`,
/// `v@:dddd` / `v@:{CGRect=…}`, `v@:@dddd` / `v@:@{CGRect=…}`,
/// `v@:dd` / `v@:{CGSize=dd}`, `v@:@dd` / `v@:@{CGSize=dd}`, `B@:`, `B@:@`,
/// `B@:@@`, `@@:`, `@@:@`, `@@:@@`, `@@:@q`, `@@:@@q`, `@@:^v` /
/// `@@:^{_NSZone=}`, `q@:`, `q@:@`, `q@:@q`, `d@:@q`.
#inline(never)
pub fn class_add_method(cls : Class, sel : Sel, types : Bytes) -> Bool {
  bind_class_imps()
  objc2_class_add_method(cls, sel, types)
}

///|
/// `objc_registerClassPair`. After this the class can be instantiated.
pub fn register_class_pair(cls : Class) -> Unit {
  objc2_register_class_pair(cls)
}

///|
/// `alloc`+`init`, store `host` in `_mbt` (`incref`).
pub fn class_new(cls : Class, host : ClassHost) -> Object? {
  bind_class_imps()
  adopt_object(objc2_class_new(cls, host))
}

///|
/// Open trait implemented by `Object` and every generated ObjC class /
/// protocol wrapper across all 195 Apple packages.
pub(open) trait ObjCObject {
  fn as_object(Self) -> Object
  fn from_object(Object) -> Self
  fn static_class() -> Class?
  fn tap(Self, (Self) -> Unit) -> Self = _
}

///|
impl ObjCObject with fn tap(self, f) {
  f(self)
  self
}

///|
pub impl ObjCObject for Object with fn as_object(self) {
  self
}

///|
pub impl ObjCObject for Object with fn from_object(obj) {
  obj
}

///|
pub impl ObjCObject for Object with fn static_class() {
  None
}

///|
pub extend Object with ObjCObject::{as_object, from_object, static_class, tap}

///|
#borrow(e)
extern "C" fn objc2_nserror_clone_object(e : NSError) -> Object = "objc2_clone_gc_handle"

///|
#borrow(e)
extern "C" fn objc2_exception_clone_object(e : Exception) -> Object = "objc2_clone_gc_handle"

///|
/// The `NSError` as a generic `Object` (shared handle).
pub fn NSError::as_object(self : NSError) -> Object {
  objc2_nserror_clone_object(self)
}

///|
/// The `NSException` as a generic `Object` (shared handle).
pub fn Exception::as_object(self : Exception) -> Object {
  objc2_exception_clone_object(self)
}

///|
/// `[a isEqual:b]` (pointer-equal objects short-circuit). Backs `Eq` for
/// every generated class.
#borrow(a, b)
pub extern "C" fn object_is_equal(a : Object, b : Object) -> Bool = "objc2_object_is_equal"

///|
/// `[a hash]` folded to `Int`. Backs `Hash` for every generated class.
#borrow(a)
pub extern "C" fn object_hash(a : Object) -> Int32 = "objc2_object_hash"

///|
/// `[a description]` as a MoonBit `String`. Backs `Show` for every
/// generated class.
#borrow(a)
pub extern "C" fn object_description_string(a : Object) -> String = "objc2_object_description_str"

///|
/// `[a isKindOfClass:cls]`.
#borrow(a, cls)
pub extern "C" fn object_is_kind_of(a : Object, cls : Class) -> Bool = "objc2_object_is_kind_of"

///|
/// `[a respondsToSelector:sel]` via `objc_opt_respondsToSelector` under leaf GIL.
#borrow(a, sel)
pub extern "C" fn object_responds_to_selector(a : Object, sel : Sel) -> Bool = "objc2_object_responds_to"

///|
#borrow(a)
extern "C" fn objc2_object_class(a : Object) -> Class = "objc2_object_class"

///|
/// `[a class]` via `objc_opt_class` under leaf GIL (`None` for nil).
pub fn object_class(a : Object) -> Class? {
  adopt_class(objc2_object_class(a))
}

///|
/// Checked dynamic ObjC cast (`isKindOfClass:` when `To::static_class()`
/// is known; unchecked protocol wrap when `To::static_class()` is `None`).
pub fn[From : ObjCObject, To : ObjCObject] cast(x : From) -> To? {
  let obj = x.as_object()
  match To::static_class() {
    None => Some(To::from_object(obj))
    Some(cls) =>
      if object_is_kind_of(obj, cls) {
        Some(To::from_object(obj))
      } else {
        None
      }
  }
}

///|
pub impl Eq for Object with fn equal(self, other) {
  object_is_equal(self, other)
}

///|
pub extend Object with Eq::{equal, not_equal}

///|
pub impl Hash for Object with fn hash_combine(self, hasher) {
  hasher.combine_int(object_hash(self))
}

///|
pub extend Object with Hash::{hash_combine, hash}

///|
pub impl Show for Object with fn output(self, logger) {
  logger.write_string(object_description_string(self))
}

///|
pub extend Object with Show::{output, to_string}

///|
pub impl Eq for NSError with fn equal(self, other) {
  object_is_equal(self.as_object(), other.as_object())
}

///|
pub extend NSError with Eq::{equal, not_equal}

///|
pub impl Show for NSError with fn output(self, logger) {
  logger.write_string(object_description_string(self.as_object()))
}

///|
pub extend NSError with Show::{output, to_string}

///|
pub impl Eq for Exception with fn equal(self, other) {
  object_is_equal(self.as_object(), other.as_object())
}

///|
pub extend Exception with Eq::{equal, not_equal}

///|
pub impl Show for Exception with fn output(self, logger) {
  logger.write_string(object_description_string(self.as_object()))
}

///|
pub extend Exception with Show::{output, to_string}

///|
/// Zero-transcode UTF-16 MoonBit `String` (`uint16_t *`) ↔ `NSString` / `CFString`.
#borrow(s)
pub extern "C" fn nsstring_from_string(s : String) -> Object = "objc2_nsstring_from_mbt_string"

///|
#borrow(s)
extern "C" fn objc2_nsstring_from_mbt_string_slice(
  s : String,
  offset : Int32,
  len : Int32,
) -> Object = "objc2_nsstring_from_mbt_string_slice"

///|
/// Zero-transcode UTF-16 `StringView` slice → `NSString` (`Object`, +1 owned)
/// with zero intermediate MoonBit `String` allocation.
pub fn nsstring_from_string_view(view : StringView) -> Object {
  let raw = view.data()
  defer keep_alive_string(raw)
  objc2_nsstring_from_mbt_string_slice(raw, view.start_offset(), view.length())
}

///|
/// Zero-transcode `NSString` → MoonBit `String` (`getCharacters:range:`).
/// Preserves interior NUL and supplementary-plane characters.
#borrow(obj)
pub extern "C" fn nsstring_to_string(obj : Object) -> String = "objc2_nsstring_to_mbt_string"

///|
#borrow(s)
extern "C" fn cfstring_from_string_raw(s : String) -> CFType = "objc2_cfstring_from_mbt_string"

///|
/// Zero-transcode `CFStringRef` → MoonBit `String` (empty for NULL).
#borrow(cf)
pub extern "C" fn cfstring_to_string(cf : CFType) -> String = "objc2_cfstring_to_mbt_string"

///|
/// Create a GC-managed `CFRetained[CFType]` (`CFStringRef`) directly from
/// a MoonBit UTF-16 `String`.
pub fn cfstring_from_string(s : String) -> CFRetained[CFType]? {
  CFRetained::adopt(cfstring_from_string_raw(s))
}

///|
/// Mutable out-parameter slot for ObjC `id *` / `T *` out/inout arguments.
pub(all) struct Out[T] {
  mut val : T?
}

///|
/// Empty out-slot (`*out = nil` going in).
pub fn[T] Out::new() -> Out[T] {
  { val: None, }
}

///|
/// Out-slot pre-filled with `v` (for `inout` `id *` parameters).
pub fn[T] Out::with_value(v : T) -> Out[T] {
  { val: Some(v), }
}

///|
/// Dynamic lookup of exported framework global constants (`NSString * const`,
/// `CFStringRef const`, `const CGFloat` / `double`).
#borrow(name)
extern "C" fn objc2_symbol_id_raw(name : Bytes) -> NullableObject = "objc2_symbol_id"

///|
/// Framework global `NullableObject` constant by symbol name (internal FFI bridge).
pub fn symbol_id_raw(name : Bytes) -> NullableObject {
  objc2_symbol_id_raw(name)
}

///|
/// Framework global `id` constant by symbol name (`b"NSFontAttributeName"`),
/// retained; `None` if the symbol is missing on this platform.
pub fn symbol_id(name : Bytes) -> Object? {
  adopt_object(symbol_id_raw(name))
}

///|
/// Framework global `CFTypeRef` constant by symbol name (NULL if missing).
/// Not retained (globals are immortal).
#borrow(name)
pub extern "C" fn symbol_cf(name : Bytes) -> CFType = "objc2_symbol_cf"

///|
/// Framework global `double` / `CGFloat` constant by symbol name (0 if
/// missing).
#borrow(name)
pub extern "C" fn symbol_f64(name : Bytes) -> Double = "objc2_symbol_f64"

///|
/// Integer `extern const` variable read at its width; `kind` is the
/// @encode char code (`'i'`, `'I'`, `'s'`, `'S'`, `'q'`, …). 0 if missing.
#borrow(name)
pub extern "C" fn symbol_int(name : Bytes, kind : Int32) -> Int64 = "objc2_symbol_int"

///|
/// `extern const float` variable widened to `Double`. 0 if missing.
#borrow(name)
pub extern "C" fn symbol_f32(name : Bytes) -> Double = "objc2_symbol_f32"

///|
/// True when the running process can resolve the C symbol `name`
/// (`b"SCDynamicStoreCopyConsoleUser"`). Generated bindings for C
/// functions that some platform lacks return zero / `None` there instead
/// of failing to link; use this to tell "absent" from "returned nothing".
#borrow(name)
pub extern "C" fn symbol_available(name : Bytes) -> Bool = "objc2_symbol_available"

///|
/// Apple platform this binary was compiled for. The tree is platform-neutral,
/// so tests and callers that exercise platform-only API branch on this
/// (`@Objc2Runtime.target_os() is MacOS`).
pub(all) enum TargetOs {
  MacOS
  IOS
  TvOS
  WatchOS
  VisionOS
  MacCatalyst
}

///|
extern "C" fn objc2_target_os() -> Int32 = "objc2_target_os"

///|
extern "C" fn objc2_target_simulator() -> Int32 = "objc2_target_simulator"

///|
/// Compile-time platform (`TARGET_OS_*`) of the running binary.
pub fn target_os() -> TargetOs {
  match objc2_target_os() {
    0 => MacOS
    2 => TvOS
    3 => WatchOS
    4 => VisionOS
    5 => MacCatalyst
    _ => IOS
  }
}

///|
/// True when built for a Simulator slice (`TARGET_OS_SIMULATOR`).
pub fn target_simulator() -> Bool {
  objc2_target_simulator() != 0
}

///|
extern "C" fn objc2_os_version() -> Int32 = "objc2_os_version"

///|
extern "C" fn objc2_os_below(
  macos : Int32,
  ios : Int32,
  tvos : Int32,
  watchos : Int32,
  visionos : Int32,
  maccatalyst : Int32,
) -> Int32 = "objc2_os_below"

///|
#borrow(api)
extern "C" fn objc2_os_unavailable_error(
  api : String,
  need : Int32,
) -> NullableObject = "objc2_os_unavailable_error"

///|
/// The running OS version packed as `major * 10000 + minor * 100 + patch`
/// (`150401` is 15.4.1), read once. Mac Catalyst reports the
/// iOS-equivalent version (macOS 14 runs Mac Catalyst 17).
pub fn os_version() -> Int32 {
  objc2_os_version()
}

///|
/// Deployment-floor guard emitted as the first statement of every binding
/// introduced above the minimum OS (`scripts/min-os.env`). Each argument
/// is that platform's required version packed like `os_version` (0: the
/// floor already has it); only the compiled platform's is read. Below it,
/// raises `CocoaError::Failed` with `NSCocoaErrorDomain` /
/// `NSFeatureUnsupportedError` (3328) and the message
/// `"<api> requires macOS 15.0, running 14.5.0"` instead of the
/// unrecognized-selector exception or missing-symbol crash the call would
/// hit. Cost: one C call (a select and a cached compare).
pub fn require_os(
  api : String,
  macos : Int32,
  ios : Int32,
  tvos : Int32,
  watchos : Int32,
  visionos : Int32,
  maccatalyst : Int32,
) -> Unit raise CocoaError {
  let need = objc2_os_below(macos, ios, tvos, watchos, visionos, maccatalyst)
  if need != 0 {
    raise Failed(adopt_nserror(objc2_os_unavailable_error(api, need)).unwrap())
  }
}

///|
/// Returns `true` when the running OS meets the platform version requirement
/// (`0` = at or below floor, `< 0` = unsupported on this platform).
pub fn os_available(
  macos : Int32,
  ios : Int32,
  tvos : Int32,
  watchos : Int32,
  visionos : Int32,
  maccatalyst : Int32,
) -> Bool {
  objc2_os_below(macos, ios, tvos, watchos, visionos, maccatalyst) == 0
}

///|
/// Guard a weak C function on multi-slice targets: raises `CocoaError::Failed`
/// (`is_unavailable() == true`) when `name` is not resolved at run time.
pub fn require_symbol(api : String, name : Bytes) -> Unit raise CocoaError {
  if !symbol_available(name) {
    raise Failed(adopt_nserror(objc2_os_unavailable_error(api, -1)).unwrap())
  }
}

///|
/// `true` for the error `require_os` raises (an API newer than the
/// running OS): `NSCocoaErrorDomain` / `NSFeatureUnsupportedError`.
pub fn CocoaError::is_unavailable(self : CocoaError) -> Bool {
  self is Failed(_) &&
  self.code() == 3328L &&
  self.domain() == "NSCocoaErrorDomain"
}

///|
#borrow(cf, type_id_fn)
extern "C" fn objc2_ffi_cf_is_type(cf : CFType, type_id_fn : Bytes) -> Bool = "objc2_cf_is_type"

///|
/// `CFGetTypeID(cf) == <type_id_fn>()` (`b"CGColorGetTypeID"`), the type-ID
/// function resolved by name. Backs the generated `T::try_from_cftype(cf)`.
pub fn[C : IsCFType] cf_is_type(cf : C, type_id_fn : Bytes) -> Bool {
  objc2_ffi_cf_is_type(cf.as_cftype(), type_id_fn)
}

///|
extern "C" fn objc2_take_out_id_raw(idx : Int32) -> NullableObject = "objc2_take_out_id"

///|
/// Drain TLS slot `idx` (0..3) filled by an ObjC `id *` out/inout stub.
pub fn take_out_id(idx : Int32) -> NullableObject {
  objc2_take_out_id_raw(idx)
}

///|
/// Read TLS scalar lane `idx` (0..15) filled by a single-call struct-return stub.
pub extern "C" fn lane_f64(idx : Int32) -> Double = "objc2_lane_f64"

///|
/// Read integer TLS lane `idx` (0..15) filled by a struct-return stub.
pub extern "C" fn lane_i64(idx : Int32) -> Int64 = "objc2_lane_i64"

///|
/// Write TLS scalar lane `idx` (0..15): a by-value struct result of a
/// MoonBit-closure Block (generated builders) travels back to C this way.
pub extern "C" fn set_lane_f64(idx : Int32, v : Double) = "objc2_set_lane_f64"

///|
/// Write integer TLS lane `idx` (0..15) (see `set_lane_f64`).
pub extern "C" fn set_lane_i64(idx : Int32, v : Int64) = "objc2_set_lane_i64"

///|
/// `lane_i64(idx)` truncated to `Int32`.
pub fn lane_i32(idx : Int32) -> Int32 {
  lane_i64(idx).to_int()
}

///|
/// `lane_i64(idx) != 0`.
pub fn lane_bool(idx : Int32) -> Bool {
  lane_i64(idx) != 0L
}

///|
/// Strongly-typed wrapper around an Objective-C `NS_OPTIONS` bitmask (`Int64`).
///
/// The phantom type parameter `_T` tags the option family (for example,
/// `Bitflags[NSWindowStyleMask]`), preventing accidental mixing of unrelated
/// bitmasks while compiling down to an unboxed `Int64`.
#warnings("-unused_type_variable")
pub struct Bitflags[T] {
  val : Int64
}

///|
/// `T` is a phantom tag, so equality does not require `T : Eq`.
pub impl[T] Eq for Bitflags[T] with fn equal(self, other) {
  self.val == other.val
}

///|
pub extend Bitflags with Eq::{not_equal, equal}

///|
pub impl[T] Hash for Bitflags[T] with fn hash_combine(self, hasher) {
  hasher.combine(self.val)
}

///|
pub extend Bitflags with Hash::{hash, hash_combine}

///|
pub impl[T] @moonbitlang/core/debug.Debug for Bitflags[T] with fn to_repr(self) {
  @moonbitlang/core/debug.Repr::integer(self.val.to_string())
}

///|
pub extend Bitflags with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub impl[T] Show for Bitflags[T] with fn output(self, logger) {
  logger.write_string("Bitflags(")
  logger.write_string(self.val.to_string())
  logger.write_string(")")
}

///|
pub extend Bitflags with Show::{to_string, output}

///|
/// The empty bitmask, so structs with an option-set field can derive `Default`.
pub impl[T] Default for Bitflags[T] with fn default() {
  { val: 0L, }
}

///|
pub extend Bitflags with Default::{default}

///|
/// Wrap a raw `Int64` bitmask into `Bitflags[T]`.
pub fn[T] Bitflags::new(bits : Int64) -> Bitflags[T] {
  { val: bits, }
}

///|
/// Wrap a raw `Int64` bitmask into `Bitflags[T]`.
pub fn[T] Bitflags::from_bits(bits : Int64) -> Bitflags[T] {
  { val: bits, }
}

///|
/// The empty bitmask (`0L`).
pub fn[T] Bitflags::empty() -> Bitflags[T] {
  { val: 0L, }
}

///|
/// Extract the underlying `Int64` bitmask to pass directly to Objective-C methods.
pub fn[T] Bitflags::bits(self : Bitflags[T]) -> Int64 {
  self.val
}

///|
/// True when no bits are set (`self.bits() == 0L`).
pub fn[T] Bitflags::is_empty(self : Bitflags[T]) -> Bool {
  self.val == 0L
}

///|
/// True when all bits in `other` are set in `self` (`(self & other) == other`).
pub fn[T] Bitflags::contains(self : Bitflags[T], other : Bitflags[T]) -> Bool {
  (self.val & other.val) == other.val
}

///|
/// True when all bits in raw `mask` are set in `self`.
pub fn[T] Bitflags::contains_bits(self : Bitflags[T], mask : Int64) -> Bool {
  (self.val & mask) == mask
}

///|
/// True when at least one bit in `other` is set in `self` (`(self & other) != 0L`).
pub fn[T] Bitflags::intersects(self : Bitflags[T], other : Bitflags[T]) -> Bool {
  (self.val & other.val) != 0L
}

///|
/// Return a new `Bitflags[T]` with the bits of `other` unioned in (`self | other`).
pub fn[T] Bitflags::insert(
  self : Bitflags[T],
  other : Bitflags[T],
) -> Bitflags[T] {
  { val: self.val | other.val, }
}

///|
/// Return a new `Bitflags[T]` with raw `mask` bits unioned in.
pub fn[T] Bitflags::insert_bits(
  self : Bitflags[T],
  mask : Int64,
) -> Bitflags[T] {
  { val: self.val | mask, }
}

///|
/// Return a new `Bitflags[T]` with the bits of `other` cleared (`self & ~other`).
pub fn[T] Bitflags::remove(
  self : Bitflags[T],
  other : Bitflags[T],
) -> Bitflags[T] {
  { val: self.val & other.val.lnot(), }
}

///|
/// Alias for `Bitflags::remove` (`self & ~other`).
pub fn[T] Bitflags::without(
  self : Bitflags[T],
  other : Bitflags[T],
) -> Bitflags[T] {
  self.remove(other)
}

///|
/// Return a new `Bitflags[T]` with raw `mask` bits cleared.
pub fn[T] Bitflags::remove_bits(
  self : Bitflags[T],
  mask : Int64,
) -> Bitflags[T] {
  { val: self.val & mask.lnot(), }
}

///|
/// Return a new `Bitflags[T]` with the bits of `other` toggled (`self ^ other`).
pub fn[T] Bitflags::toggle(
  self : Bitflags[T],
  other : Bitflags[T],
) -> Bitflags[T] {
  { val: self.val ^ other.val, }
}

///|
/// Combine an array of raw `Int64` option constants into `Bitflags[T]`.
pub fn[T] Bitflags::from_array(flags : Array[Int64]) -> Bitflags[T] {
  let mut acc = 0L
  for f in flags {
    acc = acc | f
  }
  { val: acc, }
}

///|
pub impl[T] BitOr for Bitflags[T] with fn lor(
  self : Bitflags[T],
  other : Bitflags[T],
) -> Bitflags[T] {
  { val: self.val | other.val, }
}

///|
pub extend Bitflags with BitOr::{lor}

///|
pub impl[T] BitAnd for Bitflags[T] with fn land(
  self : Bitflags[T],
  other : Bitflags[T],
) -> Bitflags[T] {
  { val: self.val & other.val, }
}

///|
pub extend Bitflags with BitAnd::{land}

///|
pub impl[T] BitXOr for Bitflags[T] with fn lxor(
  self : Bitflags[T],
  other : Bitflags[T],
) -> Bitflags[T] {
  { val: self.val ^ other.val, }
}

///|
pub extend Bitflags with BitXOr::{lxor}

///|
/// Set difference (`self & ~other`).
pub impl[T] Sub for Bitflags[T] with fn sub(
  self : Bitflags[T],
  other : Bitflags[T],
) -> Bitflags[T] {
  { val: self.val & other.val.lnot(), }
}

///|
pub extend Bitflags with Sub::{sub}

///|
/// A C string's UTF-8 bytes (no NUL) as a `String`, invalid sequences
/// replaced (generated wrappers of `const char *` results).
pub fn utf8_to_string(bytes : Bytes) -> String {
  runtime_utf8_to_string(bytes)
}

///|
/// The UTF-8 bytes of `s` (no NUL).
pub fn utf8_bytes(s : String) -> Bytes {
  @utf8.encode(s[:])
}

///|
/// `cstring(s)` for `Some(s)`, empty `Bytes` (passed as `NULL`) for `None`:
/// nullable `const char *` arguments.
pub fn cstring_or_null(s : String?) -> Bytes {
  match s {
    Some(s) => cstring(s)
    None => b""
  }
}

///|
/// UTF-8 bytes of `s` plus a terminating NUL, for `const char *` C
/// arguments (generated C-function wrappers take `String`).
pub fn cstring(s : String) -> Bytes {
  objc2_mbt_string_to_cstring(s)
}

///|
/// UTF-16 → UTF-8 + NUL in one pass in C (was a per-char `Array::push`).
#borrow(s)
extern "C" fn objc2_mbt_string_to_cstring(s : String) -> Bytes = "objc2_mbt_string_to_cstring"

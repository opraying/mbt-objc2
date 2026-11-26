///|
/// Toll-free bridging between Foundation objects and their CoreFoundation
/// twins (`NSString` ↔ `CFString`, `NSArray` ↔ `CFArray`, `NSData` ↔
/// `CFData`, …). objc2: `CFRetained::cast_unchecked` / `Retained::into_raw`.

///|
#borrow(o)
extern "C" fn objc2_bridge_to_cf(o : Object) -> CFType = "objc2_bridge_to_cf"

///|
#borrow(cf)
extern "C" fn objc2_bridge_from_cf(cf : CFType) -> NullableObject = "objc2_bridge_from_cf"

///|
#borrow(cf)
extern "C" fn objc2_cf_retain_count(cf : CFType) -> Int64 = "objc2_cf_retain_count"

///|
/// The CoreFoundation view of `obj` (same pointer, +1 owned by the result).
pub fn[T : ObjCObject] bridge_to_cf(obj : T) -> CFRetained[CFType] {
  match CFRetained::adopt(objc2_bridge_to_cf(obj.as_object())) {
    Some(r) => r
    None => abort("bridge_to_cf: nil object")
  }
}

///|
/// The Foundation view of a CF object, checked against `T`'s class
/// (`None` for a NULL `cf` or a class mismatch, e.g. a CFArray as NSString).
pub fn[C : IsCFType, T : ObjCObject] bridge_from_cf(cf : C) -> T? {
  match adopt_object(objc2_bridge_from_cf(cf.as_cftype())) {
    None => None
    Some(o) => cast(o)
  }
}

///|
#borrow(o)
extern "C" fn objc2_object_retain_count(o : Object) -> Int64 = "objc2_object_retain_count"

///|
/// Retain count of an ObjC / bridged object (diagnostics and tests only).
pub fn[T : ObjCObject] retain_count(obj : T) -> Int64 {
  objc2_object_retain_count(obj.as_object())
}

///|
/// `CFGetRetainCount` (diagnostics and tests only).
pub fn[C : IsCFType] cf_retain_count(cf : C) -> Int64 {
  objc2_cf_retain_count(cf.as_cftype())
}

///|
extern "C" fn objc2_autorelease_pool_push() -> Int64 = "objc2_autorelease_pool_push"

///|
extern "C" fn objc2_autorelease_pool_pop(token : Int64) -> Unit = "objc2_autorelease_pool_pop"

///|
/// Run `f` inside an Objective-C autorelease pool (`@autoreleasepool { }`;
/// objc2: `autoreleasepool(|_| ...)`). Other-family results are retained
/// into their `Object` wrapper, but the callee's autorelease stays in the
/// current pool until it drains. App run loops drain one per event; command
/// line programs, tests, and long loops on a thread without a run loop should
/// wrap work in this so those references are released. The pool is popped
/// even when `f` raises. Must not be split across threads or `async`
/// suspension points.
pub fn[R] autoreleasepool(f : () -> R raise?) -> R raise? {
  let token = objc2_autorelease_pool_push()
  defer objc2_autorelease_pool_pop(token)
  f()
}

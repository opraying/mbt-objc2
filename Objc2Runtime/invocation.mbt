///|
/// The `NSInvocation` an invocation method (`Methods::add_invocation`)
/// receives. Argument indices are 0-based (the first argument after `_cmd`);
/// a getter on a mismatched or missing argument returns zero / `None`.
pub struct Invocation {
  priv obj : Object
}

///|
#borrow(inv)
extern "C" fn objc2_inv_selector(inv : Object) -> Sel = "objc2_inv_selector"

///|
#borrow(inv)
extern "C" fn objc2_inv_arg_count(inv : Object) -> Int = "objc2_inv_arg_count"

///|
#borrow(inv)
extern "C" fn objc2_inv_arg_int(inv : Object, i : Int) -> Int64 = "objc2_inv_arg_int"

///|
#borrow(inv)
extern "C" fn objc2_inv_arg_double(inv : Object, i : Int) -> Double = "objc2_inv_arg_double"

///|
#borrow(inv)
extern "C" fn objc2_inv_arg_object(inv : Object, i : Int) -> NullableObject = "objc2_inv_arg_object"

///|
#borrow(inv)
extern "C" fn objc2_inv_arg_block(inv : Object, i : Int) -> Block = "objc2_inv_arg_object"

///|
#borrow(inv)
extern "C" fn objc2_inv_arg_sel(inv : Object, i : Int) -> Sel = "objc2_inv_arg_sel"

///|
#borrow(inv, out)
extern "C" fn objc2_inv_arg_doubles(
  inv : Object,
  i : Int,
  out : FixedArray[Double],
  n : Int,
) -> Unit = "objc2_inv_arg_doubles"

///|
#borrow(inv)
extern "C" fn objc2_inv_ret_int(inv : Object, v : Int64) -> Unit = "objc2_inv_ret_int"

///|
#borrow(inv)
extern "C" fn objc2_inv_ret_double(inv : Object, v : Double) -> Unit = "objc2_inv_ret_double"

///|
#borrow(inv, obj)
extern "C" fn objc2_inv_ret_object(inv : Object, obj : Object) -> Unit = "objc2_inv_ret_object"

///|
/// Wrap an `NSInvocation` object.
pub fn Invocation::from_object(obj : Object) -> Invocation {
  { obj, }
}

///|
pub fn Invocation::as_object(self : Invocation) -> Object {
  self.obj
}

///|
/// The invoked selector.
pub fn Invocation::selector(self : Invocation) -> Sel {
  objc2_inv_selector(self.obj)
}

///|
/// Number of arguments after `self` and `_cmd`.
pub fn Invocation::arg_count(self : Invocation) -> Int {
  objc2_inv_arg_count(self.obj)
}

///|
/// Integer argument `i` (`char` … `long long`, `BOOL`), sign- or
/// zero-extended by its declared type.
pub fn Invocation::arg_int(self : Invocation, i : Int) -> Int64 {
  objc2_inv_arg_int(self.obj, i)
}

///|
pub fn Invocation::arg_uint(self : Invocation, i : Int) -> UInt64 {
  objc2_inv_arg_int(self.obj, i).reinterpret_as_uint64()
}

///|
pub fn Invocation::arg_bool(self : Invocation, i : Int) -> Bool {
  objc2_inv_arg_int(self.obj, i) != 0L
}

///|
/// `double` / `float` argument `i`.
pub fn Invocation::arg_double(self : Invocation, i : Int) -> Double {
  objc2_inv_arg_double(self.obj, i)
}

///|
/// Object (or Block / Class) argument `i`, retained; `None` for `nil`.
pub fn Invocation::arg_object(self : Invocation, i : Int) -> Object? {
  adopt_object(objc2_inv_arg_object(self.obj, i))
}

///|
/// Block argument `i`, copied to the heap and retained (call it later,
/// e.g. a completion handler, with `block_call_*`); `None` for `nil`.
pub fn Invocation::arg_block(self : Invocation, i : Int) -> Block? {
  match self.arg_object(i) {
    None => None
    Some(_) => Some(objc2_inv_arg_block(self.obj, i))
  }
}

///|
/// Selector argument `i`.
pub fn Invocation::arg_sel(self : Invocation, i : Int) -> Sel {
  objc2_inv_arg_sel(self.obj, i)
}

///|
/// The first `n` doubles of struct argument `i` (`CGRect` 4, `CGPoint` /
/// `CGSize` 2).
pub fn Invocation::arg_doubles(self : Invocation, i : Int, n : Int) -> FixedArray[Double] {
  let out = FixedArray::make(n, 0.0)
  objc2_inv_arg_doubles(self.obj, i, out, n)
  out
}

///|
/// Set an integer / `BOOL` result (narrowed to the declared type).
pub fn Invocation::set_return_int(self : Invocation, v : Int64) -> Unit {
  objc2_inv_ret_int(self.obj, v)
}

///|
pub fn Invocation::set_return_bool(self : Invocation, v : Bool) -> Unit {
  objc2_inv_ret_int(self.obj, if v { 1L } else { 0L })
}

///|
pub fn Invocation::set_return_double(self : Invocation, v : Double) -> Unit {
  objc2_inv_ret_double(self.obj, v)
}

///|
/// Set an object result (returned +0 and autoreleased, like a getter).
pub fn Invocation::set_return_object(self : Invocation, v : Object?) -> Unit {
  objc2_inv_ret_object(self.obj, object_or_none(v))
}

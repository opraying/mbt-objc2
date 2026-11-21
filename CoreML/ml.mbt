///|
/// Idiomatic MoonBit covers for `CoreML` (`MLMultiArray` and `MLFeatureValue`).

///|
fn ml_i64_nsarray(
  dims : Array[Int64],
) -> @Foundation.NSArrayOf[@Foundation.NSNumber] {
  let nums : Array[@Foundation.NSNumber] = []
  for d in dims {
    match @Foundation.NSNumber::new_i64(d) {
      Some(n) => nums.push(n)
      None => ()
    }
  }
  @Foundation.NSArrayOf::from_array(nums)
}

///|
fn ml_nsarray_to_i64(arr : @Foundation.NSArray?) -> Array[Int64] {
  let out : Array[Int64] = []
  match arr {
    None => out
    Some(a) => {
      let n = a.len().to_int()
      let mut i = 0
      while i < n {
        let v : @Foundation.NSNumber? = a.get_as(i)
        match v {
          Some(num) => out.push(num.as_i64())
          None => ()
        }
        i = i + 1
      }
      out
    }
  }
}

///|
/// Allocate and initialize an `MLMultiArray` from MoonBit shape dimensions
/// (`-[MLMultiArray initWithShape:dataType:error:]`).
pub fn MLMultiArray::with_shape(
  shape : Array[Int64],
  data_type : Int64,
) -> MLMultiArray? raise @Objc2Runtime.CocoaError {
  match MLMultiArray::alloc() {
    None => None
    Some(raw) =>
      raw.init_with_shape_data_type_error(ml_i64_nsarray(shape), data_type)
  }
}

///|
/// Return the tensor shape dimensions of `self` as `Array[Int64]`.
pub fn MLMultiArray::shape_dims(self : MLMultiArray) -> Array[Int64] {
  ml_nsarray_to_i64(self.shape().map(fn(a) { a.as_nsarray() }))
}

///|
/// Return the tensor stride dimensions of `self` as `Array[Int64]`.
pub fn MLMultiArray::stride_dims(self : MLMultiArray) -> Array[Int64] {
  ml_nsarray_to_i64(self.strides().map(fn(a) { a.as_nsarray() }))
}

///|
/// Read a linear element as `Double` (`-[MLMultiArray objectAtIndexedSubscript:]`).
pub fn MLMultiArray::get_f64(self : MLMultiArray, index : Int64) -> Double? {
  match self.object_at_indexed_subscript(index) {
    Some(n) => Some(n.as_f64())
    None => None
  }
}

///|
/// Write a linear element from `Double` (`-[MLMultiArray setObject:atIndexedSubscript:]`).
pub fn MLMultiArray::set_f64(
  self : MLMultiArray,
  index : Int64,
  value : Double,
) -> Unit {
  match @Foundation.NSNumber::new_f64(value) {
    Some(n) => self.set_object_at_indexed_subscript(n, index)
    None => ()
  }
}

///|
/// Read a multi-dimensional element at `coords` as `Double`
/// (`-[MLMultiArray objectForKeyedSubscript:]`).
pub fn MLMultiArray::get_at(
  self : MLMultiArray,
  coords : Array[Int64],
) -> Double? {
  match self.object_for_keyed_subscript(ml_i64_nsarray(coords)) {
    Some(n) => Some(n.as_f64())
    None => None
  }
}

///|
/// Write a multi-dimensional element at `coords` from `Double`
/// (`-[MLMultiArray setObject:forKeyedSubscript:]`).
pub fn MLMultiArray::set_at(
  self : MLMultiArray,
  coords : Array[Int64],
  value : Double,
) -> Unit {
  match @Foundation.NSNumber::new_f64(value) {
    Some(n) => self.set_object_for_keyed_subscript(n, ml_i64_nsarray(coords))
    None => ()
  }
}

///|
/// Construct a string `MLFeatureValue` from a MoonBit `String`
/// (`+[MLFeatureValue featureValueWithString:]`).
pub fn MLFeatureValue::of_str(value : String) -> MLFeatureValue? {
  MLFeatureValue::feature_value_with_string(@Foundation.NSString::of(value))
}

///|
/// Read the string payload of an `MLFeatureValue` as a MoonBit `String`
/// (`-[MLFeatureValue stringValue]`).
pub fn MLFeatureValue::str_value(self : MLFeatureValue) -> String? {
  match self.string_value() {
    Some(s) => Some(s.to_str())
    None => None
  }
}
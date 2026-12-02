///|
/// - **Overlay**: sum-view
///
/// Algebraic MoonBit sum-type view over untyped Foundation property-list, JSON,
/// `userInfo`, and `NSUserDefaults` object graphs (`NSNull`, `NSNumber`,
/// `NSString`, `NSData`, `NSDate`, `NSArray`, `NSDictionary`, with
/// `Object(NSObject)` fallback for custom Objective-C classes).
///
/// Enables idiomatic MoonBit nested structural `match` / `is` pattern matching
/// instead of repetitive `T::cast` chains.

///|
/// Algebraic view of a Foundation property-list / JSON / `userInfo` value.
#derive(Eq)
pub(all) enum ObjCValueView {
  Null
  Bool(Bool)
  Int(Int64)
  Float(Double)
  Str(String)
  Data(Bytes)
  Date(Double)
  Array(Array[ObjCValueView])
  Dict(Map[String, ObjCValueView])
  Object(NSObject)
}

///|
pub extend ObjCValueView with Eq::{equal, not_equal}

///|
pub impl Show for ObjCValueView with fn output(self, logger) {
  match self {
    Null => logger.write_string("Null")
    Bool(b) => logger.write_string("Bool(\{b})")
    Int(i) => logger.write_string("Int(\{i})")
    Float(f) => logger.write_string("Float(\{f})")
    Str(s) => logger.write_string("Str(\"\{s}\")")
    Data(b) => logger.write_string("Data(\{b.length()} bytes)")
    Date(ts) => logger.write_string("Date(\{ts})")
    Array(xs) => {
      logger.write_string("Array([")
      for i, x in xs {
        if i > 0 {
          logger.write_string(", ")
        }
        x.output(logger)
      }
      logger.write_string("])")
    }
    Dict(m) => {
      logger.write_string("Dict({")
      let mut first = true
      for k, v in m {
        if !first {
          logger.write_string(", ")
        }
        first = false
        logger.write_string("\"\{k}\": ")
        v.output(logger)
      }
      logger.write_string("})")
    }
    Object(o) => {
      logger.write_string("Object(")
      o.output(logger)
      logger.write_char(')')
    }
  }
}

///|
pub extend ObjCValueView with Show::{output, to_string}

///|
pub impl @debug.Debug for ObjCValueView with fn to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
pub extend ObjCValueView with @debug.Debug::{to_repr}

///|
/// Convert any `NSObject` recursively into an algebraic `ObjCValueView`.
///
/// Accurately distinguishes `CFBoolean` (`kCFBooleanTrue`/`kCFBooleanFalse`)
/// from integer `NSNumber` (`@(1)` / `@(0)`) and floating-point `NSNumber`
/// (`f`/`d` `@encode`). Unrecognized Objective-C classes are preserved in
/// `Object(self)`.
pub fn NSObject::to_value_view(self : NSObject) -> ObjCValueView {
  if NSNull::cast(self) is Some(_) {
    return Null
  }
  if @Objc2Runtime.is_cfboolean(self.as_object()) is Some(b) {
    return Bool(b)
  }
  if NSNumber::cast(self) is Some(num) {
    let enc = NSValue::from_object(num.as_object()).obj_c_type()
    if enc.length() > 0 && (enc[0] == b'f' || enc[0] == b'd') {
      return Float(num.as_f64())
    }
    return Int(num.as_i64())
  }
  if NSString::cast(self) is Some(s) {
    return Str(s.to_string())
  }
  if NSData::cast(self) is Some(d) {
    return Data(d.to_bytes())
  }
  if NSDate::cast(self) is Some(dt) {
    return Date(dt.time_interval_since1970())
  }
  if NSArray::cast(self) is Some(arr) {
    let out : Array[ObjCValueView] = Array(capacity=arr.len().to_int())
    for item in arr.iter() {
      out.push(item.to_value_view())
    }
    return Array(out)
  }
  if NSDictionary::cast(self) is Some(dict) {
    return Dict(dict.to_value_map())
  }
  Object(self)
}

///|
/// Convert an `NSDictionary` recursively into a MoonBit `Map[String, ObjCValueView]`.
/// Non-`NSString` keys fall back to their Objective-C `-description`.
pub fn NSDictionary::to_value_map(
  self : NSDictionary,
) -> Map[String, ObjCValueView] {
  let out : Map[String, ObjCValueView] = Map([])
  for k, v in self.iter2() {
    let key = match NSString::cast(k) {
      Some(s) => s.to_string()
      None => k.description().unwrap_or("")
    }
    out.set(key, v.to_value_view())
  }
  out
}

///|
/// Materialize an `ObjCValueView` back into a Foundation `NSObject` graph.
pub fn ObjCValueView::to_nsobject(self : ObjCValueView) -> NSObject {
  match self {
    Null => NSNull::null().as_nsobject()
    Bool(b) => NSNumber::new_bool(b).as_nsobject()
    Int(i) => NSNumber::new_i64(i).as_nsobject()
    Float(f) => NSNumber::new_f64(f).as_nsobject()
    Str(s) => NSString::of(s).as_nsobject()
    Data(b) => NSData::from_bytes(b).as_nsobject()
    Date(ts) => NSDate::date_with_time_interval_since1970(ts).as_nsobject()
    Array(xs) => {
      let arr = NSMutableArray::array()
      for x in xs {
        arr.add_object(x.to_nsobject())
      }
      arr.as_nsarray().as_nsobject()
    }
    Dict(m) => {
      let dict = NSMutableDictionary::dictionary()
      for k, v in m {
        dict.put_str(k, v.to_nsobject())
      }
      dict.as_nsdictionary().as_nsobject()
    }
    Object(o) => o
  }
}

///|
/// Look up a string key inside a `Dict` view (`view["key"]`). Returns `None`
/// for non-`Dict` variants or missing keys.
#alias("_[_]")
pub fn ObjCValueView::get_key(
  self : ObjCValueView,
  key : StringView,
) -> ObjCValueView? {
  match self {
    Dict(m) => m.get(key.to_owned())
    _ => None
  }
}

///|
/// Bounds-checked element lookup inside an `Array` view. Returns `None` for
/// non-`Array` variants or out-of-bounds indices.
pub fn ObjCValueView::at(self : ObjCValueView, index : Int32) -> ObjCValueView? {
  match self {
    Array(xs) =>
      if index >= 0 && index < xs.length() {
        Some(xs[index])
      } else {
        None
      }
    _ => None
  }
}

///|
/// Extract a `Bool` if `self` is `Bool(b)`.
pub fn ObjCValueView::as_bool(self : ObjCValueView) -> Bool? {
  match self {
    Bool(b) => Some(b)
    _ => None
  }
}

///|
/// Extract an `Int64` if `self` is `Int(i)`.
pub fn ObjCValueView::as_int(self : ObjCValueView) -> Int64? {
  match self {
    Int(i) => Some(i)
    _ => None
  }
}

///|
/// Extract a `Double` if `self` is `Float(f)` or `Int(i)` (widened to `Double`).
pub fn ObjCValueView::as_float(self : ObjCValueView) -> Double? {
  match self {
    Float(f) => Some(f)
    Int(i) => Some(i.to_double())
    _ => None
  }
}

///|
/// Extract a `String` if `self` is `Str(s)`.
pub fn ObjCValueView::as_str(self : ObjCValueView) -> String? {
  match self {
    Str(s) => Some(s)
    _ => None
  }
}

///|
/// Extract `Bytes` if `self` is `Data(b)`.
pub fn ObjCValueView::as_bytes(self : ObjCValueView) -> Bytes? {
  match self {
    Data(b) => Some(b)
    _ => None
  }
}

///|
/// Parse UTF-8 JSON bytes in `self` via `NSJSONSerialization` directly into an
/// algebraic `ObjCValueView` (fragments allowed).
pub fn NSData::parse_json(
  self : NSData,
) -> ObjCValueView raise @Objc2Runtime.CocoaError {
  NSJSONSerialization::json_object_with_data(
    self,
    options=NSJSONReadingOptions::fragments_allowed(),
  ).to_value_view()
}

///|
/// Serialize `self` to UTF-8 JSON `NSData` via `NSJSONSerialization`.
pub fn ObjCValueView::to_json_data(
  self : ObjCValueView,
  pretty~ : Bool = false,
) -> NSData raise @Objc2Runtime.CocoaError {
  let opts = if pretty {
    NSJSONWritingOptions::pretty_printed() |
    NSJSONWritingOptions::fragments_allowed() |
    NSJSONWritingOptions::sorted_keys()
  } else {
    NSJSONWritingOptions::fragments_allowed()
  }
  NSJSONSerialization::data_with_json_object(self.to_nsobject(), options=opts)
}

///|
/// Serialize `self` to a MoonBit JSON `String` via `NSJSONSerialization`.
pub fn ObjCValueView::to_json_string(
  self : ObjCValueView,
  pretty~ : Bool = false,
) -> String raise @Objc2Runtime.CocoaError {
  let data = self.to_json_data(pretty~)
  match NSString::from_utf8(data.to_bytes()) {
    Some(s) => s.to_string()
    None => ""
  }
}

///|
/// Parse XML or binary Apple Property List bytes in `self` via
/// `NSPropertyListSerialization` directly into an algebraic `ObjCValueView`.
pub fn NSData::parse_plist(
  self : NSData,
) -> ObjCValueView raise @Objc2Runtime.CocoaError {
  let fmt = Ref(NSPropertyListFormat::binary_formatv10())
  NSPropertyListSerialization::property_list_with_data(
    self,
    options=0UL,
    format=fmt,
  ).to_value_view()
}

///|
/// Serialize `self` into Apple Property List `NSData` (binary by default, or
/// XML when `binary=false`).
pub fn ObjCValueView::to_plist_data(
  self : ObjCValueView,
  binary~ : Bool = true,
) -> NSData raise @Objc2Runtime.CocoaError {
  let fmt = if binary {
    NSPropertyListFormat::binary_formatv10()
  } else {
    NSPropertyListFormat::xml_formatv10()
  }
  NSPropertyListSerialization::data_with_property_list(
    self.to_nsobject(),
    format=fmt,
    options=0UL,
  )
}

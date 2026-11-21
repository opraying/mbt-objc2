///|
/// Runtime types used by generated CF facades that return `id`.
///
/// Owned (`+1`) results are always `CFRetained[...]` (released by the GC,
/// or early with `release_now`); `CFType` results are `+0` borrows.
///
/// Handwritten vs objc2 `src/*.rs`:
/// - Cover: `string.rs` from_str, `data.rs` from_bytes, `url.rs`
///   from_file_path, `geometry.rs` CGPoint/CGSize/CGRect, `number.rs`
///   i64/i32, `date.rs` unix seconds, `error.rs` create.
/// - Cannot: `array.rs`/`dictionary.rs` from_objects (`r^*` callbacks),
///   UUID-bytes struct, bitfields.
/// - Skip (Rust-only): macros, retained/opaque, thread_safety, type_traits,
///   Display/Ord, SystemTime.
pub using @Objc2Runtime {
  type Object,
  type NullableObject,
  type CFType,
  type CFRetained,
}

///|
/// `kCFStringEncodingUTF8` (0x08000100).
pub const CF_STRING_ENCODING_UTF8 : UInt = 134217984U

///|
#borrow(cf)
extern "C" fn objc2_cf_is_null(cf : CFType) -> Bool = "objc2_cf_is_null"

///|
extern "C" fn objc2_cf_null() -> CFType = "objc2_cf_null"

///|
extern "C" fn objc2_cf_number_from_i64(v : Int64) -> CFType = "objc2_cf_number_from_i64"

///|
#borrow(n)
extern "C" fn objc2_cf_number_as_i64(n : CFType) -> Int64 = "objc2_cf_number_as_i64"

///|
extern "C" fn objc2_cf_boolean(v : Bool) -> CFType = "objc2_cf_boolean"

///|
/// NULL `CFAllocatorRef` (default allocator).
pub fn cf_null() -> CFType {
  objc2_cf_null()
}

///|
/// `kCFAbsoluteTimeIntervalSince1970`.
pub const CF_ABSOLUTE_TIME_INTERVAL_SINCE_1970 : Double = 978307200.0

///|
/// GC-managed `CFDate` from Unix seconds (`CFDateCreate`; objc2
/// `from_system_time` without `SystemTime`).
pub fn cf_date_from_unix(seconds : Double) -> CFRetained[CFType]? {
  cf_date_create(
    objc2_cf_null(),
    seconds - CF_ABSOLUTE_TIME_INTERVAL_SINCE_1970,
  )
}

///|
/// GC-managed `CFError` (`CFErrorCreate`, `userInfo` NULL; objc2
/// `CFError::new`).
pub fn cf_error_new(domain : CFType, code : Int64) -> CFRetained[CFType]? {
  cf_error_create(objc2_cf_null(), domain, code, objc2_cf_null())
}

///|
pub fn cfnumber_as_i64(n : CFType) -> Int64 {
  objc2_cf_number_as_i64(n)
}

///|
/// `kCFBooleanTrue` / `kCFBooleanFalse`. Static; do not `CFRelease`.
pub fn cf_boolean(v : Bool) -> CFType {
  objc2_cf_boolean(v)
}

///|
/// NULL check only: `None` for NULL, otherwise the same unowned handle.
/// Takes no ownership; use `CFRetained::adopt` for a `+1` result.
pub fn adopt_cftype(cf : CFType) -> CFType? {
  if objc2_cf_is_null(cf) {
    None
  } else {
    Some(cf)
  }
}

///|
/// GC-managed `CFString` from UTF-8 `Bytes` (`CFStringCreateWithBytes`;
/// copies `utf8`, including interior NUL). objc2 `CFString::from_str`.
/// For a MoonBit `String` use `cfstring_from_string` (no transcode).
pub fn cf_string_from_utf8(utf8 : Bytes) -> CFRetained[CFType]? {
  cf_string_create_with_bytes(
    objc2_cf_null(),
    utf8,
    utf8.length().to_int64(),
    CF_STRING_ENCODING_UTF8,
    false,
  )
}

///|
pub fn cfdata_len(data : CFType) -> Int64 {
  cf_data_get_length(data)
}

///|
/// GC-managed `CFAttributedString` with no attributes
/// (`CFAttributedStringCreate`).
pub fn cf_attributed_string_from_str(utf8 : Bytes) -> CFRetained[CFType]? {
  match cf_string_from_utf8(utf8) {
    None => None
    Some(s) =>
      s.with_raw(fn(raw) {
        cf_attributed_string_create(objc2_cf_null(), raw, objc2_cf_null())
      })
  }
}

///|
/// `CFStringGetLength`. macOS check: UTF-8 `CFString` length.
pub fn cfstring_length(s : CFType) -> Int64 {
  cf_string_get_length(s)
}

///|
/// Manual `CFRelease` of a raw handle the caller owns (a `+1` obtained
/// with `CFRetained::into_raw` or a manual `cf_retain`). Owned helper
/// results are `CFRetained`: use `CFRetained::release_now` for a
/// deterministic release instead.
pub fn cf_release_now(cf : CFType) -> Unit {
  cf_release(cf)
}

///|
/// Zero-transcode UTF-16 MoonBit `String` → GC-managed `CFRetained[CFType]` (`CFStringRef`).
pub fn cfstring_from_string(s : String) -> CFRetained[CFType]? {
  @Objc2Runtime.cfstring_from_string(s)
}

///|
/// Zero-transcode `CFStringRef` → MoonBit UTF-16 `String`.
pub fn cfstring_to_string(s : CFType) -> String {
  @Objc2Runtime.cfstring_to_string(s)
}

///|
extern "C" fn objc2_cf_number_from_i32(v : Int) -> CFType = "objc2_cf_number_from_i32"

///|
extern "C" fn objc2_cf_number_from_f64(v : Double) -> CFType = "objc2_cf_number_from_f64"

///|
#borrow(n)
extern "C" fn objc2_cf_number_as_f64(n : CFType) -> Double = "objc2_cf_number_as_f64"

///|
extern "C" fn objc2_cf_type_array_callbacks() -> CFType = "objc2_cf_type_array_callbacks"

///|
extern "C" fn objc2_cf_type_dictionary_key_callbacks() -> CFType = "objc2_cf_type_dictionary_key_callbacks"

///|
extern "C" fn objc2_cf_type_dictionary_value_callbacks() -> CFType = "objc2_cf_type_dictionary_value_callbacks"

///|
/// `CFArrayGetCount` (objc2 `CFArray::len`).
pub fn cf_array_count(arr : CFType) -> Int64 {
  cf_array_get_count(arr)
}

///|
/// Bounds-checked `CFArrayGetValueAtIndex` (`+0` unretained element, or `None`
/// if `idx` is out of bounds or the stored pointer is NULL).
pub fn cf_array_get_value(arr : CFType, idx : Int64) -> CFType? {
  if idx < 0L || idx >= cf_array_get_count(arr) {
    None
  } else {
    adopt_cftype(cf_array_get_value_at_index(arr, idx))
  }
}

///|
/// Bounds-checked `CFArrayGetValueAtIndex` retained into a GC-managed
/// `CFRetained[CFType]` (objc2 `CFArray::get`).
pub fn cf_array_get_retained(arr : CFType, idx : Int64) -> CFRetained[CFType]? {
  if idx < 0L || idx >= cf_array_get_count(arr) {
    None
  } else {
    CFRetained::retain(cf_array_get_value_at_index(arr, idx))
  }
}

///|
/// Create a mutable `CFArray` configured with `kCFTypeArrayCallBacks`
/// (objc2 `CFMutableArray::with_capacity`).
pub fn cf_mutable_array(capacity? : Int64 = 0L) -> CFRetained[CFType]? {
  cf_array_create_mutable(
      objc2_cf_null(),
      capacity,
      objc2_cf_type_array_callbacks(),
    )
}

///|
/// Create a `CFArray` retaining each `CFType` element via
/// `kCFTypeArrayCallBacks` (objc2 `CFArray::from_objects`).
pub fn cf_array_from_values(values : Array[CFType]) -> CFRetained[CFType]? {
  match cf_mutable_array(capacity=values.length().to_int64()) {
    None => None
    Some(arr) => {
      for v in values {
        cf_array_append_value(arr.raw(), v)
      }
      Some(arr)
    }
  }
}

///|
/// `CFDictionaryGetCount` (objc2 `CFDictionary::len`).
pub fn cf_dictionary_count(dict : CFType) -> Int64 {
  cf_dictionary_get_count(dict)
}

///|
/// `CFDictionaryGetValue` wrapped with NULL check (`+0` unretained value, or
/// `None` if `key` is absent). Note: raw `cf_dictionary_get_value` is emitted
/// in `cf.generated.mbt`.
pub fn cf_dictionary_get(dict : CFType, key : CFType) -> CFType? {
  adopt_cftype(cf_dictionary_get_value(dict, key))
}

///|
/// `CFDictionaryGetValue` retained into a GC-managed `CFRetained[CFType]`
/// (objc2 `CFDictionary::get`).
pub fn cf_dictionary_get_retained(
  dict : CFType,
  key : CFType,
) -> CFRetained[CFType]? {
  CFRetained::retain(cf_dictionary_get_value(dict, key))
}

///|
/// Create a mutable `CFDictionary` configured with
/// `kCFTypeDictionaryKeyCallBacks` and `kCFTypeDictionaryValueCallBacks`
/// (objc2 `CFMutableDictionary::with_capacity`).
pub fn cf_mutable_dictionary(capacity? : Int64 = 0L) -> CFRetained[CFType]? {
  cf_dictionary_create_mutable(
      objc2_cf_null(),
      capacity,
      objc2_cf_type_dictionary_key_callbacks(),
      objc2_cf_type_dictionary_value_callbacks(),
    )
}

///|
/// Create a `CFDictionary` from `(key, value)` `CFType` pairs using
/// `kCFTypeDictionary*CallBacks` (objc2 `CFDictionary::from_slices`).
pub fn cf_dictionary_from_pairs(
  pairs : Array[(CFType, CFType)],
) -> CFRetained[CFType]? {
  match cf_mutable_dictionary(capacity=pairs.length().to_int64()) {
    None => None
    Some(dict) => {
      for pair in pairs {
        let (k, v) = pair
        cf_dictionary_set_value(dict.raw(), k, v)
      }
      Some(dict)
    }
  }
}

///|
/// GC-managed `CFNumber` from `Int64` (`kCFNumberSInt64Type`, objc2
/// `CFNumber::new_i64`).
pub fn cf_number_i64(v : Int64) -> CFRetained[CFType]? {
  CFRetained::adopt(objc2_cf_number_from_i64(v))
}

///|
/// GC-managed `CFNumber` from `Int` (`kCFNumberSInt32Type`, objc2
/// `CFNumber::new_i32`).
pub fn cf_number_i32(v : Int) -> CFRetained[CFType]? {
  CFRetained::adopt(objc2_cf_number_from_i32(v))
}

///|
/// GC-managed `CFNumber` from `Double` (`kCFNumberFloat64Type`, objc2
/// `CFNumber::new_f64`).
pub fn cf_number_f64(v : Double) -> CFRetained[CFType]? {
  CFRetained::adopt(objc2_cf_number_from_f64(v))
}

///|
/// Read `CFNumber` as `Int64` (`kCFNumberSInt64Type`, objc2
/// `CFNumber::as_i64`).
pub fn cf_number_get_i64(n : CFType) -> Int64 {
  objc2_cf_number_as_i64(n)
}

///|
/// Read `CFNumber` as `Double` (`kCFNumberFloat64Type`, objc2
/// `CFNumber::as_f64`).
pub fn cf_number_get_f64(n : CFType) -> Double {
  objc2_cf_number_as_f64(n)
}

///|
/// GC-managed `CFData` copied from `Bytes` (`CFDataCreate`, objc2
/// `CFData::from_bytes`).
pub fn cf_data_from_bytes(bytes : Bytes) -> CFRetained[CFType]? {
  cf_data_create(objc2_cf_null(), bytes, bytes.length().to_int64())
}

///|
/// `CFDataGetLength` (objc2 `CFData::len`).
pub fn cf_data_length(data : CFType) -> Int64 {
  cf_data_get_length(data)
}

///|
/// Copy the contents of a `CFData` into MoonBit `Bytes` (`CFDataGetBytes`,
/// objc2 `CFData::to_vec`).
pub fn cf_data_to_bytes(data : CFType) -> Bytes {
  let n = cf_data_get_length(data)
  if n <= 0L {
    b""
  } else {
    let buf = Bytes::make(n.to_int(), b'\x00')
    cf_data_get_bytes(data, { location: 0L, length: n }, buf)
    buf
  }
}

///|
/// GC-managed `CFURL` parsed from a URL `String` (`CFURLCreateWithString`,
/// objc2 `CFURL::from_string`).
pub fn cf_url_from_string(s : String) -> CFRetained[CFType]? {
  match cfstring_from_string(s) {
    None => None
    Some(cf_s) =>
      cfurl_create_with_string(objc2_cf_null(), cf_s.raw(), objc2_cf_null())
  }
}

///|
/// GC-managed `CFURL` from POSIX path `Bytes`
/// (`CFURLCreateFromFileSystemRepresentation`, objc2 `CFURL::from_file_path`).
pub fn cf_url_from_file_path(
  path : Bytes,
  is_directory? : Bool = false,
) -> CFRetained[CFType]? {
  cfurl_create_from_file_system_representation(
      objc2_cf_null(),
      path,
      path.length().to_int64(),
      is_directory,
    )
}

///|
/// GC-managed `CFURL` from a POSIX path `String`
/// (`CFURLCreateWithFileSystemPath` + `kCFURLPOSIXPathStyle`).
pub fn cf_url_from_path_str(
  path : String,
  is_directory? : Bool = false,
) -> CFRetained[CFType]? {
  match cfstring_from_string(path) {
    None => None
    Some(cf_path) =>
      cfurl_create_with_file_system_path(
          objc2_cf_null(),
          cf_path.raw(),
          kCFURLPOSIXPathStyle,
          is_directory,
        )
  }
}

///|
/// URL string of a `CFURL` as a MoonBit `String` (`CFURLGetString`, objc2
/// `CFURL::string`).
pub fn cf_url_string(url : CFType) -> String {
  cfstring_to_string(cfurl_get_string(url))
}

///|
/// POSIX file-system path of a `CFURL` as a MoonBit `String`
/// (`CFURLCopyFileSystemPath` + `kCFURLPOSIXPathStyle`).
pub fn cf_url_path_str(url : CFType) -> String? {
  match cfurl_copy_file_system_path(url, kCFURLPOSIXPathStyle) {
    Some(cf_s) => Some(cfstring_to_string(cf_s.raw()))
    None => None
  }
}
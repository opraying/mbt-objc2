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
pub const CF_STRING_ENCODING_UTF8 : UInt32 = 134217984U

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
pub fn cf_date_from_unix(seconds : Double) -> CFRetained[CFDate]? {
  cf_date_create(
    objc2_cf_null(),
    seconds - CF_ABSOLUTE_TIME_INTERVAL_SINCE_1970,
  )
}

///|
/// GC-managed `CFError` (`CFErrorCreate`, `userInfo` NULL; objc2
/// `CFError::new`).
pub fn cf_error_new(domain : CFString, code : Int64) -> CFRetained[CFError]? {
  cf_error_create(objc2_cf_null(), domain, code, null_cfdictionary())
}

///|
pub fn cfnumber_as_i64(n : CFNumber) -> Int64 {
  objc2_cf_number_as_i64(n.as_cftype())
}

///|
/// `kCFBooleanTrue` / `kCFBooleanFalse`. Static; do not `CFRelease`.
pub fn cf_boolean(v : Bool) -> CFBoolean {
  CFBoolean::from_cftype(objc2_cf_boolean(v))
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
pub fn cf_string_from_utf8(utf8 : Bytes) -> CFRetained[CFString]? {
  cf_string_create_with_bytes(
    objc2_cf_null(),
    utf8,
    utf8.length().to_int64(),
    CF_STRING_ENCODING_UTF8,
    false,
  )
}

///|
pub fn[D : AsCFData] cfdata_len(data : D) -> Int64 {
  cf_data_get_length(data)
}

///|
/// GC-managed `CFAttributedString` with no attributes
/// (`CFAttributedStringCreate`).
pub fn cf_attributed_string_from_str(
  utf8 : Bytes,
) -> CFRetained[CFAttributedString]? {
  match cf_string_from_utf8(utf8) {
    None => None
    Some(s) =>
      s.with_raw(fn(raw) {
        cf_attributed_string_create(objc2_cf_null(), raw, null_cfdictionary())
      })
  }
}

///|
/// `CFStringGetLength`. macOS check: UTF-8 `CFString` length.
pub fn[S : AsCFString] cfstring_length(s : S) -> Int64 {
  cf_string_get_length(s)
}

///|
/// Manual `CFRelease` of a raw handle the caller owns (a `+1` obtained
/// with `CFRetained::into_raw` or a manual `cf_retain`). Owned helper
/// results are `CFRetained`: use `CFRetained::release_now` for a
/// deterministic release instead.
pub fn[C : @Objc2Runtime.IsCFType] cf_release_now(cf : C) -> Unit {
  cf_release(cf)
}

///|
/// Zero-transcode UTF-16 MoonBit `String` → GC-managed `CFRetained[CFString]`.
pub fn cfstring_from_string(s : String) -> CFRetained[CFString]? {
  match @Objc2Runtime.cfstring_from_string(s) {
    Some(r) => Some(r.cast_unchecked())
    None => None
  }
}

///|
/// Zero-transcode `CFStringRef` → MoonBit UTF-16 `String` (empty for NULL).
/// An untyped `CFType` known to be a string: `@Objc2Runtime.cfstring_to_string`.
pub fn[S : AsCFString] cfstring_to_string(s : S) -> String {
  @Objc2Runtime.cfstring_to_string(s.as_cfstring().as_cftype())
}

///|
extern "C" fn objc2_cf_number_from_i32(v : Int32) -> CFType = "objc2_cf_number_from_i32"

///|
extern "C" fn objc2_cf_number_from_f64(v : Double) -> CFType = "objc2_cf_number_from_f64"

///|
#borrow(n)
extern "C" fn objc2_cf_number_as_f64(n : CFType) -> Double = "objc2_cf_number_as_f64"

///|
extern "C" fn objc2_cf_type_array_callbacks() -> @Objc2Runtime.Ptr = "objc2_cf_type_array_callbacks"

///|
extern "C" fn objc2_cf_type_dictionary_key_callbacks() -> @Objc2Runtime.Ptr = "objc2_cf_type_dictionary_key_callbacks"

///|
extern "C" fn objc2_cf_type_dictionary_value_callbacks() -> @Objc2Runtime.Ptr = "objc2_cf_type_dictionary_value_callbacks"

///|
/// `CFArrayGetCount` (objc2 `CFArray::len`).
pub fn[A : AsCFArray] cf_array_count(arr : A) -> Int64 {
  cf_array_get_count(arr)
}

///|
/// Bounds-checked `CFArrayGetValueAtIndex` (`+0` unretained element, or `None`
/// if `idx` is out of bounds or the stored pointer is NULL).
pub fn[A : AsCFArray] cf_array_get_value(arr : A, idx : Int64) -> CFType? {
  let arr = arr.as_cfarray()
  if idx < 0L || idx >= cf_array_get_count(arr) {
    None
  } else {
    adopt_cftype(cf_array_get_value_at_index(arr, idx))
  }
}

///|
/// Bounds-checked `CFArrayGetValueAtIndex` retained into a GC-managed
/// `CFRetained[CFType]` (objc2 `CFArray::get`).
pub fn[A : AsCFArray] cf_array_get_retained(
  arr : A,
  idx : Int64,
) -> CFRetained[CFType]? {
  let arr = arr.as_cfarray()
  if idx < 0L || idx >= cf_array_get_count(arr) {
    None
  } else {
    CFRetained::retain(cf_array_get_value_at_index(arr, idx))
  }
}

///|
/// Create a mutable `CFArray` configured with `kCFTypeArrayCallBacks`
/// (objc2 `CFMutableArray::with_capacity`).
pub fn cf_mutable_array(capacity~ : Int64 = 0L) -> CFRetained[CFMutableArray]? {
  cf_array_create_mutable(
    objc2_cf_null(),
    capacity,
    objc2_cf_type_array_callbacks(),
  )
}

///|
/// Create a `CFArray` retaining each element via `kCFTypeArrayCallBacks`
/// (objc2 `CFArray::from_objects`). Mixed element types: `as_cftype()`.
pub fn[C : @Objc2Runtime.IsCFType] cf_array_from_values(
  values : Array[C],
) -> CFRetained[CFArray]? {
  match cf_mutable_array(capacity=values.length().to_int64()) {
    None => None
    Some(arr) => {
      arr.with_raw(fn(raw_arr) {
        for v in values {
          cf_array_append_value(raw_arr, v)
        }
      })
      Some(arr.cast_unchecked())
    }
  }
}

///|
/// `CFDictionaryGetCount` (objc2 `CFDictionary::len`).
pub fn[D : AsCFDictionary] cf_dictionary_count(dict : D) -> Int64 {
  cf_dictionary_get_count(dict)
}

///|
/// `CFDictionaryGetValue` wrapped with NULL check (`+0` unretained value, or
/// `None` if `key` is absent). Note: raw `cf_dictionary_get_value` is emitted
/// in `cf.generated.mbt`.
pub fn[D : AsCFDictionary, K : @Objc2Runtime.IsCFType] cf_dictionary_get(
  dict : D,
  key : K,
) -> CFType? {
  adopt_cftype(cf_dictionary_get_value(dict, key))
}

///|
/// `CFDictionaryGetValue` retained into a GC-managed `CFRetained[CFType]`
/// (objc2 `CFDictionary::get`).
pub fn[D : AsCFDictionary, K : @Objc2Runtime.IsCFType] cf_dictionary_get_retained(
  dict : D,
  key : K,
) -> CFRetained[CFType]? {
  CFRetained::retain(cf_dictionary_get_value(dict, key))
}

///|
/// Create a mutable `CFDictionary` configured with
/// `kCFTypeDictionaryKeyCallBacks` and `kCFTypeDictionaryValueCallBacks`
/// (objc2 `CFMutableDictionary::with_capacity`).
pub fn cf_mutable_dictionary(
  capacity~ : Int64 = 0L,
) -> CFRetained[CFMutableDictionary]? {
  cf_dictionary_create_mutable(
    objc2_cf_null(),
    capacity,
    objc2_cf_type_dictionary_key_callbacks(),
    objc2_cf_type_dictionary_value_callbacks(),
  )
}

///|
/// Create a `CFDictionary` from `(key, value)` pairs using
/// `kCFTypeDictionary*CallBacks` (objc2 `CFDictionary::from_slices`).
/// Mixed value types: `as_cftype()`.
pub fn[K : @Objc2Runtime.IsCFType, V : @Objc2Runtime.IsCFType] cf_dictionary_from_pairs(
  pairs : Array[(K, V)],
) -> CFRetained[CFDictionary]? {
  match cf_mutable_dictionary(capacity=pairs.length().to_int64()) {
    None => None
    Some(dict) => {
      dict.with_raw(fn(raw_dict) {
        for pair in pairs {
          let (k, v) = pair
          cf_dictionary_set_value(raw_dict, k, v)
        }
      })
      Some(dict.cast_unchecked())
    }
  }
}

///|
/// GC-managed `CFNumber` from `Int64` (`kCFNumberSInt64Type`, objc2
/// `CFNumber::new_i64`).
pub fn cf_number_i64(v : Int64) -> CFRetained[CFNumber]? {
  CFRetained::adopt(CFNumber::from_cftype(objc2_cf_number_from_i64(v)))
}

///|
/// GC-managed `CFNumber` from `Int` (`kCFNumberSInt32Type`, objc2
/// `CFNumber::new_i32`).
pub fn cf_number_i32(v : Int32) -> CFRetained[CFNumber]? {
  CFRetained::adopt(CFNumber::from_cftype(objc2_cf_number_from_i32(v)))
}

///|
/// GC-managed `CFNumber` from `Double` (`kCFNumberFloat64Type`, objc2
/// `CFNumber::new_f64`).
pub fn cf_number_f64(v : Double) -> CFRetained[CFNumber]? {
  CFRetained::adopt(CFNumber::from_cftype(objc2_cf_number_from_f64(v)))
}

///|
/// Read `CFNumber` as `Int64` (`kCFNumberSInt64Type`, objc2
/// `CFNumber::as_i64`).
pub fn cf_number_get_i64(n : CFNumber) -> Int64 {
  objc2_cf_number_as_i64(n.as_cftype())
}

///|
/// Read `CFNumber` as `Double` (`kCFNumberFloat64Type`, objc2
/// `CFNumber::as_f64`).
pub fn cf_number_get_f64(n : CFNumber) -> Double {
  objc2_cf_number_as_f64(n.as_cftype())
}

///|
/// GC-managed `CFData` copied from `Bytes` (`CFDataCreate`, objc2
/// `CFData::from_bytes`).
pub fn cf_data_from_bytes(bytes : Bytes) -> CFRetained[CFData]? {
  cf_data_create(objc2_cf_null(), bytes, bytes.length().to_int64())
}

///|
/// `CFDataGetLength` (objc2 `CFData::len`).
pub fn[D : AsCFData] cf_data_length(data : D) -> Int64 {
  cf_data_get_length(data)
}

///|
/// Copy the contents of a `CFData` into MoonBit `Bytes` (`CFDataGetBytes`,
/// objc2 `CFData::to_vec`).
pub fn[D : AsCFData] cf_data_to_bytes(data : D) -> Bytes {
  let data = data.as_cfdata()
  let n = cf_data_get_length(data)
  if n <= 0L {
    b""
  } else {
    let buf = Bytes::make(n.to_int(), b'\x00')
    cf_data_get_bytes(data, { location: 0L, length: n, }, buf)
    buf
  }
}

///|
/// GC-managed `CFURL` parsed from a URL `String` (`CFURLCreateWithString`,
/// objc2 `CFURL::from_string`).
pub fn cf_url_from_string(s : String) -> CFRetained[CFURL]? {
  match cfstring_from_string(s) {
    None => None
    Some(cf_s) =>
      cf_s.with_raw(fn(raw) {
        cfurl_create_with_string(objc2_cf_null(), raw, null_cfurl())
      })
  }
}

///|
/// GC-managed `CFURL` from POSIX path `Bytes`
/// (`CFURLCreateFromFileSystemRepresentation`, objc2 `CFURL::from_file_path`).
pub fn cf_url_from_file_path(
  path : Bytes,
  is_directory~ : Bool = false,
) -> CFRetained[CFURL]? {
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
  is_directory~ : Bool = false,
) -> CFRetained[CFURL]? {
  match cfstring_from_string(path) {
    None => None
    Some(cf_path) =>
      cf_path.with_raw(fn(raw) {
        cfurl_create_with_file_system_path(
          objc2_cf_null(),
          raw,
          kCFURLPOSIXPathStyle,
          is_directory,
        )
      })
  }
}

///|
/// URL string of a `CFURL` as a MoonBit `String` (`CFURLGetString`, objc2
/// `CFURL::string`).
pub fn cf_url_string(url : CFURL) -> String {
  cfstring_to_string(cfurl_get_string(url))
}

///|
/// POSIX file-system path of a `CFURL` as a MoonBit `String`
/// (`CFURLCopyFileSystemPath` + `kCFURLPOSIXPathStyle`).
pub fn cf_url_path_str(url : CFURL) -> String? {
  match cfurl_copy_file_system_path(url, kCFURLPOSIXPathStyle) {
    Some(cf_s) => Some(cf_s.with_raw(fn(raw) { cfstring_to_string(raw) }))
    None => None
  }
}

///|
/// `kCFStringTokenizerUnitWord`.
pub const TOKENIZER_UNIT_WORD : UInt64 = 0UL

///|
/// `kCFStringTokenizerUnitSentence`.
pub const TOKENIZER_UNIT_SENTENCE : UInt64 = 1UL

///|
/// `kCFStringTokenizerUnitParagraph`.
pub const TOKENIZER_UNIT_PARAGRAPH : UInt64 = 2UL

///|
/// `kCFStringTokenizerUnitLineBreak`.
pub const TOKENIZER_UNIT_LINEBREAK : UInt64 = 3UL

///|
/// `kCFStringTokenizerUnitWordBoundary`.
pub const TOKENIZER_UNIT_WORD_BOUNDARY : UInt64 = 4UL

///|
/// Segment `text` into UTF-16 ranges `(start_utf16, len_utf16, token_type)` via
/// `CFStringTokenizer` (`Intl.Segmenter` foundation).
pub fn segment_utf16(
  text : String,
  unit~ : UInt64 = TOKENIZER_UNIT_WORD,
  locale? : String,
) -> Array[(Int32, Int32, UInt64)] {
  let cf_text = match cfstring_from_string(text) {
    Some(s) => s
    None => return []
  }
  let out : Array[(Int32, Int32, UInt64)] = []
  cf_text.with_raw(fn(raw_text) {
    let len = cf_string_get_length(raw_text)
    if len <= 0L {
      return
    }
    let cf_loc_opt : CFRetained[CFLocale]? = match locale {
      Some(loc_id) =>
        match cfstring_from_string(loc_id) {
          Some(cf_loc_id) =>
            cf_loc_id.with_raw(fn(raw_id) {
              cf_locale_create(objc2_cf_null(), raw_id)
            })
          None => cf_locale_copy_current()
        }
      None => cf_locale_copy_current()
    }
    let tok_opt = match cf_loc_opt {
      Some(cf_loc) =>
        cf_loc.with_raw(fn(raw_loc) {
          cf_string_tokenizer_create(
            objc2_cf_null(),
            raw_text,
            { location: 0L, length: len, },
            unit,
            raw_loc,
          )
        })
      None =>
        cf_string_tokenizer_create(
          objc2_cf_null(),
          raw_text,
          { location: 0L, length: len, },
          unit,
          null_cflocale(),
        )
    }
    match tok_opt {
      Some(tok) =>
        tok.with_raw(fn(raw_tok) {
          while true {
            let token_type = cf_string_tokenizer_advance_to_next_token(raw_tok)
            if token_type == 0UL {
              break
            }
            let r = cf_string_tokenizer_get_current_token_range(raw_tok)
            if r.location >= 0L && r.length >= 0L {
              out.push((r.location.to_int(), r.length.to_int(), token_type))
            }
          }
        })
      None => ()
    }
  })
  out
}

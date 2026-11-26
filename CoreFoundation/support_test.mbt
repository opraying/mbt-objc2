// Shared helpers for the black-box tests in this package.
// One MoonBit test file per subject; this is not a separate test layer.

///|
/// Black-box port of objc2-core-foundation's Rust unit tests
/// (CoreFoundation/src/**/*.rs, 64 #[test] fns). Every Rust test is ported
/// here, covered by a test in `cf_test.mbt`, or mapped as n/a / BLOCKED
/// in the "objc2 test map" comment block at `support_test.mbt`. Uses the
/// shared helpers in `support_test.mbt`. void* value-pointer APIs
/// (CFNumberCreate / CFNumberGetValue / CFArrayCreate) are fed a scratch
/// CFMutableData buffer, using public API only.
// port-status: accepted

///|
fn port_str(s : String) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFString] {
  need(@CoreFoundation.cfstring_from_string(s), s)
}

///|
fn port_utf8_cf(
  utf8 : Bytes,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFString] {
  need(
    @CoreFoundation.cf_string_create_with_bytes(
      @CoreFoundation.cf_null(),
      utf8,
      utf8.length().to_int64(),
      @CoreFoundation.kCFStringEncodingUTF8,
      false,
    ),
    "utf8 CFString",
  )
}

///|
fn port_to_string(cf : @CoreFoundation.CFString) -> String {
  @CoreFoundation.cfstring_to_string(cf)
}

///|
/// Zero-filled scratch memory owned by a CFMutableData.
fn port_scratch(
  size : Int32,
) -> (
  @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableData],
  @Objc2Runtime.Ptr,
) {
  let data = need(
    @CoreFoundation.cf_data_create_mutable(@CoreFoundation.cf_null(), 0L),
    "scratch",
  )
  @CoreFoundation.cf_data_set_length(data.raw(), size.to_int64())
  (data, @CoreFoundation.cf_data_get_mutable_byte_ptr(data.raw()))
}

///|
/// Little-endian encoding of the low n bytes of v.
fn port_le(v : Int64, n : Int32) -> Bytes {
  let out : Array[Byte] = []
  for i in 0..<n {
    out.push((v >> (8 * i)).to_byte())
  }
  Bytes::from_array(out)
}

///|
/// CFNumberCreate(theType, &value) where value is the given raw bytes.
fn port_number(
  ty : Int64,
  raw : Bytes,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFNumber] {
  let (buf, p) = port_scratch(16)
  @Objc2Runtime.ptr_write_bytes(p, raw)
  let n = need(
    @CoreFoundation.cf_number_create(@CoreFoundation.cf_null(), ty, p),
    "CFNumber",
  )
  buf.release()
  n
}

///|
/// CFNumberGetValue(theType) as raw bytes; None when CF reports a lossy
/// conversion (objc2 as_* returning None).
fn port_number_value(
  n : @CoreFoundation.CFNumber,
  ty : Int64,
  size : Int32,
) -> Bytes? {
  // `void *valuePtr` is a caller buffer (`Bytes`).
  let buf = Bytes::make(16, b'\x00')
  let ok = @CoreFoundation.cf_number_get_value(n, ty, buf)
  if ok {
    Some(buf[0:size].to_owned())
  } else {
    None
  }
}

///|
fn port_ascii(b : Bytes) -> String {
  let sb = StringBuilder()
  for byte in b {
    sb.write_char(byte.to_int().unsafe_to_char())
  }
  sb.to_string()
}

///|
fn port_until_nul(b : Bytes) -> Bytes {
  let mut n = 0
  while n < b.length() && b[n] != b'\x00' {
    n += 1
  }
  b[0:n].to_owned()
}

///|
/// CF behaviour that changed between the CF objc2 was written against and
/// the host's: accept exactly the listed outcomes.
fn port_one_of(actual : Bytes?, expected : Array[Bytes]) -> Unit raise {
  match actual {
    Some(b) if expected.contains(b) => ()
    _ => fail("unexpected file path (not one of the accepted outcomes)")
  }
}

///|
fn port_strip_slash(b : Bytes) -> Bytes {
  if b.length() > 1 && b[b.length() - 1] == b'/' {
    b[0:b.length() - 1].to_owned()
  } else {
    b
  }
}

///|
/// objc2 CFURL::to_file_path (CFURLGetFileSystemRepresentation, resolve
/// against base, PATH_MAX buffer).
fn port_file_path(url : @CoreFoundation.CFURL) -> Bytes? {
  let buf = Bytes::make(1024, b'\x00')
  if @CoreFoundation.cfurl_get_file_system_representation(url, true, buf, 1024L) {
    Some(port_until_nul(buf))
  } else {
    None
  }
}

///|
/// objc2 CFURL::from_file_path / from_directory_path.
fn port_url_path(
  path : Bytes,
  dir~ : Bool = false,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFURL]? {
  @CoreFoundation.cf_url_from_file_path(path, is_directory=dir)
}

///|
/// objc2 CFURL::path (CFURLCopyPath).
fn port_url_copy_path(url : @CoreFoundation.CFURL) -> String? {
  match @CoreFoundation.cfurl_copy_path(url) {
    Some(s) => Some(port_to_string(s.raw()))
    None => None
  }
}

///|
/// objc2 CFURL::file_system_path (CFURLCopyFileSystemPath).
fn port_fs_path(url : @CoreFoundation.CFURL, style : Int64) -> String? {
  match @CoreFoundation.cfurl_copy_file_system_path(url, style) {
    Some(s) => Some(port_to_string(s.raw()))
    None => None
  }
}

///|
/// objc2 CFURL::from_str_unchecked (CFURLCreateWithBytes, UTF-8).
fn port_url_unchecked(
  s : Bytes,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFURL]? {
  @CoreFoundation.cfurl_create_with_bytes(
    @CoreFoundation.cf_null(),
    s,
    s.length().to_int64(),
    @CoreFoundation.kCFStringEncodingUTF8,
    @CoreFoundation.null_cfurl(),
  )
}

///|
fn port_absolute(
  url : @CoreFoundation.CFURL,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFURL] {
  need(@CoreFoundation.cfurl_copy_absolute_url(url), "absolute url")
}

// ---------------------------------------------------------------- array.rs

///|
fn port_dir_url(
  path : String,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFURL] {
  need(
    @CoreFoundation.cfurl_create_with_file_system_path(
      @CoreFoundation.cf_null(),
      port_str(path).raw(),
      @CoreFoundation.kCFURLPOSIXPathStyle,
      true,
    ),
    path,
  )
}

///|
const PORT_F32_442 : Int64 = 0x43DD0000L

///|
const PORT_F64_442 : Int64 = 0x407BA00000000000L

///|
fn port_url_relative(
  path : Bytes,
  base : @CoreFoundation.CFURL,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFURL] {
  need(
    @CoreFoundation.cfurl_create_from_file_system_representation_relative_to_base(
      @CoreFoundation.cf_null(),
      path,
      path.length().to_int64(),
      false,
      base,
    ),
    "relative url",
  )
}

///|
fn port_uuid_filled(
  v : Byte,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFUUID] {
  need(
    @CoreFoundation.cfuuid_create_from_uuid_bytes(
      @CoreFoundation.cf_null(),
      (v, v, v, v, v, v, v, v, v, v, v, v, v, v, v, v),
    ),
    "uuid",
  )
}

///|
/// Black-box CF tests. Spec: `CoreFoundation/src/{string,array,number,
/// data,dictionary,date,uuid}.rs` interesting cases on APIs we emit.
/// Create/Copy is +1; tests `CFRelease`. Skipped on purpose:
/// - `Display` / `to_string` (GetBytes out-param)
/// - Gregorian / UUID-bytes / `{?=qi}` stream error (Cannot / later)
/// - `kCFType*CallBacks` globals (not in IR; mutable dict uses NULL callbacks)
/// Remaining generated skips are out-params and leftover Block signatures.

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

// objc2 test map
// (64 #[test] fns under CoreFoundation/src; "covered by" names a test in `cf_test.mbt`)
// __cf_macros/cf_dictionary.rs::empty -> n/a: cf_dictionary! {} / {,} macro syntax; empty CFDictionary behaviour is ported in "dictionary: empty"
// __cf_macros/cf_dictionary.rs::duplicate_keys -> ported "cf_dictionary: duplicate_keys"
// allocator.rs::allocator_impl -> n/a: tests Rust core::alloc::Allocator trait impl on CFAllocator (Layout/grow/deallocate)
// allocator.rs::created_allocator -> n/a: builds a CFAllocator from a Rust GlobalAlloc (Global / Arc<System>)
// array.rs::array_with_invalid_pointers -> ported "array: array_with_invalid_pointers"
// array.rs::object_array_cannot_contain_null -> n/a: #[ignore] upstream, aborts the process by design
// array.rs::correct_retain_count -> ported "array: correct_retain_count"
// array.rs::iter -> ported "array: iter"
// array.rs::iter_fused -> ported "array: iter_fused"
// array.rs::mutate -> ported "array: mutate"
// array.rs::mutate_while_iter_unchecked -> n/a: Rust iterator debug_assert (should_panic) on mutation during iteration
// bundle.rs::safari_executable_url -> ported "bundle: safari_executable_url"
// bundle.rs::safari_private_frameworks_url -> ported "bundle: safari_private_frameworks_url"
// bundle.rs::non_existent_bundle -> ported "bundle: non_existent_bundle"
// bundle.rs::main -> ported "bundle: main"
// data.rs::roundtrip -> covered by "CFRetained CFData from_bytes length and to_bytes"
// data.rs::empty -> covered by "CFRetained CFData from_bytes length and to_bytes"
// date.rs::cmp -> covered by "CFDate create compare"
// date.rs::system_time_roundtrip -> ported "date: system_time_roundtrip"
// date.rs::system_time_cmp -> n/a: ordering between std::time::SystemTime and CFDate (Rust PartialOrd impls)
// date.rs::system_time_from_odd -> ported "date: system_time_from_odd"
// date.rs::system_time_unrepresentable -> n/a: CFDate::to_system_time overflow into Rust SystemTime (Option)
// dictionary.rs::empty -> ported "dictionary: empty"
// dictionary.rs::mutable_dictionary -> ported "dictionary: mutable_dictionary"
// dictionary.rs::contains -> ported "dictionary: contains"
// dictionary.rs::heterogenous -> ported "dictionary: heterogenous"
// dictionary.rs::from_slices_not_same_length -> n/a: Rust slice-length panic; cf_dictionary_from_pairs takes (key, value) tuples so mismatch is unrepresentable
// error.rs::null -> ported "error: null"
// geometry.rs::test_cgsize_new -> ported "geometry: test_cgsize_new"
// number.rs::to_from_bool -> ported "number: to_from_bool"
// number.rs::new -> ported "number: new"
// number.rs::value -> ported "number: value"
// number.rs::cmp_number -> ported "number: cmp_number"
// number.rs::signed_to_unsigned -> ported "number: signed_to_unsigned"
// number.rs::weird_floats -> ported "number: weird_floats"
// string.rs::basic_conversion -> ported "string: basic_conversion"
// string.rs::cstr_conversion -> ported "string: cstr_conversion"
// string.rs::byte_conversion -> ported "string: byte_conversion"
// string.rs::from_incomplete -> ported "string: from_incomplete"
// string.rs::internal_nul_byte -> ported "string: internal_nul_byte"
// string.rs::as_str_correct_on_unicode -> ported "string: as_str_correct_on_unicode"
// string.rs::utf8_on_boundary -> ported "string: utf8_on_boundary"
// string.rs::create_with_cstring_broken_on_non_8_bit -> n/a: returns early on macOS >= 26 upstream (CF asserts); host is macOS 26
// string.rs::test_static -> n/a: CFString::from_static_str is a compile-time CFSTR constant (Rust macro); runtime conversion is "string: basic_conversion"
// string.rs::eq -> ported "string: eq"
// thread_safety.rs::base -> n/a: static_assertions on Rust Send/Sync auto traits
// thread_safety.rs::mutable_or_mutable_variant -> n/a: static_assertions on Rust Send/Sync auto traits
// thread_safety.rs::immutable -> n/a: static_assertions on Rust Send/Sync auto traits
// thread_safety.rs::uncertain -> n/a: static_assertions on Rust Send/Sync auto traits
// timezone.rs::cmp -> ported "timezone: cmp"
// url.rs::from_string -> ported "url: from_string"
// url.rs::to_string_may_extra_percent_encode -> ported "url: to_string_may_extra_percent_encode"
// url.rs::invalid_with_nul_bytes -> ported "url: invalid_with_nul_bytes"
// url.rs::to_from_path -> ported "url: to_from_path"
// url.rs::invalid_path -> ported "url: invalid_path"
// url.rs::from_dir_strips_dot -> ported "url: from_dir_strips_dot"
// url.rs::path_with_trailing_nul -> ported "url: path_with_trailing_nul"
// url.rs::path_with_base -> ported "url: path_with_base"
// url.rs::path_invalid_utf8 -> ported "url: path_invalid_utf8"
// url.rs::path_percent_encoded -> ported "url: path_percent_encoded"
// url.rs::path_percent_encoded_eq -> ported "url: path_percent_encoded_eq"
// url.rs::hfs_invalid_utf8 -> n/a: #[ignore] upstream ("TODO: Crashes")
// uuid.rs::eq -> ported "uuid: eq"
// uuid.rs::roundtrip -> ported "uuid: roundtrip"

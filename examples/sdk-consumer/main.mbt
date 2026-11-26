///|
/// Several Foundation packages from this module: equality, a typed array,
/// and a CoreFoundation string. `match` reads the optional results.
fn main {
  let hello = @Foundation.NSString::of("hello from sdk-consumer")
  let same = @Foundation.NSString::of("hello from sdk-consumer")
  let other = @Foundation.NSString::of("two")
  let arr = @Foundation.NSArrayOf::from_array([hello, other])
  let first = match arr[0] {
    Some(item) => item.to_string()
    None => abort("empty array")
  }
  let joined = arr
    .as_nsarray()
    .iter()
    .map(fn(obj) { obj.description().unwrap_or("") })
    .collect()
    .join(",")
  let cf_len = match @CoreFoundation.cf_string_from_utf8(b"cf hello") {
    Some(cf) => @CoreFoundation.cfstring_length(cf.raw())
    None => abort("cf string")
  }
  let _cls = @Objc2Runtime.class_get(b"NSString")
  match (hello == same, hello.hash() == same.hash(), first, cf_len > 0) {
    (true, true, "hello from sdk-consumer", true) =>
      println(
        "sdk-consumer: eq hash first=\{first} array=\{joined} cf=\{cf_len}",
      )
    (eq, hash_eq, first, cf_ok) =>
      abort(
        "sdk-consumer mismatch eq=\{eq} hash=\{hash_eq} first=\{first} cf_ok=\{cf_ok}",
      )
  }
}

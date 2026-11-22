///|
/// Consumer demo: one objc2 dependency, several packages imported.
///
/// Linking: prebuild.py attaches `-framework` only for packages this
/// executable imports (transitively). You do not download a separate SDK
/// per Apple framework — one objc2 module contains them all.

///|
fn main {
  let hello = @Foundation.NSString::of("hello from sdk-consumer")
  println("Foundation NSString=\{hello.to_string()} len=\{hello.length()}")

  let arr = @Foundation.NSArray::of([hello])
  println("Foundation NSArray count=\{arr.count()}")

  match @CoreFoundation.cf_string_from_utf8(b"cf hello") {
    None => println("CoreFoundation: none")
    Some(cf) =>
      println(
        "CoreFoundation CFString len=\{@CoreFoundation.cfstring_length(cf.raw())}",
      )
  }

  ignore(@Objc2Runtime.class_get(b"NSString"))
  println("sdk-consumer: ok")
}

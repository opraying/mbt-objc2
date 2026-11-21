///|
/// Black-box OSAKit. No objc2 `src/tests`. In-process AppleScript only: no
/// script addresses another application, so no Automation (TCC) prompt.
/// Covers languages, compile / execute, handler calls, error dictionaries
/// (`Out[NSDictionary]`), and compiled-data round-trip. No script UI.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn applescript() -> @OSAKit.OSALanguage {
  need(
    @OSAKit.OSALanguage::language_for_name(@Foundation.NSString::of("AppleScript")),
    "AppleScript language",
  )
}

///|
fn script(src : String) -> @OSAKit.OSAScript {
  need(
    need(@OSAKit.OSAScript::alloc(), "alloc").init_with_source_language(
      @Foundation.NSString::of(src),
      Some(applescript()),
    ),
    "OSAScript",
  )
}

///|
test "OSALanguage available and default" {
  let langs = need(@OSAKit.OSALanguage::available_languages(), "available")
  assert_true(langs.count() > 0UL)
  let lang = need(@OSAKit.OSALanguage::default_language(), "default")
  let name = need(lang.name(), "name")
  assert_true(name.length() > 0UL)
}

///|
test "AppleScript language features" {
  let lang = applescript()
  assert_eq(need(lang.name(), "name").to_str(), "AppleScript")
  let features = lang.features()
  assert_true(
    (features & @OSAKit.OSALanguageFeatures::supports_compiling()).bits() != 0L,
  )
  assert_true(
    (features & @OSAKit.OSALanguageFeatures::supports_get_source()).bits() != 0L,
  )
  assert_true(lang.shared_language_instance() is Some(_))
  // OSType 'osa ' / 'ascr'.
  assert_eq(lang.type_(), 0x6F736120)
  assert_eq(lang.sub_type(), 0x61736372)
}

///|
test "OSAScript compiles and executes arithmetic and strings" {
  let s = script("6 * 7")
  assert_false(s.is_compiled())
  let err : @Objc2Runtime.Out[@Foundation.NSDictionary] = @Objc2Runtime.Out::new()
  assert_true(s.compile_and_return_error(err))
  assert_true(s.is_compiled())
  assert_true(err.val is None)
  let result = need(s.execute_and_return_error(err), "execute")
  assert_eq(result.int32_value(), 42)
  assert_eq(need(s.source(), "source").to_str(), "6 * 7")

  let t = script("\"objc2\" & \"-\" & (length of \"moon\")")
  let r2 = need(t.execute_and_return_error(err), "execute string")
  assert_eq(need(r2.string_value(), "stringValue").to_str(), "objc2-4")
}

///|
test "OSAScript handler call with arguments" {
  let s = script("on add(a, b)\n  return a + b\nend add")
  let err : @Objc2Runtime.Out[@Foundation.NSDictionary] = @Objc2Runtime.Out::new()
  assert_true(s.compile_and_return_error(err))
  let args = @Foundation.NSArray::of([
    need(@Foundation.NSAppleEventDescriptor::descriptor_with_int32(40), "40"),
    need(@Foundation.NSAppleEventDescriptor::descriptor_with_int32(2), "2"),
  ])
  let r = need(
    s.execute_handler_with_name_arguments_error(@Foundation.NSString::of("add"), args, err),
    "executeHandlerWithName:",
  )
  assert_eq(r.int32_value(), 42)
}

///|
test "OSAScript reports compile and runtime errors in errorInfo" {
  let bad = script("this is not ( valid applescript")
  let err : @Objc2Runtime.Out[@Foundation.NSDictionary] = @Objc2Runtime.Out::new()
  assert_false(bad.compile_and_return_error(err))
  let info = need(err.val, "compile errorInfo")
  let msg : @Foundation.NSString? = info.get_as(
    need(@OSAKit.osa_script_error_message_key(), "OSAScriptErrorMessageKey"),
  )
  assert_true(need(msg, "error message").length() > 0UL)

  let boom = script("error \"boom\" number 1234")
  let err2 : @Objc2Runtime.Out[@Foundation.NSDictionary] = @Objc2Runtime.Out::new()
  assert_true(boom.execute_and_return_error(err2) is None)
  let info2 = need(err2.val, "runtime errorInfo")
  let num : @Foundation.NSNumber? = info2.get_as(
    need(@OSAKit.osa_script_error_number_key(), "OSAScriptErrorNumberKey"),
  )
  assert_eq(need(num, "error number").as_i64(), 1234L)
  let m2 : @Foundation.NSString? = info2.get_as(
    need(@OSAKit.osa_script_error_message_key(), "key"),
  )
  assert_eq(need(m2, "message").to_str(), "boom")
}

///|
test "OSAScript compiled data round-trip" {
  let s = script("return 99")
  let err : @Objc2Runtime.Out[@Foundation.NSDictionary] = @Objc2Runtime.Out::new()
  assert_true(s.compile_and_return_error(err))
  let data = need(
    s.compiled_data_for_type_using_storage_options_error(
      @Foundation.NSString::of("scpt"),
      @OSAKit.OSAStorageOptions::null(),
      err,
    ),
    "compiledDataForType:",
  )
  assert_true(data.len() > 0L)
  let back = need(
    need(@OSAKit.OSAScript::alloc(), "alloc").init_with_compiled_data_from_url_using_storage_options_error(
      data,
      None,
      @OSAKit.OSAStorageOptions::null(),
    ),
    "initWithCompiledData:",
  )
  assert_true(back.is_compiled())
  assert_eq(need(back.execute_and_return_error(err), "execute").int32_value(), 99)
}
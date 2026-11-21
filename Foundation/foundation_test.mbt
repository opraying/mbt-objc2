// Foundation services that are not one collection type: files, defaults, JSON, timers, operations, archiving.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "task: class_cluster_and_wait_method" {
  let sel = @Objc2Runtime.sel_register(b"waitUntilExit")
  assert_false(@Foundation.NSTask::instances_respond_to_selector(sel))
  let task = need(@Foundation.NSTask::new(), "task")
  assert_true(task.as_nsobject().responds_to_selector(sel))
}

///|
test "lock: lock_unlock" {
  let lock = need(@Foundation.NSLock::new(), "lock")
  let locking = @Foundation.NSLocking::from_object(lock.as_object())
  locking.lock()
  assert_false(lock.try_lock())
  locking.unlock()
  assert_true(lock.try_lock())
  locking.unlock()
}

///|
test "proxy: dummy" {
  let cls = need(@Foundation.NSProxy::static_class(), "NSProxy class")
  assert_true(@Foundation.NSProxy::class() == cls)
  let name = @Objc2Runtime.class_name(cls)
  assert_eq(name, b"NSProxy")
}

///|
test "measurement: create" {
  let grams = need(@Foundation.NSUnitMass::grams(), "grams")
  let mass = need(
    need(@Foundation.NSMeasurement::alloc(), "alloc").init_with_double_value_unit(
      10.0,
      grams.as_nsunit(),
    ),
    "initWithDoubleValue:unit:",
  )
  assert_eq(mass.double_value(), 10.0)
  assert_true(need(mass.unit(), "unit") == grams.as_nsunit())
}

///|
test "process_info: encoding_operating_system_version" {
  let info = need(@Foundation.NSProcessInfo::process_info(), "processInfo")
  let version = info.operating_system_version()
  let { major_version: major, minor_version: minor, patch_version: patch } = version
  assert_true(major >= 10L)
  assert_true(minor >= 0L && patch >= 0L)
  assert_eq(info.operating_system_version().major_version, major)
  inspect(version.to_string() == "\{major}.\{minor}.\{patch}", content="true")
  assert_true(info.is_operating_system_at_least_version(version))
  assert_true(
    info.is_operating_system_at_least_version(
      @Foundation.NSOperatingSystemVersion::new(10L, 0L, 0L),
    ),
  )
}

///|
test "NSObject new is kind of NSObject" {
  let obj = need(@Foundation.NSObject::new(), "NSObject")
  assert_true(obj.is_kind_of_class(@Foundation.NSObject::class_cls()))
}

///|
test "NSProcessInfo processName" {
  let info = need(@Foundation.NSProcessInfo::process_info(), "processInfo")
  let name = need(info.process_name(), "processName")
  assert_true(name.len() > 0L)
}

///|
test "NSOperationQueue add_operation_with_block" {
  let hits = Ref(0)
  let q = need(@Foundation.NSOperationQueue::new(), "queue")
  q.add_operation_with_block(fn() { hits.val = hits.val + 1 })
  q.wait_until_all_operations_are_finished()
  assert_eq(hits.val, 1)
}

///|
test "NSOperation completion_block roundtrip" {
  let hits = Ref(0)
  let done = need(
    @Objc2Runtime.block_void(fn() { hits.val = hits.val + 1 }),
    "done",
  )
  let op = need(@Foundation.NSOperation::new(), "op")
  op.set_completion_block_raw(done)
  match op.completion_block() {
    None => abort("nil completionBlock")
    Some(b) => @Objc2Runtime.block_call_void(b)
  }
  assert_eq(hits.val, 1)
}

///|
test "NSKeyedArchiver archivedData requiringSecureCoding error trampoline" {
  let s = need(@Foundation.NSString::from_str(b"x"), "s")
  match @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
    s.as_nsobject(),
    false,
  ) {
    None => abort("nil data")
    Some(data) => assert_true(data.len() > 0L)
  }
}

///|
test "ObjCObject universal Eq Hash Show and dynamic cast" {
  let a1 = @Foundation.NSString::of("alpha")
  let a2 = @Foundation.NSString::of("alpha")
  let b = @Foundation.NSString::of("beta")
  assert_true(a1 == a2)
  assert_true(a1 != b)
  assert_eq(a1.to_string(), "alpha")

  let map : Map[@Foundation.NSString, Int] = Map([])
  map.set(a1, 99)
  assert_eq(map.get(a2), Some(99))
  assert_eq(map.get(b), None)

  let obj : @Foundation.NSObject = a1.as_nsobject()
  let ok_str : @Foundation.NSString? = @Objc2Runtime.cast(obj)
  assert_eq(need(ok_str, "cast NSString").to_str(), "alpha")
  let num = need(@Foundation.NSNumber::new_i32(7), "num")
  let bad_str : @Foundation.NSString? = @Objc2Runtime.cast(num)
  assert_true(bad_str is None)
}

///|
test "single-call tuple range_of_string and generated .m exception catching" {
  let s = @Foundation.NSString::of("hello, moonbit world")
  let found = s.range_of_string(@Foundation.NSString::of("moonbit"))
  assert_eq(found, @Foundation.NSRange::new(7UL, 7UL))

  // Out-of-bounds range inside a long-tail `.generated.m` stub throws
  // NSRangeException in Objective-C; `@try/@catch` traps it into TLS!
  ignore(@Objc2Runtime.take_exception())
  let zero = s.range_of_string_options_range(
    @Foundation.NSString::of("x"),
    @Objc2Runtime.Bitflags::new(0L),
    @Foundation.NSRange::new(999UL, 10UL),
  )
  assert_eq(zero, @Foundation.NSRange::new(0UL, 0UL))
  let caught = need(@Objc2Runtime.take_exception(), "caught NSRangeException")
  assert_true(caught.to_string().length() > 0)
}

///|
test "NSFileManager exists_is_directory" {
  let fm = need(@Foundation.NSFileManager::default(), "defaultManager")
  let (tmp_exists, tmp_dir) = fm.exists_is_directory("/tmp")
  assert_true(tmp_exists)
  assert_true(tmp_dir)
  let (nope_exists, nope_dir) = fm.exists_is_directory(
    "/tmp/objc2-definitely-does-not-exist-987654321",
  )
  assert_false(nope_exists)
  assert_false(nope_dir)
}

///|
test "NSDateFormatter iso8601 format and parse round-trip" {
  let fmt = need(@Foundation.NSDateFormatter::iso8601(), "iso8601 formatter")
  let epoch = need(
    @Foundation.NSDate::date_with_time_interval_since1970(0.0),
    "epoch date",
  )
  assert_eq(fmt.format(epoch), "1970-01-01T00:00:00Z")

  // 1700000000s since Unix epoch == 2023-11-14T22:13:20Z
  let d = need(
    @Foundation.NSDate::date_with_time_interval_since1970(1700000000.0),
    "known date",
  )
  let formatted = fmt.format(d)
  assert_true(formatted.contains("2023-11-14"))
  assert_true(formatted.contains("22:13:20Z"))
  assert_eq(formatted, "2023-11-14T22:13:20Z")

  let parsed = need(fmt.parse(formatted), "parse iso8601")
  assert_eq(parsed.time_interval_since1970(), 1700000000.0)
  assert_true(parsed.is_equal_to_date(d))
}

///|
test "NSUserDefaults string bool round-trip and remove" {
  let defaults = need(@Foundation.NSUserDefaults::standard(), "standard defaults")
  let uid = need(@Foundation.NSUUID::random(), "uuid").to_str()
  let str_key = "com.objc2.test.defaults.str.\{uid}"
  let bool_key = "com.objc2.test.defaults.bool.\{uid}"

  assert_true(defaults.get_string(str_key) is None)
  assert_false(defaults.get_bool(bool_key))

  defaults.set_string("moonbit-objc", str_key)
  assert_eq(defaults.get_string(str_key), Some("moonbit-objc"))

  defaults.set_bool(true, bool_key)
  assert_true(defaults.get_bool(bool_key))
  defaults.set_bool(false, bool_key)
  assert_false(defaults.get_bool(bool_key))
  defaults.set_bool(true, bool_key)
  assert_true(defaults.get_bool(bool_key))

  defaults.remove(str_key)
  defaults.remove(bool_key)
  assert_true(defaults.get_string(str_key) is None)
  assert_false(defaults.get_bool(bool_key))
}

///|
test "NSJSONSerialization serialize and deserialize NSDictionary round-trip" {
  let tags = @Foundation.NSArray::of(
    [@Foundation.NSString::of("objc"), @Foundation.NSString::of("moonbit")],
  )
  let dict = @Foundation.NSDictionary::of_pairs(
    [
      (@Foundation.NSString::of("pkg"), @Foundation.NSString::of("Foundation").as_nsobject()),
      (@Foundation.NSString::of("version"), need(@Foundation.NSNumber::new_i64(2L), "2").as_nsobject()),
      (@Foundation.NSString::of("stable"), need(@Foundation.NSNumber::new_bool(true), "true").as_nsobject()),
      (@Foundation.NSString::of("tags"), tags.as_nsobject()),
    ],
  )
  assert_true(@Foundation.NSJSONSerialization::is_valid_json_object(dict.as_nsobject()))

  let json_data = need(
    @Foundation.NSJSONSerialization::data_with_json_object_options_error(
      dict.as_nsobject(),
      @Objc2Runtime.Bitflags::new(0L),
    ),
    "json data",
  )
  assert_true(json_data.len() > 0L)

  let decoded_obj = need(
    @Foundation.NSJSONSerialization::json_object_with_data_options_error(
      json_data,
      @Objc2Runtime.Bitflags::new(0L),
    ),
    "decoded json object",
  )
  let decoded : @Foundation.NSDictionary = need(
    @Objc2Runtime.cast(decoded_obj),
    "cast NSDictionary",
  )
  let pkg : @Foundation.NSString = need(decoded.get_str("pkg"), "pkg")
  assert_eq(pkg.to_str(), "Foundation")
  let ver : @Foundation.NSNumber = need(decoded.get_str("version"), "version")
  assert_eq(ver.as_i64(), 2L)
  let stable : @Foundation.NSNumber = need(decoded.get_str("stable"), "stable")
  assert_true(stable.as_bool())
  let dec_tags : @Foundation.NSArray = need(decoded.get_str("tags"), "tags")
  assert_eq(dec_tags.len(), 2L)
  let tag1 : @Foundation.NSString = need(dec_tags.get_as(1), "tags[1]")
  assert_eq(tag1.to_str(), "moonbit")

  let bad_json = need(@Foundation.NSData::from_bytes(b"{invalid json"), "bad json")
  try
    @Foundation.NSJSONSerialization::json_object_with_data_options_error(
      bad_json,
      @Objc2Runtime.Bitflags::new(0L),
    )
  catch {
    @Objc2Runtime.Failed(_) => ()
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected invalid JSON error")
  }
}

///|
test "NSRegularExpression match count range and replacement" {
  let pattern = @Foundation.NSString::of("([a-z]+)=([0-9]+)")
  let regex = need(
    @Foundation.NSRegularExpression::regular_expression_with_pattern_options_error(
      pattern,
      @Objc2Runtime.Bitflags::new(0L),
    ),
    "regex",
  )
  assert_eq(regex.number_of_capture_groups(), 2UL)

  let input = @Foundation.NSString::of("foo=12 bar=345 baz=6")
  let len = input.length()
  let whole = @Foundation.NSRange::new(0UL, len)
  let count = regex.number_of_matches_in_string_options_range(
    input,
    @Objc2Runtime.Bitflags::new(0L),
    whole,
  )
  assert_eq(count, 3UL)

  let first = regex.range_of_first_match_in_string_options_range(
    input,
    @Objc2Runtime.Bitflags::new(0L),
    whole,
  )
  assert_eq(first, @Foundation.NSRange::new(0UL, 6UL))

  let replaced = need(
    regex.string_by_replacing_matches_in_string_options_range_with_template(
      input,
      @Objc2Runtime.Bitflags::new(0L),
      whole,
      @Foundation.NSString::of("$1:$2"),
    ),
    "replaced",
  )
  assert_eq(replaced.to_str(), "foo:12 bar:345 baz:6")

  try
    @Foundation.NSRegularExpression::regular_expression_with_pattern_options_error(
      @Foundation.NSString::of("[unclosed"),
      @Objc2Runtime.Bitflags::new(0L),
    )
  catch {
    @Objc2Runtime.Failed(_) => ()
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected regex compile error")
  }
}

///|
test "NSTimer block creation synchronous fire and invalidate" {
  let fired = Ref(0)
  let seen_valid = Ref(false)
  // Typed closure: the Block's `NSTimer *` argument arrives as `NSTimer`.
  let timer = need(
    @Foundation.NSTimer::timer_with_time_interval_repeats_block(60.0, true, fn(t) {
      fired.val = fired.val + 1
      seen_valid.val = t.is_valid()
    }),
    "timer",
  )
  assert_true(timer.is_valid())
  assert_eq(timer.time_interval(), 60.0)

  timer.fire()
  assert_eq(fired.val, 1)
  assert_true(seen_valid.val)
  assert_true(timer.is_valid())

  timer.invalidate()
  assert_false(timer.is_valid())
}
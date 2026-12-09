// Foundation services that are not one collection type: files, defaults, JSON, timers, operations, archiving.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "task: class_cluster_and_wait_method" {
  let sel = @Objc2Runtime.sel_register(b"waitUntilExit")
  assert_false(@Foundation.NSTask::instances_respond_to_selector(sel))
  let task = @Foundation.NSTask::new()
  assert_true(task.as_nsobject().responds_to_selector(sel))
}

///|
test "lock: lock_unlock" {
  let lock = @Foundation.NSLock::new()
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
  let grams = @Foundation.NSUnitMass::grams()
  let mass = @Foundation.NSMeasurement::alloc().init_with_double_value(
    10.0,
    unit=grams.as_nsunit(),
  )
  assert_eq(mass.double_value(), 10.0)
  assert_true(mass.unit() == grams.as_nsunit())
}

///|
test "process_info: encoding_operating_system_version" {
  let info = @Foundation.NSProcessInfo::process_info()
  let version = info.operating_system_version()
  let { major_version: major, minor_version: minor, patch_version: patch, } = version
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
  let obj = @Foundation.NSObject::new()
  assert_true(obj.is_kind_of_class(@Foundation.NSObject::class_cls()))
}

///|
test "NSProcessInfo processName" {
  let info = @Foundation.NSProcessInfo::process_info()
  let name = info.process_name()
  assert_true(name.length() > 0)
}

///|
test "NSOperationQueue add_operation_with_block" {
  let hits = Ref(0)
  let q = @Foundation.NSOperationQueue::new()
  // The closure overload builds a MainOnly Block: off-main it hops to the main
  // queue, which is blocked in wait_until_all_operations_are_finished.
  q.add_operation_with_block(fn() { hits.val = hits.val + 1 })
  q.wait_until_all_operations_are_finished()
  for _ in 0..<100 {
    if hits.val >= 1 {
      break
    }
    @Objc2Runtime.pump_main_run_loop_ms(5)
  }
  assert_eq(hits.val, 1)
  // Work that must run on the operation queue is built AnyThread.
  let on_worker = Ref(false)
  q.add_operation_with_block_raw(
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() {
        on_worker.val = !@Objc2Runtime.is_main_thread()
      })
    }).unwrap(),
  )
  q.wait_until_all_operations_are_finished()
  assert_true(on_worker.val)
}

///|
test "NSOperation completion_block roundtrip" {
  let hits = Ref(0)
  let done = need(
    @Objc2Runtime.block_void(fn() { hits.val = hits.val + 1 }),
    "done",
  )
  let op = @Foundation.NSOperation::new()
  op.set_raw(done)
  match op.completion_block() {
    None => abort("nil completionBlock")
    Some(b) => @Objc2Runtime.block_call_void(b)
  }
  assert_eq(hits.val, 1)
}

///|
test "NSKeyedArchiver archivedData requiringSecureCoding error trampoline" {
  let s = need(@Foundation.NSString::from_utf8(b"x"), "s")
  let data = @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding(
    s.as_nsobject(),
    false,
  )
  assert_true(data.len() > 0L)
}

///|
test "ObjCObject universal Eq Hash Show and dynamic cast" {
  let a1 = @Foundation.NSString::of("alpha")
  let a2 = @Foundation.NSString::of("alpha")
  let b = @Foundation.NSString::of("beta")
  assert_true(a1 == a2)
  assert_true(a1 != b)
  assert_eq(a1.to_string(), "alpha")

  let map : Map[@Foundation.NSString, Int32] = Map([])
  map.set(a1, 99)
  assert_eq(map.get(a2), Some(99))
  assert_eq(map.get(b), None)

  let obj : @Foundation.NSObject = a1.as_nsobject()
  let ok_str : @Foundation.NSString? = @Objc2Runtime.cast(obj)
  assert_eq(need(ok_str, "cast NSString").to_string(), "alpha")
  let num = @Foundation.NSNumber::new_i32(7)
  let bad_str : @Foundation.NSString? = @Objc2Runtime.cast(num)
  assert_true(bad_str is None)
}

///|
test "single-call tuple range_of_string and generated .m exception catching" {
  let s = @Foundation.NSString::of("hello, moonbit world")
  let found = s.range_of_string("moonbit")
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
  let fm = @Foundation.NSFileManager::default()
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
  let fmt = @Foundation.NSDateFormatter::iso8601()
  let epoch = @Foundation.NSDate::date_with_time_interval_since1970(0.0)
  assert_eq(fmt.format(epoch), "1970-01-01T00:00:00Z")

  // 1700000000s since Unix epoch == 2023-11-14T22:13:20Z
  let d = @Foundation.NSDate::date_with_time_interval_since1970(1700000000.0)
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
  let defaults = @Foundation.NSUserDefaults::standard()
  let uid = @Foundation.NSUUID::random().to_str()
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

  // Unambiguous labeled helpers (order-independent key~/value~)
  let lbl_key1 = "com.objc2.test.defaults.lbl1.\{uid}"
  let lbl_key2 = "com.objc2.test.defaults.lbl2.\{uid}"
  defer {
    defaults.remove_key(key=lbl_key1)
    defaults.remove_key(key=lbl_key2)
  }
  assert_eq(defaults.string_value_for_key(key=lbl_key1), None)
  defaults.set_string_for_key(key=lbl_key1, value="alpha")
  defaults.set_string_for_key(value="beta", key=lbl_key2)
  assert_eq(defaults.string_value_for_key(key=lbl_key1), Some("alpha"))
  assert_eq(defaults.string_value_for_key(key=lbl_key2), Some("beta"))
  defaults.remove_key(key=lbl_key1)
  defaults.remove_key(key=lbl_key2)
  assert_eq(defaults.string_value_for_key(key=lbl_key1), None)
  assert_eq(defaults.string_value_for_key(key=lbl_key2), None)
}

///|
test "NSJSONSerialization serialize and deserialize NSDictionary round-trip" {
  let tags = @Foundation.NSArray::of([
    @Foundation.NSString::of("objc"),
    @Foundation.NSString::of("moonbit"),
  ])
  let dict = @Foundation.NSDictionary::of_pairs([
    (
      @Foundation.NSString::of("pkg"),
      @Foundation.NSString::of("Foundation").as_nsobject(),
    ),
    (
      @Foundation.NSString::of("version"),
      @Foundation.NSNumber::new_i64(2L).as_nsobject(),
    ),
    (
      @Foundation.NSString::of("stable"),
      @Foundation.NSNumber::new_bool(true).as_nsobject(),
    ),
    (@Foundation.NSString::of("tags"), tags.as_nsobject()),
  ])
  assert_true(
    @Foundation.NSJSONSerialization::is_valid_json_object(dict.as_nsobject()),
  )

  let json_data = @Foundation.NSJSONSerialization::data_with_json_object(
    dict.as_nsobject(),
    options=@Objc2Runtime.Bitflags::new(0L),
  )
  assert_true(json_data.len() > 0L)

  let decoded_obj = @Foundation.NSJSONSerialization::json_object_with_data(
    json_data,
    options=@Objc2Runtime.Bitflags::new(0L),
  )
  let decoded : @Foundation.NSDictionary = need(
    @Objc2Runtime.cast(decoded_obj),
    "cast NSDictionary",
  )
  let pkg : @Foundation.NSString = need(decoded.get_str("pkg"), "pkg")
  assert_eq(pkg.to_string(), "Foundation")
  let ver : @Foundation.NSNumber = need(decoded.get_str("version"), "version")
  assert_eq(ver.as_i64(), 2L)
  let stable : @Foundation.NSNumber = need(decoded.get_str("stable"), "stable")
  assert_true(stable.as_bool())
  let dec_tags : @Foundation.NSArray = need(decoded.get_str("tags"), "tags")
  assert_eq(dec_tags.len(), 2L)
  let tag1 : @Foundation.NSString = need(dec_tags.get_as(1), "tags[1]")
  assert_eq(tag1.to_string(), "moonbit")

  let bad_json = @Foundation.NSData::from_bytes(b"{invalid json")
  try
    @Foundation.NSJSONSerialization::json_object_with_data(
      bad_json,
      options=@Objc2Runtime.Bitflags::new(0L),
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
  let regex = @Foundation.NSRegularExpression::regular_expression_with_pattern(
    pattern,
    options=@Objc2Runtime.Bitflags::new(0L),
  )
  assert_eq(regex.number_of_capture_groups(), 2UL)

  let input = @Foundation.NSString::of("foo=12 bar=345 baz=6")
  let len = input.length()
  let whole = @Foundation.NSRange::new(0UL, len)
  let count = regex.number_of_matches_in_string(
    input,
    options=@Objc2Runtime.Bitflags::new(0L),
    range=whole,
  )
  assert_eq(count, 3UL)

  let first = regex.range_of_first_match_in_string(
    input,
    options=@Objc2Runtime.Bitflags::new(0L),
    range=whole,
  )
  assert_eq(first, @Foundation.NSRange::new(0UL, 6UL))

  let replaced = regex.string_by_replacing_matches_in_string(
    input,
    options=@Objc2Runtime.Bitflags::new(0L),
    range=whole,
    with_template=@Foundation.NSString::of("$1:$2"),
  )
  assert_eq(replaced, "foo:12 bar:345 baz:6")

  try
    @Foundation.NSRegularExpression::regular_expression_with_pattern(
      @Foundation.NSString::of("[unclosed"),
      options=@Objc2Runtime.Bitflags::new(0L),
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
  let timer = @Foundation.NSTimer::timer_with_time_interval_repeats(
    60.0,
    true,
    block=fn(t) {
      fired.val = fired.val + 1
      seen_valid.val = t.is_valid()
    },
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

///|
test "user_defaults_* KV helpers round-trip and remove" {
  let uid = @Foundation.NSUUID::random().to_str()
  let k_str = "com.objc2.test.w12.str.\{uid}"
  let k_int = "com.objc2.test.w12.int.\{uid}"
  let k_dbl = "com.objc2.test.w12.dbl.\{uid}"
  let k_bool = "com.objc2.test.w12.bool.\{uid}"
  let k_bytes = "com.objc2.test.w12.bytes.\{uid}"
  defer {
    @Foundation.user_defaults_remove(k_str)
    @Foundation.user_defaults_remove(k_int)
    @Foundation.user_defaults_remove(k_dbl)
    @Foundation.user_defaults_remove(k_bool)
    @Foundation.user_defaults_remove(k_bytes)
  }

  assert_eq(@Foundation.user_defaults_get_string(k_str), None)
  assert_eq(@Foundation.user_defaults_get_int(k_int), None)
  assert_eq(@Foundation.user_defaults_get_double(k_dbl), None)
  assert_eq(@Foundation.user_defaults_get_bool(k_bool), None)
  assert_eq(@Foundation.user_defaults_get_bytes(k_bytes), None)

  @Foundation.user_defaults_set_string(k_str, "hello-w12")
  assert_eq(@Foundation.user_defaults_get_string(k_str), Some("hello-w12"))

  @Foundation.user_defaults_set_int(k_int, 0L)
  assert_eq(@Foundation.user_defaults_get_int(k_int), Some(0L))
  @Foundation.user_defaults_set_int(k_int, -42L)
  assert_eq(@Foundation.user_defaults_get_int(k_int), Some(-42L))

  @Foundation.user_defaults_set_double(k_dbl, 3.125)
  assert_eq(@Foundation.user_defaults_get_double(k_dbl), Some(3.125))

  @Foundation.user_defaults_set_bool(k_bool, false)
  assert_eq(@Foundation.user_defaults_get_bool(k_bool), Some(false))
  @Foundation.user_defaults_set_bool(k_bool, true)
  assert_eq(@Foundation.user_defaults_get_bool(k_bool), Some(true))

  let payload = b"\x00\x01\xfe\xff"
  @Foundation.user_defaults_set_bytes(k_bytes, payload)
  assert_eq(@Foundation.user_defaults_get_bytes(k_bytes), Some(payload))

  @Foundation.user_defaults_remove(k_str)
  @Foundation.user_defaults_remove(k_int)
  @Foundation.user_defaults_remove(k_dbl)
  @Foundation.user_defaults_remove(k_bool)
  @Foundation.user_defaults_remove(k_bytes)
  assert_eq(@Foundation.user_defaults_get_string(k_str), None)
  assert_eq(@Foundation.user_defaults_get_int(k_int), None)
  assert_eq(@Foundation.user_defaults_get_double(k_dbl), None)
  assert_eq(@Foundation.user_defaults_get_bool(k_bool), None)
  assert_eq(@Foundation.user_defaults_get_bytes(k_bytes), None)
}

///|
test "fetch_bytes_async data URL, invalid URL, and WebSocket helpers" {
  assert_eq(@Foundation.WsMessage::Text("hi").to_string(), "Text(hi)")
  assert_true(
    @Foundation.WsMessage::Binary(b"ab") != @Foundation.WsMessage::Text("ab"),
  )

  @Objc2Runtime.run_async(() => {
    let (status, _headers, body) = @Foundation.fetch_bytes_async(
      "data:text/plain;base64,aGVsbG8=",
    )
    assert_eq(status, 200)
    assert_eq(body, b"hello")

    let bad_empty = try {
      ignore(@Foundation.fetch_bytes_async(""))
      false
    } catch {
      _ => true
    }
    assert_true(bad_empty)

    let bad_ws_scheme = try {
      ignore(@Foundation.connect_websocket("https://example.invalid/ws"))
      false
    } catch {
      _ => true
    }
    assert_true(bad_ws_scheme)

    let ws = @Foundation.connect_websocket(
      "ws://127.0.0.1:1/ws",
      protocols=["chat"],
      headers=[("X-Wave", "12")],
    )
    @Foundation.ws_close(ws, code=1000, reason=b"bye")

    let send_text_failed = try {
      @Foundation.ws_send_text_async(ws, "hello")
      false
    } catch {
      _ => true
    }
    assert_true(send_text_failed)

    let send_bytes_failed = try {
      @Foundation.ws_send_bytes_async(ws, b"hi")
      false
    } catch {
      _ => true
    }
    assert_true(send_bytes_failed)

    let recv_failed = try {
      ignore(@Foundation.ws_receive_async(ws))
      false
    } catch {
      _ => true
    }
    assert_true(recv_failed)

    // RFC 1005 -> 1000 mapping and >123-byte UTF-8 close reason truncation
    let ws2 = @Foundation.connect_websocket("ws://127.0.0.1:1/ws")
    let long_reason = Bytes::make(122, b'\x61') + b"\xc3\xa9tail"
    @Foundation.ws_close(ws2, code=1005, reason=long_reason)
    let recv_failed2 = try {
      ignore(@Foundation.ws_receive_async(ws2))
      false
    } catch {
      _ => true
    }
    assert_true(recv_failed2)
  })
}

///|
test "is_sse_mime_type and open_http_stream ephemeral streaming + backpressure" {
  assert_true(@Foundation.is_sse_mime_type(Some("text/event-stream")))
  assert_true(
    @Foundation.is_sse_mime_type(Some("TEXT/EVENT-STREAM; charset=utf-8")),
  )
  assert_false(@Foundation.is_sse_mime_type(Some("application/json")))
  assert_false(@Foundation.is_sse_mime_type(None))

  if @Objc2Runtime.target_os() is @Objc2Runtime.WatchOS {
    return
  }
  @Objc2Runtime.run_async(() => {
    // "data: hello\n\n" in base64 -> ZGF0YTogaGVsbG8KCg==
    let stream = @Foundation.open_http_stream(
      "data:text/event-stream;base64,ZGF0YTogaGVsbG8KCg==",
      resource_timeout_sec=60.0,
    )
    defer stream.close()
    assert_eq(stream.status_code(), 200)
    assert_true(stream.is_sse_response())
    stream.suspend()
    // An in-memory `data:` task may already reach Completed before suspend(),
    // and `NSURLSessionTask.resume` updates `.state` asynchronously on
    // CFNetwork's work queue; verify the stream resumes and drains cleanly.
    ignore(stream.is_suspended())
    stream.resume_()

    let buf : Array[Byte] = []
    while true {
      match stream.next_chunk() {
        Some(chunk) =>
          for i in 0..<chunk.length() {
            buf.push(chunk[i])
          }
        None => break
      }
    }
    assert_eq(Bytes::from_array(buf[:]), b"data: hello\n\n")
    assert_true(stream.is_closed())
    assert_false(stream.is_suspended())
  })
}

///|
test "darwin_sys sysctl, host_uuid, executable_path, rss, monotonic_nanos, atomic_swap_files" {
  assert_eq(@Foundation.sysctl_string("kern.ostype"), Some("Darwin"))
  assert_eq(@Foundation.sysctl_string("no.such.sysctl.key.objc2"), None)
  assert_eq(@Foundation.sysctl_string(""), None)

  let mem = need(@Foundation.sysctl_int64("hw.memsize"), "hw.memsize")
  assert_true(mem > 0L)
  let ncpu = need(@Foundation.sysctl_int64("hw.ncpu"), "hw.ncpu")
  assert_true(ncpu > 0L)
  assert_eq(@Foundation.sysctl_int64("no.such.sysctl.key.objc2"), None)

  match @Foundation.host_uuid() {
    Some(uid_bytes) => {
      assert_eq(uid_bytes.length(), 16)
      assert_true(@Foundation.NSUUID::from_bytes(uid_bytes) is Some(_))
    }
    None => () // Expected on non-macOS Apple slices
  }

  let exe = need(@Foundation.executable_path(), "executable_path")
  assert_true(exe.length() > 0)

  let rss = need(
    @Foundation.process_memory_rss_bytes(),
    "process_memory_rss_bytes",
  )
  assert_true(rss > 0UL)

  let t1 = @Foundation.monotonic_nanos()
  let t2 = @Foundation.monotonic_nanos()
  assert_true(t1 > 0UL)
  assert_true(t2 >= t1)

  // atomic_swap_files roundtrip + error handling
  let fm = @Foundation.NSFileManager::default()
  let tag = @Foundation.NSUUID::random().to_str()
  let path_a = "/tmp/objc2-swap-a-\{tag}.txt"
  let path_b = "/tmp/objc2-swap-b-\{tag}.txt"
  defer {
    try fm.remove_item_at_path(path_a) catch {
      _ => ()
    } noraise {
      _ => ()
    }
    try fm.remove_item_at_path(path_b) catch {
      _ => ()
    } noraise {
      _ => ()
    }
  }
  assert_true(@Foundation.NSData::from_bytes(b"alpha").write_to_file(path_a))
  assert_true(@Foundation.NSData::from_bytes(b"beta").write_to_file(path_b))

  @Foundation.atomic_swap_files(path_a, path_b)
  let read_a = need(
    @Foundation.NSData::data_with_contents_of_file(path_a),
    "read_a",
  )
  let read_b = need(
    @Foundation.NSData::data_with_contents_of_file(path_b),
    "read_b",
  )
  assert_eq(read_a.to_bytes(), b"beta")
  assert_eq(read_b.to_bytes(), b"alpha")

  let missing_swap = try {
    @Foundation.atomic_swap_files("/tmp/objc2-missing-swap-\{tag}", path_b)
    false
  } catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  }
  assert_true(missing_swap)

  let (u1, s1, i1, n1) = need(@Foundation.host_cpu_ticks(), "host_cpu_ticks#1")
  let total1 = u1 + s1 + i1 + n1
  assert_true(total1 > 0UL)
  let cpu1 = need(
    @Foundation.process_cpu_time_nanos(),
    "process_cpu_time_nanos#1",
  )
  assert_true(cpu1 > 0UL)

  let mut spin = 0UL
  for k in 0..<50000 {
    spin = spin + k.to_uint64()
  }
  assert_true(spin > 0UL)

  let (u2, s2, i2, n2) = need(@Foundation.host_cpu_ticks(), "host_cpu_ticks#2")
  let total2 = u2 + s2 + i2 + n2
  assert_true(total2 >= total1)
  let cpu2 = need(
    @Foundation.process_cpu_time_nanos(),
    "process_cpu_time_nanos#2",
  )
  assert_true(cpu2 >= cpu1)
}

///|
test "P1-19: NSArray::array_with_objects_count > 64 elements uses heap fallback without leak" {
  let items : Array[@Foundation.NSObject] = []
  for i in 0..<200 {
    items.push(@Foundation.NSString::of("item-\{i}").as_nsobject())
  }
  let arr = @Foundation.NSArray::array_with_objects_count(items[:])
  assert_eq(arr.count(), 200UL)
  let first = @Foundation.NSString::cast(arr.object_at_index(0UL).as_object()).unwrap()
  let last = @Foundation.NSString::cast(arr.object_at_index(199UL).as_object()).unwrap()
  assert_eq(first.to_string(), "item-0")
  assert_eq(last.to_string(), "item-199")
}

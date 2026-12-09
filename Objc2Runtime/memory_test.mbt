///|
/// Retain / release balance under stress. Every check reads the ObjC retain
/// count (`CFGetRetainCount`) of a long-lived `marker` object while a
/// second wrapper of it (+1, owned by MoonBit) travels through Blocks, class
/// hosts, and sends. When that wrapper is collected the count must drop back:
/// that proves the Block dispose / dealloc / finalizer path released it.

///|
fn mem_sel(name : Bytes) -> @Objc2Runtime.Sel {
  @Objc2Runtime.sel_register(name)
}

///|
fn mem_new_nsobject() -> @Objc2Runtime.Object {
  need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSObject"),
      mem_sel(b"new"),
      @Objc2Runtime.New,
    ),
    "NSObject new",
  )
}

///|
fn mem_rc(o : @Objc2Runtime.Object) -> Int64 {
  @Objc2Runtime.retain_count(o)
}

///|
/// A second MoonBit wrapper of `o`: `-self` is +0, the runtime retains it.
fn mem_second(o : @Objc2Runtime.Object) -> @Objc2Runtime.Object {
  need(
    @Objc2Runtime.msg_send_id_object(o, mem_sel(b"self"), @Objc2Runtime.Other),
    "self",
  )
}

///|
test "memory: NSObject wrappers own exactly one retain over 2000 cycles" {
  let marker = mem_new_nsobject()
  for _ in 0..<2000 {
    let o = mem_new_nsobject()
    assert_eq(mem_rc(o), 1L)
    let h = mem_second(marker)
    assert_eq(mem_rc(marker), 2L)
    ignore(h)
  }
  assert_eq(mem_rc(marker), 1L)
}

///|
test "memory: alloc + init balances (init consumes self, runtime re-retains)" {
  let cls = @Objc2Runtime.class_get(b"NSObject")
  for _ in 0..<500 {
    let a = need(
      @Objc2Runtime.msg_send_id(cls, mem_sel(b"alloc"), @Objc2Runtime.Alloc),
      "alloc",
    )
    let i = need(
      @Objc2Runtime.msg_send_id_object(a, mem_sel(b"init"), @Objc2Runtime.Init),
      "init",
    )
    // Same object (NSObject -init returns self): one retain per wrapper.
    // (Check the count before the last use of `a`: Perceus drops it there.)
    assert_eq(mem_rc(i), 2L)
    assert_true(a == i)
    assert_eq(mem_rc(i), 1L)
  }
}

///|
test "memory: Object arguments are borrowed by sends" {
  let marker = mem_new_nsobject()
  let arr = need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSMutableArray"),
      mem_sel(b"new"),
      @Objc2Runtime.New,
    ),
    "array",
  )
  let eq = mem_sel(b"isEqual:")
  for _ in 0..<1000 {
    assert_true(@Objc2Runtime.msg_send_bool_id(marker, eq, marker))
  }
  assert_eq(mem_rc(marker), 1L)
  let add = mem_sel(b"addObject:")
  for _ in 0..<100 {
    @Objc2Runtime.msg_send_void_id(arr, add, marker)
  }
  assert_eq(mem_rc(marker), 101L)
  @Objc2Runtime.msg_send_void(arr, mem_sel(b"removeAllObjects"))
  assert_eq(mem_rc(marker), 1L)
}

///|
fn mem_block_round_trip(marker : @Objc2Runtime.Object) -> Unit raise {
  let h = mem_second(marker)
  let hits = Ref(0)
  let b = need(
    @Objc2Runtime.block_void(fn() {
      ignore(h)
      hits.val = hits.val + 1
    }),
    "block",
  )
  for _ in 0..<1000 {
    @Objc2Runtime.block_call_void(b)
  }
  let c = need(@Objc2Runtime.block_copy(b), "copy")
  @Objc2Runtime.block_call_void(c)
  // The captured wrapper is alive while either Block is.
  assert_eq(mem_rc(marker), 2L)
  let as_obj = @Objc2Runtime.block_as_object(b)
  ignore(as_obj)
  assert_eq(hits.val, 1001)
  // Perceus already dropped `b`, `c`, `as_obj`: the closure (and `h`) went
  // with the last Block reference.
  assert_eq(mem_rc(marker), 1L)
}

///|
test "memory: Block closures are released when the Block is dropped" {
  let marker = mem_new_nsobject()
  for _ in 0..<50 {
    mem_block_round_trip(marker)
    assert_eq(mem_rc(marker), 1L)
  }
}

///|
test "memory: Block object arguments are retained only for the call" {
  let marker = mem_new_nsobject()
  let seen = Ref(0L)
  let b = need(
    @Objc2Runtime.block_id(fn(o) {
      match o {
        Some(x) => seen.val = mem_rc(x)
        None => ()
      }
    }),
    "block",
  )
  for _ in 0..<1000 {
    @Objc2Runtime.block_call_id(b, Some(marker))
  }
  assert_eq(seen.val, 2L)
  assert_eq(mem_rc(marker), 1L)
  let b2 = need(
    @Objc2Runtime.block_id_id_id(fn(a, b, c) {
      ignore(a)
      ignore(b)
      ignore(c)
    }),
    "block3",
  )
  for _ in 0..<500 {
    @Objc2Runtime.block_call_id_id_id(b2, Some(marker), None, Some(marker))
  }
  assert_eq(mem_rc(marker), 1L)
}

///|
test "memory: Block id returns are +0 and drain with the pool" {
  let marker = mem_new_nsobject()
  let b = need(@Objc2Runtime.block_ret_id(fn() { Some(marker) }), "block")
  @Objc2Runtime.autoreleasepool(fn() raise {
    for _ in 0..<1000 {
      let r = need(@Objc2Runtime.block_call_ret_id(b), "ret")
      assert_true(r == marker)
    }
  })
  assert_eq(mem_rc(marker), 1L)
}

///|
test "memory: autoreleasepool drains Other-family returns" {
  let marker = mem_new_nsobject()
  let arr_cls = @Objc2Runtime.class_get(b"NSArray")
  let with_obj = mem_sel(b"arrayWithObject:")
  @Objc2Runtime.autoreleasepool(fn() {
    for _ in 0..<200 {
      ignore(
        @Objc2Runtime.msg_send_id_id_class(
          arr_cls,
          with_obj,
          marker,
          @Objc2Runtime.Other,
        ),
      )
    }
  })
  assert_eq(mem_rc(marker), 1L)
  // The value of the closure comes back out.
  let n = @Objc2Runtime.autoreleasepool(fn() { 41 + 1 })
  assert_eq(n, 42)
}

///|
fn mem_define_probe(
  name : Bytes,
  superclass : @Objc2Runtime.Class,
) -> @Objc2Runtime.Class raise {
  let cls = need(@Objc2Runtime.define_class(name, superclass), "define_class")
  assert_true(@Objc2Runtime.class_add_method(cls, mem_sel(b"probe"), b"B@:"))
  @Objc2Runtime.register_class_pair(cls)
  cls
}

///|
fn mem_instance_round_trip(
  cls : @Objc2Runtime.Class,
  marker : @Objc2Runtime.Object,
) -> Unit raise {
  let h = mem_second(marker)
  let host = @Objc2Runtime.class_host(fn(_sel) { () }, fn(_sel) { None }, fn(
    _sel,
  ) {
    mem_rc(h) == 2L
  })
  let obj = need(@Objc2Runtime.class_new(cls, host), "instance")
  assert_eq(mem_rc(obj), 1L)
  for _ in 0..<100 {
    assert_true(@Objc2Runtime.msg_send_bool(obj, mem_sel(b"probe")))
  }
}

///|
test "memory: define_class dealloc releases the MoonBit host" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let cls = mem_define_probe(b"Objc2MemProbe", nso)
  let marker = mem_new_nsobject()
  for _ in 0..<200 {
    mem_instance_round_trip(cls, marker)
    assert_eq(mem_rc(marker), 1L)
  }
}

///|
test "memory: dealloc of a define_class subclass of a define_class class" {
  // Before the fix the inner dealloc IMP sent -dealloc to
  // [object_getClass(self) superclass] forever (stack overflow).
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let parent = mem_define_probe(b"Objc2MemProbeParent", nso)
  let child = mem_define_probe(b"Objc2MemProbeChild", parent)
  let grandchild = mem_define_probe(b"Objc2MemProbeGrandchild", child)
  let marker = mem_new_nsobject()
  for _ in 0..<50 {
    mem_instance_round_trip(child, marker)
    assert_eq(mem_rc(marker), 1L)
    mem_instance_round_trip(grandchild, marker)
    assert_eq(mem_rc(marker), 1L)
  }
}

///|
test "memory: CFRetained retain / release_now / drop keep CF counts balanced" {
  @Objc2Runtime.autoreleasepool(fn() raise {
    let s = need(
      @Objc2Runtime.cfstring_from_string(
        "objc2 memory test: long enough that CF never tags it \u{2713}",
      ),
      "cfstring",
    )
    let raw = s.raw()
    let base = @Objc2Runtime.cf_retain_count(raw)
    for _ in 0..<1000 {
      let extra = need(@Objc2Runtime.CFRetained::retain(raw), "retain")
      assert_eq(@Objc2Runtime.cf_retain_count(raw), base + 1L)
      extra.release()
      extra.release()
      assert_true(extra.is_released())
      assert_eq(@Objc2Runtime.cf_retain_count(raw), base)
    }
    for _ in 0..<1000 {
      // Dropped without release_now: the GC finalizer releases.
      ignore(@Objc2Runtime.CFRetained::retain(raw))
    }
    assert_eq(@Objc2Runtime.cf_retain_count(raw), base)
    let n = s.with_raw(fn(r) { @Objc2Runtime.cfstring_to_string(r).length() })
    assert_true(n > 40)
    // `s` died at its last use (with_raw): only the pool's +1 from `raw()`
    // keeps the string alive now.
    assert_eq(@Objc2Runtime.cf_retain_count(raw), base - 1L)
  })
}

///|
test "memory: CFRetained::with_raw and is_released do not touch the pool" {
  // No autoreleasepool here on purpose: with_raw / is_released used to push
  // a retain into the (never drained) pool on every call.
  let s = need(
    @Objc2Runtime.cfstring_from_string(
      "objc2 memory test: with_raw must not autorelease \u{2713}",
    ),
    "cfstring",
  )
  let before = s.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) })
  for _ in 0..<1000 {
    assert_false(s.is_released())
    ignore(s.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) }))
  }
  let after = s.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) })
  assert_eq(after, before)
  s.release()
  assert_true(s.is_released())
}

///|
test "memory: toll-free bridge_to_cf / bridge_from_cf balance" {
  let marker = mem_new_nsobject()
  for _ in 0..<500 {
    let cf = @Objc2Runtime.bridge_to_cf(marker)
    assert_eq(mem_rc(marker), 2L)
    cf.release()
    assert_eq(mem_rc(marker), 1L)
  }
  for _ in 0..<500 {
    let cf = @Objc2Runtime.bridge_to_cf(marker)
    let count = cf.with_raw(fn(raw) {
      let back : @Objc2Runtime.Object? = @Objc2Runtime.bridge_from_cf(raw)
      match back {
        Some(b) => mem_rc(b)
        None => -1L
      }
    })
    assert_eq(count, 3L)
  }
  assert_eq(mem_rc(marker), 1L)
}

///|
test "memory: NSString conversions do not leak" {
  let text = "objc2 memory test: \u{65e5}\u{672c}\u{8a9e} and long enough to skip tagging"
  for _ in 0..<2000 {
    let ns = @Objc2Runtime.nsstring_from_string(text)
    assert_eq(mem_rc(ns), 1L)
    assert_eq(@Objc2Runtime.nsstring_to_string(ns), text)
    let u = @Objc2Runtime.nsstring_from_utf8(
      b"objc2 memory test: utf8 bytes, long enough",
    )
    assert_eq(mem_rc(u), 1L)
  }
}

///|
test "memory: Out / Ref slots and TLS lanes" {
  // Out-of-range TLS indices are ignored, not out-of-bounds reads.
  assert_true(@Objc2Runtime.adopt_object(@Objc2Runtime.take_out_id(-1)) is None)
  assert_true(@Objc2Runtime.adopt_object(@Objc2Runtime.take_out_id(4)) is None)
  assert_true(@Objc2Runtime.adopt_object(@Objc2Runtime.take_out_id(0)) is None)
  assert_eq(@Objc2Runtime.lane_f64(-1), 0.0)
  assert_eq(@Objc2Runtime.lane_f64(16), 0.0)
  assert_eq(@Objc2Runtime.lane_i64(1000), 0L)
  // Ref write-back ignores a short buffer instead of reading past it.
  let r = Ref(7U)
  @Objc2Runtime.ref_u32_back(b"\x01", r)
  assert_eq(r.val, 7U)
  let d = Ref(2.5)
  @Objc2Runtime.ref_f64_back(b"", d)
  assert_eq(d.val, 2.5)
  let o = @Objc2Runtime.Out::new()
  for i in 0..<1000 {
    let q = Ref(i.to_int64())
    @Objc2Runtime.ref_i64_back(@Objc2Runtime.ref_i64_buf(q), q)
    assert_eq(q.val, i.to_int64())
    o.val = Some(i)
  }
  assert_eq(o.val, Some(999))
  let none : Ref[Double]? = None
  @Objc2Runtime.ref_opt_f64_back(@Objc2Runtime.ref_opt_f64_buf(none), none)
}

///|
extern "C" fn mem_usleep(us : UInt32) -> Int32 = "usleep"

///|
test "memory: Blocks run and disposed on worker threads release their closures" {
  let marker = mem_new_nsobject()
  let q = need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSOperationQueue"),
      mem_sel(b"new"),
      @Objc2Runtime.New,
    ),
    "queue",
  )
  @Objc2Runtime.msg_send_void_i64(
    q,
    mem_sel(b"setMaxConcurrentOperationCount:"),
    8L,
  )
  let hits = Ref(0)
  let add = mem_sel(b"addOperationWithBlock:")
  // addOperationWithBlock: autoreleases its NSBlockOperation on this thread;
  // without a pool the operations (and the Blocks they copy) never die.
  @Objc2Runtime.autoreleasepool(fn() {
    for _ in 0..<200 {
      let h = mem_second(marker)
      let b = need(
        @Objc2Runtime.with_any_thread_block(fn() {
          @Objc2Runtime.block_void(fn() {
            // Worker thread, MoonBit lock held: allocate and drop ObjC objects.
            ignore(h)
            ignore(mem_new_nsobject())
            hits.val = hits.val + 1
          })
        }),
        "block",
      )
      @Objc2Runtime.msg_send_void_block(q, add, b)
    }
  })
  @Objc2Runtime.msg_send_void(q, mem_sel(b"waitUntilAllOperationsAreFinished"))
  assert_eq(hits.val, 200)
  // Blocks disposed on worker threads defer the closure decref to the main
  // thread; the next wrap on the main thread drains them. Operations may be
  // released a little after the wait returns, so poll briefly.
  let mut tries = 0
  while mem_rc(marker) != 1L && tries < 200 {
    ignore(mem_new_nsobject())
    ignore(mem_usleep(5000))
    tries = tries + 1
  }
  assert_eq(mem_rc(marker), 1L)
}

///|
test "CFRetained Eq, Hash (Map key), and Show (CFCopyDescription)" {
  let a = @Objc2Runtime.cfstring_from_string("objc2-cf-trait").unwrap()
  let b = @Objc2Runtime.cfstring_from_string("objc2-cf-trait").unwrap()
  let c = @Objc2Runtime.cfstring_from_string("different").unwrap()
  assert_true(a == b)
  assert_true(a != c)
  assert_eq(a.hash(), b.hash())
  let m : Map[@Objc2Runtime.CFRetained[@Objc2Runtime.CFType], Int32] = Map([])
  m.set(a, 42)
  assert_eq(m.get(b), Some(42))
  assert_eq(m.get(c), None)
  let desc = a.to_string()
  assert_true(desc.contains("objc2-cf-trait"))
  assert_eq("\{a}", desc)
  // A live handle always shows its CF description, never the released marker.
  let e = @Objc2Runtime.cfstring_from_string("").unwrap()
  assert_true(e.to_string().contains("CFString"))
  e.release()
  assert_eq(e.to_string(), "<released CFRetained>")
  // Two released handles compare equal (NULL == NULL), like CFEqual's
  // pointer fast path; a live one never equals a released one.
  assert_true(e != b)
  a.release()
  b.release()
  c.release()
}

///|
test "StatusError: kind, code, Show with platform messages" {
  let e = @Objc2Runtime.StatusError(@Objc2Runtime.StatusKind::OSStatus, -25300)
  assert_eq(e.code(), -25300)
  assert_eq(e.kind(), @Objc2Runtime.StatusKind::OSStatus)
  // errSecItemNotFound: SecCopyErrorMessageString knows it.
  assert_true(e.message().length() > 0)
  assert_true(e.to_string().has_prefix("OSStatus -25300: "))
  // 'fmt?' (kAudioConverterErr_FormatNotSupported) spells a four-char code.
  let f = @Objc2Runtime.StatusError(
    @Objc2Runtime.StatusKind::OSStatus,
    0x666d743f,
  )
  assert_true(f.to_string().contains("('fmt?')"))
  let k = @Objc2Runtime.StatusError(@Objc2Runtime.StatusKind::KernReturn, 4)
  assert_eq(k.message(), "(os/kern) invalid argument")
  let cv = @Objc2Runtime.StatusError(@Objc2Runtime.StatusKind::CVReturn, -6661)
  assert_eq(cv.to_string(), "CVReturn -6661: kCVReturnInvalidArgument")
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, 0)
  let r : Result[Unit, @Objc2Runtime.StatusError] = Ok(
    @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::IOReturn, -536870206),
  ) catch {
    e => Err(e)
  }
  match r {
    Err(StatusError(IOReturn, c)) => assert_eq(c, -536870206)
    _ => abort("expected StatusError")
  }
  assert_true(@Objc2Runtime.take_cferror() is None)
}

///|
priv suberror CFWithRawTestError {
  Boom(String)
}

///|
test "CFRetained::with_raw supports non-raising and raising closures with keep_alive" {
  let s = @Objc2Runtime.cfstring_from_string("hello-cf").unwrap()
  let plain = s.with_raw(fn(raw) { @Objc2Runtime.cfstring_to_string(raw) })
  assert_eq(plain, "hello-cf")

  let ok_res : Result[String, CFWithRawTestError] = Ok(
    s.with_raw(fn(raw) raise CFWithRawTestError {
      if false {
        raise Boom("never")
      }
      @Objc2Runtime.cfstring_to_string(raw)
    }),
  ) catch {
    e => Err(e)
  }
  assert_true(ok_res is Ok("hello-cf"))

  let s2 = @Objc2Runtime.cfstring_from_string("with-raw-raise").unwrap()
  let seen_rc = Ref(0L)
  let seen_str = Ref("")
  let err_res : Result[String, CFWithRawTestError] = Ok(
    s2.with_raw(fn(raw) raise CFWithRawTestError {
      seen_rc.val = @Objc2Runtime.cf_retain_count(raw)
      seen_str.val = @Objc2Runtime.cfstring_to_string(raw)
      raise Boom("cf-boom")
    }),
  ) catch {
    e => Err(e)
  }
  assert_true(seen_rc.val >= 1L)
  assert_eq(seen_str.val, "with-raw-raise")
  match err_res {
    Err(Boom(msg)) => assert_eq(msg, "cf-boom")
    Ok(_) => fail("expected Boom")
  }
}

///|
test "Other-family factory claims autoreleased return without pool buildup" {
  let cls = @Objc2Runtime.class_get(b"NSMutableData")
  let sel = @Objc2Runtime.sel_register(b"dataWithLength:")
  let mut deallocs = 0
  @Objc2Runtime.autoreleasepool(() => {
    // Verify single-object RC == 1 (not 2 from an extra outer-pool retain)
    // and immediate deallocation via on_dealloc before the outer pool drains.
    for _ in 0..<256 {
      let d = need(
        @Objc2Runtime.msg_send_id_i64_class(cls, sel, 32L, @Objc2Runtime.Other),
        "NSMutableData",
      )
      assert_eq(@Objc2Runtime.retain_count(d), 1L)
      let obs = @Objc2Runtime.on_dealloc(d, fn() { deallocs = deallocs + 1 })
      ignore(obs)
    }
    // Every iteration's object must already have been deallocated before pool pop!
    @Objc2Runtime.drain_deferred_releases()
    assert_eq(deallocs, 256)
  })
}

///|
test "cached symbol_id, symbol_cf, and objc_opt_isKindOfClass" {
  let s1 = need(@Objc2Runtime.symbol_id(b"NSRunLoopCommonModes"), "sym1")
  let s2 = need(@Objc2Runtime.symbol_id(b"NSRunLoopCommonModes"), "sym2")
  assert_true(s1 == s2)
  assert_true(
    @Objc2Runtime.object_is_kind_of(s1, @Objc2Runtime.class_get(b"NSString")),
  )
  assert_false(
    @Objc2Runtime.object_is_kind_of(s1, @Objc2Runtime.class_get(b"NSArray")),
  )
  let cf1 = @Objc2Runtime.symbol_cf(b"kCFBooleanTrue")
  let cf2 = @Objc2Runtime.symbol_cf(b"kCFBooleanTrue")
  assert_false(@Objc2Runtime.cftype_is_null(cf1))
  assert_true(@Objc2Runtime.cf_equal(cf1, cf2))
}

///|
test "keep_alive, ptr_write_bytes_view, nsstring_from_string_view, and is_cfboolean" {
  let raw_str = "abc-HelloWorld-xyz"
  let ns = @Objc2Runtime.nsstring_from_string_view(raw_str[4:14])
  assert_eq(@Objc2Runtime.nsstring_to_string(ns), "HelloWorld")
  @Objc2Runtime.keep_alive(ns)

  // Verify is_cfboolean distinguishes kCFBooleanTrue/False from NSNumber(1)/NSNumber(0)
  let cls_num = @Objc2Runtime.class_get(b"NSNumber")
  let bool_true = need(
    @Objc2Runtime.msg_send_id_bool_class(
      cls_num,
      @Objc2Runtime.sel_register(b"numberWithBool:"),
      true,
      @Objc2Runtime.Other,
    ),
    "bool true",
  )
  let bool_false = need(
    @Objc2Runtime.msg_send_id_bool_class(
      cls_num,
      @Objc2Runtime.sel_register(b"numberWithBool:"),
      false,
      @Objc2Runtime.Other,
    ),
    "bool false",
  )
  let int_one = need(
    @Objc2Runtime.msg_send_id_i64_class(
      cls_num,
      @Objc2Runtime.sel_register(b"numberWithLongLong:"),
      1L,
      @Objc2Runtime.Other,
    ),
    "int 1",
  )
  assert_eq(@Objc2Runtime.is_cfboolean(bool_true), Some(true))
  assert_eq(@Objc2Runtime.is_cfboolean(bool_false), Some(false))
  assert_eq(@Objc2Runtime.is_cfboolean(int_one), None)
  assert_eq(@Objc2Runtime.is_cfboolean(ns), None)

  // ptr_write_bytes_view copies a BytesView sub-slice into NSMutableData
  let cls_data = @Objc2Runtime.class_get(b"NSMutableData")
  let mdata = need(
    @Objc2Runtime.msg_send_id_i64_class(
      cls_data,
      @Objc2Runtime.sel_register(b"dataWithLength:"),
      8L,
      @Objc2Runtime.Other,
    ),
    "NSMutableData",
  )
  let ptr = @Objc2Runtime.msg_send_ptr(
    mdata,
    @Objc2Runtime.sel_register(b"mutableBytes"),
  )
  let src = b"0123456789"
  @Objc2Runtime.ptr_write_bytes_view(
    @Objc2Runtime.ptr_offset(ptr, 2L),
    src[4:8],
  )
  assert_eq(@Objc2Runtime.ptr_read_bytes(ptr, 8), b"\x00\x004567\x00\x00")
  @Objc2Runtime.keep_alive(mdata)
}

///|
extern "C" fn objc2_test_is_tsan_ffi() -> Int32 = "objc2_test_is_tsan"

///|
test "callee IMP objc_autoreleaseReturnValue shakes hands with OBJC2_CLAIM_ARV (zero pool buildup)" {
  let tsan = objc2_test_is_tsan_ffi() != 0
  let cls_data = @Objc2Runtime.class_get(b"NSMutableData")
  let data_sel = @Objc2Runtime.sel_register(b"dataWithLength:")
  let make_sel = @Objc2Runtime.sel_register(b"makeFreshData")
  let decl = @Objc2Runtime.ClassDecl::new("Obc2ArvCalleeProbe").with_methods(fn(
    m,
  ) {
    m.add_id("makeFreshData", fn(_me) {
      @Objc2Runtime.msg_send_id_i64_class(
        cls_data,
        data_sel,
        32L,
        @Objc2Runtime.Other,
      )
    })
  })
  let producer = need(decl.instance(), "producer")
  let mut deallocs = 0
  @Objc2Runtime.autoreleasepool(() => {
    for _ in 0..<256 {
      let d = need(
        @Objc2Runtime.msg_send_id_object(
          producer,
          make_sel,
          @Objc2Runtime.Other,
        ),
        "fresh data",
      )
      if !tsan {
        assert_eq(@Objc2Runtime.retain_count(d), 1L)
      }
      let obs = @Objc2Runtime.on_dealloc(d, fn() { deallocs = deallocs + 1 })
      ignore(obs)
    }
    @Objc2Runtime.drain_deferred_releases()
    if !tsan {
      assert_eq(deallocs, 256)
    }
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(deallocs, 256)
}

///|
test "super Other-family send claims autoreleased return without pool buildup" {
  let tsan = objc2_test_is_tsan_ffi() != 0
  let cls_data = @Objc2Runtime.class_get(b"NSMutableData")
  let data_sel = @Objc2Runtime.sel_register(b"dataWithLength:")
  let make_sel = @Objc2Runtime.sel_register(b"makeSuperData")
  let base = @Objc2Runtime.ClassDecl::new("Obc2ArvSuperBase").with_methods(fn(
    m,
  ) {
    m.add_id("makeSuperData", fn(_me) {
      @Objc2Runtime.msg_send_id_i64_class(
        cls_data,
        data_sel,
        16L,
        @Objc2Runtime.Other,
      )
    })
  })
  let base_cls = need(base.register(), "base_cls")
  let child = @Objc2Runtime.ClassDecl::new(
    "Obc2ArvSuperChild",
    superclass=base_cls,
  )
  let inst = need(child.instance(), "child")
  let mut deallocs = 0
  @Objc2Runtime.autoreleasepool(() => {
    for _ in 0..<128 {
      let d = need(
        @Objc2Runtime.msg_send_super_id(
          inst,
          base_cls,
          make_sel,
          @Objc2Runtime.Other,
        ),
        "super data",
      )
      if !tsan {
        assert_eq(@Objc2Runtime.retain_count(d), 1L)
      }
      let obs = @Objc2Runtime.on_dealloc(d, fn() { deallocs = deallocs + 1 })
      ignore(obs)
    }
    @Objc2Runtime.drain_deferred_releases()
    if !tsan {
      assert_eq(deallocs, 128)
    }
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(deallocs, 128)
}

///|
test "memory: CFRetained::raw and as_cftype RC fast path skips autorelease when outer rc >= 2" {
  // No autoreleasepool on purpose: when outer `CFRetained[T]` has rc >= 2
  // (shared handle even though inner `CFBox` has rc == 1), `raw()` and
  // `as_cftype()` must NOT call CFRetain + CFAutorelease.
  let s = need(
    @Objc2Runtime.cfstring_from_string(
      "objc2 CFRetained::raw RC fast path test string \u{2713} 日本語 🚀",
    ),
    "cfstring",
  )
  let holder : Array[@Objc2Runtime.CFRetained[@Objc2Runtime.CFType]] = [s]
  let before = s.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) })
  for _ in 0..<1000 {
    let r1 = s.raw()
    let r2 = s.as_cftype()
    assert_eq(
      @Objc2Runtime.cfstring_to_string(r1),
      "objc2 CFRetained::raw RC fast path test string \u{2713} 日本語 🚀",
    )
    assert_false(@Objc2Runtime.cftype_is_null(r2))
  }
  let after = s.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) })
  assert_eq(after, before)
  assert_eq(holder.length(), 1)
  s.release()
  assert_true(holder[0].is_released())

  // Last syntactic use (`outer rc == 1 && box rc == 1`) still extends lifetime
  // safely through the autorelease pool so the raw pointer stays valid.
  @Objc2Runtime.autoreleasepool(fn() raise {
    let raw = need(
      @Objc2Runtime.cfstring_from_string(
        "objc2 CFRetained::raw last-use pool extension \u{2713}",
      ),
      "last-use cfstring",
    ).raw()
    assert_eq(
      @Objc2Runtime.cfstring_to_string(raw),
      "objc2 CFRetained::raw last-use pool extension \u{2713}",
    )
  })
}

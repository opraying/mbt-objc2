///|
/// Black-box runtime tests (objc2 `crates/tests`). Links Foundation.
/// Cloud: `moon check` only — no libobjc.

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "class_get and sel_register" {
  ignore(@Objc2Runtime.class_get(b"NSObject"))
  ignore(@Objc2Runtime.class_get(b"NSString"))
  ignore(@Objc2Runtime.sel_register(b"length"))
  ignore(@Objc2Runtime.sel_register(b"isEqual:"))
}

///|
test "NSString from utf8: length and equality" {
  let a = @Objc2Runtime.nsstring_from_utf8(b"abc")
  let b = @Objc2Runtime.nsstring_from_utf8(b"abc")
  let c = @Objc2Runtime.nsstring_from_utf8(b"def")
  assert_eq(@Objc2Runtime.nsstring_length(a), 3)
  let eq = @Objc2Runtime.sel_register(b"isEqual:")
  assert_true(@Objc2Runtime.msg_send_bool_id(a, eq, b))
  assert_false(@Objc2Runtime.msg_send_bool_id(a, eq, c))
  assert_false(
    @Objc2Runtime.msg_send_bool_id(a, eq, @Objc2Runtime.object_or_none(None)),
  )
}

///|
test "msg_send Other family retains stringWithUTF8String" {
  let cls = @Objc2Runtime.class_get(b"NSString")
  let sel = @Objc2Runtime.sel_register(b"stringWithUTF8String:")
  let s = need(
    @Objc2Runtime.msg_send_id_cstr(cls, sel, b"hello", @Objc2Runtime.Other),
    "string",
  )
  assert_eq(@Objc2Runtime.nsstring_length(s), 5)
}

///|
test "empty NSString length is 0" {
  let s = @Objc2Runtime.nsstring_from_utf8(b"")
  assert_eq(@Objc2Runtime.nsstring_length(s), 0)
}

///|
test "block_void invoke increments" {
  let hits = Ref(0)
  let block = need(
    @Objc2Runtime.block_void(fn() { hits.val = hits.val + 1 }),
    "block",
  )
  @Objc2Runtime.block_call_void(block)
  @Objc2Runtime.block_call_void(block)
  assert_eq(hits.val, 2)
}

///|
test "completionBlock getter copies a void Block" {
  let hits = Ref(0)
  let done = need(
    @Objc2Runtime.block_void(fn() { hits.val = hits.val + 1 }),
    "done",
  )
  let op = need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSOperation"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "op",
  )
  @Objc2Runtime.msg_send_void_block(
    op,
    @Objc2Runtime.sel_register(b"setCompletionBlock:"),
    done,
  )
  let got = need(
    @Objc2Runtime.msg_send_block(
      op,
      @Objc2Runtime.sel_register(b"completionBlock"),
    ),
    "completionBlock",
  )
  @Objc2Runtime.block_call_void(got)
  assert_eq(hits.val, 1)
}

///|
test "addOperationWithBlock runs a void Block" {
  let hits = Ref(0)
  let block = need(
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() { hits.val = hits.val + 1 })
    }),
    "block",
  )
  let cls = @Objc2Runtime.class_get(b"NSOperationQueue")
  let q = need(
    @Objc2Runtime.msg_send_id(
      cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "queue",
  )
  @Objc2Runtime.msg_send_void_block(
    q,
    @Objc2Runtime.sel_register(b"addOperationWithBlock:"),
    block,
  )
  @Objc2Runtime.msg_send_void(
    q,
    @Objc2Runtime.sel_register(b"waitUntilAllOperationsAreFinished"),
  )
  assert_eq(hits.val, 1)
}

///|
test "block_id_idx_stop constructs" {
  let block = need(
    @Objc2Runtime.block_id_idx_stop(fn(_obj, _idx) { false }),
    "block",
  )
  ignore(block)
}

///|
test "define_class IMP returns true" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let cls = need(
    @Objc2Runtime.define_class(b"Obc2RuntimeTestFlag", nso),
    "class",
  )
  let ok = @Objc2Runtime.sel_register(b"ok")
  assert_true(@Objc2Runtime.class_add_method(cls, ok, b"B@:"))
  @Objc2Runtime.register_class_pair(cls)
  let host = @Objc2Runtime.class_host(fn(_sel) { () }, fn(_sel) { None }, fn(
    _sel,
  ) {
    true
  })
  let obj = need(@Objc2Runtime.class_new(cls, host), "instance")
  assert_true(@Objc2Runtime.msg_send_bool(obj, ok))
}

///|
test "NSObject class-receiver trampolines" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let nss = @Objc2Runtime.class_get(b"NSString")
  let is_sub = @Objc2Runtime.sel_register(b"isSubclassOfClass:")
  let responds = @Objc2Runtime.sel_register(b"instancesRespondToSelector:")
  let length = @Objc2Runtime.sel_register(b"length")
  let hash = @Objc2Runtime.sel_register(b"hash")
  let ivars = @Objc2Runtime.sel_register(b"accessInstanceVariablesDirectly")
  let class_sel = @Objc2Runtime.sel_register(b"class")
  let version = @Objc2Runtime.sel_register(b"version")
  let set_version = @Objc2Runtime.sel_register(b"setVersion:")
  let cancel = @Objc2Runtime.sel_register(
    b"cancelPreviousPerformRequestsWithTarget:",
  )
  let sig = @Objc2Runtime.sel_register(b"instanceMethodSignatureForSelector:")
  assert_true(@Objc2Runtime.msg_send_bool_cls_class(nss, is_sub, nso))
  assert_true(@Objc2Runtime.msg_send_bool_sel_class(nss, responds, length))
  ignore(@Objc2Runtime.msg_send_i64_class(nso, hash))
  ignore(@Objc2Runtime.msg_send_bool_class(nso, ivars))
  ignore(@Objc2Runtime.msg_send_cls_class(nss, class_sel))
  let v = @Objc2Runtime.msg_send_i64_class(nso, version)
  @Objc2Runtime.msg_send_void_i64_class(nso, set_version, v)
  let target = @Objc2Runtime.nsstring_from_utf8(b"x")
  @Objc2Runtime.msg_send_void_id_class(nso, cancel, target)
  ignore(
    @Objc2Runtime.msg_send_id_sel_class(nss, sig, length, @Objc2Runtime.Other),
  )
}

///|
test "msg_send packs NSRange and CGSize args" {
  let s = @Objc2Runtime.nsstring_from_utf8(b"hello")
  let sub_sel = @Objc2Runtime.sel_register(b"substringWithRange:")
  let sub = need(
    @Objc2Runtime.msg_send_id_q2(s, sub_sel, 1L, 3L, @Objc2Runtime.Other),
    "substring",
  )
  assert_eq(@Objc2Runtime.nsstring_length(sub), 3)
  let eq = @Objc2Runtime.sel_register(b"isEqual:")
  let expect = @Objc2Runtime.nsstring_from_utf8(b"ell")
  assert_true(@Objc2Runtime.msg_send_bool_id(sub, eq, expect))
  let cls = @Objc2Runtime.class_get(b"NSValue")
  let with_size = @Objc2Runtime.sel_register(b"valueWithSize:")
  let v = need(
    @Objc2Runtime.msg_send_id_d2_class(
      cls,
      with_size,
      10.0,
      20.0,
      @Objc2Runtime.Other,
    ),
    "NSValue",
  )
  let size_sel = @Objc2Runtime.sel_register(b"sizeValue")
  assert_eq(@Objc2Runtime.msg_send_d2_field(v, size_sel, (0 : Int32)), 10.0)
  assert_eq(@Objc2Runtime.msg_send_d2_field(v, size_sel, (1 : Int32)), 20.0)
}

///|
test "msg_send stashes NSError ** from contentsOfDirectoryAtPath" {
  let fm_cls = @Objc2Runtime.class_get(b"NSFileManager")
  let dm = @Objc2Runtime.sel_register(b"defaultManager")
  let fm = need(
    @Objc2Runtime.msg_send_id(fm_cls, dm, @Objc2Runtime.Other),
    "NSFileManager",
  )
  let sel = @Objc2Runtime.sel_register(b"contentsOfDirectoryAtPath:error:")
  let root = @Objc2Runtime.nsstring_from_utf8(b"/")
  let listing = @Objc2Runtime.msg_send_id_id_error(
    fm,
    sel,
    root,
    @Objc2Runtime.Other,
  )
  match @Objc2Runtime.take_nserror() {
    None => ()
    Some(_) => abort("unexpected NSError for /")
  }
  ignore(need(listing, "listing"))
  let missing = @Objc2Runtime.nsstring_from_utf8(b"/no/such/objc2_nserror_test")
  ignore(
    @Objc2Runtime.msg_send_id_id_error(fm, sel, missing, @Objc2Runtime.Other),
  )
  match @Objc2Runtime.take_nserror() {
    None => abort("expected NSError for missing path")
    Some(_) => ()
  }
}

///|
test "object_or_none repeated None does not free null sentinel" {
  let a = @Objc2Runtime.nsstring_from_utf8(b"abc")
  let eq = @Objc2Runtime.sel_register(b"isEqual:")
  let mut i = 0
  while i < 64 {
    assert_false(
      @Objc2Runtime.msg_send_bool_id(a, eq, @Objc2Runtime.object_or_none(None)),
    )
    i = i + 1
  }
}

///|
test "msg_send_id_u64 catches NSRangeException into TLS" {
  let arr_cls = @Objc2Runtime.class_get(b"NSArray")
  let empty = need(
    @Objc2Runtime.msg_send_id(
      arr_cls,
      @Objc2Runtime.sel_register(b"array"),
      @Objc2Runtime.Other,
    ),
    "empty array",
  )
  let got = @Objc2Runtime.msg_send_id_u64(
    empty,
    @Objc2Runtime.sel_register(b"objectAtIndex:"),
    99L,
    @Objc2Runtime.Other,
  )
  match got {
    None => ()
    Some(_) => abort("expected None on out-of-bounds")
  }
  let ex = need(@Objc2Runtime.take_exception(), "expected NSRangeException")
  assert_true(@Objc2Runtime.exception_message(ex).length() > 0)
}

///|
test "Ptr read and write on NSMutableData" {
  assert_true(@Objc2Runtime.ptr_is_null(@Objc2Runtime.null_ptr()))
  assert_eq(
    @Objc2Runtime.ptr_read_bytes(@Objc2Runtime.null_ptr(), 4).length(),
    0,
  )
  let cls = @Objc2Runtime.class_get(b"NSMutableData")
  let data = need(
    @Objc2Runtime.msg_send_id_i64_class(
      cls,
      @Objc2Runtime.sel_register(b"dataWithLength:"),
      4L,
      @Objc2Runtime.Other,
    ),
    "NSMutableData",
  )
  let mut_ptr = @Objc2Runtime.msg_send_ptr(
    data,
    @Objc2Runtime.sel_register(b"mutableBytes"),
  )
  assert_false(@Objc2Runtime.ptr_is_null(mut_ptr))
  @Objc2Runtime.ptr_write_bytes(mut_ptr, b"OBC2")
  let ro_ptr = @Objc2Runtime.msg_send_ptr(
    data,
    @Objc2Runtime.sel_register(b"bytes"),
  )
  let read_back = @Objc2Runtime.ptr_read_bytes(ro_ptr, 4)
  // Keep `data` alive across the interior `ro_ptr` read (with zero-pool
  // OBJC2_CLAIM_ARV, Perceus drops `data` immediately after its last use).
  assert_true(@Objc2Runtime.retain_count(data) >= 1L)
  assert_eq(read_back, b"OBC2")
}

///|
test "block_id, block_id_id, block_bool_id, and block_id_idx_stop pass Object? safely" {
  let seen_len = Ref(-1)
  let seen_nil = Ref(false)
  let b1 = need(
    @Objc2Runtime.block_id(fn(opt) {
      match opt {
        Some(o) => seen_len.val = @Objc2Runtime.nsstring_length(o)
        None => seen_nil.val = true
      }
    }),
    "block_id",
  )
  let hello = @Objc2Runtime.nsstring_from_utf8(b"hello")
  @Objc2Runtime.block_call_id(b1, Some(hello))
  assert_eq(seen_len.val, 5)
  @Objc2Runtime.block_call_id(b1, None)
  assert_true(seen_nil.val)

  let pair_sum = Ref(0)
  let b2 = need(
    @Objc2Runtime.block_id_id(fn(a, b) {
      let la = match a {
        Some(o) => @Objc2Runtime.nsstring_length(o)
        None => 0
      }
      let lb = match b {
        Some(o) => @Objc2Runtime.nsstring_length(o)
        None => 10
      }
      pair_sum.val = la + lb
    }),
    "block_id_id",
  )
  @Objc2Runtime.block_call_id_id(b2, Some(hello), None)
  assert_eq(pair_sum.val, 15)

  let ok_flag = Ref(false)
  let b3 = need(
    @Objc2Runtime.block_bool_id(fn(ok, err) {
      ok_flag.val = ok &&
        (match err {
          None => true
          Some(_) => false
        })
    }),
    "block_bool_id",
  )
  @Objc2Runtime.block_call_bool_id(b3, true, None)
  assert_true(ok_flag.val)

  let arr_cls = @Objc2Runtime.class_get(b"NSArray")
  let arr = need(
    @Objc2Runtime.msg_send_id_id_class(
      arr_cls,
      @Objc2Runtime.sel_register(b"arrayWithObject:"),
      hello,
      @Objc2Runtime.Other,
    ),
    "arrayWithObject",
  )
  let enum_len = Ref(0)
  let enum_block = need(
    @Objc2Runtime.block_id_idx_stop(fn(elem, idx) {
      if idx == 0UL {
        match elem {
          Some(o) => enum_len.val = @Objc2Runtime.nsstring_length(o)
          None => ()
        }
      }
      true
    }),
    "enum_block",
  )
  @Objc2Runtime.msg_send_void_block(
    arr,
    @Objc2Runtime.sel_register(b"enumerateObjectsUsingBlock:"),
    enum_block,
  )
  assert_eq(enum_len.val, 5)
}

///|
test "define_class supports protocols, super sends, id returns, and 1/2-arg delegate IMPs" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let cls = need(
    @Objc2Runtime.define_class(b"Obc2RuntimeRichDelegate", nso),
    "define_class",
  )
  let copying = need(@Objc2Runtime.protocol_get(b"NSCopying"), "NSCopying")
  assert_true(@Objc2Runtime.class_add_protocol(cls, copying))

  let label_sel = @Objc2Runtime.sel_register(b"label")
  let echo_sel = @Objc2Runtime.sel_register(b"echo:")
  let copy_zone_sel = @Objc2Runtime.sel_register(b"copyWithZone:")
  let notify_sel = @Objc2Runtime.sel_register(b"onNote:")
  let pair_sel = @Objc2Runtime.sel_register(b"onPair:with:")
  let check_sel = @Objc2Runtime.sel_register(b"accepts:")
  let count_sel = @Objc2Runtime.sel_register(b"itemCount")
  let super_desc_sel = @Objc2Runtime.sel_register(b"superDescription")

  assert_true(@Objc2Runtime.class_add_method(cls, label_sel, b"@@:"))
  assert_true(
    @Objc2Runtime.class_add_method(cls, copy_zone_sel, b"@@:^{_NSZone=}"),
  )
  assert_true(@Objc2Runtime.class_add_method(cls, super_desc_sel, b"@@:"))
  assert_true(@Objc2Runtime.class_add_method(cls, echo_sel, b"@@:@"))
  assert_true(@Objc2Runtime.class_add_method(cls, notify_sel, b"v@:@"))
  assert_true(@Objc2Runtime.class_add_method(cls, pair_sel, b"v@:@@"))
  assert_true(@Objc2Runtime.class_add_method(cls, check_sel, b"B@:@"))
  assert_true(@Objc2Runtime.class_add_method(cls, count_sel, b"q@:"))
  @Objc2Runtime.register_class_pair(cls)
  assert_true(@Objc2Runtime.class_conforms_to_protocol(cls, copying))

  let note_hits = Ref(0)
  let pair_len = Ref(0)
  let desc_sel = @Objc2Runtime.sel_register(b"description")
  let eq_sel = @Objc2Runtime.sel_register(b"isEqual:")
  let tag = @Objc2Runtime.nsstring_from_utf8(b"delegate-ok")

  let host = @Objc2Runtime.ClassHost::empty()
    .on_id_self(fn(me, sel) {
      if sel == super_desc_sel {
        @Objc2Runtime.msg_send_super_id(me, nso, desc_sel, @Objc2Runtime.Other)
      } else {
        Some(tag)
      }
    })
    .on_id_id(fn(_me, _sel, arg) { arg })
    .on_void_id(fn(_me, _sel, arg) {
      match arg {
        Some(_) => note_hits.val = note_hits.val + 1
        None => ()
      }
    })
    .on_void_id_id(fn(_me, _sel, a, b) {
      let la = match a {
        Some(o) => @Objc2Runtime.nsstring_length(o)
        None => 0
      }
      let lb = match b {
        Some(o) => @Objc2Runtime.nsstring_length(o)
        None => 0
      }
      pair_len.val = la + lb
    })
    .on_bool_id(fn(_me, _sel, arg) {
      match arg {
        Some(o) => @Objc2Runtime.msg_send_bool_id(o, eq_sel, tag)
        None => false
      }
    })
    .on_i64(fn(_me, _sel) { 42L })

  let inst = need(@Objc2Runtime.class_new(cls, host), "instance")
  let got_label = need(
    @Objc2Runtime.msg_send_id_object(inst, label_sel, @Objc2Runtime.Other),
    "label",
  )
  assert_true(@Objc2Runtime.msg_send_bool_id(got_label, eq_sel, tag))

  let copy_sel = @Objc2Runtime.sel_register(b"copy")
  let copied = need(
    @Objc2Runtime.msg_send_id_object(inst, copy_sel, @Objc2Runtime.Copy),
    "copy",
  )
  assert_true(@Objc2Runtime.msg_send_bool_id(copied, eq_sel, tag))

  let sdesc = need(
    @Objc2Runtime.msg_send_id_object(inst, super_desc_sel, @Objc2Runtime.Other),
    "superDescription",
  )
  assert_true(@Objc2Runtime.nsstring_length(sdesc) > 0)

  let echoed = need(
    @Objc2Runtime.msg_send_id_id(inst, echo_sel, tag, @Objc2Runtime.Other),
    "echo",
  )
  assert_true(@Objc2Runtime.msg_send_bool_id(echoed, eq_sel, tag))
  match
    @Objc2Runtime.msg_send_id_id(
      inst,
      echo_sel,
      @Objc2Runtime.object_or_none(None),
      @Objc2Runtime.Other,
    ) {
    None => ()
    Some(_) => abort("expected None for nil echo")
  }

  @Objc2Runtime.msg_send_void_id(inst, notify_sel, tag)
  assert_eq(note_hits.val, 1)

  let two = @Objc2Runtime.nsstring_from_utf8(b"xy")
  @Objc2Runtime.msg_send_void_id_id(inst, pair_sel, tag, two)
  assert_eq(pair_len.val, 13)

  assert_true(@Objc2Runtime.msg_send_bool_id(inst, check_sel, tag))
  assert_false(
    @Objc2Runtime.msg_send_bool_id(
      inst,
      check_sel,
      @Objc2Runtime.object_or_none(None),
    ),
  )
  assert_eq(@Objc2Runtime.msg_send_i64(inst, count_sel), 42L)
}

///|
test "UTF-16 MoonBit String <-> NSString and CFString roundtrip with CJK, Emoji, and interior NUL" {
  let cases = [
    "", "hello, objc2", "你好，世界", "🚀🎉✨", "a\u{0000}b\u{0000}🚀",
  ]
  for s in cases {
    let ns = @Objc2Runtime.nsstring_from_string(s)
    assert_eq(@Objc2Runtime.nsstring_to_string(ns), s)
    let cf = need(@Objc2Runtime.cfstring_from_string(s), "cfstring")
    assert_eq(@Objc2Runtime.cfstring_to_string(cf.raw()), s)
    let cf2 = need(@Objc2Runtime.cfstring_from_string(s), "cfstring2")
    assert_true(cf == cf2)
    cf.release()
    assert_true(cf.is_released())
    // Second release is idempotent and will not double-free on GC
    cf.release()
    assert_true(cf.is_released())
  }
}

///|
test "Object Eq, Hash in Map, Show, and CFRetained::retain" {
  let a1 = @Objc2Runtime.nsstring_from_string("apple")
  let a2 = @Objc2Runtime.nsstring_from_string("apple")
  let b = @Objc2Runtime.nsstring_from_string("banana")
  assert_true(a1 == a2)
  assert_true(a1 != b)
  assert_eq(a1.to_string(), "apple")

  let map : Map[@Objc2Runtime.Object, Int32] = Map([])
  map.set(a1, 99)
  assert_eq(map.get(a2), Some(99))
  assert_eq(map.get(b), None)

  let cf1 = need(@Objc2Runtime.cfstring_from_string("shared"), "cf1")
  let cf2 = need(@Objc2Runtime.CFRetained::retain(cf1.raw()), "cf2")
  assert_true(cf1 == cf2)
  cf1.release()
  assert_eq(@Objc2Runtime.cfstring_to_string(cf2.raw()), "shared")
}

///|
test "block_as_object increments MoonBit handle RC without double-free" {
  let count = Ref(0)
  let b = need(
    @Objc2Runtime.block_void(fn() { count.val = count.val + 1 }),
    "block",
  )
  let mut i = 0
  while i < 16 {
    let obj = @Objc2Runtime.block_as_object(b)
    assert_true(obj.to_string().length() > 0)
    @Objc2Runtime.block_call_void(b)
    i = i + 1
  }
  assert_eq(count.val, 16)
}

///|
test "block_bool, block_i64, block_id_id_id, block_predicate, and block_id_bool invoke and pass arguments" {
  let bool_log : Array[Bool] = []
  let b_bool = need(
    @Objc2Runtime.block_bool(fn(v) { bool_log.push(v) }),
    "block_bool",
  )
  @Objc2Runtime.block_call_bool(b_bool, true)
  @Objc2Runtime.block_call_bool(b_bool, false)
  assert_eq(bool_log, [true, false])

  let i64_sum = Ref(0L)
  let b_i64 = need(
    @Objc2Runtime.block_i64(fn(v) { i64_sum.val = i64_sum.val + v }),
    "block_i64",
  )
  @Objc2Runtime.block_call_i64(b_i64, -42L)
  @Objc2Runtime.block_call_i64(b_i64, 0x1_0000_002AL)
  assert_eq(i64_sum.val, 0x1_0000_0000L)

  let data = @Objc2Runtime.nsstring_from_string("payload")
  let resp = @Objc2Runtime.nsstring_from_string("200 OK")
  let triple_summary = Ref("")
  let b_id3 = need(
    @Objc2Runtime.block_id_id_id(fn(a, b, c) {
      let sa = match a {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      let sb = match b {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      let sc = match c {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      triple_summary.val = "\{sa}|\{sb}|\{sc}"
    }),
    "block_id_id_id",
  )
  @Objc2Runtime.block_call_id_id_id(b_id3, Some(data), Some(resp), None)
  assert_eq(triple_summary.val, "payload|200 OK|nil")

  let b_pred = need(
    @Objc2Runtime.block_predicate(fn(opt) {
      match opt {
        Some(o) => @Objc2Runtime.nsstring_length(o) > 3
        None => false
      }
    }),
    "block_predicate",
  )
  let short_s = @Objc2Runtime.nsstring_from_string("hi")
  assert_true(@Objc2Runtime.block_call_predicate(b_pred, Some(data)))
  assert_false(@Objc2Runtime.block_call_predicate(b_pred, Some(short_s)))
  assert_false(@Objc2Runtime.block_call_predicate(b_pred, None))

  let id_bool_state = Ref("")
  let b_id_bool = need(
    @Objc2Runtime.block_id_bool(fn(opt, flag) {
      let label = match opt {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "none"
      }
      id_bool_state.val = "\{label}:\{flag}"
    }),
    "block_id_bool",
  )
  @Objc2Runtime.block_call_id_bool(b_id_bool, Some(data), true)
  assert_eq(id_bool_state.val, "payload:true")
  @Objc2Runtime.block_call_id_bool(b_id_bool, None, false)
  assert_eq(id_bool_state.val, "none:false")
}

///|
test "block_comparator sorts NSArray via sortedArrayUsingComparator: and block_id_id_stop enumerates NSDictionary" {
  let marr_cls = @Objc2Runtime.class_get(b"NSMutableArray")
  let marr = need(
    @Objc2Runtime.msg_send_id(
      marr_cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSMutableArray",
  )
  let add_sel = @Objc2Runtime.sel_register(b"addObject:")
  let s_pear = @Objc2Runtime.nsstring_from_string("pear")
  let s_a = @Objc2Runtime.nsstring_from_string("a")
  let s_banana = @Objc2Runtime.nsstring_from_string("banana")
  @Objc2Runtime.msg_send_void_id(marr, add_sel, s_pear)
  @Objc2Runtime.msg_send_void_id(marr, add_sel, s_a)
  @Objc2Runtime.msg_send_void_id(marr, add_sel, s_banana)

  let cmp = need(
    @Objc2Runtime.block_comparator(fn(lhs, rhs) {
      let la = match lhs {
        Some(o) => @Objc2Runtime.nsstring_length(o)
        None => 0
      }
      let lb = match rhs {
        Some(o) => @Objc2Runtime.nsstring_length(o)
        None => 0
      }
      if la < lb {
        -1L
      } else if la > lb {
        1L
      } else {
        0L
      }
    }),
    "block_comparator",
  )
  assert_eq(
    @Objc2Runtime.block_call_comparator(cmp, Some(s_a), Some(s_pear)),
    -1L,
  )
  assert_eq(
    @Objc2Runtime.block_call_comparator(cmp, Some(s_banana), Some(s_pear)),
    1L,
  )
  assert_eq(
    @Objc2Runtime.block_call_comparator(cmp, Some(s_pear), Some(s_pear)),
    0L,
  )

  let sorted = need(
    @Objc2Runtime.msg_send_id_id(
      marr,
      @Objc2Runtime.sel_register(b"sortedArrayUsingComparator:"),
      @Objc2Runtime.block_as_object(cmp),
      @Objc2Runtime.Other,
    ),
    "sortedArrayUsingComparator:",
  )
  let at_sel = @Objc2Runtime.sel_register(b"objectAtIndex:")
  let r0 = need(
    @Objc2Runtime.msg_send_id_u64(sorted, at_sel, 0L, @Objc2Runtime.Other),
    "sorted[0]",
  )
  let r1 = need(
    @Objc2Runtime.msg_send_id_u64(sorted, at_sel, 1L, @Objc2Runtime.Other),
    "sorted[1]",
  )
  let r2 = need(
    @Objc2Runtime.msg_send_id_u64(sorted, at_sel, 2L, @Objc2Runtime.Other),
    "sorted[2]",
  )
  assert_eq(@Objc2Runtime.nsstring_to_string(r0), "a")
  assert_eq(@Objc2Runtime.nsstring_to_string(r1), "pear")
  assert_eq(@Objc2Runtime.nsstring_to_string(r2), "banana")

  let mdict_cls = @Objc2Runtime.class_get(b"NSMutableDictionary")
  let mdict = need(
    @Objc2Runtime.msg_send_id(
      mdict_cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSMutableDictionary",
  )
  let set_sel = @Objc2Runtime.sel_register(b"setObject:forKey:")
  @Objc2Runtime.msg_send_void_id_id(
    mdict,
    set_sel,
    @Objc2Runtime.nsstring_from_string("v1"),
    @Objc2Runtime.nsstring_from_string("k1"),
  )
  @Objc2Runtime.msg_send_void_id_id(
    mdict,
    set_sel,
    @Objc2Runtime.nsstring_from_string("v2"),
    @Objc2Runtime.nsstring_from_string("k2"),
  )
  let visited = Ref(0)
  let stop_after_one = need(
    @Objc2Runtime.block_id_id_stop(fn(_k, _v) {
      visited.val = visited.val + 1
      true
    }),
    "block_id_id_stop",
  )
  @Objc2Runtime.msg_send_void_block(
    mdict,
    @Objc2Runtime.sel_register(b"enumerateKeysAndObjectsUsingBlock:"),
    stop_after_one,
  )
  assert_eq(visited.val, 1)
  assert_true(@Objc2Runtime.block_call_id_id_stop(stop_after_one, None, None))
}

///|
test "define_class 3-arg void IMP (v@:@@@) and CGRect / scalar delegate IMPs" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let cls = need(
    @Objc2Runtime.define_class(b"Obc2RuntimeMultiArgDelegate", nso),
    "define_class",
  )
  let triple_sel = @Objc2Runtime.sel_register(b"onTriple:second:third:")
  let select_sel = @Objc2Runtime.sel_register(b"onSelect:row:")
  let cell_row_sel = @Objc2Runtime.sel_register(b"onCell:column:row:")
  let progress_sel = @Objc2Runtime.sel_register(b"onProgress:fraction:")
  let draw_rect_sel = @Objc2Runtime.sel_register(b"drawRect:")
  let view_rect_sel = @Objc2Runtime.sel_register(b"view:didLayoutInRect:")
  let view_d4_sel = @Objc2Runtime.sel_register(b"view:didAnimateD4:")

  assert_true(@Objc2Runtime.class_add_method(cls, triple_sel, b"v@:@@@"))
  assert_true(@Objc2Runtime.class_add_method(cls, select_sel, b"v@:@q"))
  assert_true(@Objc2Runtime.class_add_method(cls, cell_row_sel, b"v@:@@q"))
  assert_true(@Objc2Runtime.class_add_method(cls, progress_sel, b"v@:@d"))
  assert_true(
    @Objc2Runtime.class_add_method(
      cls, draw_rect_sel, b"v@:{CGRect={CGPoint=dd}{CGSize=dd}}",
    ),
  )
  assert_true(
    @Objc2Runtime.class_add_method(
      cls, view_rect_sel, b"v@:@{CGRect={CGPoint=dd}{CGSize=dd}}",
    ),
  )
  assert_true(@Objc2Runtime.class_add_method(cls, view_d4_sel, b"v@:@dddd"))
  @Objc2Runtime.register_class_pair(cls)

  let triple_log = Ref("")
  let select_log = Ref("")
  let cell_row_log = Ref("")
  let progress_log = Ref("")
  let draw_rect_sum = Ref(0.0)
  let view_rect_log = Ref("")

  let host = @Objc2Runtime.ClassHost::empty()
    .on_void_id_id_id(fn(_me, _sel, a, b, c) {
      let sa = match a {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      let sb = match b {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      let sc = match c {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      triple_log.val = "\{sa},\{sb},\{sc}"
    })
    .on_void_id_i64(fn(_me, _sel, obj, row) {
      let s = match obj {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      select_log.val = "\{s}:\{row}"
    })
    .on_void_id_id_i64(fn(_me, _sel, a, b, row) {
      let sa = match a {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      let sb = match b {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      cell_row_log.val = "\{sa}/\{sb}#\{row}"
    })
    .on_void_id_f64(fn(_me, _sel, obj, frac) {
      let s = match obj {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      progress_log.val = "\{s}@\{frac}"
    })
    .on_void_d4(fn(_me, _sel, x, y, w, h) {
      draw_rect_sum.val = x * 1000.0 + y * 100.0 + w * 10.0 + h
    })
    .on_void_id_d4(fn(_me, _sel, obj, x, y, w, h) {
      let s = match obj {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      view_rect_log.val = "\{s}:\{x},\{y},\{w},\{h}"
    })

  let inst = need(@Objc2Runtime.class_new(cls, host), "instance")
  let s1 = @Objc2Runtime.nsstring_from_string("alpha")
  let s2 = @Objc2Runtime.nsstring_from_string("beta")
  let s3 = @Objc2Runtime.nsstring_from_string("gamma")

  @Objc2Runtime.msg_send_void_id_id_id(inst, triple_sel, s1, s2, s3)
  assert_eq(triple_log.val, "alpha,beta,gamma")
  @Objc2Runtime.msg_send_void_id_id_id(
    inst,
    triple_sel,
    s1,
    @Objc2Runtime.object_or_none(None),
    s3,
  )
  assert_eq(triple_log.val, "alpha,nil,gamma")

  @Objc2Runtime.msg_send_void_id_i64(inst, select_sel, s1, 7L)
  assert_eq(select_log.val, "alpha:7")

  @Objc2Runtime.msg_send_void_id_id_i64(inst, cell_row_sel, s1, s2, 19L)
  assert_eq(cell_row_log.val, "alpha/beta#19")

  @Objc2Runtime.msg_send_void_id_f64(inst, progress_sel, s2, 0.75)
  assert_eq(progress_log.val, "beta@0.75")

  @Objc2Runtime.msg_send_void_d4(inst, draw_rect_sel, 1.0, 2.0, 3.0, 4.0)
  assert_eq(draw_rect_sum.val, 1234.0)

  @Objc2Runtime.msg_send_void_id_d4(
    inst, view_rect_sel, s3, 10.0, 20.0, 30.0, 40.0,
  )
  assert_eq(view_rect_log.val, "gamma:10,20,30,40")

  @Objc2Runtime.msg_send_void_id_d4(inst, view_d4_sel, s1, 5.0, 6.0, 7.0, 8.0)
  assert_eq(view_rect_log.val, "alpha:5,6,7,8")
}

///|
test "define_class dataSource IMPs (@@:@q, @@:@@q, @@:@@, B@:@@)" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let cls = need(
    @Objc2Runtime.define_class(b"Obc2RuntimeDataSourceDelegate", nso),
    "define_class",
  )
  let row_item_sel = @Objc2Runtime.sel_register(b"itemForSource:row:")
  let col_row_sel = @Objc2Runtime.sel_register(
    b"tableView:objectValueForTableColumn:row:",
  )
  let pair_id_sel = @Objc2Runtime.sel_register(b"combineFirst:withSecond:")
  let check_pair_sel = @Objc2Runtime.sel_register(b"source:acceptsItem:")

  assert_true(@Objc2Runtime.class_add_method(cls, row_item_sel, b"@@:@q"))
  assert_true(@Objc2Runtime.class_add_method(cls, col_row_sel, b"@@:@@q"))
  assert_true(@Objc2Runtime.class_add_method(cls, pair_id_sel, b"@@:@@"))
  assert_true(@Objc2Runtime.class_add_method(cls, check_pair_sel, b"B@:@@"))
  @Objc2Runtime.register_class_pair(cls)

  let host = @Objc2Runtime.ClassHost::empty()
    .on_id_id_i64(fn(_me, _sel, src, row) {
      if row < 0L {
        None
      } else {
        let name = match src {
          Some(o) => @Objc2Runtime.nsstring_to_string(o)
          None => "none"
        }
        Some(@Objc2Runtime.nsstring_from_string("\{name}[\{row}]"))
      }
    })
    .on_id_id_id_i64(fn(_me, _sel, tv, col, row) {
      let stv = match tv {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      let scol = match col {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      Some(@Objc2Runtime.nsstring_from_string("\{stv}.\{scol}@\{row}"))
    })
    .on_id_id_id(fn(_me, _sel, a, b) {
      let sa = match a {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      let sb = match b {
        Some(o) => @Objc2Runtime.nsstring_to_string(o)
        None => "nil"
      }
      Some(@Objc2Runtime.nsstring_from_string("\{sa}+\{sb}"))
    })
    .on_bool_id_id(fn(_me, _sel, a, b) {
      match (a, b) {
        (Some(oa), Some(ob)) => oa == ob
        _ => false
      }
    })

  let inst = need(@Objc2Runtime.class_new(cls, host), "instance")
  let src = @Objc2Runtime.nsstring_from_string("rows")
  let col = @Objc2Runtime.nsstring_from_string("title")

  let got3 = need(
    @Objc2Runtime.msg_send_id_id_i64(
      inst,
      row_item_sel,
      src,
      3L,
      @Objc2Runtime.Other,
    ),
    "itemForSource:row: 3",
  )
  assert_eq(@Objc2Runtime.nsstring_to_string(got3), "rows[3]")

  match
    @Objc2Runtime.msg_send_id_id_i64(
      inst,
      row_item_sel,
      src,
      -1L,
      @Objc2Runtime.Other,
    ) {
    None => ()
    Some(_) => abort("expected None for negative row")
  }

  let cell_val = need(
    @Objc2Runtime.msg_send_id_id_id_i64(
      inst,
      col_row_sel,
      src,
      col,
      12L,
      @Objc2Runtime.Other,
    ),
    "tableView:objectValueForTableColumn:row:",
  )
  assert_eq(@Objc2Runtime.nsstring_to_string(cell_val), "rows.title@12")

  let combined = need(
    @Objc2Runtime.msg_send_id_id_id(
      inst,
      pair_id_sel,
      src,
      col,
      @Objc2Runtime.Other,
    ),
    "combineFirst:withSecond:",
  )
  assert_eq(@Objc2Runtime.nsstring_to_string(combined), "rows+title")

  assert_true(@Objc2Runtime.msg_send_bool_id_id(inst, check_pair_sel, src, src))
  assert_false(
    @Objc2Runtime.msg_send_bool_id_id(inst, check_pair_sel, src, col),
  )
}

///|
test "block_main_void and block_main_id hop background NSOperationQueue callbacks onto main thread" {
  assert_true(@Objc2Runtime.is_main_thread())
  let q_cls = @Objc2Runtime.class_get(b"NSOperationQueue")
  let q = need(
    @Objc2Runtime.msg_send_id(
      q_cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSOperationQueue",
  )
  let add_sel = @Objc2Runtime.sel_register(b"addOperationWithBlock:")
  let ran_on_main = Ref(false)
  let got_text = Ref("")
  let id_cb = need(
    @Objc2Runtime.block_main_id(fn(opt) {
      ran_on_main.val = @Objc2Runtime.is_main_thread()
      match opt {
        Some(o) => got_text.val = @Objc2Runtime.nsstring_to_string(o)
        None => got_text.val = "nil"
      }
    }),
    "block_main_id",
  )
  let payload = @Objc2Runtime.nsstring_from_string("from-worker-thread")
  // Invoke `id_cb` from a background NSOperationQueue worker thread:
  let worker_block = need(
    @Objc2Runtime.block_void(fn() {
      @Objc2Runtime.block_call_id(id_cb, Some(payload))
    }),
    "worker_block",
  )
  @Objc2Runtime.msg_send_void_block(q, add_sel, worker_block)
  let mut spins = 0
  while got_text.val == "" && spins < 500 {
    @Objc2Runtime.pump_main_run_loop_ms(5)
    spins = spins + 1
  }
  assert_eq(got_text.val, "from-worker-thread")
  assert_true(ran_on_main.val)
}

///|
test "AsyncBox + run_async suspends across background NSOperationQueue, all_async, and with_timeout_ms cancellation" {
  @Objc2Runtime.run_async(() => {
    let q_cls = @Objc2Runtime.class_get(b"NSOperationQueue")
    let q = need(
      @Objc2Runtime.msg_send_id(
        q_cls,
        @Objc2Runtime.sel_register(b"new"),
        @Objc2Runtime.New,
      ),
      "NSOperationQueue",
    )
    let add_sel = @Objc2Runtime.sel_register(b"addOperationWithBlock:")

    // 1. Concurrent background operations via AsyncBox + all_async
    let tasks : Array[async () -> Int32] = []
    let mut k = 0
    while k < 8 {
      let idx = k
      tasks.push(() => {
        let box = @Objc2Runtime.AsyncBox::new()
        let cb = box.block_void()
        @Objc2Runtime.msg_send_void_block(q, add_sel, cb)
        box.wait_void()
        idx * 10
      })
      k = k + 1
    }
    let results = @Objc2Runtime.all_async(tasks[:])
    assert_eq(results, [0, 10, 20, 30, 40, 50, 60, 70])

    // 2. Timeout cancellation disarms wakeup pipe cleanly before delayed completion fires
    let slow_box = @Objc2Runtime.AsyncBox::new()
    let timed = @Objc2Runtime.with_timeout_ms(15, () => {
      slow_box.wait_void()
      42
    })
    assert_eq(timed, None)
    // Complete the box AFTER timeout disarmed and closed the pipe: must not write to stale fd!
    @Objc2Runtime.block_call_void(slow_box.block_void())
    assert_true(slow_box.is_ready())

    // 3. Offloading a synchronous NSError ** selector onto GCD background worker queue
    let fm_cls = @Objc2Runtime.class_get(b"NSFileManager")
    let fm = need(
      @Objc2Runtime.msg_send_id(
        fm_cls,
        @Objc2Runtime.sel_register(b"defaultManager"),
        @Objc2Runtime.Other,
      ),
      "NSFileManager",
    )
    let bad_path = @Objc2Runtime.nsstring_from_string(
      "/nonexistent_objc2_bg_remove_path_999999",
    )
    try
      @Objc2Runtime.dispatch_bg_bool_id_error_async(
        fm,
        @Objc2Runtime.sel_register(b"removeItemAtPath:error:"),
        bad_path,
      )
    catch {
      @Objc2Runtime.Failed(_) as err => {
        assert_eq(err.domain(), "NSCocoaErrorDomain")
        assert_true(err.code() != 0L)
        // Show names the reason: "NSCocoaErrorDomain(4): …".
        assert_true(err.to_string().has_prefix("NSCocoaErrorDomain("))
      }
      e => fail("expected CocoaError::Failed, got \{e}")
    } noraise {
      _ => fail("expected an NSError on missing file removal")
    }
  })
}

///|
test "run_async_with_runloop drives CFRunLoopDriver while awaiting background AsyncBox and block_main_void" {
  let main_hop_count = Ref(0)
  @Objc2Runtime.run_async_with_runloop(() => {
    let q_cls = @Objc2Runtime.class_get(b"NSOperationQueue")
    let q = need(
      @Objc2Runtime.msg_send_id(
        q_cls,
        @Objc2Runtime.sel_register(b"new"),
        @Objc2Runtime.New,
      ),
      "NSOperationQueue",
    )
    let add_sel = @Objc2Runtime.sel_register(b"addOperationWithBlock:")
    let hop = need(
      @Objc2Runtime.block_main_void(fn() {
        if @Objc2Runtime.is_main_thread() {
          main_hop_count.val = main_hop_count.val + 1
        }
      }),
      "hop",
    )
    @Objc2Runtime.msg_send_void_block(q, add_sel, hop)
    let box = @Objc2Runtime.AsyncBox::new()
    @Objc2Runtime.msg_send_void_block(q, add_sel, box.block_void())
    box.wait_void()
    let mut tries = 0
    while main_hop_count.val == 0 && tries < 50 {
      @Objc2Runtime.sleep_ms(5)
      tries = tries + 1
    }
  })
  assert_eq(main_hop_count.val, 1)
}

///|
test "MainThreadMarker and AsyncStream stream multi-event background notifications and close cleanly" {
  // 1. MainThreadMarker::obtain() is Some on main thread and None on background NSOperationQueue
  assert_true(@Objc2Runtime.MainThreadMarker::obtain() is Some(_))
  ignore(@Objc2Runtime.MainThreadMarker::assert_main())
  let q_cls = @Objc2Runtime.class_get(b"NSOperationQueue")
  let q = need(
    @Objc2Runtime.msg_send_id(
      q_cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSOperationQueue",
  )
  let add_sel = @Objc2Runtime.sel_register(b"addOperationWithBlock:")
  let bg_saw_none = Ref(false)
  let check_bg = need(
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() {
        bg_saw_none.val = @Objc2Runtime.MainThreadMarker::obtain() is None
      })
    }),
    "check_bg",
  )
  @Objc2Runtime.msg_send_void_block(q, add_sel, check_bg)
  @Objc2Runtime.msg_send_void(
    q,
    @Objc2Runtime.sel_register(b"waitUntilAllOperationsAreFinished"),
  )
  assert_true(bg_saw_none.val)

  // 2. AsyncStream receives ordered burst of objects from background thread and terminates on close()
  @Objc2Runtime.run_async(() => {
    let v = @Objc2Runtime.MainThreadMarker::run_on_main_async(_mtm => {
      assert_true(@Objc2Runtime.is_main_thread())
      777
    })
    assert_eq(v, 777)

    let stream = @Objc2Runtime.AsyncStream::new()
    let push_cb = stream.block_id()
    let s1 = @Objc2Runtime.nsstring_from_string("ev-1")
    let s2 = @Objc2Runtime.nsstring_from_string("ev-2")
    let s3 = @Objc2Runtime.nsstring_from_string("ev-3")
    let producer = need(
      @Objc2Runtime.with_any_thread_block(fn() {
        @Objc2Runtime.block_void(fn() {
          @Objc2Runtime.block_call_id(push_cb, Some(s1))
          @Objc2Runtime.block_call_id(push_cb, Some(s2))
          @Objc2Runtime.block_call_id(push_cb, Some(s3))
          stream.close()
        })
      }),
      "producer",
    )
    @Objc2Runtime.msg_send_void_block(q, add_sel, producer)

    let received : Array[String] = []
    while stream.next_id() is Some(item) {
      match item {
        Some(obj) => received.push(@Objc2Runtime.nsstring_to_string(obj))
        None => received.push("nil")
      }
    }
    assert_eq(received, ["ev-1", "ev-2", "ev-3"])
    assert_true(stream.is_closed())
  })
}

///|
type TestStyleTag = Int64

///|
test "Bitflags[T] typed bitmask operations and concurrent background block_void serialization" {
  let empty : @Objc2Runtime.Bitflags[TestStyleTag] = @Objc2Runtime.Bitflags::empty()
  assert_true(empty.is_empty())
  let f1 : @Objc2Runtime.Bitflags[TestStyleTag] = @Objc2Runtime.Bitflags::new(
    1L,
  )
  let f2 : @Objc2Runtime.Bitflags[TestStyleTag] = @Objc2Runtime.Bitflags::new(
    2L,
  )
  let f4 : @Objc2Runtime.Bitflags[TestStyleTag] = @Objc2Runtime.Bitflags::new(
    4L,
  )
  let combined = f1 | f2 | f4
  assert_eq(combined.bits(), 7L)
  assert_true(combined.contains(f1 | f2))
  assert_true(combined.contains_bits(4L))
  assert_true(combined.intersects(f2))
  let diff = combined - f2
  assert_eq(diff.bits(), 5L)
  assert_true(!diff.contains(f2))
  assert_eq((diff ^ f1).bits(), 4L)
  let arr_flags : @Objc2Runtime.Bitflags[TestStyleTag] = @Objc2Runtime.Bitflags::from_array([
      1L, 8L, 16L,
    ],
  )
  assert_eq(arr_flags.bits(), 25L)

  // Concurrent background NSOperationQueue workers invoking a shared block_void closure
  let q_cls = @Objc2Runtime.class_get(b"NSOperationQueue")
  let q = need(
    @Objc2Runtime.msg_send_id(
      q_cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSOperationQueue",
  )
  let add_sel = @Objc2Runtime.sel_register(b"addOperationWithBlock:")
  let count = Ref(0)
  let b = need(
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() { count.val = count.val + 1 })
    }),
    "bg_shared_block",
  )
  for _ in 0..<16 {
    @Objc2Runtime.msg_send_void_block(q, add_sel, b)
  }
  @Objc2Runtime.msg_send_void(
    q,
    @Objc2Runtime.sel_register(b"waitUntilAllOperationsAreFinished"),
  )
  assert_eq(count.val, 16)
}

///|
test "MoonBit lock: background block_void closures and main-thread MoonBit share an Array" {
  // Without the MoonBit lock, worker closures pushing into `log` race the
  // main thread's pushes (non-atomic RC, Array growth) and lose updates or
  // crash. With it, main runs MoonBit only between ObjC sends.
  let q = need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSOperationQueue"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSOperationQueue",
  )
  let add_sel = @Objc2Runtime.sel_register(b"addOperationWithBlock:")
  let count_sel = @Objc2Runtime.sel_register(b"operationCount")
  let log : Array[Int32] = []
  let workers = 400
  for i in 0..<workers {
    let b = need(
      @Objc2Runtime.with_any_thread_block(fn() {
        @Objc2Runtime.block_void(fn() {
          let tmp = Array::make(16, i)
          log.push(tmp[0] + 1)
        })
      }),
      "worker",
    )
    @Objc2Runtime.msg_send_void_block(q, add_sel, b)
  }
  let mut main_pushes = 0
  while @Objc2Runtime.msg_send_i64(q, count_sel) > 0L {
    let tmp = Array::make(16, 0)
    log.push(-1 - tmp[0])
    main_pushes = main_pushes + 1
  }
  @Objc2Runtime.msg_send_void(
    q,
    @Objc2Runtime.sel_register(b"waitUntilAllOperationsAreFinished"),
  )
  assert_eq(log.length(), workers + main_pushes)
  let mut seen = 0
  for x in log {
    if x > 0 {
      seen = seen + 1
    }
  }
  assert_eq(seen, workers)
}

///|
fn rt_exc_text(exc : @Objc2Runtime.Exception) -> String {
  let sb = StringBuilder()
  for b in @Objc2Runtime.exception_message(exc) {
    sb.write_char(b.to_int().unsafe_to_char())
  }
  sb.to_string()
}

///|
test "fast_enumerate NSArray in order; try_next detects mutation and exceptions" {
  let marr = need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSMutableArray"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSMutableArray",
  )
  let add_sel = @Objc2Runtime.sel_register(b"addObject:")
  let words = ["a", "bb", "ccc"]
  for w in words {
    @Objc2Runtime.msg_send_void_id(
      marr,
      add_sel,
      @Objc2Runtime.nsstring_from_string(w),
    )
  }
  let lens = @Objc2Runtime.fast_enumerate(marr)
    .map(fn(o) { @Objc2Runtime.nsstring_length(o) })
    .collect()
  assert_eq(lens, [1, 2, 3])

  // 40 items crosses the 16-slot buffer boundary when the collection uses it.
  let many = need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSMutableSet"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSMutableSet",
  )
  for i in 0..<40 {
    @Objc2Runtime.msg_send_void_id(
      many,
      add_sel,
      @Objc2Runtime.nsstring_from_string("item\{i}"),
    )
  }
  assert_eq(@Objc2Runtime.fast_enumerate(many).count(), 40)

  let e = @Objc2Runtime.FastEnumerator::new(marr)
  let first = need(e.try_next(), "first")
  @Objc2Runtime.msg_send_void_id(
    marr,
    @Objc2Runtime.sel_register(b"removeObject:"),
    first,
  )
  let mutated = Ok(e.try_next()) catch { err => Err(err) }
  assert_true(mutated is Err(@Objc2Runtime.MutationDetected))

  // A plain NSObject does not conform: the send throws inside @try.
  let plain = need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSObject"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSObject",
  )
  let raised = Ok(@Objc2Runtime.FastEnumerator::new(plain).try_next()) catch {
    err => Err(err)
  }
  match raised {
    Err(@Objc2Runtime.Raised(exc)) =>
      assert_true(rt_exc_text(exc).contains("countByEnumeratingWithState"))
    _ => fail("expected Raised")
  }
}

///|
test "define_root_class: stock IMPs on a class without NSObject" {
  let cls = need(
    @Objc2Runtime.define_root_class(b"Objc2RuntimeRootProbe"),
    "root class",
  )
  let add = fn(name : Bytes, imp : @Objc2Runtime.RootImp) raise {
    assert_true(
      @Objc2Runtime.root_class_add_method(
        cls,
        @Objc2Runtime.sel_register(name),
        imp,
      ),
    )
  }
  add(b"new", ClassNew)
  add(b"doesNotRecognizeSelector:", DoesNotRecognizeSelector)
  add(b"forwardInvocation:", ForwardInvocation)
  add(b"release", ReleaseDisposes)
  add(b"hash", IdentityHash)
  add(b"isEqual:", IdentityIsEqual)
  @Objc2Runtime.register_class_pair(cls)
  // Name is taken now.
  assert_true(@Objc2Runtime.define_root_class(b"Objc2RuntimeRootProbe") is None)

  let a = need(@Objc2Runtime.class_create_instance(cls), "a")
  let b = need(
    @Objc2Runtime.msg_send_id(
      cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "+new",
  )
  let hash_sel = @Objc2Runtime.sel_register(b"hash")
  assert_true(@Objc2Runtime.msg_send_i64(a, hash_sel) != 0L)
  assert_true(
    @Objc2Runtime.msg_send_i64(a, hash_sel) !=
    @Objc2Runtime.msg_send_i64(b, hash_sel),
  )
  let eq_sel = @Objc2Runtime.sel_register(b"isEqual:")
  assert_true(@Objc2Runtime.msg_send_bool_id(a, eq_sel, a))
  assert_false(@Objc2Runtime.msg_send_bool_id(a, eq_sel, b))
  let exc = need(
    @Objc2Runtime.try_msg_send_void(
      a,
      @Objc2Runtime.sel_register(b"objc2Missing"),
    ),
    "unrecognized selector throws",
  )
  let text = rt_exc_text(exc)
  assert_true(
    text.contains("does not recognize: -[Objc2RuntimeRootProbe objc2Missing]"),
    msg=text,
  )
}

///|
test "runtime Blocks carry extended type signatures" {
  let v = need(@Objc2Runtime.block_void(fn() {  }), "block_void")
  inspect(@Objc2Runtime.block_signature(v), content="b\"v8@?0\"")
  assert_eq(@Objc2Runtime.block_signature_nargs(v), 1)
  let i = need(@Objc2Runtime.block_id(fn(_x) {  }), "block_id")
  inspect(@Objc2Runtime.block_signature(i), content="b\"v16@?0@8\"")
  let be = need(@Objc2Runtime.block_bool_id(fn(_b, _e) {  }), "block_bool_id")
  assert_eq(@Objc2Runtime.block_signature_nargs(be), 3)
  let st = need(
    @Objc2Runtime.block_id_idx_stop(fn(_x, _i) { false }),
    "block_id_idx_stop",
  )
  assert_eq(@Objc2Runtime.block_signature_nargs(st), 4)
  let cmp = need(
    @Objc2Runtime.block_comparator(fn(_a, _b) { 0L }),
    "comparator",
  )
  inspect(@Objc2Runtime.block_signature(cmp), content="b\"q24@?0@8@16\"")
  let m = need(@Objc2Runtime.block_main_id_id(fn(_a, _b) {  }), "main")
  assert_eq(@Objc2Runtime.block_signature_nargs(m), 3)
  // AsyncBox completion Blocks (the XPC reply case).
  let box = @Objc2Runtime.AsyncBox::new()
  inspect(
    @Objc2Runtime.block_signature(box.block_id_error()),
    content="b\"v24@?0@8@16\"",
  )
  assert_eq(@Objc2Runtime.block_signature_nargs(box.block_id_id_error()), 4)
  assert_eq(@Objc2Runtime.block_signature_nargs(box.block_av_cgimage()), 6)
  let s = need(@Objc2Runtime.block_f64_ret_id(fn(_d) { None }), "f64_ret_id")
  inspect(@Objc2Runtime.block_signature(s), content="b\"@16@?0d8\"")
  let u = need(@Objc2Runtime.block_u32(fn(_v) {  }), "u32")
  inspect(@Objc2Runtime.block_signature(u), content="b\"v12@?0I8\"")
}

///|
test "value-returning and exact-width Blocks round-trip" {
  let got_u : Ref[UInt32] = { val: 0, }
  let u = need(@Objc2Runtime.block_u32(fn(v) { got_u.val = v }), "u32")
  @Objc2Runtime.block_call_u32(u, 0xFFFF_FFFEU)
  assert_eq(got_u.val, 0xFFFF_FFFEU)
  let got_i : Ref[Int32] = { val: 0, }
  let i = need(@Objc2Runtime.block_i32(fn(v) { got_i.val = v }), "i32")
  @Objc2Runtime.block_call_i32(i, -7)
  assert_eq(got_i.val, -7)
  let got_d : Ref[Double] = { val: 0.0, }
  let d = need(@Objc2Runtime.block_f64(fn(v) { got_d.val = v }), "f64")
  @Objc2Runtime.block_call_f64(d, 2.5)
  assert_eq(got_d.val, 2.5)
  // NSString *(^)(double)
  let desc = need(
    @Objc2Runtime.block_f64_ret_id(fn(v) {
      Some(
        @Objc2Runtime.nsstring_from_utf8(
          if v > 1.0 {
            b"big"
          } else {
            b"small"
          },
        ),
      )
    }),
    "f64_ret_id",
  )
  let big = need(@Objc2Runtime.block_call_f64_ret_id(desc, 3.0), "big")
  assert_eq(@Objc2Runtime.nsstring_length(big), 3)
  let small = need(@Objc2Runtime.block_call_f64_ret_id(desc, 0.5), "small")
  assert_eq(@Objc2Runtime.nsstring_length(small), 5)
  let nil_ret = need(@Objc2Runtime.block_ret_id(fn() { None }), "ret_id")
  assert_true(@Objc2Runtime.block_call_ret_id(nil_ret) is None)
  let echo = need(@Objc2Runtime.block_id_ret_id(fn(x) { x }), "id_ret_id")
  let s = @Objc2Runtime.nsstring_from_utf8(b"echo")
  let back = need(@Objc2Runtime.block_call_id_ret_id(echo, Some(s)), "echo")
  assert_eq(@Objc2Runtime.nsstring_length(back), 4)
  let num = need(
    @Objc2Runtime.block_i64_ret_id(fn(n) {
      Some(@Objc2Runtime.nsstring_from_utf8(Bytes::make(n.to_int(), b'x')))
    }),
    "i64_ret_id",
  )
  let xs = need(@Objc2Runtime.block_call_i64_ret_id(num, 6L), "xs")
  assert_eq(@Objc2Runtime.nsstring_length(xs), 6)
  let t = need(@Objc2Runtime.block_ret_bool(fn() { true }), "ret_bool")
  assert_true(@Objc2Runtime.block_call_ret_bool(t))
  let q = need(@Objc2Runtime.block_ret_i64(fn() { -42L }), "ret_i64")
  assert_eq(@Objc2Runtime.block_call_ret_i64(q), -42L)
  let len = need(
    @Objc2Runtime.block_id_ret_i64(fn(x) {
      match x {
        Some(o) => @Objc2Runtime.nsstring_length(o).to_int64()
        None => -1L
      }
    }),
    "id_ret_i64",
  )
  assert_eq(@Objc2Runtime.block_call_id_ret_i64(len, Some(s)), 4L)
  assert_eq(@Objc2Runtime.block_call_id_ret_i64(len, None), -1L)
  let pi = need(@Objc2Runtime.block_ret_f64(fn() { 3.25 }), "ret_f64")
  assert_eq(@Objc2Runtime.block_call_ret_f64(pi), 3.25)
  let half = need(
    @Objc2Runtime.block_f64_ret_f64(fn(v) { v / 2.0 }),
    "f64_ret_f64",
  )
  assert_eq(@Objc2Runtime.block_call_f64_ret_f64(half, 9.0), 4.5)
  let idd = need(@Objc2Runtime.block_id_ret_f64(fn(_x) { 1.5 }), "id_ret_f64")
  assert_eq(@Objc2Runtime.block_call_id_ret_f64(idd, None), 1.5)
  let got_pair : Ref[Double] = { val: 0.0, }
  let pair = need(
    @Objc2Runtime.block_id_f64(fn(x, v) { if x is Some(_) { got_pair.val = v } }),
    "id_f64",
  )
  @Objc2Runtime.block_call_id_f64(pair, Some(s), 7.0)
  assert_eq(got_pair.val, 7.0)
}

///|
test "NSError ** convention: return value decides, error only on failure" {
  let err = need(
    @Objc2Runtime.msg_send_id_id_i64_id_class(
      @Objc2Runtime.class_get(b"NSError"),
      @Objc2Runtime.sel_register(b"errorWithDomain:code:userInfo:"),
      @Objc2Runtime.nsstring_from_utf8(b"objc2.test"),
      0L,
      @Objc2Runtime.object_or_none(None),
      @Objc2Runtime.Other,
    ),
    "NSError",
  )
  // Success that also wrote the slot (SFAuthorization obtainWithRight:...).
  @Objc2Runtime.stash_nserror_failed(Some(err), false)
  assert_true(@Objc2Runtime.take_nserror() is None)
  @Objc2Runtime.stash_nserror_failed(Some(err), true)
  assert_true(@Objc2Runtime.take_nserror() is Some(_))
  // Failure without an error still reports Err.
  @Objc2Runtime.stash_nserror_failed(None, true)
  assert_true(@Objc2Runtime.take_nserror() is Some(_))
  // Real BOOL + NSError ** failure: writing into a missing directory.
  let path = @Objc2Runtime.nsstring_from_utf8(b"/no/such/dir/objc2.txt")
  let ok = @Objc2Runtime.msg_send_bool_id_bool_i64_error(
    @Objc2Runtime.nsstring_from_utf8(b"x"),
    @Objc2Runtime.sel_register(b"writeToFile:atomically:encoding:error:"),
    path,
    true,
    4L,
  )
  assert_false(ok)
  assert_true(@Objc2Runtime.take_nserror() is Some(_))
  // Exception inside a BOOL ... error: trampoline is a failure too.
  let thrown = @Objc2Runtime.msg_send_bool_id_error(
    @Objc2Runtime.nsstring_from_utf8(b"x"),
    @Objc2Runtime.sel_register(b"objc2NoSuchMethod:error:"),
    path,
  )
  assert_false(thrown)
  assert_true(@Objc2Runtime.take_nserror() is Some(_))
  assert_true(@Objc2Runtime.take_exception() is Some(_))
}

///|
test "async send that throws raises CocoaError::Thrown instead of hanging" {
  let raised : Ref[Bool] = { val: false, }
  @Objc2Runtime.run_async(() => {
    let box = @Objc2Runtime.AsyncBox::new()
    // The completion-taking send raises (unrecognized selector), so the
    // Block is never scheduled; the generated *_async shape must not wait.
    try {
      @Objc2Runtime.msg_send_void_id(
        @Objc2Runtime.nsstring_from_utf8(b"x"),
        @Objc2Runtime.sel_register(b"objc2NoSuchCompletion:"),
        @Objc2Runtime.block_as_object(box.block_id_error()),
      )
      box.raise_if_thrown()
      ignore(box.wait_id_error())
    } catch {
      @Objc2Runtime.Thrown(_) as e => {
        assert_eq(e.domain(), "NSInvalidArgumentException")
        raised.val = true
      }
      _ => ()
    }
  })
  assert_true(raised.val)
}

///|
test "cstring: UTF-8 with NUL terminator" {
  inspect(@Objc2Runtime.cstring("ab") == b"ab\x00", content="true")
  inspect(@Objc2Runtime.cstring("é") == b"\xc3\xa9\x00", content="true")
  inspect(@Objc2Runtime.cstring("€😀").length(), content="8")
  inspect(@Objc2Runtime.cstring("") == b"\x00", content="true")
}

///|
test "block_u64 passes NSUInteger values unsigned" {
  let got : Ref[UInt64] = Ref(0UL)
  let b = @Objc2Runtime.block_u64(fn(v) { got.val = v }).unwrap()
  // Same ABI as `block_i64`: an all-ones NSUInteger arrives as UInt64::MAX.
  @Objc2Runtime.block_call_i64(b, -1L)
  assert_eq(got.val, 0xFFFFFFFFFFFFFFFFUL)
}

///|
test "Methods dispatches two void_id selectors without a hand-written switch" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let cls = need(
    @Objc2Runtime.define_class(b"Obc2MethodsDispatch", nso),
    "class",
  )
  let speed = Ref(0)
  let ticks = Ref(0)
  let methods = @Objc2Runtime.Methods::new()
    .add_void_id("speedChanged:", fn(_me, _sender) { speed.val = speed.val + 1 })
    .add_void_id("tick:", fn(_me, _sender) { ticks.val = ticks.val + 1 })
    .add_i64_id("numberOfRowsInTableView:", fn(_me, _table) { 5L })
  assert_true(methods.install(cls))
  @Objc2Runtime.register_class_pair(cls)
  let obj = need(@Objc2Runtime.class_new(cls, methods.host()), "instance")
  @Objc2Runtime.msg_send_void_id(
    obj,
    @Objc2Runtime.sel_register(b"tick:"),
    @Objc2Runtime.object_or_none(None),
  )
  @Objc2Runtime.msg_send_void_id(
    obj,
    @Objc2Runtime.sel_register(b"speedChanged:"),
    @Objc2Runtime.object_or_none(None),
  )
  assert_eq(ticks.val, 1)
  assert_eq(speed.val, 1)
  assert_eq(
    @Objc2Runtime.msg_send_i64_id(
      obj,
      @Objc2Runtime.sel_register(b"numberOfRowsInTableView:"),
      obj,
    ),
    5L,
  )
}

///|
test "define_class accepts a CGSize argument the way MTKViewDelegate does" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let cls = need(@Objc2Runtime.define_class(b"Obc2SizeDelegate", nso), "class")
  let got_w = Ref(0.0)
  let got_h = Ref(0.0)
  let methods = @Objc2Runtime.Methods::new().add_void_id_size(
    "mtkView:drawableSizeWillChange:",
    fn(_me, _view, w, h) {
      got_w.val = w
      got_h.val = h
    },
  )
  assert_true(methods.install(cls))
  @Objc2Runtime.register_class_pair(cls)
  let obj = need(@Objc2Runtime.class_new(cls, methods.host()), "instance")
  @Objc2Runtime.msg_send_void_id_d2(
    obj,
    @Objc2Runtime.sel_register(b"mtkView:drawableSizeWillChange:"),
    obj,
    12.0,
    34.0,
  )
  assert_eq(got_w.val, 12.0)
  assert_eq(got_h.val, 34.0)
  assert_true(
    @Objc2Runtime.class_add_method(
      cls,
      @Objc2Runtime.sel_register(b"view:size:"),
      b"v@:@{CGSize=dd}",
    ),
  )
}

///|
test "kCFRunLoopCommonModes is not the identifier NSRunLoopCommonModes" {
  let common = need(
    @Objc2Runtime.cfstring_symbol("kCFRunLoopCommonModes"),
    "common",
  )
  assert_eq(@Objc2Runtime.nsstring_to_string(common), "kCFRunLoopCommonModes")
  let wrong = @Objc2Runtime.nsstring_from_string("NSRunLoopCommonModes")
  assert_false(@Objc2Runtime.object_is_equal(common, wrong))
}

///|
test "target_os agrees with the platform's classes" {
  // `NSAppleScript` is a macOS-only Foundation class.
  let mac_only = @Objc2Runtime.Class::lookup(b"NSAppleScript") is Some(_)
  match @Objc2Runtime.target_os() {
    MacOS => {
      assert_true(mac_only)
      assert_false(@Objc2Runtime.target_simulator())
    }
    IOS | TvOS | WatchOS | VisionOS => assert_false(mac_only)
    MacCatalyst => assert_false(@Objc2Runtime.target_simulator())
  }
}

///|
test "all_async and any_async respect max_concurrent" {
  @Objc2Runtime.run_async(() => {
    let active = Ref(0)
    let max_seen = Ref(0)
    let tasks : Array[async () -> Int32] = Array::makei(8, fn(i) {
      async fn() {
        active.val = active.val + 1
        if active.val > max_seen.val {
          max_seen.val = active.val
        }
        defer {
          active.val = active.val - 1
        }
        @Objc2Runtime.sleep_ms(5)
        i * 3
      }
    })
    let all_res = @Objc2Runtime.all_async(tasks[:], max_concurrent=2)
    assert_eq(all_res, [0, 3, 6, 9, 12, 15, 18, 21])
    assert_true(max_seen.val >= 1 && max_seen.val <= 2)

    active.val = 0
    max_seen.val = 0
    let any_tasks : Array[async () -> String] = Array::makei(6, fn(i) {
      async fn() {
        active.val = active.val + 1
        if active.val > max_seen.val {
          max_seen.val = active.val
        }
        defer {
          active.val = active.val - 1
        }
        if i < 2 {
          @Objc2Runtime.sleep_ms(5)
          fail("skip")
        }
        @Objc2Runtime.sleep_ms(if i == 3 { 1 } else { 30 })
        "ok-\{i}"
      }
    })
    let first = @Objc2Runtime.any_async(
      any_tasks[:],
      max_concurrent=2,
      allow_failure=true,
    )
    assert_eq(first, "ok-3")
    assert_true(max_seen.val >= 1 && max_seen.val <= 2)
  })
}

///|
test "CocoaError: failure_reason, recovery_suggestion, help_anchor, user_info, user_info_string, underlying_error" {
  let dict_cls = @Objc2Runtime.class_get(b"NSMutableDictionary")
  let dict = need(
    @Objc2Runtime.msg_send_id(
      dict_cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "NSMutableDictionary",
  )
  let set_sel = @Objc2Runtime.sel_register(b"setObject:forKey:")
  let err_cls = @Objc2Runtime.class_get(b"NSError")
  let err_sel = @Objc2Runtime.sel_register(b"errorWithDomain:code:userInfo:")
  let underlying = need(
    @Objc2Runtime.msg_send_id_id_i64_id_class(
      err_cls,
      err_sel,
      @Objc2Runtime.nsstring_from_utf8(b"objc2.inner"),
      7L,
      @Objc2Runtime.object_or_none(None),
      @Objc2Runtime.Other,
    ),
    "underlying",
  )
  @Objc2Runtime.msg_send_void_id_id(
    dict,
    set_sel,
    @Objc2Runtime.nsstring_from_utf8(b"bad input"),
    @Objc2Runtime.nsstring_from_utf8(b"NSLocalizedFailureReason"),
  )
  @Objc2Runtime.msg_send_void_id_id(
    dict,
    set_sel,
    @Objc2Runtime.nsstring_from_utf8(b"try again"),
    @Objc2Runtime.nsstring_from_utf8(b"NSLocalizedRecoverySuggestion"),
  )
  @Objc2Runtime.msg_send_void_id_id(
    dict,
    set_sel,
    @Objc2Runtime.nsstring_from_utf8(b"anchor-1"),
    @Objc2Runtime.nsstring_from_utf8(b"NSHelpAnchor"),
  )
  @Objc2Runtime.msg_send_void_id_id(
    dict,
    set_sel,
    @Objc2Runtime.nsstring_from_utf8(b"extra-val"),
    @Objc2Runtime.nsstring_from_utf8(b"CustomKey"),
  )
  @Objc2Runtime.msg_send_void_id_id(
    dict,
    set_sel,
    underlying,
    @Objc2Runtime.nsstring_from_utf8(b"NSUnderlyingError"),
  )
  let nserr = need(
    @Objc2Runtime.msg_send_id_id_i64_id_class(
      err_cls,
      err_sel,
      @Objc2Runtime.nsstring_from_utf8(b"objc2.outer"),
      42L,
      dict,
      @Objc2Runtime.Other,
    ),
    "outer",
  )
  let failed = match @Objc2Runtime.CocoaError::from_object(Some(nserr)) {
    Some(e) => e
    None => fail("expected CocoaError::Failed")
  }
  assert_eq(failed.failure_reason(), Some("bad input"))
  assert_eq(failed.recovery_suggestion(), Some("try again"))
  assert_eq(failed.help_anchor(), Some("anchor-1"))
  assert_true(failed.user_info() is Some(_))
  assert_eq(failed.user_info_string("CustomKey"), Some("extra-val"))
  assert_eq(failed.user_info_string("MissingKey"), None)
  match failed.underlying_error() {
    Some(@Objc2Runtime.Failed(_) as inner) => {
      assert_eq(inner.domain(), "objc2.inner")
      assert_eq(inner.code(), 7L)
    }
    _ => fail("expected Some(Failed(underlying))")
  }
  let exc_dict = need(
    @Objc2Runtime.msg_send_id(
      dict_cls,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "exc NSMutableDictionary",
  )
  @Objc2Runtime.msg_send_void_id_id(
    exc_dict,
    set_sel,
    @Objc2Runtime.nsstring_from_utf8(b"exc-val"),
    @Objc2Runtime.nsstring_from_utf8(b"ExcKey"),
  )
  let exc_obj = need(
    @Objc2Runtime.msg_send_id_id_id_id_class(
      @Objc2Runtime.class_get(b"NSException"),
      @Objc2Runtime.sel_register(b"exceptionWithName:reason:userInfo:"),
      @Objc2Runtime.nsstring_from_utf8(b"Objc2TestException"),
      @Objc2Runtime.nsstring_from_utf8(b"boom reason"),
      exc_dict,
      @Objc2Runtime.Other,
    ),
    "NSException",
  )
  let thrown = match
    @Objc2Runtime.try_msg_send_void(
      exc_obj,
      @Objc2Runtime.sel_register(b"raise"),
    ) {
    Some(e) => @Objc2Runtime.Thrown(e)
    None => fail("expected raised NSException")
  }
  assert_eq(thrown.failure_reason(), Some("boom reason"))
  assert_eq(thrown.recovery_suggestion(), None)
  assert_eq(thrown.help_anchor(), None)
  assert_true(thrown.user_info() is Some(_))
  assert_eq(thrown.user_info_string("ExcKey"), Some("exc-val"))
  assert_true(thrown.underlying_error() is None)
}

///|
suberror GilTestBoom {
  GilTestBoom(String)
}

///|
#warnings("-deprecated")
test "with_gil_released returns value, restores on error, and Bitflags::without/^" {
  let v = @Objc2Runtime.with_gil_released(fn() { 21 * 2 })
  assert_eq(v, 42)
  let err_res : Result[Int32, GilTestBoom] = Ok(
    @Objc2Runtime.with_gil_released(fn() -> Int32 raise GilTestBoom {
      raise GilTestBoom("gil-err")
    }),
  ) catch {
    e => Err(e)
  }
  match err_res {
    Err(GilTestBoom(msg)) => assert_eq(msg, "gil-err")
    Ok(_) => fail("expected GilTestBoom")
  }
  let a : @Objc2Runtime.Bitflags[TestStyleTag] = @Objc2Runtime.Bitflags::new(
    0b1101L,
  )
  let b : @Objc2Runtime.Bitflags[TestStyleTag] = @Objc2Runtime.Bitflags::new(
    0b0101L,
  )
  assert_eq((a ^ b).bits(), 0b1000L)
  assert_eq(a.without(b).bits(), 0b1000L)
}

///|
test "with_gil_acquired and GilReleaseToken::{none, release, is_active, restore}" {
  let none_tok = @Objc2Runtime.GilReleaseToken::none()
  assert_false(none_tok.is_active())
  none_tok.restore()
  none_tok.restore()
  assert_false(none_tok.is_active())

  let got = @Objc2Runtime.with_gil_acquired(fn() { 99 })
  assert_eq(got, 99)

  let err_res : Result[Int32, GilTestBoom] = Ok(
    @Objc2Runtime.with_gil_acquired(fn() -> Int32 raise GilTestBoom {
      raise GilTestBoom("acq-err")
    }),
  ) catch {
    e => Err(e)
  }
  match err_res {
    Err(GilTestBoom(msg)) => assert_eq(msg, "acq-err")
    Ok(_) => fail("expected GilTestBoom")
  }

  let active_source = @Objc2Runtime.block_void(fn() { () })
  @Objc2Runtime.with_gil_acquired(() => {
    let tok = @Objc2Runtime.GilReleaseToken::release()
    assert_true(tok.is_active())
    tok.restore()
    assert_false(tok.is_active())
    // Second restore must be an idempotent no-op.
    tok.restore()
    assert_false(tok.is_active())
  })
  ignore(active_source)
}

///|
test "msg_send_str fast path and ObjCObject::tap" {
  let ns = @Objc2Runtime.nsstring_from_string("Hello ObjC2")
  let upper = @Objc2Runtime.msg_send_str(
    ns,
    @Objc2Runtime.sel_register(b"uppercaseString"),
    @Objc2Runtime.Other,
  )
  assert_eq(upper, Some("HELLO OBJC2"))
  let upper_nn = @Objc2Runtime.msg_send_str_nonnull(
    ns,
    @Objc2Runtime.sel_register(b"uppercaseString"),
    @Objc2Runtime.Other,
    "NSString::uppercaseString",
  )
  assert_eq(upper_nn, "HELLO OBJC2")
  let copied = @Objc2Runtime.msg_send_str(
    ns,
    @Objc2Runtime.sel_register(b"copy"),
    @Objc2Runtime.Copy,
  )
  assert_eq(copied, Some("Hello ObjC2"))
  let nil_obj = @Objc2Runtime.object_or_none(None)
  assert_eq(
    @Objc2Runtime.msg_send_str(
      nil_obj,
      @Objc2Runtime.sel_register(b"description"),
      @Objc2Runtime.Other,
    ),
    None,
  )
  let tapped_len = Ref(0)
  let same = ns.tap(fn(o) {
    tapped_len.val = @Objc2Runtime.nsstring_to_string(o).length()
  })
  assert_eq(tapped_len.val, 11)
  assert_eq(@Objc2Runtime.nsstring_to_string(same), "Hello ObjC2")
}

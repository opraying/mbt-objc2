///|
fn ext_sel(s : String) -> @Objc2Runtime.Sel {
  @Objc2Runtime.sel_register(@Objc2Runtime.cstring(s))
}

///|
fn mut_data_buffer(size : Int64) -> (@Objc2Runtime.Object, @Objc2Runtime.Ptr) {
  let cls = @Objc2Runtime.class_get(b"NSMutableData")
  let alloc_obj = @Objc2Runtime.msg_send_id(
    cls,
    ext_sel("alloc"),
    @Objc2Runtime.Alloc,
  ).unwrap()
  let obj = @Objc2Runtime.msg_send_id_u64(
    alloc_obj,
    ext_sel("initWithLength:"),
    size,
    @Objc2Runtime.Init,
  ).unwrap()
  let ptr = @Objc2Runtime.msg_send_ptr(obj, ext_sel("mutableBytes"))
  (obj, ptr)
}

///|
test "Ptr: typed accessors, unaligned offsets, copy_from, fill, NULL safety" {
  let (owner, p) = mut_data_buffer(128L)
  assert_false(p.is_null())

  p.fill(b'\xAA', 16)
  assert_eq(p.read_bytes(4), b"\xAA\xAA\xAA\xAA")
  assert_eq(p.read_u8(offset=15L), b'\xAA')

  p.write_u8(b'\xFE', offset=1L)
  assert_eq(p.read_u8(offset=1L), b'\xFE')
  p.write_i8(-5, offset=2L)
  assert_eq(p.read_i8(offset=2L), -5)

  p.write_u16((0xBEEF).to_uint16(), offset=3L)
  assert_eq(p.read_u16(offset=3L), (0xBEEF).to_uint16())
  p.write_i16(-1234, offset=5L)
  assert_eq(p.read_i16(offset=5L), -1234)

  p.write_u32(0xDEAD_BEEFU, offset=7L)
  assert_eq(p.read_u32(offset=7L), 0xDEAD_BEEFU)
  p.write_i32(-987654, offset=11L)
  assert_eq(p.read_i32(offset=11L), -987654)

  p.write_u64(0x0102_0304_0506_0708UL, offset=15L)
  assert_eq(p.read_u64(offset=15L), 0x0102_0304_0506_0708UL)
  p.write_i64(-1_234_567_890_123L, offset=23L)
  assert_eq(p.read_i64(offset=23L), -1_234_567_890_123L)

  p.write_f32(Float::from_double(3.5), offset=31L)
  assert_eq(p.read_f32(offset=31L), Float::from_double(3.5))
  p.write_f64(123.75, offset=35L)
  assert_eq(p.read_f64(offset=35L), 123.75)

  // Overlapping memmove via copy_from.
  let dst = p.offset(64L)
  dst.write_bytes(b"abcdefgh")
  dst.offset(2L).copy_from(dst, 6)
  assert_eq(dst.read_bytes(8), b"ababcdef")

  // NULL safety.
  let np = @Objc2Runtime.Ptr::null()
  np.fill(b'\x01', 8)
  np.copy_from(p, 8)
  p.copy_from(np, 8)
  np.write_i64(42L)
  assert_eq(np.read_u8(), b'\x00')
  assert_eq(np.read_i64(), 0L)
  assert_eq(np.read_f64(), 0.0)
  ignore(owner)
}

///|
test "with_c_argv: builds NUL-terminated char** and frees on exit" {
  let seen : Array[String] = []
  let argc_out = @Objc2Runtime.with_c_argv(["prog", "--flag"], fn(argc, argv) {
    assert_eq(argc, 2) catch {
      _ => abort("argc")
    }
    assert_false(argv.is_null()) catch {
      _ => abort("argv non-null")
    }
    let p0 = argv.read_ptr(0L)
    let p1 = argv.read_ptr(1L)
    let p2 = argv.read_ptr(2L)
    assert_true(p2.is_null()) catch {
      _ => abort("argv terminator")
    }
    seen.push(p0.read_bytes(4).to_unchecked_string())
    assert_eq(p0.read_bytes(5), b"prog\x00") catch {
      _ => abort("argv0")
    }
    assert_eq(p1.read_bytes(7), b"--flag\x00") catch {
      _ => abort("argv1")
    }
    argc
  })
  assert_eq(argc_out, 2)
  assert_eq(seen.length(), 1)
}

///|
test "WeakRef: returns Some while retained, None once target deallocs" {
  let weak_box : Ref[@Objc2Runtime.WeakRef[@Objc2Runtime.Object]?] = {
    val: None,
  }
  let decl = @Objc2Runtime.ClassDecl::new("Obc2TestWeakTarget").with_methods(fn(
    m,
  ) {
    m.add_i64("ping", fn(_me) { 77L })
  })
  let make_drop = fn() raise {
    let obj = decl.instance().unwrap()
    let w = @Objc2Runtime.WeakRef::new(obj)
    let loaded = w.get().unwrap()
    assert_eq(@Objc2Runtime.msg_send_i64(loaded, ext_sel("ping")), 77L)
    // Keep `obj` live across `w.get()` so Perceus drops it only when `make_drop` exits.
    assert_eq(@Objc2Runtime.msg_send_i64(obj, ext_sel("ping")), 77L)
    weak_box.val = Some(w)
  }
  @Objc2Runtime.autoreleasepool(fn() raise { make_drop() })
  assert_true(weak_box.val.unwrap().get() is None)
}

///|
test "AssociatedObjects: Retain keeps alive until cleared/removed; Assign and Copy work" {
  let host = @Objc2Runtime.msg_send_id(
    @Objc2Runtime.class_get(b"NSObject"),
    ext_sel("new"),
    @Objc2Runtime.New,
  ).unwrap()
  let key1 = @Objc2Runtime.Ptr::from_addr(0x10101L)
  let key2 = @Objc2Runtime.Ptr::from_addr(0x20202L)
  let weak_val : Ref[@Objc2Runtime.WeakRef[@Objc2Runtime.Object]?] = {
    val: None,
  }

  let attach = fn() {
    let val = @Objc2Runtime.ClassDecl::new("Obc2TestAssocVal")
      .with_methods(fn(m) { m.add_i64("v", fn(_me) { 99L }) })
      .instance()
      .unwrap()
    weak_val.val = Some(@Objc2Runtime.WeakRef::new(val))
    @Objc2Runtime.set_associated_object(
      host,
      key1,
      Some(val),
      @Objc2Runtime.Retain,
    )
  }
  attach()
  // Strong local dropped, but associated object still retains it!
  let got = @Objc2Runtime.get_associated_object(host, key1).unwrap()
  assert_eq(@Objc2Runtime.msg_send_i64(got, ext_sel("v")), 99L)
  assert_true(weak_val.val.unwrap().get() is Some(_))

  // Copy policy with mutable string: copied string is unaffected if original mutates.
  let mstr_cls = @Objc2Runtime.class_get(b"NSMutableString")
  let mstr = @Objc2Runtime.msg_send_id_id_class(
    mstr_cls,
    ext_sel("stringWithString:"),
    @Objc2Runtime.nsstring_from_string("init"),
    @Objc2Runtime.Other,
  ).unwrap()
  @Objc2Runtime.set_associated_object(
    host,
    key2,
    Some(mstr),
    @Objc2Runtime.CopyNonatomic,
  )
  @Objc2Runtime.msg_send_void_id(
    mstr,
    ext_sel("appendString:"),
    @Objc2Runtime.nsstring_from_string("-mutated"),
  )
  let copied = @Objc2Runtime.get_associated_object(host, key2).unwrap()
  assert_eq(@Objc2Runtime.nsstring_to_string(copied), "init")

  // Remove associated objects releases key1 value.
  @Objc2Runtime.set_associated_object(host, key1, None, @Objc2Runtime.Retain)
  assert_true(@Objc2Runtime.get_associated_object(host, key1) is None)
  @Objc2Runtime.remove_associated_objects(host)
  assert_true(@Objc2Runtime.get_associated_object(host, key2) is None)
  ignore(got)
  ignore(copied)
}

///|
test "dlopen / dlsym / dlclose / load_framework" {
  assert_true(@Objc2Runtime.load_framework("CoreFoundation"))
  assert_false(@Objc2Runtime.load_framework("NoSuchFrameworkXYZ999"))
  let h = @Objc2Runtime.dlopen("/usr/lib/libSystem.B.dylib").unwrap()
  assert_true(@Objc2Runtime.dlsym(h, "strlen") is Some(_))
  assert_true(@Objc2Runtime.dlsym(h, "nonexistent_symbol_xyz_123") is None)
  assert_true(@Objc2Runtime.dlclose(h))
  assert_true(
    @Objc2Runtime.dlsym(@Objc2Runtime.Ptr::null(), "getpid") is Some(_),
  )
}

///|
test "ClassDecl: super dispatch with args and struct returns (d2, d4, q2)" {
  // Base MoonBit class exposing methods with various signatures & struct returns.
  let log : Array[String] = []
  let base_decl_ref : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }
  let base_decl = @Objc2Runtime.ClassDecl::new("Obc2SuperTestBase").with_methods(fn(
      m,
    ) {
      let m = m
        .add_void("ping", fn(_me) { log.push("base:ping") })
        .add_void_id("voidId:", fn(_me, a) {
          let s = match a {
            Some(o) => @Objc2Runtime.nsstring_to_string(o)
            None => "nil"
          }
          log.push("base:voidId:\{s}")
        })
        .add_bool_id("boolId:", fn(_me, a) { a is Some(_) })
        .add_i64_id("i64Id:", fn(_me, a) {
          match a {
            Some(o) => @Objc2Runtime.nsstring_to_string(o).length().to_int64()
            None => 0L
          }
        })
        .add_id("idZero", fn(_me) {
          Some(@Objc2Runtime.nsstring_from_string("base-id"))
        })
        .add_id_id("idId:", fn(_me, a) {
          let s = match a {
            Some(o) => @Objc2Runtime.nsstring_to_string(o)
            None => "nil"
          }
          Some(@Objc2Runtime.nsstring_from_string("base:" + s))
        })
        .add_invocation("voidBool:", b"v@:B", fn(_me, inv) {
          log.push("base:bool:\{inv.arg_bool(0)}")
        })
        .add_invocation("voidF64:", b"v@:d", fn(_me, inv) {
          log.push("base:f64:\{inv.arg_double(0)}")
        })
        .add_invocation("voidD2:", b"v@:{CGPoint=dd}", fn(_me, inv) {
          let d = inv.arg_doubles(0, 2)
          log.push("base:d2:\{d[0]},\{d[1]}")
        })
        .add_invocation("voidD4:", b"v@:{CGRect={CGPoint=dd}{CGSize=dd}}", fn(
          _me,
          inv,
        ) {
          let d = inv.arg_doubles(0, 4)
          log.push("base:d4:\{d[0]},\{d[1]},\{d[2]},\{d[3]}")
        })
        .add_invocation("boolD2:id:", b"B@:{CGPoint=dd}@", fn(_me, inv) {
          let d = inv.arg_doubles(0, 2)
          inv.set_return_bool(d[0] > 0.0 && inv.arg_object(1) is Some(_))
        })
        .add_invocation("f64Id:", b"d@:@", fn(_me, inv) {
          let ok = inv.arg_object(0) is Some(_)
          inv.set_return_double(if ok { 3.5 } else { 1.5 })
        })
        .add_invocation("d2Val", b"{CGSize=dd}@:", fn(_me, inv) {
          inv.set_return_doubles([11.0, 22.0])
        })
        .add_invocation("d2Id:", b"{CGSize=dd}@:@", fn(_me, inv) {
          let bump = if inv.arg_object(0) is Some(_) { 1.0 } else { 0.0 }
          inv.set_return_doubles([5.0 + bump, 6.0 + bump])
        })
        .add_invocation("d4Val", b"{CGRect={CGPoint=dd}{CGSize=dd}}@:", fn(
          _me,
          inv,
        ) {
          inv.set_return_doubles([1.0, 2.0, 30.0, 40.0])
        })
        .add_invocation("d4Id:", b"{CGRect={CGPoint=dd}{CGSize=dd}}@:@", fn(
          _me,
          inv,
        ) {
          let bump = if inv.arg_object(0) is Some(_) { 10.0 } else { 0.0 }
          inv.set_return_doubles([1.0, 2.0, 30.0 + bump, 40.0 + bump])
        })
        .add_invocation("q2Val", b"{_NSRange=QQ}@:", fn(_me, inv) {
          inv.set_return_u64s([7L, 19L])
        })
        .add_invocation("q2Id:", b"{_NSRange=QQ}@:@", fn(_me, inv) {
          let add = if inv.arg_object(0) is Some(_) { 3L } else { 0L }
          inv.set_return_u64s([10L + add, 20L + add])
        })
      let _ = base_decl_ref.val
      m
    },
  )
  let base_cls = base_decl.register().unwrap()
  base_decl_ref.val = Some(base_decl)

  let sub_ref : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }
  let get_sub = fn() { sub_ref.val.unwrap() }
  let sub_decl = @Objc2Runtime.ClassDecl::new(
    "Obc2SuperTestSub",
    superclass=base_cls,
  ).with_methods(fn(m) {
    m
    .add_void_id("voidId:", fn(me, a) {
      log.push("sub:voidId")
      get_sub().call_super_void_id(me, "voidId:", a)
    })
    .add_bool_id("boolId:", fn(me, a) {
      !get_sub().call_super_bool_id(me, "boolId:", a)
    })
    .add_i64_id("i64Id:", fn(me, a) {
      get_sub().call_super_i64_id(me, "i64Id:", a) + 100L
    })
    .add_id_id("idId:", fn(me, a) { get_sub().call_super_id_id(me, "idId:", a) })
    .add_invocation("f64Id:", b"d@:@", fn(me, inv) {
      let v = get_sub().call_super_f64_id(me, "f64Id:", inv.arg_object(0))
      inv.set_return_double(v * 2.0)
    })
    .add_invocation("d2Val", b"{CGSize=dd}@:", fn(me, inv) {
      let (w, h) = get_sub().call_super_d2(me, "d2Val")
      inv.set_return_doubles([w + 1.0, h + 1.0])
    })
    .add_invocation("d4Val", b"{CGRect={CGPoint=dd}{CGSize=dd}}@:", fn(
      me,
      inv,
    ) {
      let (x, y, w, h) = get_sub().call_super_d4(me, "d4Val")
      inv.set_return_doubles([x + 1.0, y, w, h])
    })
    .add_invocation("q2Val", b"{_NSRange=QQ}@:", fn(me, inv) {
      let (loc, len) = get_sub().call_super_q2(me, "q2Val")
      inv.set_return_u64s([loc + 1L, len + 2L])
    })
    .add_invocation("q2Id:", b"{_NSRange=QQ}@:@", fn(me, inv) {
      let (loc, len) = get_sub().call_super_q2_id(
        me,
        "q2Id:",
        inv.arg_object(0),
      )
      inv.set_return_u64s([loc + 100L, len])
    })
  })
  sub_ref.val = Some(sub_decl)
  let obj = sub_decl.instance().unwrap()

  // Inherited non-overridden method from Base still dispatches!
  @Objc2Runtime.msg_send_void(obj, ext_sel("ping"))
  let s_arg = @Objc2Runtime.nsstring_from_string("abc")
  @Objc2Runtime.msg_send_void_id(obj, ext_sel("voidId:"), s_arg)
  assert_eq(log, ["base:ping", "sub:voidId", "base:voidId:abc"])

  assert_false(@Objc2Runtime.msg_send_bool_id(obj, ext_sel("boolId:"), s_arg))
  assert_eq(@Objc2Runtime.msg_send_i64_id(obj, ext_sel("i64Id:"), s_arg), 103L)
  let id_r = @Objc2Runtime.msg_send_id_id(
    obj,
    ext_sel("idId:"),
    s_arg,
    @Objc2Runtime.Other,
  ).unwrap()
  assert_eq(@Objc2Runtime.nsstring_to_string(id_r), "base:abc")
  assert_eq(@Objc2Runtime.msg_send_f64_id(obj, ext_sel("f64Id:"), s_arg), 7.0)
  assert_eq(
    @Objc2Runtime.msg_send_d2_tuple(obj, ext_sel("d2Val")),
    (12.0, 23.0),
  )
  assert_eq(
    @Objc2Runtime.msg_send_d4_tuple(obj, ext_sel("d4Val")),
    (2.0, 2.0, 30.0, 40.0),
  )
  assert_eq(@Objc2Runtime.msg_send_q2_tuple(obj, ext_sel("q2Val")), (8L, 21L))
  assert_eq(sub_decl.call_super_q2_id(obj, "q2Id:", Some(s_arg)), (13L, 23L))
  // Also test NSObject / NSIndexSet super on Foundation class!
  let idx_cls = @Objc2Runtime.class_get(b"NSIndexSet")
  let idx_sub_ref : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }
  let idx_decl = @Objc2Runtime.ClassDecl::new(
    "Obc2IndexSetSuperSub",
    superclass=idx_cls,
  ).with_methods(fn(m) {
    m.add_bool_id("isEqual:", fn(me, other) {
      idx_sub_ref.val.unwrap().call_super_bool_id(me, "isEqual:", other)
    })
  })
  idx_sub_ref.val = Some(idx_decl)
  let idx_obj = idx_decl
    .instance_with(fn(o) {
      @Objc2Runtime.msg_send_id_q2(
        o,
        ext_sel("initWithIndexesInRange:"),
        10L,
        5L,
        @Objc2Runtime.Init,
      )
    })
    .unwrap()
  assert_true(
    @Objc2Runtime.msg_send_bool_id(idx_obj, ext_sel("isEqual:"), idx_obj),
  )
  assert_true(idx_decl.call_super_bool_i64(idx_obj, "containsIndex:", 12L))
  assert_false(idx_decl.call_super_bool_i64(idx_obj, "containsIndex:", 2L))
}

///|
test "ClassDecl: attach before init, system register_default, and with_factory" {
  let seen_during_init : Array[Int64] = []
  let d_before = @Objc2Runtime.ClassDecl::new("Obc2InitAttached").with_methods(fn(
    m,
  ) {
    m
    .add_i64("secretCode", fn(_me) { 4242L })
    .add_id("init", fn(me) {
      let code = @Objc2Runtime.msg_send_i64(me, ext_sel("secretCode"))
      seen_during_init.push(code)
      Some(me)
    })
  })
  ignore(d_before.instance().unwrap())
  ignore(
    d_before
    .instance_with(fn(o) {
      @Objc2Runtime.msg_send_id_object(o, ext_sel("init"), @Objc2Runtime.Init)
    })
    .unwrap(),
  )
  assert_eq(seen_during_init, [4242L, 4242L])

  // System `+alloc/-init` dispatch via register_default.
  let def_decl = @Objc2Runtime.ClassDecl::new("Obc2SysDefaultCls").with_methods(fn(
      m,
    ) {
      m.add_i64("magic", fn(_me) { 8080L })
    },
  )
  let def_cls = def_decl.register_default().unwrap()
  let sys_inst = @Objc2Runtime.msg_send_id(
    def_cls,
    ext_sel("new"),
    @Objc2Runtime.New,
  ).unwrap()
  assert_eq(@Objc2Runtime.msg_send_i64(sys_inst, ext_sel("magic")), 8080L)

  // System `+alloc/-init` with lazy per-instance factory isolation!
  let fac_decl = @Objc2Runtime.ClassDecl::new("Obc2SysFactoryCls")
    .with_methods(fn(m) { m.add_i64("bump", fn(_me) { -1L }) })
    .with_factory(fn(_me) {
      let c = Ref(0L)
      @Objc2Runtime.Methods::new().add_i64("bump", fn(_me) {
        c.val = c.val + 1L
        c.val
      })
    })
  let fac_cls = fac_decl.register().unwrap()
  let a = @Objc2Runtime.msg_send_id(fac_cls, ext_sel("new"), @Objc2Runtime.New).unwrap()
  let b = @Objc2Runtime.msg_send_id(fac_cls, ext_sel("new"), @Objc2Runtime.New).unwrap()
  assert_eq(@Objc2Runtime.msg_send_i64(a, ext_sel("bump")), 1L)
  assert_eq(@Objc2Runtime.msg_send_i64(a, ext_sel("bump")), 2L)
  assert_eq(@Objc2Runtime.msg_send_i64(b, ext_sel("bump")), 1L)
  assert_eq(@Objc2Runtime.msg_send_i64(a, ext_sel("bump")), 3L)
}

///|
test "Invocation: arg_ptr, arg_u64s, set_return_ptr, set_return_u64s, set_return_doubles" {
  let seen_bytes : Ref[Bytes] = { val: b"", }
  let seen_range : Ref[(Int64, Int64)] = { val: (0L, 0L), }
  let cls_decl = @Objc2Runtime.ClassDecl::new("Obc2InvExtTest").with_methods(fn(
    m,
  ) {
    m
    .add_invocation("readPtr:", b"v@:^v", fn(_me, inv) {
      let p = inv.arg_ptr(0)
      seen_bytes.val = @Objc2Runtime.ptr_read_bytes(p, 5)
    })
    .add_invocation("ptrVal", b"^v@:", fn(_me, inv) {
      inv.set_return_ptr(@Objc2Runtime.Ptr::from_addr(0x1008L))
    })
    .add_invocation("takeRange:", b"v@:{_NSRange=QQ}", fn(_me, inv) {
      let r = inv.arg_u64s(0, 2)
      seen_range.val = (r[0], r[1])
    })
    .add_invocation("rectVal", b"{CGRect={CGPoint=dd}{CGSize=dd}}@:", fn(
      _me,
      inv,
    ) {
      inv.set_return_doubles([1.5, 2.5, 3.5, 4.5])
    })
  })
  let obj = cls_decl.instance().unwrap()
  @Objc2Runtime.msg_send_void_ptr(obj, ext_sel("readPtr:"), b"hello")
  assert_eq(seen_bytes.val, b"hello")
  let out_p = @Objc2Runtime.msg_send_ptr(obj, ext_sel("ptrVal"))
  assert_eq(out_p.addr(), 0x1008L)
  @Objc2Runtime.msg_send_void_q2(obj, ext_sel("takeRange:"), 10L, 20L)
  assert_eq(seen_range.val, (10L, 20L))
  assert_eq(
    @Objc2Runtime.msg_send_d4_tuple(obj, ext_sel("rectVal")),
    (1.5, 2.5, 3.5, 4.5),
  )
}

///|
test "Ptr: binary16 read_f16/write_f16 and zero-copy copy_bytes_from" {
  let (owner, p) = mut_data_buffer(64L)
  assert_false(p.is_null())

  // Normal & negative zero binary16 values.
  p.write_f16(Float::from_double(1.0), offset=0L)
  assert_eq(p.read_u16(offset=0L), (0x3C00).to_uint16())
  assert_eq(p.read_f16(offset=0L), Float::from_double(1.0))

  p.write_f16(Float::from_double(-2.5), offset=2L)
  assert_eq(p.read_u16(offset=2L), (0xC100).to_uint16())
  assert_eq(p.read_f16(offset=2L), Float::from_double(-2.5))

  p.write_f16(Float::from_double(65504.0), offset=4L)
  assert_eq(p.read_u16(offset=4L), (0x7BFF).to_uint16())
  assert_eq(p.read_f16(offset=4L), Float::from_double(65504.0))

  // Subnormal smallest positive binary16 (2^-24).
  p.write_u16((0x0001).to_uint16(), offset=6L)
  let sub = p.read_f16(offset=6L)
  assert_true(sub > Float::from_double(0.0))
  p.write_f16(sub, offset=8L)
  assert_eq(p.read_u16(offset=8L), (0x0001).to_uint16())

  // Overflow -> +Inf (0x7C00), NaN -> quiet NaN.
  p.write_f16(Float::from_double(100000.0), offset=10L)
  assert_eq(p.read_u16(offset=10L), (0x7C00).to_uint16())
  assert_true(p.read_f16(offset=10L).is_pos_inf())

  p.write_f16(Float::from_double(0.0 / 0.0), offset=12L)
  assert_true(p.read_f16(offset=12L).is_nan())

  // Zero-copy Bytes memcpy with offset and prefix len.
  p.fill(b'\x00', 32)
  p.copy_bytes_from(b"Hello, Metal!", offset=16L)
  assert_eq(p.offset(16L).read_bytes(13), b"Hello, Metal!")
  p.copy_bytes_from(b"ABCDEF", len=3, offset=20L)
  assert_eq(p.offset(16L).read_bytes(13), b"HellABCMetal!")
  // Clamps len > src.length() and skips len <= 0.
  p.copy_bytes_from(b"XY", len=99, offset=30L)
  assert_eq(p.offset(30L).read_bytes(2), b"XY")
  p.copy_bytes_from(b"ZZ", len=0, offset=30L)
  assert_eq(p.offset(30L).read_bytes(2), b"XY")

  // NULL safety.
  let np = @Objc2Runtime.Ptr::null()
  np.write_f16(Float::from_double(1.0))
  assert_eq(np.read_f16(), Float::from_double(0.0))
  np.copy_bytes_from(b"abc")
  ignore(owner)
}

///|
test "object_set_class swaps ObjC isa and returns previous Class" {
  let cls_a = @Objc2Runtime.ClassDecl::new("Obc2SetClassA")
    .with_methods(fn(m) { m.add_i64("tag", fn(_me) { 10L }) })
    .register()
    .unwrap()
  let cls_b = @Objc2Runtime.ClassDecl::new("Obc2SetClassB", superclass=cls_a)
    .with_methods(fn(m) { m.add_i64("tag", fn(_me) { 20L }) })
    .register()
    .unwrap()
  let obj = @Objc2Runtime.msg_send_id(
    cls_a,
    @Objc2Runtime.sel_register(b"new"),
    @Objc2Runtime.New,
  ).unwrap()
  assert_eq(
    @Objc2Runtime.msg_send_i64(obj, @Objc2Runtime.sel_register(b"tag")),
    10L,
  )
  let prev = @Objc2Runtime.object_set_class(obj, cls_b).unwrap()
  assert_true(prev == cls_a)
  assert_true(@Objc2Runtime.msg_send_class(obj, ext_sel("class")) == cls_b)
  assert_eq(
    @Objc2Runtime.msg_send_i64(obj, @Objc2Runtime.sel_register(b"tag")),
    20L,
  )
}

///|
fn attach_on_dealloc_scoped(
  cls : @Objc2Runtime.Class,
  fired : Ref[Int32],
) -> @Objc2Runtime.Subscription {
  let obj = @Objc2Runtime.msg_send_id(
    cls,
    @Objc2Runtime.sel_register(b"new"),
    @Objc2Runtime.New,
  ).unwrap()
  @Objc2Runtime.on_dealloc(obj, fn() { fired.val = fired.val + 1 })
}

///|
test "on_dealloc fires on target release and cancel() disarms cleanly" {
  let nsobj = @Objc2Runtime.Class::lookup(b"NSObject").unwrap()
  let fired = Ref(0)
  let sub1 = attach_on_dealloc_scoped(nsobj, fired)
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(fired.val, 1)
  assert_true(sub1.is_active())
  sub1.cancel()
  assert_false(sub1.is_active())

  let canceled_fired = Ref(0)
  let obj2 = @Objc2Runtime.msg_send_id(
    nsobj,
    @Objc2Runtime.sel_register(b"new"),
    @Objc2Runtime.New,
  ).unwrap()
  let sub2 = @Objc2Runtime.on_dealloc(obj2, fn() {
    canceled_fired.val = canceled_fired.val + 1
  })
  sub2.cancel()
  sub2.cancel()
  assert_false(sub2.is_active())
  ignore(obj2)
  assert_eq(canceled_fired.val, 0)
}

///|
test "ClassDecl::call_super_d4_d4 dispatches CGRect -> CGRect super call" {
  let base = @Objc2Runtime.ClassDecl::new("Obc2SuperD4D4Base").with_methods(fn(
    m,
  ) {
    m.add_invocation(
      "insetRect:",
      b"{CGRect={CGPoint=dd}{CGSize=dd}}@:{CGRect={CGPoint=dd}{CGSize=dd}}",
      fn(_me, inv) {
        let r = inv.arg_doubles(0, 4)
        inv.set_return_doubles([r[0] + 1.0, r[1] + 2.0, r[2] - 2.0, r[3] - 4.0])
      },
    )
  })
  let base_cls = base.register().unwrap()
  let sub_ref : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }
  let sub = @Objc2Runtime.ClassDecl::new(
    "Obc2SuperD4D4Sub",
    superclass=base_cls,
  ).with_methods(fn(m) {
    m
    .add_invocation(
      "insetRect:",
      b"{CGRect={CGPoint=dd}{CGSize=dd}}@:{CGRect={CGPoint=dd}{CGSize=dd}}",
      fn(me, inv) {
        let r = inv.arg_doubles(0, 4)
        let (x, y, w, h) = sub_ref.val
          .unwrap()
          .call_super_d4_d4(me, "insetRect:", r[0], r[1], r[2], r[3])
        inv.set_return_doubles([x * 10.0, y * 10.0, w * 10.0, h * 10.0])
      },
    )
    .add_invocation("runInsetTest", b"{CGRect={CGPoint=dd}{CGSize=dd}}@:", fn(
      me,
      inv,
    ) {
      let (x, y, w, h) = sub_ref.val
        .unwrap()
        .call_super_d4_d4(me, "insetRect:", 5.0, 6.0, 20.0, 30.0)
      inv.set_return_doubles([x * 10.0, y * 10.0, w * 10.0, h * 10.0])
    })
  })
  sub_ref.val = Some(sub)
  let inst = sub.instance().unwrap()
  let (x, y, w, h) = @Objc2Runtime.msg_send_d4_tuple(
    inst,
    ext_sel("runInsetTest"),
  )
  assert_eq((x, y, w, h), (60.0, 80.0, 180.0, 260.0))
}

///|
extern "C" fn objc2_test_realtime_thread_probe_ffi() -> Int32 = "objc2_test_realtime_thread_probe"

///|
test "is_realtime_thread returns false on main and GCD threads, true under THREAD_TIME_CONSTRAINT_POLICY" {
  // Normal main/test thread is not a Mach real-time thread.
  assert_false(@Objc2Runtime.is_realtime_thread())

  // GCD global queue worker threads are not real-time threads either.
  let worker_rt = Ref(false)
  let worker_ran = Ref(0)
  let blk = @Objc2Runtime.with_any_thread_block(fn() {
    @Objc2Runtime.block_void(fn() {
      if @Objc2Runtime.is_realtime_thread() {
        worker_rt.val = true
      }
      worker_ran.val = worker_ran.val + 1
    })
  }).unwrap()
  let group = @Objc2Runtime.stress_dispatch_start(blk, 2, 2)
  @Objc2Runtime.stress_dispatch_wait(group)
  assert_eq(worker_ran.val, 4)
  assert_false(worker_rt.val)

  // Spawn a short C pthread, verify non-RT before policy set, and RT after
  // setting THREAD_TIME_CONSTRAINT_POLICY when permitted by the OS.
  let flags = objc2_test_realtime_thread_probe_ffi()
  assert_true((flags & 1) != 0)
  if (flags & 2) != 0 {
    assert_true((flags & 4) != 0)
  }
}

///|
test "CocoaError::posix wraps POSIX errno in NSPOSIXErrorDomain" {
  let e = @Objc2Runtime.CocoaError::posix(2, context="open")
  assert_eq(e.domain(), "NSPOSIXErrorDomain")
  assert_eq(e.code(), 2L)
  assert_true(e.message().contains("open"))
  let e_plain = @Objc2Runtime.CocoaError::posix(17)
  assert_eq(e_plain.domain(), "NSPOSIXErrorDomain")
  assert_eq(e_plain.code(), 17L)
  assert_true(e_plain.message().length() > 0)
}

///|
test "object_responds_to_selector, object_class, and static global block_noop_*" {
  let s = @Objc2Runtime.nsstring_from_string("hello")
  let len_sel = @Objc2Runtime.sel_register(b"length")
  let missing_sel = @Objc2Runtime.sel_register(b"nonExistentObjc2ProbeSel:")
  assert_true(@Objc2Runtime.object_responds_to_selector(s, len_sel))
  assert_false(@Objc2Runtime.object_responds_to_selector(s, missing_sel))
  let cls = @Objc2Runtime.object_class(s).unwrap()
  assert_true(cls.name_str().length() > 0)
  assert_true(@Objc2Runtime.object_is_kind_of(s, cls))

  // Static _NSConcreteGlobalBlock no-op blocks: callable, copyable without heap churn,
  // and carry valid signatures.
  let bv = @Objc2Runtime.block_noop_void()
  let bi = @Objc2Runtime.block_noop_id()
  let bb = @Objc2Runtime.block_noop_bool()
  let bbi = @Objc2Runtime.block_noop_bool_id()
  @Objc2Runtime.block_call_void(bv)
  @Objc2Runtime.block_call_id(bi, Some(s))
  @Objc2Runtime.block_call_bool(bb, true)
  @Objc2Runtime.block_call_bool_id(bbi, true, Some(s))
  for _ in 0..<1000 {
    let copied = @Objc2Runtime.block_copy(bv).unwrap()
    assert_true(
      @Objc2Runtime.block_as_object(copied) == @Objc2Runtime.block_as_object(bv),
    )
  }
}

///|
test "Object::raw_ptr and MainThreadEventQueue push/drain/close lifecycle" {
  let s = @Objc2Runtime.nsstring_from_string("raw-ptr-probe")
  let p = s.raw_ptr()
  defer @Objc2Runtime.keep_alive(s)
  assert_false(p.is_null())
  assert_true(p == @Objc2Runtime.object_raw_ptr(s))

  let received : Array[(Int32, Int32, Int32, String)] = []
  let q = @Objc2Runtime.MainThreadEventQueue::new(fn(k, a1, a2, txt) {
    received.push((k, a1, a2, txt))
  })
  assert_true(q.is_active())
  assert_false(q.raw_handle().is_null())
  assert_true(q.push(1, arg1=10, arg2=20, text="hello"))
  assert_true(q.push(2, arg1=30, arg2=40))
  assert_eq(q.drain(), 2)
  assert_eq(received, [(1, 10, 20, "hello"), (2, 30, 40, "")])

  q.close()
  q.close() // idempotent
  assert_false(q.is_active())
  assert_false(q.push(3, text="after-close"))
  assert_eq(q.drain(), 0)
}

///|
test "ClassDecl throwing -init cleans up host and gil_sources" {
  // 1. Native ObjC throwing -init (NSKeyedUnarchiver throws NSInvalidArgumentException on -init).
  let inv_cls = @Objc2Runtime.Class::lookup(b"NSKeyedUnarchiver").unwrap()
  let throwing_decl = @Objc2Runtime.ClassDecl::new(
    "Obc2ThrowingInitProbe",
    superclass=inv_cls,
  )
  assert_true(throwing_decl.register() is Some(_))
  // 2. MoonBit ClassDecl -init returning None (also leaves allocated alive until objc2_class_new cleans it).
  let nil_decl = @Objc2Runtime.ClassDecl::new("Obc2NilInitProbe").with_methods(fn(
    m,
  ) {
    m.add_id("init", fn(_me) { None })
  })
  assert_true(nil_decl.register() is Some(_))

  // First call installs default host if needed; subsequent failing creations must not leak gil_sources.
  let _ = throwing_decl.instance()
  let _ = @Objc2Runtime.take_exception()
  let _ = nil_decl.instance()
  @Objc2Runtime.drain_deferred_releases()
  let before = @Objc2Runtime.gil_source_count()
  for _ in 0..<8 {
    assert_true(throwing_decl.instance() is None)
    assert_true(@Objc2Runtime.take_exception() is Some(_))
    assert_true(nil_decl.instance() is None)
  }
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(@Objc2Runtime.gil_source_count(), before)
}

///|
test "P1-18: Invocation set_return_object respects owning selector families (new/copy)" {
  let decl = @Objc2Runtime.ClassDecl::new("Obc2InvOwningRetProbe").with_methods(fn(
      m,
    ) {
      m
      .add_invocation("newOwnedText", b"@@:", fn(_me, inv) {
        let s = @Objc2Runtime.nsstring_from_string("inv-new-owned")
        inv.set_return_object(Some(s))
      })
      .add_invocation("copyOwnedText", b"@@:", fn(_me, inv) {
        let s = @Objc2Runtime.nsstring_from_string("inv-copy-owned")
        inv.set_return_object(Some(s))
      })
      .add_invocation("borrowedText", b"@@:", fn(_me, inv) {
        let s = @Objc2Runtime.nsstring_from_string("inv-borrowed")
        inv.set_return_object(Some(s))
      })
    },
  )
  let obj = decl.instance().unwrap()
  // Escape returned objects out of an inner autoreleasepool: owning families
  // (+1) must survive pool drain without over-release or UAF.
  let mut new_out : @Objc2Runtime.Object? = None
  let mut copy_out : @Objc2Runtime.Object? = None
  let mut other_out : @Objc2Runtime.Object? = None
  @Objc2Runtime.autoreleasepool(fn() {
    new_out = @Objc2Runtime.msg_send_id_object(
      obj,
      ext_sel("newOwnedText"),
      @Objc2Runtime.New,
    )
    copy_out = @Objc2Runtime.msg_send_id_object(
      obj,
      ext_sel("copyOwnedText"),
      @Objc2Runtime.Copy,
    )
    other_out = @Objc2Runtime.msg_send_id_object(
      obj,
      ext_sel("borrowedText"),
      @Objc2Runtime.Other,
    )
  })
  assert_eq(@Objc2Runtime.nsstring_to_string(new_out.unwrap()), "inv-new-owned")
  assert_eq(
    @Objc2Runtime.nsstring_to_string(copy_out.unwrap()),
    "inv-copy-owned",
  )
  assert_eq(
    @Objc2Runtime.nsstring_to_string(other_out.unwrap()),
    "inv-borrowed",
  )
}

///|
test "P0-15..P2-11: bg block pin, NSData zero-pool + catch, super null cls, _error early stash, async deferred release" {
  // P0-15: background-thread invocation of comparator/predicate/id_bool/id_id_stop/bool/i64/id_id_id
  // where closures perform ObjC sends (releasing GIL) must keep closures pinned.
  let bg_hits = Ref(0)
  let probe_str = @Objc2Runtime.nsstring_from_string("pin-probe")
  let (blk_bool, blk_i64, blk_cmp, blk_pred, blk_id_bool, blk_stop, driver) = @Objc2Runtime.with_any_thread_block(fn() {
      let blk_bool = @Objc2Runtime.block_bool(fn(flag) {
        if flag {
          ignore(@Objc2Runtime.nsstring_to_string(probe_str))
          bg_hits.val = bg_hits.val + 1
        }
      }).unwrap()
      let blk_i64 = @Objc2Runtime.block_i64(fn(v) {
        if v == 7L {
          ignore(@Objc2Runtime.nsstring_to_string(probe_str))
          bg_hits.val = bg_hits.val + 1
        }
      }).unwrap()
      let blk_cmp = @Objc2Runtime.block_comparator(fn(a, b) {
        ignore(a)
        ignore(b)
        ignore(@Objc2Runtime.nsstring_to_string(probe_str))
        bg_hits.val = bg_hits.val + 1
        0L
      }).unwrap()
      let blk_pred = @Objc2Runtime.block_predicate(fn(a) {
        ignore(a)
        ignore(@Objc2Runtime.nsstring_to_string(probe_str))
        bg_hits.val = bg_hits.val + 1
        true
      }).unwrap()
      let blk_id_bool = @Objc2Runtime.block_id_bool(fn(a, f) {
        ignore(a)
        if f {
          ignore(@Objc2Runtime.nsstring_to_string(probe_str))
          bg_hits.val = bg_hits.val + 1
        }
      }).unwrap()
      let blk_stop = @Objc2Runtime.block_id_id_stop(fn(k, v) {
        ignore(k)
        ignore(v)
        ignore(@Objc2Runtime.nsstring_to_string(probe_str))
        bg_hits.val = bg_hits.val + 1
        true
      }).unwrap()
      let driver = @Objc2Runtime.block_void(fn() {
        @Objc2Runtime.block_call_bool(blk_bool, true)
        @Objc2Runtime.block_call_i64(blk_i64, 7L)
        ignore(
          @Objc2Runtime.block_call_comparator(
            blk_cmp,
            Some(probe_str),
            Some(probe_str),
          ),
        )
        ignore(@Objc2Runtime.block_call_predicate(blk_pred, Some(probe_str)))
        @Objc2Runtime.block_call_id_bool(blk_id_bool, Some(probe_str), true)
        ignore(
          @Objc2Runtime.block_call_id_id_stop(
            blk_stop,
            Some(probe_str),
            Some(probe_str),
          ),
        )
      }).unwrap()
      (blk_bool, blk_i64, blk_cmp, blk_pred, blk_id_bool, blk_stop, driver)
    },
  )
  ignore((blk_bool, blk_i64, blk_cmp, blk_pred, blk_id_bool, blk_stop))
  let grp = @Objc2Runtime.stress_dispatch_start(driver, 2, 2)
  @Objc2Runtime.stress_dispatch_wait(grp)
  assert_eq(bg_hits.val, 24)

  // P1-21: nsdata_from_bytes_slice (+1 alloc/init, no root autoreleasepool buildup),
  // nsmutabledata_append_bytes_slice catches NSException on immutable NSData,
  // and cfstring_from_string handles empty string safely.
  @Objc2Runtime.autoreleasepool(fn() raise {
    let immut = @Objc2Runtime.nsdata_from_bytes_slice(b"abcdef", 1, 4)
    assert_eq(@Objc2Runtime.retain_count(immut), 1L)
    @Objc2Runtime.nsmutabledata_append_bytes_slice(immut, b"xyz", 0, 3)
    assert_true(@Objc2Runtime.take_exception() is Some(_))
  })
  let empty_cf = @Objc2Runtime.cfstring_from_string("").unwrap()
  assert_eq(@Objc2Runtime.cfstring_to_string(empty_cf.raw()), "")
  empty_cf.release()

  // P1-22: msg_send_super_id with null superclass + Init family must not leak receiver retain.
  let raw_obj = @Objc2Runtime.msg_send_id(
    @Objc2Runtime.class_get(b"NSObject"),
    ext_sel("new"),
    @Objc2Runtime.New,
  ).unwrap()
  let rc_before = @Objc2Runtime.retain_count(raw_obj)
  let null_cls = @Objc2Runtime.class_get(b"NoSuchClassObjc2SuperNullProbe")
  assert_true(
    @Objc2Runtime.msg_send_super_id(
      raw_obj,
      null_cls,
      ext_sel("init"),
      @Objc2Runtime.Init,
    )
    is None,
  )
  assert_eq(@Objc2Runtime.retain_count(raw_obj), rc_before)

  // P1-23: *_error trampolines stash missingError on early return (null sel / null cls).
  assert_false(
    @Objc2Runtime.msg_send_bool_error(raw_obj, @Objc2Runtime.Sel::null()),
  )
  let bool_err_raised = try {
    @Objc2Runtime.check_nserror()
    false
  } catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  }
  assert_true(bool_err_raised)

  assert_true(
    @Objc2Runtime.msg_send_id_object_error(
      raw_obj,
      @Objc2Runtime.Sel::null(),
      @Objc2Runtime.Other,
    )
    is None,
  )
  let id_err_raised = try {
    @Objc2Runtime.check_nserror()
    false
  } catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  }
  assert_true(id_err_raised)

  // P1-20: AsyncBox and AsyncStream holding ObjC objects defer release under GIL safely.
  let async_deallocs = Ref(0)
  let drop_async_holders = fn() {
    let bx = @Objc2Runtime.AsyncBox::new()
    let t1 = @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSObject"),
      ext_sel("new"),
      @Objc2Runtime.New,
    ).unwrap()
    let o1 = @Objc2Runtime.on_dealloc(t1, fn() {
      async_deallocs.val = async_deallocs.val + 1
    })
    bx.cancel_with(t1)
    ignore(o1)
    let st = @Objc2Runtime.AsyncStream::new()
    let t2 = @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSObject"),
      ext_sel("new"),
      @Objc2Runtime.New,
    ).unwrap()
    let o2 = @Objc2Runtime.on_dealloc(t2, fn() {
      async_deallocs.val = async_deallocs.val + 1
    })
    @Objc2Runtime.block_call_id(st.block_id(), Some(t2))
    ignore(o2)
  }
  drop_async_holders()
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(async_deallocs.val, 2)

  // P2-11: Overwriting register_default / with_factory releases previous host/factory cleanly.
  let ow_cls_name = "Obc2OverwriteHostFactoryProbe"
  let d1 = @Objc2Runtime.ClassDecl::new(ow_cls_name)
    .with_methods(fn(m) { m.add_i64("ver", fn(_me) { 1L }) })
    .with_factory(fn(_me) {
      @Objc2Runtime.Methods::new().add_i64("ver", fn(_me) { 10L })
    })
  let ow_cls = d1.register_default().unwrap()
  let d2 = @Objc2Runtime.ClassDecl::new(ow_cls_name)
    .with_methods(fn(m) { m.add_i64("ver", fn(_me) { 2L }) })
    .with_factory(fn(_me) {
      @Objc2Runtime.Methods::new().add_i64("ver", fn(_me) { 20L })
    })
  ignore(d2.register_default())
  let inst = @Objc2Runtime.msg_send_id(
    ow_cls,
    ext_sel("new"),
    @Objc2Runtime.New,
  ).unwrap()
  assert_eq(@Objc2Runtime.msg_send_i64(inst, ext_sel("ver")), 20L)
}

///|
test "RT-P1-2 & RT-P2-1 & GATE-4: deferred block/CF/fast_enum finalizers, C-string bytes send, and Waker stress" {
  // RT-P2-1: msg_send_bool_bytes_class handles non-NUL-terminated raw Bytes safely
  let cls = @Objc2Runtime.class_get(b"NSObject")
  let ok = @Objc2Runtime.msg_send_bool_bytes_class(
    cls,
    ext_sel("respondsToSelector:"),
    b"description",
  )
  ignore(ok)

  // RT-P1-2: Blocks, CF boxes, and fast-enum iterators dropped while GIL is held
  // defer release safely and complete cleanly upon drain_deferred_releases().
  let block_drops : Ref[Int32] = { val: 0, }
  let waker_fires : Ref[Int32] = { val: 0, }
  let waker = @Objc2Runtime.MainLoopWaker::new(fn() { waker_fires.val += 1 })
  defer waker.close()
  let arr_cls = @Objc2Runtime.class_get(b"NSArray")
  let empty_arr = @Objc2Runtime.msg_send_id(
    arr_cls,
    ext_sel("array"),
    @Objc2Runtime.Other,
  ).unwrap()
  for _ in 0..<32 {
    let blk = @Objc2Runtime.block_void(fn() { block_drops.val += 1 }).unwrap()
    @Objc2Runtime.block_call_void(blk)
    let cf = @Objc2Runtime.bridge_to_cf(empty_arr)
    ignore(cf.is_released())
    let it = @Objc2Runtime.FastEnumerator::new(empty_arr)
    ignore(it.next())
    waker.wake()
  }
  @Objc2Runtime.drain_deferred_releases()
  @Objc2Runtime.pump_main_run_loop_ms(20)
  assert_eq(block_drops.val, 32)
  assert_true(waker_fires.val >= 1)
}

///|
test "§23.4 R7: MainOnly void Block invoked on background GCD hops to main thread with 0 foreign entries" {
  let ran_on_main = Ref(0)
  @Objc2Runtime.main_hop_reset()
  @Objc2Runtime.foreign_entry_reset()
  @Objc2Runtime.affinity_violation_reset()
  // Default MainOnly void Block (NOT wrapped in with_any_thread_block)
  let main_only_blk = @Objc2Runtime.block_void(fn() {
    if @Objc2Runtime.is_main_thread() {
      ran_on_main.val += 1
    }
  }).unwrap()
  let grp = @Objc2Runtime.stress_dispatch_start(main_only_blk, 2, 4)
  @Objc2Runtime.stress_dispatch_wait(grp)
  // Pump main runloop so all 8 hopped invocations drain on the main queue
  for _ in 0..<50 {
    if ran_on_main.val >= 8 {
      break
    }
    @Objc2Runtime.pump_main_run_loop_ms(10)
  }
  assert_eq(ran_on_main.val, 8)
  assert_eq(@Objc2Runtime.main_hop_count(), 8L)
  assert_eq(@Objc2Runtime.foreign_entry_count(), 0L)
  assert_eq(@Objc2Runtime.affinity_violation_count(), 0L)
}

///|
test "§23.4 R7: MainOnly non-hoppable ret_id Block on background GCD returns nil and increments violation count" {
  @Objc2Runtime.with_affinity_abort(false, fn() raise {
    @Objc2Runtime.affinity_violation_reset()
    defer @Objc2Runtime.affinity_violation_reset()
    let ran = Ref(false)
    let got_some = Ref(false)
    let main_only_ret = @Objc2Runtime.block_ret_id(fn() {
      ran.val = true
      Some(@Objc2Runtime.nsstring_from_string("should-not-run"))
    }).unwrap()
    let caller = @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() {
        let r = @Objc2Runtime.block_call_ret_id(main_only_ret)
        if r is Some(_) {
          got_some.val = true
        }
      })
    }).unwrap()
    let grp = @Objc2Runtime.stress_dispatch_start(caller, 1, 1)
    @Objc2Runtime.stress_dispatch_wait(grp)
    assert_false(ran.val)
    assert_false(got_some.val)
    assert_eq(@Objc2Runtime.affinity_violation_count(), 1L)
  })
}

///|
fn run_any_thread_registry_churn(hits : Ref[Int32]) -> Unit {
  let driver = @Objc2Runtime.with_any_thread_block(fn() {
    @Objc2Runtime.block_void(fn() {
      // Background-created block auto-registers in any_thread table and unregisters on dispose
      let inner = @Objc2Runtime.block_void(fn() { hits.val += 1 }).unwrap()
      @Objc2Runtime.block_call_void(inner)
    })
  }).unwrap()
  let grp = @Objc2Runtime.stress_dispatch_start(driver, 4, 250)
  @Objc2Runtime.stress_dispatch_wait(grp)
}

///|
test "§23.4 R7: any_thread Block registry churn returns to len==0 with bounded cap" {
  let baseline_len = @Objc2Runtime.any_thread_registry_len()
  let hits = Ref(0)
  run_any_thread_registry_churn(hits)
  // Drain deferred block releases on main thread so driver & all inner blocks unregister
  @Objc2Runtime.drain_deferred_releases()
  @Objc2Runtime.pump_main_run_loop_ms(20)
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(hits.val, 1000)
  assert_eq(@Objc2Runtime.any_thread_registry_len(), baseline_len)
  // Registry capacity stays bounded (tombstones trigger in-place rehash, no
  // unbounded growth). Up to all 1000 inner Blocks can be live at once when
  // their wrapper releases wait for the main-thread drain (slow ASan runs),
  // and the table grows only while len * 4 >= cap.
  assert_true(@Objc2Runtime.any_thread_registry_cap() <= 8192L)
}

///|
test "§26: MainOnly void Block hopped then owner disposed before main runs safely skips side effects" {
  let alive = Ref(true)
  let side_effects = Ref(0)
  let ran = Ref(0)
  let blk = @Objc2Runtime.block_void(fn() {
    ran.val += 1
    if alive.val {
      side_effects.val += 1
    }
  }).unwrap()
  let grp = @Objc2Runtime.stress_dispatch_start(blk, 1, 4)
  @Objc2Runtime.stress_dispatch_wait(grp)
  // Owner disposes BEFORE main runloop drains the hopped callbacks
  alive.val = false
  for _ in 0..<50 {
    if ran.val >= 4 {
      break
    }
    @Objc2Runtime.pump_main_run_loop_ms(10)
  }
  assert_eq(ran.val, 4)
  assert_eq(side_effects.val, 0)
}

///|
test "§23 Step 3: MainOnly Block and MainLoopWaker acquire 0 GIL sources" {
  let before = @Objc2Runtime.gil_source_count()
  let blk = @Objc2Runtime.block_void(fn() { () }).unwrap()
  let waker = @Objc2Runtime.MainLoopWaker::new(fn() { () })
  defer waker.close()
  assert_eq(@Objc2Runtime.gil_source_count(), before)
  ignore(blk)
  // Explicit any_thread Block DOES increment gil_source_count by +1
  let any_blk = @Objc2Runtime.with_any_thread_block(fn() {
    @Objc2Runtime.block_void(fn() { () }).unwrap()
  })
  assert_eq(@Objc2Runtime.gil_source_count(), before + 1L)
  ignore(any_blk)
}

///|
test "§25.3 #1: OBJC2_AFFINITY_ABORT=1 child aborts with SIGABRT and names the tag on stderr" {
  @Objc2Runtime.affinity_violation_reset()
  let ran = Ref(false)
  let main_only_ret = @Objc2Runtime.block_ret_id(fn() {
    ran.val = true
    None
  }).unwrap()
  match @Objc2Runtime.affinity_abort_probe(main_only_ret) {
    Signaled(signal~, stderr~) => {
      assert_eq(signal, 6) // SIGABRT
      assert_true(stderr.contains("objc2: fatal: MainOnly Block/IMP"))
      assert_true(stderr.contains("'objc2_block_invoke_ret_id'"))
    }
    Exited(code~, stderr~) =>
      fail("child exited \{code} without aborting: \{stderr}")
    ProbeFailed => fail("affinity_abort_probe: fork/pipe failed")
    // ThreadSanitizer builds cannot start threads after a multi-threaded fork.
    Skipped => ()
  }
  // The violation happened in the child only.
  assert_false(ran.val)
  assert_eq(@Objc2Runtime.affinity_violation_count(), 0L)
}

///|
test "§25.3 #2 (smoke): background-copied Blocks register, release to len==0, bounded cap" {
  let baseline = @Objc2Runtime.any_thread_registry_len()
  let hits = Ref(0)
  let tmpl = @Objc2Runtime.block_void(fn() { hits.val += 1 }).unwrap()
  let r = @Objc2Runtime.stress_any_thread_registry(
    tmpl,
    threads=4,
    iters=2000,
    copies=2,
  )
  assert_eq(r.unregistered, 0L)
  assert_eq(r.final_len, baseline)
  assert_eq(@Objc2Runtime.any_thread_registry_len(), baseline)
  // Live entries never exceed the hand-off rings (4 x 1024 + in flight), and
  // the table grows only while len * 4 >= cap: capacity is bounded by the live
  // set, not by the iteration count.
  assert_true(r.max_cap <= 65536L)
  assert_eq(hits.val, 0)
}

///|
test "§25.3 #3 (smoke): MainOnly Block copied/released off-main keeps its closure refcount" {
  // Capture state so the closure is a heap object (not a static constant).
  let count = Ref(0)
  let tmpl = @Objc2Runtime.block_void(fn() { count.val += 1 }).unwrap()
  let rc0 = @Objc2Runtime.stress_block_closure_rc(tmpl)
  assert_true(rc0 > 0)
  let h = @Objc2Runtime.stress_block_rc_start(tmpl, 4, 5000)
  // The main thread keeps running MoonBit (allocating) while workers churn.
  let acc : Array[String] = []
  while !@Objc2Runtime.stress_block_rc_done(h) {
    acc.push("x\{acc.length()}")
    if acc.length() > 4096 {
      acc.clear()
    }
  }
  @Objc2Runtime.stress_block_rc_wait(h)
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(@Objc2Runtime.stress_block_closure_rc(tmpl), rc0)
  assert_eq(count.val, 0)
}

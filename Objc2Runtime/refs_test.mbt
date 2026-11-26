///|
test "Ref in/out slots round-trip through the C width" {
  let u = Ref(0xDEADBEEFU)
  let b = @Objc2Runtime.ref_u32_buf(u)
  inspect(b.length(), content="4")
  u.val = 0
  @Objc2Runtime.ref_u32_back(b, u)
  inspect(u.val == 0xDEADBEEFU, content="true")
  let s = Ref(-2)
  @Objc2Runtime.ref_i16_back(@Objc2Runtime.ref_i16_buf(s), s)
  inspect(s.val, content="-2")
  let f = Ref(1.5)
  @Objc2Runtime.ref_f32_back(@Objc2Runtime.ref_f32_buf(f), f)
  inspect(f.val, content="1.5")
  let i = Ref(-7L)
  @Objc2Runtime.ref_i64_back(@Objc2Runtime.ref_i64_buf(i), i)
  inspect(i.val, content="-7")
  let t = Ref(true)
  @Objc2Runtime.ref_bool_back(@Objc2Runtime.ref_bool_buf(t), t)
  inspect(t.val, content="true")
  let none : Ref[UInt32]? = None
  inspect(@Objc2Runtime.ref_opt_u32_buf(none).length(), content="0")
}

///|
test "Ptr addresses and pointer-to-pointer slots" {
  let p = @Objc2Runtime.Ptr::from_addr(0x1000L)
  inspect(p.addr(), content="4096")
  inspect(@Objc2Runtime.Ptr::null().addr(), content="0")
  inspect(@Objc2Runtime.ptr_from_addr(0L).is_null(), content="true")
  let r = Ref(p)
  let b = @Objc2Runtime.ref_ptr_buf(r)
  inspect(b.length(), content="8")
  r.val = @Objc2Runtime.Ptr::null()
  @Objc2Runtime.ref_ptr_back(b, r)
  inspect(r.val.addr(), content="4096")
  let empty : @Objc2Runtime.Bitflags[Int32] = @Objc2Runtime.Bitflags::default()
  inspect(empty.bits(), content="0")
}

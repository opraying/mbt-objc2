///|
test "DispatchData: bytes round trip, concat, subrange" {
  let a = @Dispatch.DispatchData::of_bytes(b"hello ")
  let b = @Dispatch.DispatchData::of_bytes(b"world")
  assert_eq(a.size(), 6L)
  assert_eq(a.to_bytes(), b"hello ")
  let ab = a.concat(b)
  assert_eq(ab.size(), 11L)
  assert_eq(ab.to_bytes(), b"hello world")
  assert_eq(ab.subrange(4L, 3L).to_bytes(), b"o w")
  assert_eq(ab.subrange(9L, 100L).to_bytes(), b"ld")
  assert_eq(@Dispatch.DispatchData::of_bytes(b"").to_bytes(), b"")
  assert_eq(@Dispatch.DispatchData::empty().size(), 0L)
  // Through the generic object handle and back.
  let o = ab.as_object()
  assert_eq(@Dispatch.DispatchData::from_object(o).to_bytes(), b"hello world")
  assert_true(
    @Dispatch.DispatchData::adopt(@Objc2Runtime.null_object()) is None,
  )
  let src = b"xxhello worldyy"
  let sliced = @Dispatch.DispatchData::from_bytes_view(src[2:13])
  assert_eq(sliced.to_bytes(), b"hello world")
  assert_eq(@Dispatch.DispatchData::from_bytes_view(src[0:0]).to_bytes(), b"")
}

///|
test "DispatchData::to_bytes single-copy helper handles empty, multi-region, and large payloads" {
  assert_eq(@Dispatch.DispatchData::empty().to_bytes(), b"")
  let p1 = Bytes::makei(1024, fn(i) { (i & 0xFF).to_byte() })
  let p2 = Bytes::makei(2048, fn(i) { ((i * 7 + 1) & 0xFF).to_byte() })
  let p3 = Bytes::makei(1024, fn(i) { ((i * 13 + 5) & 0xFF).to_byte() })
  let combined = @Dispatch.DispatchData::of_bytes(p1)
    .concat(@Dispatch.DispatchData::of_bytes(p2))
    .concat(@Dispatch.DispatchData::of_bytes(p3))
  assert_eq(combined.size(), 4096L)
  let out = combined.to_bytes()
  assert_eq(out.length(), 4096)
  assert_eq(out[0:1024].to_owned(), p1)
  assert_eq(out[1024:3072].to_owned(), p2)
  assert_eq(out[3072:4096].to_owned(), p3)
  let cross = combined.subrange(1020L, 12L).to_bytes()
  assert_eq(cross[0:4].to_owned(), p1[1020:1024].to_owned())
  assert_eq(cross[4:12].to_owned(), p2[0:8].to_owned())
}

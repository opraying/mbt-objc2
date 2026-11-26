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

// Data buffers.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "data: test_bytes" {
  let bytes = b"\x03\x07\x10\x34\x70\x13"
  let data = @Foundation.NSData::from_bytes(bytes)
  assert_eq(data.len(), 6L)
  assert_eq(data.to_bytes(), bytes)
}

///|
test "data: test_no_bytes" {
  let data = @Foundation.NSData::new()
  assert_eq(data.len(), 0L)
  assert_eq(data.to_bytes(), b"")
}

///|
test "NSMutableData::to_bytes" {
  let empty = @Foundation.NSMutableData::from_bytes(b"")
  assert_eq(empty.to_bytes(), b"")
  let m = @Foundation.NSMutableData::from_bytes(b"\x00\x01\x02\x00\xFF")
  assert_eq(m.to_bytes(), b"\x00\x01\x02\x00\xFF")
  m.append_bytes(b"\x0A", length=1UL)
  assert_eq(m.to_bytes(), b"\x00\x01\x02\x00\xFF\x0A")
}

// --------------------------------------------------------- mutable_data.rs

///|
test "mutable_data: test_bytes_mut" {
  let data = port_mdata(b"\x07\x10")
  @Objc2Runtime.ptr_write_bytes(data.__mutableBytes(), b"\x03")
  assert_eq(data.as_nsdata().to_bytes(), b"\x03\x10")
}

///|
test "mutable_data: test_set_len" {
  let data = port_mdata(b"\x07\x10")
  data.set_length(4UL)
  assert_eq(data.as_nsdata().len(), 4L)
  assert_eq(data.as_nsdata().to_bytes(), b"\x07\x10\x00\x00")
  data.set_length(1UL)
  assert_eq(data.as_nsdata().len(), 1L)
  assert_eq(data.as_nsdata().to_bytes(), b"\x07")
}

///|
test "mutable_data: test_append" {
  let data = port_mdata(b"\x07\x10")
  data.append_bytes(b"\x03\x34", length=2UL)
  assert_eq(data.as_nsdata().len(), 4L)
  assert_eq(data.as_nsdata().to_bytes(), b"\x07\x10\x03\x34")
}

///|
test "mutable_data: test_replace" {
  let data = port_mdata(b"\x07\x10")
  data.replace_bytes_in_range_with_bytes_length(
    @Foundation.NSRange::new(0UL, 0UL),
    b"\x03",
    1UL,
  )
  assert_eq(data.as_nsdata().to_bytes(), b"\x03\x07\x10")
  data.replace_bytes_in_range_with_bytes_length(
    @Foundation.NSRange::new(1UL, 1UL),
    b"\x34\x0d",
    2UL,
  )
  assert_eq(data.as_nsdata().to_bytes(), b"\x03\x34\x0d\x10")
  data.replace_bytes_in_range_with_bytes_length(
    @Foundation.NSRange::new(2UL, 2UL),
    b"\x06",
    1UL,
  )
  assert_eq(data.as_nsdata().to_bytes(), b"\x03\x34\x06")
  data.set_data(@Foundation.NSData::from_bytes(b"\x08\x11"))
  assert_eq(data.as_nsdata().to_bytes(), b"\x08\x11")
}

///|
test "mutable_data: test_from_data" {
  let data = @Foundation.NSData::from_bytes(b"\x01\x02")
  let mut_data = @Foundation.NSMutableData::data_with_data(data)
  assert_true(data.is_equal_to_data(mut_data.as_nsdata()))
  mut_data.append_bytes(b"\x03", length=1UL)
  assert_false(data.is_equal_to_data(mut_data.as_nsdata()))
}

///|
test "mutable_data: test_with_capacity" {
  let data = need(@Foundation.NSMutableData::data_with_capacity(5UL), "cap")
  assert_eq(data.as_nsdata().to_bytes(), b"")
  data.append_bytes(b"\x01\x02\x03\x04\x05", length=5UL)
  assert_eq(data.as_nsdata().to_bytes(), b"\x01\x02\x03\x04\x05")
  data.append_bytes(b"\x06\x07", length=2UL)
  assert_eq(data.as_nsdata().to_bytes(), b"\x01\x02\x03\x04\x05\x06\x07")
}

///|
test "mutable_data: test_extend" {
  let data = port_mdata(b"\x01\x02")
  data.append_bytes(b"\x03\x04\x05", length=3UL)
  assert_eq(data.as_nsdata().to_bytes(), b"\x01\x02\x03\x04\x05")
  data.append_data(@Foundation.NSData::from_bytes(b"\x06\x07"))
  assert_eq(data.as_nsdata().to_bytes(), b"\x01\x02\x03\x04\x05\x06\x07")
}

///|
test "NSData::from_bytes_view and NSMutableData::append_bytes_view copy sub-slices" {
  let src = b"\x00\x11\x22\x33\x44\x55\x66\x77\x88"
  let d = @Foundation.NSData::from_bytes_view(src[2:6])
  assert_eq(d.to_bytes(), b"\x22\x33\x44\x55")
  assert_eq(@Foundation.NSData::from_bytes_view(src[3:3]).to_bytes(), b"")
  let m = @Foundation.NSMutableData::data_with_data(d)
  m.append_bytes_view(src[6:9])
  m.append_bytes_view(src[0:0])
  assert_eq(m.to_bytes(), b"\x22\x33\x44\x55\x66\x77\x88")
}

///|
test "NSData::clamped_view slice syntax and ObjCObject::tap" {
  let d = @Foundation.NSData::from_bytes(b"\x00\x11\x22\x33\x44\x55\x66\x77")
  assert_eq(d[2:6].to_bytes(), b"\x22\x33\x44\x55")
  assert_eq(d[:3].to_bytes(), b"\x00\x11\x22")
  assert_eq(d[5:].to_bytes(), b"\x55\x66\x77")
  assert_eq(d[:].to_bytes(), b"\x00\x11\x22\x33\x44\x55\x66\x77")
  assert_eq(d[-3:2].to_bytes(), b"\x00\x11")
  assert_eq(d[4:100].to_bytes(), b"\x44\x55\x66\x77")
  assert_eq(d[100:200].to_bytes(), b"")
  assert_eq(d[6:2].to_bytes(), b"")
  assert_eq(@Foundation.NSData::new()[:].to_bytes(), b"")
  let tapped = @Foundation.NSMutableData::from_bytes(b"\x01").tap(fn(m) {
    m.append_bytes(b"\x02\x03", length=2UL)
  })
  assert_eq(tapped.to_bytes(), b"\x01\x02\x03")
}

// ----------------------------------------------------- attributed_string.rs

///|
/// - **Overlay**: builder-values
///
/// Handwritten NSData entry points (objc2 `data.rs`).

///|
/// `dataWithBytes:length:`. Copies `bytes`.
pub fn NSData::from_bytes(bytes : Bytes) -> NSData {
  NSData::data_with_bytes(bytes, length=bytes.length().to_uint64())
}

///|
/// `dataWithBytes:length:` from a zero-copy `BytesView` slice (no intermediate `Bytes` copy).
pub fn NSData::from_bytes_view(view : BytesView) -> NSData {
  let raw = view.data()
  defer @Objc2Runtime.keep_alive_bytes(raw)
  NSData::from_object(
    @Objc2Runtime.nsdata_from_bytes_slice(
      raw,
      view.start_offset(),
      view.length(),
    ),
  )
}

///|
/// Append the bytes of `view` directly onto `self` (`appendBytes:length:`) with
/// no intermediate `Bytes` copy.
pub fn NSMutableData::append_bytes_view(
  self : NSMutableData,
  view : BytesView,
) -> Unit {
  let raw = view.data()
  defer @Objc2Runtime.keep_alive_bytes(raw)
  @Objc2Runtime.nsmutabledata_append_bytes_slice(
    self.as_object(),
    raw,
    view.start_offset(),
    view.length(),
  )
}

///|
/// New mutable data holding a copy of `bytes`.
pub fn NSMutableData::from_bytes(bytes : Bytes) -> NSMutableData {
  NSMutableData::data_with_bytes(bytes, length=bytes.length().to_uint64())
}

///|
/// Length in bytes (`length`).
pub fn NSData::len(self : NSData) -> Int64 {
  self.length().reinterpret_as_int64()
}

///|
/// `true` when the data has no bytes.
pub fn NSData::is_empty(self : NSData) -> Bool {
  self.len() == 0L
}

///|
/// Copy of the buffer (`getBytes:length:`). Empty data → empty `Bytes`.
pub fn NSData::to_bytes(self : NSData) -> Bytes {
  let n = self.len()
  if n == 0L {
    b""
  } else {
    let buf = Bytes::make(n.to_int(), b'\x00')
    self.get_bytes_length(buf, n.reinterpret_as_uint64())
    buf
  }
}

///|
/// Copy of the mutable buffer (`getBytes:length:`). Empty data → empty `Bytes`.
pub fn NSMutableData::to_bytes(self : NSMutableData) -> Bytes {
  self.as_nsdata().to_bytes()
}

///|
/// Write the bytes in `self` to `path` (`-[NSData writeToFile:atomically:]`).
pub fn[S : ToNSString] NSData::write_to_file(
  self : NSData,
  path : S,
  atomically~ : Bool = true,
) -> Bool {
  self.write_to_file_atomically(path, atomically)
}

///|
/// Return a sub-slice of bytes clamped to `[0, self.len()]` (`nsdata[start:end]`).
#alias("_[_:_]")
pub fn NSData::clamped_view(
  self : NSData,
  start~ : Int32 = 0,
  end? : Int32,
) -> NSData {
  let total = self.len()
  let start64 = start.to_int64()
  let s = if start64 < 0L {
    0L
  } else if start64 > total {
    total
  } else {
    start64
  }
  let end64 = match end {
    Some(v) => v.to_int64()
    None => total
  }
  let e = if end64 < s { s } else if end64 > total { total } else { end64 }
  self.subdata_with_range(
    NSRange::new(s.reinterpret_as_uint64(), (e - s).reinterpret_as_uint64()),
  )
}

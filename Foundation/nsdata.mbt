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
/// Concise zero-copy constructor from a `BytesView` slice (alias of `NSData::from_bytes_view`).
pub fn NSData::of(bytes : BytesView) -> NSData {
  NSData::from_bytes_view(bytes)
}

///|
/// Allocate a zero-initialized `NSMutableData` of `len` bytes.
pub fn NSMutableData::of_length(len : Int32) -> NSMutableData {
  if len < 0 {
    abort("NSMutableData::of_length: negative length")
  }
  match NSMutableData::data_with_length(len.to_uint64()) {
    Some(d) => d
    None => abort("NSMutableData::of_length: allocation failed")
  }
}

///|
/// Borrow the interior read-only byte buffer `(ptr, len)` of `self` safely across `f`.
/// Keeps `self` alive via `defer @Objc2Runtime.keep_alive(self)` so Perceus
/// cannot release the backing `NSData` while `f` reads from `ptr`.
/// Propagates any error raised by `f` (`raise?`).
pub fn[R] NSData::with_bytes_raw(
  self : NSData,
  f : (@Objc2Runtime.Ptr, Int32) -> R raise?,
) -> R raise? {
  let len = self.length().to_int()
  let ptr = if len == 0 { @Objc2Runtime.Ptr::null() } else { self.__bytes() }
  defer @Objc2Runtime.keep_alive(self)
  f(ptr, len)
}

///|
/// Borrow the interior mutable byte buffer `(ptr, len)` of `self` safely across `f`.
/// Keeps `self` alive via `defer @Objc2Runtime.keep_alive(self)` so Perceus
/// cannot release the backing `NSMutableData` while `f` reads or mutates `ptr`.
/// Propagates any error raised by `f` (`raise?`).
pub fn[R] NSMutableData::with_mutable_bytes_raw(
  self : NSMutableData,
  f : (@Objc2Runtime.Ptr, Int32) -> R raise?,
) -> R raise? {
  let len = self.as_nsdata().length().to_int()
  let ptr = if len == 0 {
    @Objc2Runtime.Ptr::null()
  } else {
    self.__mutableBytes()
  }
  defer @Objc2Runtime.keep_alive(self)
  f(ptr, len)
}

///|
/// Copy `len` bytes starting at `offset` into fresh MoonBit `Bytes`.
/// Bounds-checked and Perceus-safe (no raw pointer exposure).
pub fn NSData::read_bytes(
  self : NSData,
  len : Int32,
  offset~ : Int32 = 0,
) -> Bytes {
  let total = self.len()
  if offset < 0 || len < 0 || offset.to_int64() + len.to_int64() > total {
    abort(
      "NSData::read_bytes: slice [\{offset}..\{offset + len}] out of bounds (len=\{total})",
    )
  }
  if len == 0 {
    return b""
  }
  self.with_bytes_raw(fn(ptr, _) {
    @Objc2Runtime.ptr_read_bytes(
      @Objc2Runtime.ptr_offset(ptr, offset.to_int64()),
      len,
    )
  })
}

///|
/// Write `bytes` directly into `self` starting at `offset` with zero intermediate
/// `Bytes` copy. Bounds-checked and Perceus-safe (no raw pointer exposure).
pub fn NSMutableData::write_bytes(
  self : NSMutableData,
  bytes : BytesView,
  offset~ : Int32 = 0,
) -> Unit {
  let total = self.as_nsdata().len()
  let n = bytes.length()
  if offset < 0 || offset.to_int64() + n.to_int64() > total {
    abort(
      "NSMutableData::write_bytes: slice [\{offset}..\{offset + n}] out of bounds (len=\{total})",
    )
  }
  if n == 0 {
    return
  }
  self.with_mutable_bytes_raw(fn(ptr, _) {
    @Objc2Runtime.ptr_write_bytes_view(
      @Objc2Runtime.ptr_offset(ptr, offset.to_int64()),
      bytes,
    )
  })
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

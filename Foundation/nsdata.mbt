///|
/// Handwritten NSData entry points (objc2 `data.rs`).

///|
/// `dataWithBytes:length:`. Copies `bytes`.
pub fn NSData::from_bytes(bytes : Bytes) -> NSData {
  NSData::data_with_bytes(bytes, length=bytes.length().to_uint64())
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
  atomically? : Bool = true,
) -> Bool {
  self.write_to_file_atomically(path, atomically)
}
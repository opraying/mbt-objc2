///|
/// Handwritten NSUUID constructors / conversions (objc2 `uuid.rs`).

///|
/// Generate a new random v4 `NSUUID` (`+[NSUUID new]`).
pub fn NSUUID::random() -> NSUUID? {
  NSUUID::new()
}

///|
/// Parse an `NSUUID` from a canonical 36-character UUID string (`initWithUUIDString:`).
/// Returns `None` if `s` is not a valid UUID string.
pub fn NSUUID::from_string(s : String) -> NSUUID? {
  match NSUUID::alloc() {
    None => None
    Some(u) => u.init_with_uuid_string(NSString::of(s))
  }
}

///|
/// Return the canonical 36-character uppercase UUID string (`-[NSUUID UUIDString]`).
pub fn NSUUID::to_str(self : NSUUID) -> String {
  match self.uuid_string() {
    Some(s) => s.to_str()
    None => ""
  }
}

///|
/// Construct the nil UUID (`00000000-0000-0000-0000-000000000000`).
pub fn NSUUID::nil() -> NSUUID? {
  NSUUID::from_bytes(Bytes::make(16, b'\x00'))
}

///|
/// Construct an `NSUUID` from 16 raw bytes (`initWithUUIDBytes:`).
/// Returns `None` if `bytes` has fewer than 16 bytes.
pub fn NSUUID::from_bytes(bytes : Bytes) -> NSUUID? {
  if bytes.length() < 16 {
    None
  } else {
    match NSUUID::alloc() {
      None => None
      Some(u) => u.init_with_uuid_bytes(bytes)
    }
  }
}

///|
/// Extract the 16 raw bytes of this `NSUUID` (`getUUIDBytes:`).
pub fn NSUUID::to_bytes(self : NSUUID) -> Bytes {
  let buf = Bytes::make(16, b'\x00')
  self.get_uuid_bytes(buf)
  buf
}

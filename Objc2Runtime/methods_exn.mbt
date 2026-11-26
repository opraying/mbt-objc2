///|
/// Fluent `Methods::add_protocol_*` variants. The plain forms return
/// `Result[Methods, String]` (the protocol's encoding did not match the
/// trampoline); these return `Methods` and abort with that message instead,
/// so a chain of `add_*` calls stays fluent:
///
/// ```moonbit
/// Methods::new()
///   .add_void_id("refresh:", on_refresh)
///   .add_protocol_void_id_exn(menu_delegate, "menuWillOpen:", on_open)
/// ```
///
/// A mismatch is a programming error (wrong `add_*` shape for the selector),
/// so aborting at class-definition time is the intended failure mode.

///|
fn methods_exn(
  what : String,
  name : String,
  r : Result[Methods, String],
) -> Methods {
  match r {
    Ok(m) => m
    Err(why) => {
      let msg = "Methods::\{what}(\{name}): \{why}"
      println(msg)
      abort(msg)
    }
  }
}

///|
/// `add_protocol_void` that aborts on a protocol encoding mismatch.
pub fn Methods::add_protocol_void_exn(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object) -> Unit,
) -> Methods {
  methods_exn("add_protocol_void", name, self.add_protocol_void(proto, name, f))
}

///|
/// `add_protocol_void_id` that aborts on a protocol encoding mismatch.
pub fn Methods::add_protocol_void_id_exn(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?) -> Unit,
) -> Methods {
  methods_exn(
    "add_protocol_void_id",
    name,
    self.add_protocol_void_id(proto, name, f),
  )
}

///|
/// `add_protocol_bool_id` that aborts on a protocol encoding mismatch.
pub fn Methods::add_protocol_bool_id_exn(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?) -> Bool,
) -> Methods {
  methods_exn(
    "add_protocol_bool_id",
    name,
    self.add_protocol_bool_id(proto, name, f),
  )
}

///|
/// `add_protocol_id_id_id_i64` that aborts on a protocol encoding mismatch.
pub fn Methods::add_protocol_id_id_id_i64_exn(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?, Object?, Int64) -> Object?,
) -> Methods {
  methods_exn(
    "add_protocol_id_id_id_i64",
    name,
    self.add_protocol_id_id_id_i64(proto, name, f),
  )
}

///|
/// `add_protocol_i64` that aborts on a protocol encoding mismatch.
pub fn Methods::add_protocol_i64_exn(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object) -> Int64,
) -> Methods {
  methods_exn("add_protocol_i64", name, self.add_protocol_i64(proto, name, f))
}

///|
/// `add_protocol_i64_id` that aborts on a protocol encoding mismatch.
pub fn Methods::add_protocol_i64_id_exn(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?) -> Int64,
) -> Methods {
  methods_exn(
    "add_protocol_i64_id",
    name,
    self.add_protocol_i64_id(proto, name, f),
  )
}

///|
/// `add_protocol_void_id_size` that aborts on a protocol encoding mismatch.
pub fn Methods::add_protocol_void_id_size_exn(
  self : Methods,
  proto : Protocol,
  name : String,
  f : (Object, Object?, Double, Double) -> Unit,
) -> Methods {
  methods_exn(
    "add_protocol_void_id_size",
    name,
    self.add_protocol_void_id_size(proto, name, f),
  )
}

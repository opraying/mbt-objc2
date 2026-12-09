///|
/// - **Overlay**: raii-async
///
/// Dispatch I/O channels (`dispatch_io_t` / `OS_dispatch_io`) and the
/// one-shot `dispatch_read` / `dispatch_write`. Handlers are MoonBit
/// closures run on the given queue; data arrives as `DispatchData`.
///
/// A channel owns its file descriptor until it is closed and its cleanup
/// handler has run; `with_path` channels open and close the file themselves.

///|
/// Channel kind for `DispatchIO::stream` / `with_path`.
#derive(Eq)
pub(all) enum DispatchIOType {
  /// `DISPATCH_IO_STREAM`: sequential; offsets are ignored.
  Stream
  /// `DISPATCH_IO_RANDOM`: seekable file; offsets are absolute.
  Random
}

///|
pub extend DispatchIOType with Eq::{equal, not_equal}

///|
fn DispatchIOType::code(self : DispatchIOType) -> Int32 {
  match self {
    Stream => 0
    Random => 1
  }
}

///|
/// Dispatch I/O channel (`dispatch_io_t`).
pub struct DispatchIO(@Objc2Runtime.Object)

///|
#borrow(queue, cleanup)
extern "C" fn objc2_dispatch_io_create_ffi(
  kind : Int32,
  fd : Int32,
  queue : @Objc2Runtime.Object,
  cleanup : @Objc2Runtime.Block,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_io_create"

///|
#borrow(path, queue, cleanup)
extern "C" fn objc2_dispatch_io_create_with_path_ffi(
  kind : Int32,
  path : Bytes,
  oflag : Int32,
  mode : Int32,
  queue : @Objc2Runtime.Object,
  cleanup : @Objc2Runtime.Block,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_io_create_with_path"

///|
#borrow(channel, queue, handler)
extern "C" fn objc2_dispatch_io_read_ffi(
  channel : @Objc2Runtime.Object,
  offset : Int64,
  length : Int64,
  queue : @Objc2Runtime.Object,
  handler : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_io_read"

///|
#borrow(channel, data, queue, handler)
extern "C" fn objc2_dispatch_io_write_ffi(
  channel : @Objc2Runtime.Object,
  offset : Int64,
  data : @Objc2Runtime.Object,
  queue : @Objc2Runtime.Object,
  handler : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_io_write"

///|
#borrow(channel)
extern "C" fn objc2_dispatch_io_close_ffi(
  channel : @Objc2Runtime.Object,
  stop : Int32,
) -> Unit = "objc2_dispatch_io_close"

///|
#borrow(channel)
extern "C" fn objc2_dispatch_io_set_water_ffi(
  channel : @Objc2Runtime.Object,
  high : Int32,
  bytes : Int64,
) -> Unit = "objc2_dispatch_io_set_water"

///|
#borrow(channel)
extern "C" fn objc2_dispatch_io_get_descriptor_ffi(
  channel : @Objc2Runtime.Object,
) -> Int32 = "objc2_dispatch_io_get_descriptor"

///|
#borrow(queue, handler)
extern "C" fn objc2_dispatch_read_ffi(
  fd : Int32,
  length : Int64,
  queue : @Objc2Runtime.Object,
  handler : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_read"

///|
#borrow(data, queue, handler)
extern "C" fn objc2_dispatch_write_ffi(
  fd : Int32,
  data : @Objc2Runtime.Object,
  queue : @Objc2Runtime.Object,
  handler : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_write"

///|
pub impl @Objc2Runtime.ObjCObject for DispatchIO with fn as_object(self) {
  self.0
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchIO with fn from_object(obj) {
  DispatchIO(obj)
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchIO with fn static_class() {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"OS_dispatch_io"))
}

///|
pub extend DispatchIO with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl Eq for DispatchIO with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.0, other.0)
}

///|
pub extend DispatchIO with Eq::{equal, not_equal}

///|
pub impl Hash for DispatchIO with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.0))
}

///|
pub extend DispatchIO with Hash::{hash_combine, hash}

///|
pub impl Show for DispatchIO with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.0))
}

///|
pub extend DispatchIO with Show::{output, to_string}

///|
/// Adopt a `dispatch_io_t`; `None` for NULL.
pub fn DispatchIO::adopt(p : @Objc2Runtime.NullableObject) -> DispatchIO? {
  @Objc2Runtime.adopt_object(p).map(fn(obj) { DispatchIO(obj) })
}

///|
fn io_cleanup_block(
  queue : DispatchQueue,
  cleanup : ((Int32) -> Unit)?,
) -> @Objc2Runtime.Block {
  let f = match cleanup {
    Some(f) => f
    None => fn(_e) { () }
  }
  match
    queue.with_block_affinity(fn() {
      @Objc2Runtime.block_i64(fn(e) { f(e.to_int()) })
    }) {
    Some(b) => b
    None => abort("block_i64 returned None")
  }
}

///|
/// `(done, data, errno)` handler as one Block: the C side packs
/// `errno << 1 | done` into the `Int64` lane.
fn io_handler_block(
  queue : DispatchQueue,
  handler : (Bool, DispatchData?, Int32) -> Unit,
) -> @Objc2Runtime.Block {
  let block = queue.with_block_affinity(fn() {
    @Objc2Runtime.block_i64_id(fn(packed, data) {
      let done = (packed & 1L) != 0L
      let err = (packed >> 1).to_int()
      let data = match data {
        Some(o) => Some(@Objc2Runtime.ObjCObject::from_object(o))
        None => None
      }
      handler(done, data, err)
    })
  })
  match block {
    Some(b) => b
    None => abort("block_i64_id returned None")
  }
}

///|
/// A channel over an open file descriptor (`dispatch_io_create`). The
/// channel takes control of `fd` until `cleanup(errno)` runs on `queue`
/// (after `close` and every pending operation); close `fd` there if you
/// own it. `None` when libdispatch refuses (bad descriptor).
pub fn DispatchIO::stream(
  fd : Int32,
  queue : DispatchQueue,
  kind~ : DispatchIOType = Stream,
  cleanup? : (Int32) -> Unit,
) -> DispatchIO? {
  DispatchIO::adopt(
    objc2_dispatch_io_create_ffi(
      kind.code(),
      fd,
      queue.as_object(),
      io_cleanup_block(queue, cleanup),
    ),
  )
}

///|
/// A channel that opens `path` itself (`dispatch_io_create_with_path`,
/// lazily, on first use) with `open(2)` `oflag` / `mode` and closes it after
/// `close`. `path` must be absolute.
pub fn DispatchIO::with_path(
  path : String,
  oflag : Int32,
  queue : DispatchQueue,
  mode~ : Int32 = 0o644,
  kind~ : DispatchIOType = Random,
  cleanup? : (Int32) -> Unit,
) -> DispatchIO? {
  DispatchIO::adopt(
    objc2_dispatch_io_create_with_path_ffi(
      kind.code(),
      dispatch_string_to_utf8(path),
      oflag,
      mode,
      queue.as_object(),
      io_cleanup_block(queue, cleanup),
    ),
  )
}

///|
/// Read up to `length` bytes (`-1`: to EOF) at `offset` (ignored for
/// `Stream`) (`dispatch_io_read`). `handler(done, data, errno)` runs on
/// `queue` one or more times; the last call has `done = true`, and
/// `errno != 0` reports a failure (`ECANCELED` after `close(stop=true)`).
pub fn DispatchIO::read(
  self : DispatchIO,
  offset : Int64,
  length : Int64,
  queue : DispatchQueue,
  handler : (Bool, DispatchData?, Int32) -> Unit,
) -> Unit {
  objc2_dispatch_io_read_ffi(
    self.0,
    offset,
    length,
    queue.as_object(),
    io_handler_block(queue, handler),
  )
}

///|
/// Write `data` at `offset` (`dispatch_io_write`). `handler(done,
/// remaining, errno)` gets the data not yet written.
pub fn DispatchIO::write(
  self : DispatchIO,
  offset : Int64,
  data : DispatchData,
  queue : DispatchQueue,
  handler : (Bool, DispatchData?, Int32) -> Unit,
) -> Unit {
  objc2_dispatch_io_write_ffi(
    self.0,
    offset,
    data.as_object(),
    queue.as_object(),
    io_handler_block(queue, handler),
  )
}

///|
/// Close the channel (`dispatch_io_close`). `stop = true`
/// (`DISPATCH_IO_STOP`) cancels pending operations (their handlers get
/// `ECANCELED`); otherwise they finish first.
pub fn DispatchIO::close(self : DispatchIO, stop~ : Bool = false) -> Unit {
  objc2_dispatch_io_close_ffi(self.0, if stop { 1 } else { 0 })
}

///|
/// Deliver read data in chunks of at most `bytes` (`dispatch_io_set_high_water`).
pub fn DispatchIO::set_high_water(self : DispatchIO, bytes : Int64) -> Unit {
  objc2_dispatch_io_set_water_ffi(self.0, 1, bytes)
}

///|
/// Deliver read data in chunks of at least `bytes` (`dispatch_io_set_low_water`).
pub fn DispatchIO::set_low_water(self : DispatchIO, bytes : Int64) -> Unit {
  objc2_dispatch_io_set_water_ffi(self.0, 0, bytes)
}

///|
/// The channel's file descriptor (`dispatch_io_get_descriptor`); `-1`
/// before a `with_path` channel has opened its file or after it closed.
pub fn DispatchIO::descriptor(self : DispatchIO) -> Int32 {
  objc2_dispatch_io_get_descriptor_ffi(self.0)
}

///|
/// One-shot read of up to `length` bytes from `fd` (`dispatch_read`;
/// `-1`: to EOF). `handler(data, errno)` runs once on `queue`; `fd` stays open.
pub fn dispatch_read(
  fd : Int32,
  length : Int64,
  queue : DispatchQueue,
  handler : (DispatchData?, Int32) -> Unit,
) -> Unit {
  let block = io_handler_block(queue, fn(_done, data, err) {
    handler(data, err)
  })
  objc2_dispatch_read_ffi(fd, length, queue.as_object(), block)
}

///|
/// One-shot write of `data` to `fd` (`dispatch_write`). `handler(remaining,
/// errno)` runs once on `queue`; `remaining` is `None` when all was written.
pub fn dispatch_write(
  fd : Int32,
  data : DispatchData,
  queue : DispatchQueue,
  handler : (DispatchData?, Int32) -> Unit,
) -> Unit {
  let block = io_handler_block(queue, fn(_done, data, err) {
    handler(data, err)
  })
  objc2_dispatch_write_ffi(fd, data.as_object(), queue.as_object(), block)
}

///|
/// Process exit and POSIX pseudo-terminal (`PtyMaster`) helpers for Darwin.

///|
extern "C" fn mbt_objc2_exit_process_ffi(code : Int32) -> Unit = "mbt_objc2_exit_process"

///|
/// Terminate the current OS process with exit status `code` (`exit(code)`).
pub fn exit_process(code : Int32) -> Unit {
  mbt_objc2_exit_process_ffi(code)
}

///|
/// Error raised by POSIX pseudo-terminal (`PtyMaster`) operations.
#derive(Eq, Debug)
pub(all) suberror PtyError {
  PtyError(errno~ : Int32, message~ : String)
}

///|
pub impl Show for PtyError with fn output(self, logger) {
  let PtyError(errno~, message~) = self
  logger.write_string("PtyError(errno=\{errno}, message=\{message})")
}

///|
pub extend PtyError with Show::{output, to_string}

///|
extern "C" fn objc2_pty_last_errno_ffi() -> Int32 = "objc2_pty_last_errno"

///|
extern "C" fn objc2_pty_strerror_ffi(err : Int32) -> Bytes = "objc2_pty_strerror"

///|
extern "C" fn objc2_pty_open_ffi() -> Int32 = "objc2_pty_open"

///|
extern "C" fn objc2_pty_pts_name_ffi(fd : Int32) -> Bytes = "objc2_pty_pts_name"

///|
#borrow(buf)
extern "C" fn objc2_pty_read_ffi(
  fd : Int32,
  buf : FixedArray[Byte],
  cap : Int32,
) -> Int32 = "objc2_pty_read"

///|
#borrow(bytes)
extern "C" fn objc2_pty_write_slice_ffi(
  fd : Int32,
  bytes : Bytes,
  offset : Int32,
  len : Int32,
) -> Int32 = "objc2_pty_write_slice"

///|
extern "C" fn objc2_pty_set_winsize_ffi(
  fd : Int32,
  cols : Int32,
  rows : Int32,
) -> Int32 = "objc2_pty_set_winsize"

///|
priv type PtyFd

///|
extern "C" fn objc2_pty_fd_wrap_ffi(fd : Int32) -> PtyFd = "objc2_pty_fd_wrap"

///|
#borrow(h)
extern "C" fn objc2_pty_fd_get_ffi(h : PtyFd) -> Int32 = "objc2_pty_fd_get"

///|
#borrow(h)
extern "C" fn objc2_pty_fd_close_ffi(h : PtyFd) -> Unit = "objc2_pty_fd_close"

///|
#borrow(h)
extern "C" fn objc2_pty_fd_keep_alive_ffi(h : PtyFd) -> Unit = "objc2_keep_alive"

///|
fn pty_utf8_to_string(bytes : Bytes) -> String {
  runtime_utf8_to_string(bytes)
}

///|
fn last_pty_error() -> PtyError {
  let err = objc2_pty_last_errno_ffi()
  let msg = pty_utf8_to_string(objc2_pty_strerror_ffi(err))
  PtyError(errno=err, message=msg)
}

///|
/// Owned master side of a POSIX pseudo-terminal (`/dev/ptmx` + `/dev/ttys*`).
/// Automatically closes the underlying file descriptor when garbage-collected
/// if `close()` was not called explicitly.
pub struct PtyMaster {
  priv handle : PtyFd
  priv pts : String
}

///|
/// Open and unlock a new Darwin POSIX pseudo-terminal master (`posix_openpt` +
/// `grantpt` + `unlockpt` + `FD_CLOEXEC`).
pub fn PtyMaster::open() -> PtyMaster raise PtyError {
  let fd = objc2_pty_open_ffi()
  if fd < 0 {
    raise last_pty_error()
  }
  let handle = objc2_pty_fd_wrap_ffi(fd)
  let name = pty_utf8_to_string(objc2_pty_pts_name_ffi(fd))
  { handle, pts: name, }
}

///|
/// Underlying master file descriptor (`-1` after `close()`).
pub fn PtyMaster::fd(self : PtyMaster) -> Int32 {
  objc2_pty_fd_get_ffi(self.handle)
}

///|
/// Slave device path (e.g. `"/dev/ttys004"`).
pub fn PtyMaster::pts_name(self : PtyMaster) -> String {
  self.pts
}

///|
/// Read up to `buf.length()` bytes from the PTY master.
pub fn PtyMaster::read(
  self : PtyMaster,
  buf : FixedArray[Byte],
) -> Int32 raise PtyError {
  let fd = objc2_pty_fd_get_ffi(self.handle)
  if fd < 0 {
    raise PtyError(errno=9, message="Bad file descriptor")
  }
  defer objc2_pty_fd_keep_alive_ffi(self.handle)
  let n = objc2_pty_read_ffi(fd, buf, buf.length())
  if n < 0 {
    raise last_pty_error()
  }
  n
}

///|
/// Write `data` directly to the PTY master without an intermediate `Bytes` copy.
pub fn PtyMaster::write(
  self : PtyMaster,
  data : BytesView,
) -> Int32 raise PtyError {
  let fd = objc2_pty_fd_get_ffi(self.handle)
  if fd < 0 {
    raise PtyError(errno=9, message="Bad file descriptor")
  }
  defer objc2_pty_fd_keep_alive_ffi(self.handle)
  let raw = data.data()
  defer keep_alive_bytes(raw)
  let n = objc2_pty_write_slice_ffi(fd, raw, data.start_offset(), data.length())
  if n < 0 {
    raise last_pty_error()
  }
  n
}

///|
/// Set the terminal window size (`TIOCSWINSZ`) on the PTY master.
pub fn PtyMaster::set_winsize(
  self : PtyMaster,
  cols~ : Int32,
  rows~ : Int32,
) -> Unit raise PtyError {
  let fd = objc2_pty_fd_get_ffi(self.handle)
  if fd < 0 {
    raise PtyError(errno=9, message="Bad file descriptor")
  }
  defer objc2_pty_fd_keep_alive_ffi(self.handle)
  if objc2_pty_set_winsize_ffi(fd, cols, rows) != 0 {
    raise last_pty_error()
  }
}

///|
/// Close the PTY master fd. Safe and idempotent when called multiple times.
pub fn PtyMaster::close(self : PtyMaster) -> Unit {
  objc2_pty_fd_close_ffi(self.handle)
}

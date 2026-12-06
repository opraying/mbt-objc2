///|
#borrow(path)
extern "C" fn objc2_pty_open_rw_test_ffi(path : Bytes) -> Int32 = "objc2_pty_open_rw"

///|
extern "C" fn objc2_pty_get_winsize_test_ffi(fd : Int32) -> Int64 = "objc2_pty_get_winsize"

///|
extern "C" fn objc2_pty_close_test_ffi(fd : Int32) -> Unit = "objc2_pty_close"

///|
test "PtyMaster: open, pts_name, set_winsize, read/write across PTY pair, idempotent close" {
  if !(target_os() is MacOS) {
    let res : Result[PtyMaster, PtyError] = Ok(PtyMaster::open()) catch {
      e => Err(e)
    }
    assert_true(res is Err(_))
    return
  }
  let master = PtyMaster::open()
  defer master.close()
  assert_true(master.fd() >= 0)
  assert_true(master.pts_name().has_prefix("/dev/"))

  let slave_fd = objc2_pty_open_rw_test_ffi(cstring(master.pts_name()))
  assert_true(slave_fd >= 0)
  defer objc2_pty_close_test_ffi(slave_fd)

  master.set_winsize(cols=120, rows=42)
  let ws = objc2_pty_get_winsize_test_ffi(master.fd())
  assert_true(ws >= 0L)
  let cols = (ws & 0xFFFF_FFFFL).to_int()
  let rows = ((ws >> 32) & 0xFFFF_FFFFL).to_int()
  assert_eq(cols, 120)
  assert_eq(rows, 42)

  // Write from slave -> read on master.
  let payload = b"XXping-pty\nYY"
  let sl_view = payload[2:11]
  let raw = sl_view.data()
  defer keep_alive_bytes(raw)
  let wn = objc2_pty_write_slice_ffi(
    slave_fd,
    raw,
    sl_view.start_offset(),
    sl_view.length(),
  )
  assert_eq(wn, 9)
  let rbuf = FixedArray::make(64, b'\x00')
  let rn = master.read(rbuf)
  assert_eq(rn, 10)
  assert_eq(Bytes::makei(rn, fn(i) { rbuf[i] }), b"ping-pty\r\n")

  // Write from master -> read on slave (master echo/input).
  let mw = master.write(b"abhello\rxy"[2:8])
  assert_eq(mw, 6)
  let sbuf = FixedArray::make(64, b'\x00')
  let sn = objc2_pty_read_ffi(slave_fd, sbuf, sbuf.length())
  assert_true(sn >= 5)

  // Idempotent close & post-close error check.
  master.close()
  assert_eq(master.fd(), -1)
  master.close()
  let post_res : Result[Int32, PtyError] = Ok(master.write(b"x"[:])) catch {
    e => Err(e)
  }
  assert_true(post_res is Err(_))
}

///|
test "runtime_utf8_to_string and pty_utf8_to_string decode non-ASCII and invalid UTF-8 lossily" {
  assert_eq(runtime_utf8_to_string(b""), "")
  assert_eq(runtime_utf8_to_string(b"NSObject"), "NSObject")
  // 2-byte, 3-byte CJK, and 4-byte emoji UTF-8 sequences
  assert_eq(
    runtime_utf8_to_string(
      b"caf\xc3\xa9-\xe4\xb8\xad\xe6\x96\x87-\xf0\x9f\x98\x80",
    ),
    "caf\u{e9}-\u{4e2d}\u{6587}-\u{1F600}",
  )
  // Lossy replacement on invalid UTF-8
  assert_eq(runtime_utf8_to_string(b"\xff\xfeok"), "\u{FFFD}\u{FFFD}ok")
  assert_eq(runtime_utf8_to_string(b"abc\xe6\x97"), "abc\u{FFFD}")
  // pty_utf8_to_string shares the same pure-MoonBit decoder
  assert_eq(pty_utf8_to_string(b""), "")
  assert_eq(pty_utf8_to_string(b"caf\xc3\xa9"), "caf\u{e9}")
  assert_eq(pty_utf8_to_string(b"\xffok"), "\u{FFFD}ok")
}

///|
fn open_and_drop_pty() -> Int32 raise PtyError {
  let m = PtyMaster::open()
  m.fd()
}

///|
test "PtyMaster GC finalizer closes fd automatically when dropped without close()" {
  if !(target_os() is MacOS) {
    return
  }
  let leaked_fd = open_and_drop_pty()
  assert_true(leaked_fd >= 0)
  // Once dropped, the finalizer must have closed `leaked_fd` so TIOCGWINSZ fails.
  assert_eq(objc2_pty_get_winsize_test_ffi(leaked_fd), -1L)
}

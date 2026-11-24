///|
#borrow(path)
extern "C" fn objc2_pty_open_rw_test_ffi(path : Bytes) -> Int32 = "objc2_pty_open_rw"

///|
extern "C" fn objc2_pty_get_winsize_test_ffi(fd : Int32) -> Int64 = "objc2_pty_get_winsize"

///|
test "PtyMaster: open, pts_name, set_winsize, read/write across PTY pair, idempotent close" {
  let master = PtyMaster::open()
  defer master.close()
  assert_true(master.fd() >= 0)
  assert_true(master.pts_name().has_prefix("/dev/"))

  let slave_fd = objc2_pty_open_rw_test_ffi(cstring(master.pts_name()))
  assert_true(slave_fd >= 0)
  defer objc2_pty_close_ffi(slave_fd)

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
  assert_eq(
    Bytes::makei(rn, fn(i) { rbuf[i] }),
    b"ping-pty\r\n",
  )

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
  let post_res : Result[Int, PtyError] = try Ok(master.write(b"x"[:])) catch {
    e => Err(e)
  }
  assert_true(post_res is Err(_))
}

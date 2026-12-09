///|
test "DispatchSemaphore: timed wait expires, signal from another queue wakes wait" {
  let sem = @Dispatch.DispatchSemaphore::new()
  assert_false(sem.wait_ms(10L))
  let q = @Dispatch.DispatchQueue::serial("com.objc2.semaphore")
  let ran = Ref(false)
  // The Block runs on `q`'s worker while the main thread blocks in
  // `sem.wait()`: it must be AnyThread. A default (MainOnly) void Block
  // would hop back to the blocked main queue and deadlock.
  q.async_block(
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() {
        ran.val = true
        ignore(sem.signal())
      })
    }).unwrap(),
  )
  // Blocks with the MoonBit lock released, so the block above can run.
  sem.wait()
  assert_true(ran.val)
  // A count of 1 is consumed by one wait.
  let one = @Dispatch.DispatchSemaphore::new(value=1L)
  assert_true(one.wait_ms(0L))
  assert_false(one.wait_ms(0L))
  ignore(one.signal())
  let cls = @Dispatch.DispatchSemaphore::static_class()
  assert_true(cls is Some(_))
}

///|
test "DispatchIO: with_path write then read round-trips bytes; cleanup handler runs" {
  let dir = @Foundation.ns_temporary_directory()
  let path = "\{dir}/objc2-dispatch-io-\{@Objc2Runtime.os_version()}.bin"
  let q = @Dispatch.DispatchQueue::serial("com.objc2.io")
  let done = @Dispatch.DispatchSemaphore::new()
  let payload = b"hello dispatch io"
  // O_WRONLY | O_CREAT | O_TRUNC (Darwin values).
  let cleaned = Ref(-1)
  let wr = match
    @Dispatch.DispatchIO::with_path(path, 0x1 | 0x200 | 0x400, q, cleanup=fn(
      e,
    ) {
      cleaned.val = e
      ignore(done.signal())
    }) {
    Some(c) => c
    None => fail("dispatch_io_create_with_path(write)")
  }
  let write_err = Ref(-1)
  wr.write(0L, @Dispatch.DispatchData::of_bytes(payload), q, fn(
    fin,
    _rest,
    err,
  ) {
    if fin {
      write_err.val = err
      ignore(done.signal())
    }
  })
  done.wait()
  assert_eq(write_err.val, 0)
  wr.close()
  done.wait() // cleanup
  assert_eq(cleaned.val, 0)
  // O_RDONLY
  let rd = match @Dispatch.DispatchIO::with_path(path, 0, q) {
    Some(c) => c
    None => fail("dispatch_io_create_with_path(read)")
  }
  let got = Ref(b"")
  let read_err = Ref(-1)
  rd.read(0L, -1L, q, fn(fin, data, err) {
    match data {
      Some(d) => got.val = got.val + d.to_bytes()
      None => ()
    }
    if fin {
      read_err.val = err
      ignore(done.signal())
    }
  })
  done.wait()
  rd.close(stop=true)
  assert_eq(read_err.val, 0)
  assert_eq(got.val, payload)
}

///|
test "DispatchSource from_object wraps an active source; cancel through the wrapper" {
  let q = @Dispatch.DispatchQueue::serial("com.objc2.source.wrap")
  let src = @Dispatch.DispatchSource::timer(q, 1000L, 0L, fn() { () })
  src.resume_()
  let wrapped : @Dispatch.DispatchSource = @Objc2Runtime.ObjCObject::from_object(
    src.as_object(),
  )
  assert_true(wrapped == src)
  wrapped.suspend()
  wrapped.resume_()
  wrapped.cancel()
  assert_true(src.is_cancelled())
  src.cancel() // idempotent; already cancelled underneath
}

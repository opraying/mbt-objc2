///|
/// ClassDecl + generated protocol hooks: an NSURLSession data delegate
/// implemented in MoonBit, called from a background thread, completing a
/// typed completion handler.

///|
test "NSURLSessionDataDelegate hook: typed completion handler, background-thread call" {
  let seen_main : Array[Bool] = []
  let decl = @Objc2Runtime.ClassDecl::new("Obc2TestDataDelegate")
    |> @Foundation.NSURLSessionDataDelegate::on_data_task_did_receive_response(fn(
      _me,
      _session,
      _task,
      _response,
      complete,
    ) {
      seen_main.push(@Objc2Runtime.is_main_thread())
      complete(@Foundation.NSURLSessionResponseDisposition::allow())
    })
    |> @Foundation.NSURLSessionDataDelegate::on_data_task_did_receive_data(fn(
      _me,
      _session,
      _task,
      data,
    ) {
      seen_main.push(data.length() == 3UL)
    })
  let delegate = @Foundation.NSURLSessionDataDelegate::from_object(
    need(decl.instance(), "instance"),
  )
  let session = @Foundation.NSURLSession::shared_session()
  let url = need(@Foundation.NSURL::parse("https://example.invalid/"), "url")
  let task = session.data_task_with_url(url)
  let response = @Foundation.NSURLResponse::new()
  let got : Array[@Foundation.NSURLSessionResponseDisposition] = []
  // 1. Main thread, through the generated caller.
  delegate.url_session_data_task_did_receive_response(session, task, response, fn(
    d,
  ) {
    got.push(d)
  })
  delegate.url_session_data_task_did_receive_data(
    session,
    task,
    @Foundation.NSData::from_bytes(b"abc"),
  )
  assert_eq(got, [@Foundation.NSURLSessionResponseDisposition::allow()])
  assert_eq(seen_main, [true, true])
  // 2. From an NSOperationQueue worker thread (the GIL serialises it).
  let queue = @Foundation.NSOperationQueue::new()
  queue.add_operation_with_block_raw(
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() {
        delegate.url_session_data_task_did_receive_response(
          session,
          task,
          response,
          fn(d) { got.push(d) },
        )
      })
    }).unwrap(),
  )
  let mut spins = 0
  while got.length() < 2 && spins < 1000 {
    @Objc2Runtime.pump_main_run_loop_ms(5)
    spins = spins + 1
  }
  assert_eq(got.length(), 2)
  assert_eq(seen_main, [true, true, false])
}

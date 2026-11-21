// Threads.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "thread: test_main_thread" {
  let current = need(@Foundation.NSThread::current_thread(), "current")
  let main = need(@Foundation.NSThread::main_thread(), "main")
  assert_true(main.is_main_thread())
  if main == current {
    assert_true(current.is_main_thread())
    assert_true(@Objc2Runtime.MainThreadMarker::obtain() is Some(_))
  } else {
    assert_false(current.is_main_thread())
    assert_true(@Objc2Runtime.MainThreadMarker::obtain() is None)
  }
}

///|
test "thread: test_not_main_thread" {
  let res = Ref(true)
  let ran = Ref(false)
  let q = need(@Foundation.NSOperationQueue::new(), "queue")
  q.add_operation_with_block_raw(
    need(
      @Objc2Runtime.block_void(fn() {
        ran.val = true
        res.val = need(@Foundation.NSThread::current_thread(), "bg").is_main_thread()
      }),
      "block",
    ),
  )
  q.wait_until_all_operations_are_finished()
  assert_true(ran.val)
  assert_false(res.val)
}

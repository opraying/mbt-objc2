///|
/// Handwritten NSThread helpers (objc2 `thread.rs`).

///|
pub fn is_multi_threaded() -> Bool {
  NSThread::is_multi_threaded()
}

///|
pub fn is_main_thread() -> Bool {
  NSThread::is_main_thread_cls()
}

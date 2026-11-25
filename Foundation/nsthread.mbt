///|
/// - **Overlay**: builder-values
///
/// Handwritten NSThread helpers (objc2 `thread.rs`).

///|
/// `true` once a thread has been detached with `NSThread` (`+[NSThread isMultiThreaded]`).
pub fn is_multi_threaded() -> Bool {
  NSThread::is_multi_threaded()
}

///|
/// `true` on the main thread (`+[NSThread isMainThread]`).
pub fn is_main_thread() -> Bool {
  NSThread::is_main_thread_cls()
}

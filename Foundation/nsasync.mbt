///|
/// - **Overlay**: raii-async
///
/// Idiomatic MoonBit `async` covers for `NSURLSession`, `NSOperationQueue`,
/// and `NSNotificationCenter`.
/// These build on `@Objc2Runtime.AsyncBox` and `@Objc2Runtime.AsyncStream`,
/// keeping Objective-C blocks in pure C on background worker threads and
/// waking awaiting MoonBit coroutines via pipe.

///|
/// Fetch data from a URL asynchronously using the shared or custom session.
///
/// Returns `(NSData, NSURLResponse)`; raises `@Objc2Runtime.CocoaError` on failure.
pub async fn NSURLSession::data_from_url_async(
  self : NSURLSession,
  url : NSURL,
) -> (NSData, NSURLResponse) {
  let box = @Objc2Runtime.AsyncBox::new()
  let task = {
    let t = self.data_task_with_url_completion_handler_raw(
      url,
      box.block_id_id_error(),
    )
    t
  }
  defer task.as_nsurlsessiontask().cancel()
  task.as_nsurlsessiontask().resume_()
  let (d_opt, r_opt) = box.wait_id_id_error()
  (
    NSData::from_object(d_opt.unwrap()),
    NSURLResponse::from_object(r_opt.unwrap()),
  )
}

///|
/// Fetch data with a custom request asynchronously.
///
/// Returns `(NSData, NSURLResponse)`; raises `@Objc2Runtime.CocoaError` on failure.
pub async fn NSURLSession::data_with_request_async(
  self : NSURLSession,
  request : NSURLRequest,
) -> (NSData, NSURLResponse) {
  let box = @Objc2Runtime.AsyncBox::new()
  let task = {
    let t = self.data_task_with_request_completion_handler_raw(
      request,
      box.block_id_id_error(),
    )
    t
  }
  defer task.as_nsurlsessiontask().cancel()
  task.as_nsurlsessiontask().resume_()
  let (d_opt, r_opt) = box.wait_id_id_error()
  (
    NSData::from_object(d_opt.unwrap()),
    NSURLResponse::from_object(r_opt.unwrap()),
  )
}

///|
/// Suspend until all previously enqueued operations on this queue have finished,
/// using `addBarrierBlock:`.
pub async fn NSOperationQueue::wait_barrier_async(
  self : NSOperationQueue,
) -> Unit {
  let box = @Objc2Runtime.AsyncBox::new()
  self.add_barrier_block_raw(box.block_void())
  box.wait_void()
}

///|
/// Multi-event asynchronous stream of `NSNotification` deliveries from an
/// `NSNotificationCenter`, backed by `@Objc2Runtime.AsyncStream`.
///
/// Notifications posted on any thread or queue are retained in pure C and queued
/// in FIFO order without touching MoonBit RC on background threads. Always call
/// `close()` (for example `defer sub.close()`) when finished subscribing.
pub struct NotificationStream {
  priv center : NSNotificationCenter
  priv mut token : NSObject?
  priv stream : @Objc2Runtime.AsyncStream
}

///|
/// Subscribe to notifications with `name` (and optional sender `object`) as an
/// asynchronous `NotificationStream`.
pub fn NSNotificationCenter::notifications(
  self : NSNotificationCenter,
  name : String,
  object? : NSObject,
) -> NotificationStream {
  let stream = @Objc2Runtime.AsyncStream::new()
  let token = self.add_observer_for_name_raw(
    Some(NSString::of(name)),
    object~,
    queue=None,
    using_block=stream.block_id(),
  )
  { center: self, token: Some(token), stream, }
}

///|
/// Suspend until the next `NSNotification` arrives, or return `None` once the
/// stream has been closed and all buffered notifications have been drained.
pub async fn NotificationStream::next(
  self : NotificationStream,
) -> NSNotification? {
  while true {
    match self.stream.next_id() {
      None => return None
      Some(Some(obj)) => return Some(NSNotification::from_object(obj))
      Some(None) => continue
    }
  }
  None
}

///|
/// Idempotently detach the `NSNotificationCenter` observer token and close the
/// underlying `AsyncStream`.
pub fn NotificationStream::close(self : NotificationStream) -> Unit {
  match self.token {
    Some(tok) => {
      self.token = None
      self.center.remove_observer(tok)
    }
    None => ()
  }
  self.stream.close()
}

///|
/// Return `true` after `close()` has been called on this subscription.
pub fn NotificationStream::is_closed(self : NotificationStream) -> Bool {
  self.stream.is_closed()
}

///|
/// Scoped structured-async subscription to notifications matching `name` (and
/// optional sender `object`). Automatically detaches the observer and closes
/// the stream via `defer` when `f` returns, raises, or is cancelled.
pub async fn[R] NSNotificationCenter::with_notifications(
  self : NSNotificationCenter,
  name : String,
  object? : NSObject,
  f : async (NotificationStream) -> R,
) -> R {
  let stream = self.notifications(name, object?)
  defer stream.close()
  f(stream)
}

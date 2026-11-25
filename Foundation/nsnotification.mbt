///|
/// - **Overlay**: higher-order
///
/// Handwritten NSNotificationCenter covers with MoonBit `String` notification
/// names and synchronous block observers.

///|
/// Return the process default notification center (`+[NSNotificationCenter defaultCenter]`).
pub fn NSNotificationCenter::default() -> NSNotificationCenter {
  NSNotificationCenter::default_center()
}

///|
/// Post a notification with `name` and optional sender `object`.
pub fn NSNotificationCenter::post_name(
  self : NSNotificationCenter,
  name : String,
  object : NSObject?,
) -> Unit {
  self.post_notification_name_object(name, an_object?=object)
}

///|
/// Register a synchronous block observer for `name` (any sender, posting
/// thread). Pass the returned token to `remove_observer` when finished.
pub fn NSNotificationCenter::observe_name(
  self : NSNotificationCenter,
  name : String,
  handler : (NSNotification) -> Unit,
) -> NSObject {
  self.add_observer_for_name(
    Some(NSString::of(name)),
    object=None,
    queue=None,
    using_block=handler,
  )
}

///|
/// Register a block observer for `name` (with optional sender `object` and
/// `queue`) and return an idempotent `@Objc2Runtime.Subscription` whose
/// `cancel()` calls `remove_observer`.
pub fn NSNotificationCenter::on_notification(
  self : NSNotificationCenter,
  name : String,
  object? : NSObject,
  queue? : NSOperationQueue,
  handler : (NSNotification) -> Unit,
) -> @Objc2Runtime.Subscription {
  let token = self.add_observer_for_name(
    Some(NSString::of(name)),
    object=object,
    queue=queue,
    using_block=handler,
  )
  @Objc2Runtime.Subscription::new(fn() { self.remove_observer(token) })
}
///|
/// Handwritten NSNotificationCenter covers with MoonBit `String` notification
/// names and synchronous block observers.

///|
/// Return the process default notification center (`+[NSNotificationCenter defaultCenter]`).
pub fn NSNotificationCenter::default() -> NSNotificationCenter? {
  NSNotificationCenter::default_center()
}

///|
/// Post a notification with `name` and optional sender `object`.
pub fn NSNotificationCenter::post_name(
  self : NSNotificationCenter,
  name : String,
  object : NSObject?,
) -> Unit {
  self.post_notification_name_object(NSString::of(name), object)
}

///|
/// Register a synchronous block observer for `name` (any sender, posting
/// thread). Pass the returned token to `remove_observer` when finished.
pub fn NSNotificationCenter::observe_name(
  self : NSNotificationCenter,
  name : String,
  handler : (NSNotification) -> Unit,
) -> NSObject? {
  self.add_observer_for_name_object_queue_using_block(
    Some(NSString::of(name)),
    None,
    None,
    handler,
  )
}

///|
/// `true` when `NSBundle.mainBundle.bundleIdentifier` is set, i.e. the
/// process runs from an `.app` bundle (or another bundle with an
/// `Info.plist` that names `CFBundleIdentifier`).
pub fn main_bundle_has_identifier() -> Bool {
  match @Foundation.NSBundle::main_bundle() {
    Some(b) => b.bundle_identifier() is Some(_)
    None => false
  }
}

///|
/// `+[UNUserNotificationCenter currentNotificationCenter]`, or `None` when
/// the process has no bundle identifier.
///
/// Use this instead of the generated
/// `UNUserNotificationCenter::current_notification_center()` in code that may
/// run unbundled (the bare executable `moon run` / `moon test` build). There,
/// Apple raises `NSInternalInconsistencyException` ("bundleProxyForCurrentProcess
/// is nil") inside a `dispatch_once` block, and libdispatch terminates the
/// process (`objc_terminate`, exit 134) before the exception reaches the
/// binding's `@try`: `OBJC2_TRY` cannot catch exceptions thrown inside
/// `dispatch_once` / `dispatch_sync` callouts. Wrap the binary in a minimal
/// `.app` (see `examples/menubar/README.md`) to get a real center.
pub fn UNUserNotificationCenter::current_checked() -> UNUserNotificationCenter? {
  if !main_bundle_has_identifier() {
    return None
  }
  UNUserNotificationCenter::current_notification_center()
}

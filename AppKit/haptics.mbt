///|
/// - **Overlay**: builder-values
///
/// Force Touch haptic feedback helpers (`NSHapticFeedbackManager`).

///|
fn dispatch_haptic(fb_pattern : NSHapticFeedbackPattern) -> Unit {
  let fire = fn() {
    NSHapticFeedbackManager::default_performer().perform_feedback_pattern(
      fb_pattern,
      performance_time=NSHapticFeedbackPerformanceTime::now(),
    )
  }
  if @Objc2Runtime.is_main_thread() {
    fire()
  } else {
    @Objc2Runtime.dispatch_main(fire)
  }
}

///|
/// Trigger a generic haptic feedback pulse on the default performer
/// (`NSHapticFeedbackManager.defaultPerformer`) at
/// `NSHapticFeedbackPerformanceTimeNow`. Dispatches to the main queue if
/// called off the main thread.
pub fn perform_generic_haptic() -> Unit {
  dispatch_haptic(NSHapticFeedbackPattern::generic())
}

///|
/// Trigger a named Force Touch haptic feedback pattern (`"generic"`,
/// `"alignment"`, or `"level"`) on `NSHapticFeedbackManager.defaultPerformer`,
/// dispatching to the main queue when called off the main thread.
/// Returns `false` for unrecognized pattern names without dispatching.
pub fn perform_haptic(pattern : String) -> Bool {
  let fb_pattern = match pattern {
    "generic" => NSHapticFeedbackPattern::generic()
    "alignment" => NSHapticFeedbackPattern::alignment()
    "level" => NSHapticFeedbackPattern::level_change()
    _ => return false
  }
  dispatch_haptic(fb_pattern)
  true
}

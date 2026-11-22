///|
/// Force Touch haptic feedback helpers (`NSHapticFeedbackManager`).

///|
/// Trigger a generic haptic feedback pulse on the default performer
/// (`NSHapticFeedbackManager.defaultPerformer`) at
/// `NSHapticFeedbackPerformanceTimeNow`. Dispatches to the main queue if
/// called off the main thread.
pub fn perform_generic_haptic() -> Unit {
  let fire = fn() {
    NSHapticFeedbackManager::default_performer().perform_feedback_pattern(
      NSHapticFeedbackPattern::generic(),
      performance_time=NSHapticFeedbackPerformanceTime::now(),
    )
  }
  if @Objc2Runtime.is_main_thread() {
    fire()
  } else {
    @Objc2Runtime.dispatch_main(fire)
  }
}

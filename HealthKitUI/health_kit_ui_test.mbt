///|
/// Black-box HealthKitUI. No objc2 `src/tests`. The framework is one view,
/// `HKActivityRingView` (iOS / watchOS; absent on macOS). On the iOS
/// Simulator: create it on the main thread and round-trip an offline
/// `HKActivitySummary` (no HealthKit authorization involved).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "HKActivityRingView activitySummary round-trip (iOS)" {
  let cls = match @HealthKitUI.HKActivityRingView::static_class() {
    Some(c) => c
    None => {
      // macOS: HealthKitUI ships no ring view.
      let raw = @Objc2Runtime.class_get(b"HKActivityRingView")
      assert_true(@Objc2Runtime.adopt_class(raw) is None)
      return
    }
  }
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  let ring = need(
    @HealthKitUI.HKActivityRingView::new_on_main(mtm),
    "HKActivityRingView",
  )
  assert_true(ring.as_uiview().as_nsobject().is_kind_of_class(cls))
  assert_true(
    ring.as_uiview().as_nsobject().is_kind_of_class(
      need(@UIKit.UIView::static_class(), "UIView class"),
    ),
  )
  assert_true(ring.activity_summary() is None)

  let summary = need(@HealthKit.HKActivitySummary::new(), "HKActivitySummary")
  summary.set_paused(true)
  // HKActivityMoveModeAppleMoveTime == 2
  summary.set_activity_move_mode(2L)
  ring.set_activity_summary(Some(summary))
  let back = need(ring.activity_summary(), "activitySummary")
  assert_true(back.is_paused())
  assert_eq(back.activity_move_mode(), 2L)

  ring.set_activity_summary_animated(None, false)
  assert_true(ring.activity_summary() is None)
}
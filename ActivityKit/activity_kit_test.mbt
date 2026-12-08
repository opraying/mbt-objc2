///|
test "ActivityKit: support is stable" {
  let s = @ActivityKit.support()
  assert_eq(s, @ActivityKit.support())
  if s == Unsupported {
    assert_false(@ActivityKit.frequent_pushes_enabled())
  }
}

///|
test "ActivityKit: request completes (an activity or a CocoaError)" {
  @Objc2Runtime.run_async(() => {
    let outcome = try
      @ActivityKit.LiveActivity::request(
        "objc2.test",
        attributes={ "order": "42" },
        state={ "eta": "10 min" },
      )
    catch {
      e => "error:\{e.domain()}"
    } noraise {
      a => {
        assert_eq(a.kind(), "objc2.test")
        assert_eq(a.attributes().get("order"), Some("42"))
        a.update({ "eta": "2 min" })
        a.end(dismissal=Immediate)
        "ok"
      }
    }
    // A test binary is not a Live-Activities app: usually an error; on a
    // device or Simulator app bundle it starts and ends.
    assert_true(outcome == "ok" || outcome.has_prefix("error:"))
  })
}

///|
test "ActivityKit: list and observers" {
  for a in @ActivityKit.LiveActivity::all() {
    assert_true(a.id() != "")
  }
  let o = @ActivityKit.observe_push_to_start(fn(_token) {  })
  o.cancel()
}

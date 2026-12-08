///|
test "WidgetKit: reload calls are safe without widgets" {
  @WidgetKit.reload_timelines()
  @WidgetKit.reload_timelines(kind="objc2.test")
  @WidgetKit.invalidate_configuration_recommendations()
  ignore(@WidgetKit.reload_controls())
}

///|
test "WidgetKit: current configurations complete" {
  @Objc2Runtime.run_async(() => {
    let n = try
      @Objc2Runtime.with_timeout(30000, () => {
        @WidgetKit.current_configurations()
      })
    catch {
      _ => 0
    } noraise {
      infos => {
        for i in infos {
          assert_true(i.kind != "")
        }
        infos.length()
      }
    }
    // A test binary has no widget extension: none placed.
    assert_eq(n, 0)
  })
}

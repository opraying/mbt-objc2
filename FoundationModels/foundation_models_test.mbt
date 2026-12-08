///|
test "availability is a known state" {
  let a = @FoundationModels.availability()
  // Any state is valid on a given host; it must be stable and printable.
  assert_eq(a, @FoundationModels.availability())
  assert_true("\{a}" != "")
  assert_eq(@FoundationModels.is_available(), a == Available)
}

///|
test "respond completes: a reply when available, a CocoaError otherwise" {
  @Objc2Runtime.run_async(() => {
    match
      @FoundationModels.LanguageModelSession::new(
        instructions="Answer with one word.",
      ) {
      None => assert_eq(@FoundationModels.availability(), FrameworkMissing)
      Some(session) => {
        let outcome = try session.respond("Say: pong") catch {
          e => "error:\{e.domain()}"
        } noraise {
          reply => "reply:\{reply.length() > 0}"
        }
        if @FoundationModels.is_available() {
          assert_eq(outcome, "reply:true")
        } else {
          assert_true(outcome.has_prefix("error:"))
        }
        assert_false(session.is_responding())
      }
    }
  })
}

///|
/// Black-box BrowserEngineCore. Upstream `tests/memory.rs`: the JIT witness
/// functions (`be_memory_inline_jit_restrict_*`) are inline asm gated on
/// `TARGET_CPU_ARM64` and skipped in `translation-config.toml` (Cannot: an
/// always-inline asm body is not a linkable symbol); the LLVM/asm golden
/// comparison is a rustc codegen test with no MoonBit analogue.
/// `BEAudioSession` and `be_kevent` are iOS 17.4+/18.4+ only
/// (`API_UNAVAILABLE(macos)`), so the live part runs on the iOS Simulator.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "BEkevent.h flag constants" {
  assert_eq(@BrowserEngineCore.BE_KEVENT_NO_FLAGS, 0L)
  assert_eq(@BrowserEngineCore.BE_KEVENT_RETURN_IMMEDIATELY, 1L)
}

///|
test "BEAudioSession wraps AVAudioSession (iOS; absent on macOS)" {
  match @BrowserEngineCore.BEAudioSession::static_class() {
    None => {
      // macOS: the class is not registered by the stub framework.
      let raw = @Objc2Runtime.class_get(b"BEAudioSession")
      assert_true(@Objc2Runtime.adopt_class(raw) is None)
    }
    Some(cls) => {
      assert_true(@BrowserEngineCore.BEAudioSession::class() == cls)
      let av = need(
        @AVFAudio.AVAudioSession::shared_instance(),
        "AVAudioSession.sharedInstance",
      )
      let session = need(
        need(@BrowserEngineCore.BEAudioSession::alloc(), "alloc").init_with_audio_session(
          av,
        ),
        "initWithAudioSession:",
      )
      assert_true(session.as_nsobject().is_kind_of_class(cls))
      // availableOutputs is an NSArray of AVAudioSessionPortDescription.
      let outputs = need(session.available_outputs(), "availableOutputs")
      assert_true(outputs.count() >= 0UL)
      // Clearing the preference (nil) succeeds and reads back as nil.
      // The Simulator has no output routing: there the call answers NO
      // without an error.
      session.set_preferred_output_error(None) catch {
        @Objc2Runtime.Failed(_) as e if @Objc2Runtime.target_simulator() &&
          e.domain() == "__objc2.missingError" => {
          println("skip: BEAudioSession preferred output not settable in the Simulator")
          return
        }
        e => raise e
      }
      assert_true(session.preferred_output() is None)
    }
  }
}
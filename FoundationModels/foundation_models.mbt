///|
/// - **Overlay**: swift-bridge
///
/// Apple's on-device language model (FoundationModels) for MoonBit.
/// FoundationModels is Swift-only and needs macOS / iOS / visionOS 26 with
/// Apple Intelligence; `availability` says whether it can run here, and
/// `LanguageModelSession::respond` is an `async fn` that raises
/// `CocoaError` (FoundationModels' own errors, or
/// `objc2.FoundationModels` code 1 when the framework is missing).

///|
/// Whether the system language model can run on this device
/// (`SystemLanguageModel.default.availability`).
#derive(Eq, Debug)
pub(all) enum ModelAvailability {
  Available
  DeviceNotEligible
  AppleIntelligenceNotEnabled
  ModelNotReady
  /// Unavailable for a reason this binding does not know yet.
  Unavailable
  /// The OS has no FoundationModels (older than 26, or tvOS / watchOS).
  FrameworkMissing
}

///|
pub impl Show for ModelAvailability with fn output(self, logger) {
  logger.write_string(
    match self {
      Available => "available"
      DeviceNotEligible => "device not eligible"
      AppleIntelligenceNotEnabled => "Apple Intelligence not enabled"
      ModelNotReady => "model not ready"
      Unavailable => "unavailable"
      FrameworkMissing => "FoundationModels missing"
    },
  )
}

///|
extern "C" fn fm_availability() -> Int32 = "objc2_fm_availability"

///|
/// Availability of the default system language model.
pub fn availability() -> ModelAvailability {
  match fm_availability() {
    0 => Available
    1 => DeviceNotEligible
    2 => AppleIntelligenceNotEnabled
    3 => ModelNotReady
    4 => Unavailable
    _ => FrameworkMissing
  }
}

///|
/// `availability() == Available`.
pub fn is_available() -> Bool {
  availability() == Available
}

///|
/// A conversation with the system language model
/// (`LanguageModelSession`). It keeps the transcript, so later prompts see
/// earlier turns.
pub struct LanguageModelSession {
  priv obj : @Objc2Runtime.Object
}

///|
#borrow(instructions)
extern "C" fn fm_session_new(
  instructions : @Objc2Runtime.Object,
) -> @Objc2Runtime.NullableObject = "objc2_fm_session_new"

///|
#borrow(session)
extern "C" fn fm_session_is_responding(session : @Objc2Runtime.Object) -> Bool = "objc2_fm_session_is_responding"

///|
#borrow(session, prompt, done)
extern "C" fn fm_session_respond(
  session : @Objc2Runtime.Object,
  prompt : @Objc2Runtime.Object,
  done : @Objc2Runtime.Block,
) -> Unit = "objc2_fm_session_respond"

///|
/// Start a session, optionally with `instructions` (the system prompt).
/// `None` when the OS has no FoundationModels.
pub fn LanguageModelSession::new(
  instructions? : String,
) -> LanguageModelSession? {
  let ins = @Objc2Runtime.object_or_none(
    instructions.map(@Objc2Runtime.nsstring_from_string),
  )
  match @Objc2Runtime.adopt_object(fm_session_new(ins)) {
    Some(obj) => Some({ obj, })
    None => None
  }
}

///|
/// Whether a `respond` call on this session is still running.
pub fn LanguageModelSession::is_responding(self : LanguageModelSession) -> Bool {
  fm_session_is_responding(self.obj)
}

///|
/// Send `prompt` and wait for the model's reply text. Raises the
/// FoundationModels error (unavailable assets, guardrail violation, context
/// window exceeded, …) as `CocoaError`.
pub async fn LanguageModelSession::respond(
  self : LanguageModelSession,
  prompt : String,
) -> String raise @Objc2Runtime.CocoaError {
  let box = @Objc2Runtime.AsyncBox::new()
  let text = @Objc2Runtime.nsstring_from_string(prompt)
  fm_session_respond(self.obj, text, box.block_id_error())
  match box.wait_id_error() {
    Some(reply) => @Objc2Runtime.nsstring_to_string(reply)
    None => ""
  }
}

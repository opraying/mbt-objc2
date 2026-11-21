///|
/// Idiomatic MoonBit covers for `LAContext` localized strings and policy
/// preflight checks (`canEvaluatePolicy:error:`).

///|
pub fn LAContext::set_localized_reason_str(
  self : LAContext,
  reason : String,
) -> Unit {
  self.set_localized_reason(@Foundation.NSString::of(reason))
}

///|
pub fn LAContext::localized_reason_str(self : LAContext) -> String? {
  match self.localized_reason() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
pub fn LAContext::set_localized_cancel_title_str(
  self : LAContext,
  title : String,
) -> Unit {
  self.set_localized_cancel_title(Some(@Foundation.NSString::of(title)))
}

///|
pub fn LAContext::localized_cancel_title_str(self : LAContext) -> String? {
  match self.localized_cancel_title() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
pub fn LAContext::set_localized_fallback_title_str(
  self : LAContext,
  title : String,
) -> Unit {
  self.set_localized_fallback_title(Some(@Foundation.NSString::of(title)))
}

///|
pub fn LAContext::localized_fallback_title_str(self : LAContext) -> String? {
  match self.localized_fallback_title() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// Preflight whether `policy` can be evaluated without prompting UI; raises
/// `@Objc2Runtime.CocoaError` (`LAErrorDomain`) when unavailable.
pub fn LAContext::can_evaluate_policy(
  self : LAContext,
  policy : Int64,
) -> Unit raise @Objc2Runtime.CocoaError {
  self.can_evaluate_policy_error(policy)
}

///|
/// Evaluate `policy` asynchronously (`-[LAContext evaluatePolicy:localizedReason:reply:]`),
/// suspending the current coroutine until `coreauthd` invokes the background XPC reply block.
/// Returns `success`; a failed evaluation raises with LocalAuthentication's error.
pub async fn LAContext::evaluate_policy_async(
  self : LAContext,
  policy : Int64,
  localized_reason : String,
) -> Bool {
  let box = @Objc2Runtime.AsyncBox::new()
  self.evaluate_policy_localized_reason_reply_raw(
    policy,
    @Foundation.NSString::of(localized_reason),
    box.block_bool_error(),
  )
  box.wait_bool_error()
}
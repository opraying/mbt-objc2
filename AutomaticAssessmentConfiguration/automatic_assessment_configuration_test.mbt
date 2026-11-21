///|
/// Black-box AutomaticAssessmentConfiguration. No objc2 `src/tests`;
/// offline `AEAssessmentConfiguration` flag / enum / NSSet round-trips,
/// `AEAssessmentApplication` and participant configuration per app,
/// `AEAssessmentBinaryExecutable`, enum values vs headers. Never calls
/// `-begin` (would lock the machine). No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "AEAssessmentConfiguration spell check" {
  let cfg = need(
    @AutomaticAssessmentConfiguration.AEAssessmentConfiguration::new(),
    "AEAssessmentConfiguration",
  )
  cfg.set_allows_spell_check(true)
  assert_true(cfg.allows_spell_check())
  cfg.set_allows_spell_check(false)
  assert_false(cfg.allows_spell_check())
}

///|
test "AEAssessmentConfiguration autocorrect mode, flags, user account type" {
  let cfg = need(
    @AutomaticAssessmentConfiguration.AEAssessmentConfiguration::new(),
    "AEAssessmentConfiguration",
  )
  cfg.set_autocorrect_mode(
    @AutomaticAssessmentConfiguration.AEAutocorrectModeSpelling |
    @AutomaticAssessmentConfiguration.AEAutocorrectModePunctuation,
  )
  assert_eq(cfg.autocorrect_mode(), 3UL)
  cfg.set_autocorrect_mode(@AutomaticAssessmentConfiguration.AEAutocorrectModeNone)
  assert_eq(cfg.autocorrect_mode(), 0UL)

  cfg.set_allows_predictive_keyboard(true)
  assert_true(cfg.allows_predictive_keyboard())
  cfg.set_allows_predictive_keyboard(false)
  assert_false(cfg.allows_predictive_keyboard())
  cfg.set_allows_keyboard_shortcuts(false)
  assert_false(cfg.allows_keyboard_shortcuts())
  cfg.set_allows_keyboard_shortcuts(true)
  assert_true(cfg.allows_keyboard_shortcuts())
  cfg.set_allows_dictation(true)
  assert_true(cfg.allows_dictation())
  cfg.set_allows_password_auto_fill(true)
  assert_true(cfg.allows_password_auto_fill())
  cfg.set_allows_password_auto_fill(false)
  assert_false(cfg.allows_password_auto_fill())
}

///|
test "AEAssessmentApplication and per-application participant configuration" {
  let app = need(
    need(
      @AutomaticAssessmentConfiguration.AEAssessmentApplication::alloc(),
      "alloc",
    ).init_with_bundle_identifier_team_identifier(
      @Foundation.NSString::of("com.example.exam"),
      Some(@Foundation.NSString::of("ABCDE12345")),
    ),
    "AEAssessmentApplication",
  )
  assert_eq(need(app.bundle_identifier(), "bundleIdentifier").to_str(), "com.example.exam")
  assert_eq(need(app.team_identifier(), "teamIdentifier").to_str(), "ABCDE12345")
  app.set_requires_signature_validation(false)
  assert_false(app.requires_signature_validation())
  app.set_requires_signature_validation(true)
  assert_true(app.requires_signature_validation())

  let pc = need(
    @AutomaticAssessmentConfiguration.AEAssessmentParticipantConfiguration::new(),
    "AEAssessmentParticipantConfiguration",
  )
  pc.set_allows_network_access(true)
  assert_true(pc.allows_network_access())
  pc.set_required(false)
  assert_false(pc.is_required())

  let cfg = need(
    @AutomaticAssessmentConfiguration.AEAssessmentConfiguration::new(),
    "AEAssessmentConfiguration",
  )
  assert_true(cfg.main_participant_configuration() is Some(_))
  cfg.set_configuration_for_application(pc, app)
  let by_app = need(cfg.configurations_by_application(), "configurationsByApplication")
  assert_eq(by_app.len(), 1)
  let got = need(by_app.get(app), "configuration for app")
  assert_true(got.as_nsobject().is_equal(pc.as_nsobject()))
  cfg.remove_application(app)
  assert_eq(need(cfg.configurations_by_application(), "after remove").len(), 0)
}

///|
test "AEAssessmentBinaryExecutable URL and team identifier" {
  let url = need(
    @Foundation.NSURL::file_url_with_path(@Foundation.NSString::of("/usr/bin/true")),
    "NSURL",
  )
  let exe = need(
    need(
      @AutomaticAssessmentConfiguration.AEAssessmentBinaryExecutable::alloc(),
      "alloc",
    ).init_with_binary_executable_url_team_identifier(
      url,
      Some(@Foundation.NSString::of("TEAM000001")),
    ),
    "AEAssessmentBinaryExecutable",
  )
  assert_eq(
    need(need(exe.binary_executable_url(), "url").path(), "path").to_str(),
    "/usr/bin/true",
  )
  assert_eq(need(exe.team_identifier(), "teamIdentifier").to_str(), "TEAM000001")
  let bc = need(
    @AutomaticAssessmentConfiguration.AEAssessmentBinaryExecutableConfiguration::new(),
    "AEAssessmentBinaryExecutableConfiguration",
  )
  bc.set_allows_network_access(true)
  assert_true(bc.allows_network_access())
}

///|
test "AE enum values and error domain" {
  assert_eq(@AutomaticAssessmentConfiguration.AEAutocorrectModeNone, 0UL)
  assert_eq(@AutomaticAssessmentConfiguration.AEAutocorrectModeSpelling, 1UL)
  assert_eq(@AutomaticAssessmentConfiguration.AEAutocorrectModePunctuation, 2UL)
  assert_eq(@AutomaticAssessmentConfiguration.AEAssessmentErrorUnknown, 1L)
  assert_eq(@AutomaticAssessmentConfiguration.AEAssessmentErrorUnsupportedPlatform, 2L)
  assert_eq(@AutomaticAssessmentConfiguration.AEUserAccountTypeGuest, 2L)
  assert_eq(
    need(
      @AutomaticAssessmentConfiguration.ae_assessment_error_domain(),
      "AEAssessmentErrorDomain",
    ).to_str(),
    "AEAssessmentErrorDomain",
  )
  assert_true(
    @AutomaticAssessmentConfiguration.AEAssessmentSession::static_class() is Some(_),
  )
}
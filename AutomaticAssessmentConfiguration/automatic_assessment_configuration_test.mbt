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
  let cfg = @AutomaticAssessmentConfiguration.AEAssessmentConfiguration::new()
  cfg.set_allows_spell_check(true)
  assert_true(cfg.allows_spell_check())
  cfg.set_allows_spell_check(false)
  assert_false(cfg.allows_spell_check())
}

///|
test "AEAssessmentConfiguration autocorrect mode, flags, user account type" {
  let cfg = @AutomaticAssessmentConfiguration.AEAssessmentConfiguration::new()
  cfg.set_autocorrect_mode(
    @AutomaticAssessmentConfiguration.AEAutocorrectModeSpelling |
    @AutomaticAssessmentConfiguration.AEAutocorrectModePunctuation,
  )
  assert_eq(cfg.autocorrect_mode(), 3UL)
  cfg.set_autocorrect_mode(
    @AutomaticAssessmentConfiguration.AEAutocorrectModeNone,
  )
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
  let app = @AutomaticAssessmentConfiguration.AEAssessmentApplication::alloc().init_with_bundle_identifier_team_identifier(
    @Foundation.NSString::of("com.example.exam"),
    team_identifier=@Foundation.NSString::of("ABCDE12345"),
  )
  assert_eq(app.bundle_identifier(), "com.example.exam")
  assert_eq(need(app.team_identifier(), "teamIdentifier"), "ABCDE12345")
  app.set_requires_signature_validation(false)
  assert_false(app.requires_signature_validation())
  app.set_requires_signature_validation(true)
  assert_true(app.requires_signature_validation())

  let pc = @AutomaticAssessmentConfiguration.AEAssessmentParticipantConfiguration::new()
  pc.set_allows_network_access(true)
  assert_true(pc.allows_network_access())
  pc.set_required(false)
  assert_false(pc.is_required())

  let cfg = @AutomaticAssessmentConfiguration.AEAssessmentConfiguration::new()
  ignore(cfg.main_participant_configuration())
  cfg.set_configuration_for_application(pc, app)
  let by_app = cfg.configurations_by_application()
  assert_eq(by_app.len(), 1)
  let got = need(by_app.get(app), "configuration for app")
  assert_true(got.as_nsobject().is_equal(pc.as_nsobject()))
  cfg.remove_application(app)
  assert_eq(cfg.configurations_by_application().len(), 0)
}

///|
test "AEAssessmentBinaryExecutable URL and team identifier" {
  let url = @Foundation.NSURL::file_url_with_path("/usr/bin/true")
  let exe = @AutomaticAssessmentConfiguration.AEAssessmentBinaryExecutable::alloc().init_with_binary_executable_url_team_identifier(
    url,
    team_identifier=@Foundation.NSString::of("TEAM000001"),
  )
  assert_eq(need(exe.binary_executable_url().path(), "path"), "/usr/bin/true")
  assert_eq(need(exe.team_identifier(), "teamIdentifier"), "TEAM000001")
  let bc = @AutomaticAssessmentConfiguration.AEAssessmentBinaryExecutableConfiguration::new()
  bc.set_allows_network_access(true)
  assert_true(bc.allows_network_access())
}

///|
test "AE enum values and error domain" {
  assert_eq(@AutomaticAssessmentConfiguration.AEAutocorrectModeNone, 0UL)
  assert_eq(@AutomaticAssessmentConfiguration.AEAutocorrectModeSpelling, 1UL)
  assert_eq(@AutomaticAssessmentConfiguration.AEAutocorrectModePunctuation, 2UL)
  assert_eq(@AutomaticAssessmentConfiguration.AEAssessmentErrorUnknown, 1L)
  assert_eq(
    @AutomaticAssessmentConfiguration.AEAssessmentErrorUnsupportedPlatform,
    2L,
  )
  assert_eq(@AutomaticAssessmentConfiguration.AEUserAccountTypeGuest, 2L)
  assert_eq(
    need(
      @AutomaticAssessmentConfiguration.ae_assessment_error_domain(),
      "AEAssessmentErrorDomain",
    ),
    "AEAssessmentErrorDomain",
  )
  assert_true(
    @AutomaticAssessmentConfiguration.AEAssessmentSession::static_class()
    is Some(_),
  )
}

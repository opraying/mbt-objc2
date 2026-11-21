///|
/// Black-box AuthenticationServices. No objc2 `src/tests` (the handwritten
/// lib.rs only re-exports). Offline credential / identity / request value
/// objects round-trip; no web-auth session is started, no authorization
/// controller performs requests (both present UI).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// macOS and iOS ship every class these tests use; tvOS, watchOS and
/// visionOS lack some. There a missing class skips the test.
fn platform_has(names : Array[String]) -> Bool {
  if @Objc2Runtime.target_os() is (MacOS | IOS | MacCatalyst) {
    return true
  }
  for n in names {
    if @Objc2Runtime.Class::lookup_str(n) is None {
      println("skip: \{n} unavailable on this platform")
      return false
    }
  }
  true
}

///|
fn[T : @Objc2Runtime.ObjCObject] str_of(o : T?, what : String) -> String {
  let s : @Foundation.NSString = need(@Objc2Runtime.cast(need(o, what)), what)
  s.to_str()
}

///|
test "ASPasswordCredential user password" {
  let user = need(@Foundation.NSString::from_str(b"user"), "user")
  let pass = need(@Foundation.NSString::from_str(b"secret"), "password")
  let cred = need(
    @AuthenticationServices.ASPasswordCredential::credential_with_user_password(
      user,
      pass,
    ),
    "credential",
  )
  assert_true(need(cred.user(), "user()").is_equal(user))
  assert_true(need(cred.password(), "password()").is_equal(pass))
  let other = need(
    @AuthenticationServices.ASPasswordCredential::credential_with_user_password(
      @Foundation.NSString::of("someone"),
      pass,
    ),
    "other",
  )
  assert_false(need(other.user(), "other user").is_equal(user))
}

///|
test "ASCredentialServiceIdentifier and ASPasswordCredentialIdentity" {
  guard platform_has(["ASCredentialServiceIdentifier","ASPasswordCredentialIdentity"]) else { return }
  let sid = need(
    need(@AuthenticationServices.ASCredentialServiceIdentifier::alloc(), "alloc").init_with_identifier_type(
      @Foundation.NSString::of("example.com"),
      @AuthenticationServices.ASCredentialServiceIdentifierTypeDomain,
    ),
    "initWithIdentifier:type:",
  )
  assert_eq(need(sid.identifier(), "identifier").to_str(), "example.com")
  assert_eq(sid.type_(), 0L)
  let url_sid = need(
    need(@AuthenticationServices.ASCredentialServiceIdentifier::alloc(), "alloc").init_with_identifier_type(
      @Foundation.NSString::of("https://example.com/login"),
      @AuthenticationServices.ASCredentialServiceIdentifierTypeURL,
    ),
    "url sid",
  )
  assert_eq(url_sid.type_(), 1L)
  let ident = need(
    @AuthenticationServices.ASPasswordCredentialIdentity::identity_with_service_identifier_user_record_identifier(
      sid,
      @Foundation.NSString::of("ada"),
      Some(@Foundation.NSString::of("rec-42")),
    ),
    "identity",
  )
  assert_eq(need(ident.user(), "user").to_str(), "ada")
  assert_eq(need(ident.record_identifier(), "record").to_str(), "rec-42")
  assert_eq(
    need(need(ident.service_identifier(), "service").identifier(), "sid").to_str(),
    "example.com",
  )
  ident.set_rank(7L)
  assert_eq(ident.rank(), 7L)
  let no_record = need(
    @AuthenticationServices.ASPasswordCredentialIdentity::identity_with_service_identifier_user_record_identifier(
      url_sid,
      @Foundation.NSString::of("grace"),
      None,
    ),
    "identity without record",
  )
  assert_true(no_record.record_identifier() is None)
}

///|
test "ASPasskeyCredentialIdentity and ASOneTimeCodeCredential" {
  guard platform_has(["ASPasskeyCredentialIdentity","ASOneTimeCodeCredential"]) else { return }
  let cred_id = need(@Foundation.NSData::from_bytes(b"\x01\x02\x03\x04"), "cred id")
  let handle = need(@Foundation.NSData::from_bytes(b"user-handle"), "handle")
  let pk = need(
    @AuthenticationServices.ASPasskeyCredentialIdentity::identity_with_relying_party_identifier_user_name_credential_id_user_handle_record_identifier(
      @Foundation.NSString::of("example.com"),
      @Foundation.NSString::of("ada@example.com"),
      cred_id,
      handle,
      None,
    ),
    "passkey identity",
  )
  assert_eq(need(pk.relying_party_identifier(), "rp").to_str(), "example.com")
  assert_eq(need(pk.user_name(), "user_name").to_str(), "ada@example.com")
  assert_eq(need(pk.credential_id(), "credential_id").to_bytes(), b"\x01\x02\x03\x04")
  assert_eq(need(pk.user_handle(), "user_handle").to_bytes(), b"user-handle")
  let otc = need(
    @AuthenticationServices.ASOneTimeCodeCredential::credential_with_code(
      @Foundation.NSString::of("123456"),
    ),
    "one-time code",
  )
  assert_eq(need(otc.code(), "code").to_str(), "123456")
}

///|
test "ASAuthorizationAppleIDProvider request scopes, state, nonce" {
  guard platform_has(["ASAuthorizationAppleIDProvider","ASAuthorizationController"]) else { return }
  let provider = need(
    @AuthenticationServices.ASAuthorizationAppleIDProvider::new(),
    "provider",
  )
  let req = need(provider.create_request(), "createRequest")
  let oidc = req.as_asauthorizationopenidrequest()
  let full_name = need(
    @AuthenticationServices.as_authorization_scope_full_name(),
    "ASAuthorizationScopeFullName",
  )
  let email = need(
    @AuthenticationServices.as_authorization_scope_email(),
    "ASAuthorizationScopeEmail",
  )
  assert_eq(full_name.to_str(), "full_name")
  assert_eq(email.to_str(), "email")
  oidc.set_requested_scopes(Some(@Foundation.NSArrayOf::from_array([full_name, email])))
  let scopes = need(oidc.requested_scopes(), "requested_scopes")
  assert_eq(scopes.count(), 2UL)
  oidc.set_state(Some(@Foundation.NSString::of("xyz")))
  oidc.set_nonce(Some(@Foundation.NSString::of("n-0S6_WzA2Mj")))
  assert_eq(need(oidc.state(), "state").to_str(), "xyz")
  assert_eq(need(oidc.nonce(), "nonce").to_str(), "n-0S6_WzA2Mj")
  req.set_user(Some(@Foundation.NSString::of("000123.abc")))
  assert_eq(need(req.user(), "user").to_str(), "000123.abc")
  let login = need(
    @AuthenticationServices.as_authorization_operation_login(),
    "ASAuthorizationOperationLogin",
  )
  oidc.set_requested_operation(login)
  assert_eq(str_of(oidc.requested_operation(), "requested_operation"), "login")
  // Building a controller with requests does not present UI.
  let ctrl = need(
    need(@AuthenticationServices.ASAuthorizationController::alloc(), "alloc").init_with_authorization_requests(
      @Foundation.NSArrayOf::from_array([req.as_asauthorizationrequest()]),
    ),
    "controller",
  )
  assert_eq(need(ctrl.authorization_requests(), "requests").count(), 1UL)
}

///|
test "ASAuthorizationPlatformPublicKeyCredentialProvider registration and assertion requests" {
  guard platform_has(["ASAuthorizationPlatformPublicKeyCredentialProvider","ASAuthorizationPlatformPublicKeyCredentialDescriptor","ASAuthorizationPublicKeyCredentialParameters"]) else { return }
  let provider = need(
    need(
      @AuthenticationServices.ASAuthorizationPlatformPublicKeyCredentialProvider::alloc(),
      "alloc",
    ).init_with_relying_party_identifier(@Foundation.NSString::of("example.com")),
    "provider",
  )
  assert_eq(need(provider.relying_party_identifier(), "rp").to_str(), "example.com")
  let challenge = need(@Foundation.NSData::from_bytes(b"challenge-bytes"), "challenge")
  let user_id = need(@Foundation.NSData::from_bytes(b"uid-1"), "uid")
  let reg = need(
    provider.create_credential_registration_request_with_challenge_name_user_id(
      challenge,
      @Foundation.NSString::of("ada"),
      user_id,
    ),
    "registration request",
  )
  let base = @AuthenticationServices.ASAuthorizationPublicKeyCredentialRegistrationRequest::from_object(
    reg.as_object(),
  )
  assert_eq(need(base.relying_party_identifier(), "reg rp").to_str(), "example.com")
  assert_eq(need(base.name(), "name").to_str(), "ada")
  assert_eq(need(base.user_id(), "user_id").to_bytes(), b"uid-1")
  assert_eq(need(base.challenge(), "challenge").to_bytes(), b"challenge-bytes")
  base.set_display_name(Some(@Foundation.NSString::of("Ada L.")))
  assert_eq(need(base.display_name(), "display_name").to_str(), "Ada L.")
  let required = need(
    @AuthenticationServices.as_authorization_public_key_credential_user_verification_preference_required(),
    "required",
  )
  assert_eq(required.to_str(), "required")
  base.set_user_verification_preference(required)
  assert_eq(
    str_of(base.user_verification_preference(), "user_verification_preference"),
    "required",
  )
  let direct = need(
    @AuthenticationServices.as_authorization_public_key_credential_attestation_kind_direct(),
    "direct",
  )
  base.set_attestation_preference(direct)
  assert_eq(str_of(base.attestation_preference(), "attestation"), "direct")
  assert_eq(reg.request_style(), 0L)
  let assertion = need(
    provider.create_credential_assertion_request_with_challenge(challenge),
    "assertion request",
  )
  let desc = need(
    need(
      @AuthenticationServices.ASAuthorizationPlatformPublicKeyCredentialDescriptor::alloc(),
      "alloc",
    ).init_with_credential_id(need(@Foundation.NSData::from_bytes(b"cid"), "cid")),
    "descriptor",
  )
  assertion.set_allowed_credentials(@Foundation.NSArrayOf::from_array([desc]))
  assert_eq(need(assertion.allowed_credentials(), "allowed").count(), 1UL)
  let params = need(
    need(
      @AuthenticationServices.ASAuthorizationPublicKeyCredentialParameters::alloc(),
      "alloc",
    ).init_with_algorithm(-7L), // ES256 (COSE)
    "parameters",
  )
  assert_eq(params.algorithm(), -7L)
}

///|
test "ASWebAuthenticationSessionCallback matches URLs; session properties" {
  guard platform_has(["ASWebAuthenticationSessionCallback","ASWebAuthenticationSession"]) else { return }
  let cb = need(
    @AuthenticationServices.ASWebAuthenticationSessionCallback::callback_with_custom_scheme(
      @Foundation.NSString::of("myapp"),
    ),
    "custom scheme callback",
  )
  assert_true(cb.matches_url(need(@Foundation.NSURL::parse("myapp://done?code=1"), "url")))
  assert_false(cb.matches_url(need(@Foundation.NSURL::parse("other://done"), "url2")))
  let https = need(
    @AuthenticationServices.ASWebAuthenticationSessionCallback::callback_with_https_host_path(
      @Foundation.NSString::of("example.com"),
      @Foundation.NSString::of("/auth/done"),
    ),
    "https callback",
  )
  assert_true(
    https.matches_url(need(@Foundation.NSURL::parse("https://example.com/auth/done"), "u3")),
  )
  assert_false(
    https.matches_url(need(@Foundation.NSURL::parse("https://evil.com/auth/done"), "u4")),
  )
  let handler = need(@Objc2Runtime.block_id_id(fn(_, _) { () }), "block")
  let session = need(
    need(@AuthenticationServices.ASWebAuthenticationSession::alloc(), "alloc").init_with_url_callback_completion_handler_raw(
      need(@Foundation.NSURL::parse("https://example.com/authorize"), "auth url"),
      cb,
      handler,
    ),
    "session",
  )
  assert_false(session.prefers_ephemeral_web_browser_session())
  session.set_prefers_ephemeral_web_browser_session(true)
  assert_true(session.prefers_ephemeral_web_browser_session())
  session.set_additional_header_fields(
    Some(
      @Foundation.NSDictionaryOf::from_pairs([
        (@Foundation.NSString::of("X-Test"), @Foundation.NSString::of("1")),
      ]),
    ),
  )
  assert_eq(need(session.additional_header_fields(), "headers").count(), 1UL)
}

///|
test "AuthenticationServices error domains and enum values" {
  assert_eq(
    need(@AuthenticationServices.as_authorization_error_domain(), "domain").to_str(),
    "com.apple.AuthenticationServices.AuthorizationError",
  )
  assert_eq(
    need(@AuthenticationServices.as_web_authentication_session_error_domain(), "domain").to_str(),
    "com.apple.AuthenticationServices.WebAuthenticationSession",
  )
  assert_eq(@AuthenticationServices.ASAuthorizationErrorCanceled, 1001L)
  assert_eq(@AuthenticationServices.ASAuthorizationErrorNotInteractive, 1005L)
  assert_eq(@AuthenticationServices.ASWebAuthenticationSessionErrorCodeCanceledLogin, 1L)
  assert_eq(@AuthenticationServices.ASCredentialServiceIdentifierTypeApp, 2L)
  assert_eq(@AuthenticationServices.ASAuthorizationAppleIDProviderCredentialTransferred, 3L)
  assert_eq(@AuthenticationServices.ASCredentialIdentityTypes::one_time_code().bits(), 4L)
}
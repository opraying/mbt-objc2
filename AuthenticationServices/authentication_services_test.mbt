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

///|
test "ASPasswordCredential user password" {
  let cred = @AuthenticationServices.ASPasswordCredential::credential_with_user(
    "user",
    password="secret",
  )
  assert_eq(cred.user(), "user")
  assert_eq(cred.password(), "secret")
  let other = @AuthenticationServices.ASPasswordCredential::credential_with_user(
    "someone",
    password="secret",
  )
  assert_true(other.user() != "user")
}

///|
test "ASCredentialServiceIdentifier and ASPasswordCredentialIdentity" {
  guard platform_has([
    "ASCredentialServiceIdentifier", "ASPasswordCredentialIdentity",
  ]) else {
    return
  }
  let sid = @AuthenticationServices.ASCredentialServiceIdentifier::alloc().init_with_identifier(
    "example.com",
    type_=@AuthenticationServices.ASCredentialServiceIdentifierTypeDomain,
  )
  assert_eq(sid.identifier(), "example.com")
  assert_eq(sid.type_(), 0L)
  let url_sid = @AuthenticationServices.ASCredentialServiceIdentifier::alloc().init_with_identifier(
    "https://example.com/login",
    type_=@AuthenticationServices.ASCredentialServiceIdentifierTypeURL,
  )
  assert_eq(url_sid.type_(), 1L)
  let ident = @AuthenticationServices.ASPasswordCredentialIdentity::identity_with_service_identifier(
    sid,
    user="ada",
    record_identifier=@Foundation.NSString::of("rec-42"),
  )
  assert_eq(ident.user(), "ada")
  assert_eq(need(ident.record_identifier(), "record"), "rec-42")
  assert_eq(ident.service_identifier().identifier(), "example.com")
  ident.set_rank(7L)
  assert_eq(ident.rank(), 7L)
  let no_record = @AuthenticationServices.ASPasswordCredentialIdentity::identity_with_service_identifier(
    url_sid,
    user="grace",
  )
  assert_true(no_record.record_identifier() is None)
}

///|
test "ASPasskeyCredentialIdentity and ASOneTimeCodeCredential" {
  guard platform_has(["ASPasskeyCredentialIdentity", "ASOneTimeCodeCredential"]) else {
    return
  }
  let cred_id = @Foundation.NSData::from_bytes(b"\x01\x02\x03\x04")
  let handle = @Foundation.NSData::from_bytes(b"user-handle")
  let pk = @AuthenticationServices.ASPasskeyCredentialIdentity::identity_with_relying_party_identifier(
    "example.com",
    user_name="ada@example.com",
    credential_id=cred_id,
    user_handle=handle,
  )
  assert_eq(pk.relying_party_identifier(), "example.com")
  assert_eq(pk.user_name(), "ada@example.com")
  assert_eq(pk.credential_id().to_bytes(), b"\x01\x02\x03\x04")
  assert_eq(pk.user_handle().to_bytes(), b"user-handle")
  let otc = @AuthenticationServices.ASOneTimeCodeCredential::credential_with_code(
    "123456",
  )
  assert_eq(otc.code(), "123456")
}

///|
test "ASAuthorizationAppleIDProvider request scopes, state, nonce" {
  guard platform_has([
    "ASAuthorizationAppleIDProvider", "ASAuthorizationController",
  ]) else {
    return
  }
  let provider = @AuthenticationServices.ASAuthorizationAppleIDProvider::new()
  let req = provider.create_request()
  let oidc = req.as_asauthorizationopenidrequest()
  let full_name = need(
    @AuthenticationServices.as_authorization_scope_full_name(),
    "ASAuthorizationScopeFullName",
  )
  let email = need(
    @AuthenticationServices.as_authorization_scope_email(),
    "ASAuthorizationScopeEmail",
  )
  assert_eq(full_name, "full_name")
  assert_eq(email, "email")
  oidc.set_requested_scopes(
    Some(
      @Foundation.NSArrayOf::from_array([
        @Foundation.NSString::of(full_name),
        @Foundation.NSString::of(email),
      ]),
    ),
  )
  let scopes = need(oidc.requested_scopes(), "requested_scopes")
  assert_eq(scopes.count(), 2UL)
  oidc.set_state(Some(@Foundation.NSString::of("xyz")))
  oidc.set_nonce(Some(@Foundation.NSString::of("n-0S6_WzA2Mj")))
  assert_eq(need(oidc.state(), "state"), "xyz")
  assert_eq(need(oidc.nonce(), "nonce"), "n-0S6_WzA2Mj")
  req.set_user(Some(@Foundation.NSString::of("000123.abc")))
  assert_eq(need(req.user(), "user"), "000123.abc")
  let login = need(
    @AuthenticationServices.as_authorization_operation_login(),
    "ASAuthorizationOperationLogin",
  )
  oidc.set_requested_operation(login)
  assert_eq(oidc.requested_operation(), "login")
  // Building a controller with requests does not present UI.
  let ctrl = @AuthenticationServices.ASAuthorizationController::alloc().init_with_authorization_requests(
    @Foundation.NSArrayOf::from_array([req.as_asauthorizationrequest()]),
  )
  assert_eq(ctrl.authorization_requests().count(), 1UL)
}

///|
test "ASAuthorizationPlatformPublicKeyCredentialProvider registration and assertion requests" {
  guard platform_has([
    "ASAuthorizationPlatformPublicKeyCredentialProvider", "ASAuthorizationPlatformPublicKeyCredentialDescriptor",
    "ASAuthorizationPublicKeyCredentialParameters",
  ]) else {
    return
  }
  let provider = @AuthenticationServices.ASAuthorizationPlatformPublicKeyCredentialProvider::alloc().init_with_relying_party_identifier(
    "example.com",
  )
  assert_eq(provider.relying_party_identifier(), "example.com")
  let challenge = @Foundation.NSData::from_bytes(b"challenge-bytes")
  let user_id = @Foundation.NSData::from_bytes(b"uid-1")
  let reg = provider.create_credential_registration_request_with_challenge(
    challenge,
    name="ada",
    user_id~,
  )
  let base = @AuthenticationServices.ASAuthorizationPublicKeyCredentialRegistrationRequest::from_object(
    reg.as_object(),
  )
  assert_eq(base.relying_party_identifier(), "example.com")
  assert_eq(base.name(), "ada")
  assert_eq(base.user_id().to_bytes(), b"uid-1")
  assert_eq(base.challenge().to_bytes(), b"challenge-bytes")
  base.set_display_name(Some(@Foundation.NSString::of("Ada L.")))
  assert_eq(need(base.display_name(), "display_name"), "Ada L.")
  let required = need(
    @AuthenticationServices.as_authorization_public_key_credential_user_verification_preference_required(),
    "required",
  )
  assert_eq(required, "required")
  base.set_user_verification_preference(required)
  assert_eq(base.user_verification_preference(), "required")
  let direct = need(
    @AuthenticationServices.as_authorization_public_key_credential_attestation_kind_direct(),
    "direct",
  )
  base.set_attestation_preference(direct)
  assert_eq(base.attestation_preference(), "direct")
  assert_eq(reg.request_style(), 0L)
  let assertion = provider.create_credential_assertion_request_with_challenge(
    challenge,
  )
  let desc = @AuthenticationServices.ASAuthorizationPlatformPublicKeyCredentialDescriptor::alloc().init_with_credential_id(
    @Foundation.NSData::from_bytes(b"cid"),
  )
  assertion.set_allowed_credentials(@Foundation.NSArrayOf::from_array([desc]))
  assert_eq(assertion.allowed_credentials().count(), 1UL)
  let params = @AuthenticationServices.ASAuthorizationPublicKeyCredentialParameters::alloc().init_with_algorithm(
    -7L, // ES256 (COSE)
  )
  assert_eq(params.algorithm(), -7L)
}

///|
test "ASWebAuthenticationSessionCallback matches URLs; session properties" {
  guard platform_has([
    "ASWebAuthenticationSessionCallback", "ASWebAuthenticationSession",
  ]) else {
    return
  }
  let cb = @AuthenticationServices.ASWebAuthenticationSessionCallback::callback_with_custom_scheme(
    "myapp",
  )
  assert_true(
    cb.matches_url(need(@Foundation.NSURL::parse("myapp://done?code=1"), "url")),
  )
  assert_false(
    cb.matches_url(need(@Foundation.NSURL::parse("other://done"), "url2")),
  )
  let https = @AuthenticationServices.ASWebAuthenticationSessionCallback::callback_with_https_host(
    "example.com",
    path="/auth/done",
  )
  assert_true(
    https.matches_url(
      need(@Foundation.NSURL::parse("https://example.com/auth/done"), "u3"),
    ),
  )
  assert_false(
    https.matches_url(
      need(@Foundation.NSURL::parse("https://evil.com/auth/done"), "u4"),
    ),
  )
  let handler = need(@Objc2Runtime.block_id_id(fn(_, _) { () }), "block")
  let session = @AuthenticationServices.ASWebAuthenticationSession::alloc().init_with_url_callback_raw(
    need(@Foundation.NSURL::parse("https://example.com/authorize"), "auth url"),
    cb,
    handler,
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
    need(@AuthenticationServices.as_authorization_error_domain(), "domain"),
    "com.apple.AuthenticationServices.AuthorizationError",
  )
  assert_eq(
    need(
      @AuthenticationServices.as_web_authentication_session_error_domain(),
      "domain",
    ),
    "com.apple.AuthenticationServices.WebAuthenticationSession",
  )
  assert_eq(@AuthenticationServices.ASAuthorizationErrorCanceled, 1001L)
  assert_eq(@AuthenticationServices.ASAuthorizationErrorNotInteractive, 1005L)
  assert_eq(
    @AuthenticationServices.ASWebAuthenticationSessionErrorCodeCanceledLogin,
    1L,
  )
  assert_eq(@AuthenticationServices.ASCredentialServiceIdentifierTypeApp, 2L)
  assert_eq(
    @AuthenticationServices.ASAuthorizationAppleIDProviderCredentialTransferred,
    3L,
  )
  assert_eq(
    @AuthenticationServices.ASCredentialIdentityTypes::one_time_code().bits(),
    4L,
  )
}

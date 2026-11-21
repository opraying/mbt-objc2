///|
/// Black-box Accounts. No objc2 `src/tests`; offline `ACAccount` /
/// `ACAccountCredential` property round-trips, `ACErrorCode` values and
/// string constants against `ACError.h` / `ACAccountType.h`. Does not
/// request access (no TCC prompt). No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "ACAccountStore new" {
  let store = need(@Accounts.ACAccountStore::new(), "ACAccountStore")
  match store.accounts() {
    None => abort("accounts")
    Some(arr) => assert_true(arr.len() >= 0L)
  }
}

///|
test "ACAccountCredential OAuth init and oauthToken round-trip" {
  let cred = need(
    need(@Accounts.ACAccountCredential::alloc(), "alloc").init_with_o_auth_token_token_secret(
      @Foundation.NSString::of("tok-123"),
      @Foundation.NSString::of("secret-456"),
    ),
    "initWithOAuthToken:tokenSecret:",
  )
  assert_eq(need(cred.oauth_token(), "oauthToken").to_str(), "tok-123")
  cred.set_oauth_token(@Foundation.NSString::of("tok-789"))
  assert_eq(need(cred.oauth_token(), "oauthToken'").to_str(), "tok-789")

  let expiry = need(
    @Foundation.NSDate::date_with_time_interval_since1970(2000000000.0),
    "NSDate",
  )
  let cred2 = need(
    need(@Accounts.ACAccountCredential::alloc(), "alloc").init_with_o_auth2_token_refresh_token_expiry_date(
      @Foundation.NSString::of("oauth2-token"),
      @Foundation.NSString::of("refresh"),
      expiry,
    ),
    "initWithOAuth2Token:",
  )
  assert_eq(need(cred2.oauth_token(), "oauth2 token").to_str(), "oauth2-token")
}

///|
test "ACAccount username, description, credential round-trip" {
  let acct = need(@Accounts.ACAccount::new(), "ACAccount")
  acct.set_username(@Foundation.NSString::of("ada@example.com"))
  acct.set_account_description(@Foundation.NSString::of("Ada's account"))
  assert_eq(need(acct.username(), "username").to_str(), "ada@example.com")
  assert_eq(
    need(acct.account_description(), "accountDescription").to_str(),
    "Ada's account",
  )
  let cred = need(
    need(@Accounts.ACAccountCredential::alloc(), "alloc").init_with_o_auth_token_token_secret(
      @Foundation.NSString::of("t"),
      @Foundation.NSString::of("s"),
    ),
    "credential",
  )
  acct.set_credential(cred)
  let back = need(acct.credential(), "credential back")
  assert_eq(need(back.oauth_token(), "token").to_str(), "t")
}

///|
test "ACErrorCode values and string constants" {
  assert_eq(@Accounts.ACErrorUnknown, 1U)
  assert_eq(@Accounts.ACErrorPermissionDenied, 7U)
  assert_eq(@Accounts.ACErrorCredentialNotFound, 11U)
  assert_eq(@Accounts.ACErrorCredentialItemNotExpired, 23U)
  assert_eq(
    need(@Accounts.ac_error_domain(), "ACErrorDomain").to_str(),
    "com.apple.accounts",
  )
  assert_eq(
    need(@Accounts.ac_account_type_identifier_twitter(), "Twitter").to_str(),
    "com.apple.twitter",
  )
  assert_eq(
    need(@Accounts.ac_account_type_identifier_facebook(), "Facebook").to_str(),
    "com.apple.facebook",
  )
  assert_true(
    need(
      @Accounts.ac_account_store_did_change_notification(),
      "ACAccountStoreDidChangeNotification",
    ).length() >
    0UL,
  )
}
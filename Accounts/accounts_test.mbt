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
  let store = @Accounts.ACAccountStore::new()
  match store.accounts() {
    None => abort("accounts")
    Some(arr) => assert_true(arr.len() >= 0L)
  }
}

///|
test "ACAccountCredential OAuth init and oauthToken round-trip" {
  let cred = @Accounts.ACAccountCredential::alloc().init_with_o_auth_token(
      @Foundation.NSString::of("tok-123"),
      token_secret=@Foundation.NSString::of("secret-456"),
    )
  assert_eq(need(cred.oauth_token(), "oauthToken"), "tok-123")
  cred.set_oauth_token("tok-789")
  assert_eq(need(cred.oauth_token(), "oauthToken'"), "tok-789")

  let expiry = @Foundation.NSDate::date_with_time_interval_since1970(2000000000.0)
  let cred2 = @Accounts.ACAccountCredential::alloc().init_with_o_auth2_token(
      @Foundation.NSString::of("oauth2-token"),
      refresh_token=@Foundation.NSString::of("refresh"),
      expiry_date=expiry,
    )
  assert_eq(need(cred2.oauth_token(), "oauth2 token"), "oauth2-token")
}

///|
test "ACAccount username, description, credential round-trip" {
  let acct = @Accounts.ACAccount::new()
  acct.set_username("ada@example.com")
  acct.set_account_description("Ada's account")
  assert_eq(need(acct.username(), "username"), "ada@example.com")
  assert_eq(
    need(acct.account_description(), "accountDescription"),
    "Ada's account",
  )
  let cred = @Accounts.ACAccountCredential::alloc().init_with_o_auth_token(
      @Foundation.NSString::of("t"),
      token_secret=@Foundation.NSString::of("s"),
    )
  acct.set_credential(cred)
  let back = need(acct.credential(), "credential back")
  assert_eq(need(back.oauth_token(), "token"), "t")
}

///|
test "ACErrorCode values and string constants" {
  assert_eq(@Accounts.ACErrorUnknown, 1U)
  assert_eq(@Accounts.ACErrorPermissionDenied, 7U)
  assert_eq(@Accounts.ACErrorCredentialNotFound, 11U)
  assert_eq(@Accounts.ACErrorCredentialItemNotExpired, 23U)
  assert_eq(
    need(@Accounts.ac_error_domain(), "ACErrorDomain"),
    "com.apple.accounts",
  )
  assert_eq(
    need(@Accounts.ac_account_type_identifier_twitter(), "Twitter"),
    "com.apple.twitter",
  )
  assert_eq(
    need(@Accounts.ac_account_type_identifier_facebook(), "Facebook"),
    "com.apple.facebook",
  )
  assert_true(
    need(
      @Accounts.ac_account_store_did_change_notification(),
      "ACAccountStoreDidChangeNotification",
    ).length() >
    0,
  )
}
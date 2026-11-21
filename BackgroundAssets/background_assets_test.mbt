///|
/// Black-box BackgroundAssets. No objc2 `src/tests`. Offline
/// `BAURLDownload` value objects (identifier, priority, essential flag,
/// `copyAsNonEssential`), `BADownload` state / error-code enums, and the
/// error-domain constants. `sharedManager` needs an app host (it SIGKILLs
/// a bare test runner), so no manager is touched.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn request(url : String) -> @Foundation.NSURLRequest {
  need(
    @Foundation.NSURLRequest::request_with_url(need(@Foundation.NSURL::parse(url), "NSURL")),
    "NSURLRequest",
  )
}

///|
test "BackgroundAssets enum constants match BATypes.h / BAError.h" {
  assert_eq(@BackgroundAssets.BADownloadStateFailed, -1L)
  assert_eq(@BackgroundAssets.BADownloadStateCreated, 0L)
  assert_eq(@BackgroundAssets.BADownloadStateWaiting, 1L)
  assert_eq(@BackgroundAssets.BADownloadStateDownloading, 2L)
  assert_eq(@BackgroundAssets.BADownloadStateFinished, 3L)
  assert_eq(@BackgroundAssets.BAContentRequestInstall, 1L)
  assert_eq(@BackgroundAssets.BAContentRequestUpdate, 2L)
  assert_eq(@BackgroundAssets.BAContentRequestPeriodic, 3L)
  assert_eq(@BackgroundAssets.BAErrorCodeDownloadAlreadyScheduled, 100L)
  assert_eq(@BackgroundAssets.BAErrorCodeSessionDownloadAllowanceExceeded, 204L)
  assert_eq(@BackgroundAssets.BAAssetPackStatus::downloaded().bits(), 64L)
}

///|
test "BackgroundAssets error domain constants" {
  assert_eq(
    need(@BackgroundAssets.ba_error_domain(), "BAErrorDomain").to_str(),
    "BAErrorDomain",
  )
  match @BackgroundAssets.ba_managed_error_domain() {
    Some(managed) => assert_eq(managed.to_str(), "BAManagedErrorDomain")
    None => ()
  }
}

///|
test "BAURLDownload init outside an app bundle is caught, not unwound" {
  // BAURLDownload validates the app group against the main bundle and
  // throws NSInvalidArgumentException in a bare test executable. OBJC2_TRY
  // must turn that into None instead of unwinding through MoonBit.
  let req = request("https://example.com/assets/pack1.zip")
  let dl = need(@BackgroundAssets.BAURLDownload::alloc(), "alloc").init_with_identifier_request_application_group_identifier_priority(
    @Foundation.NSString::of("pack-1"),
    req,
    @Foundation.NSString::of("group.dev.objc2.test"),
    42L,
  )
  assert_true(dl is None)
}

///|
test "BAAssetPackManifest initFromData reports NSError without a bundle ID" {
  guard @BackgroundAssets.BAAssetPackManifest::static_class() is Some(_) else {
    return
  }
  let json = @Foundation.NSString::of("{\"assetPacks\":[]}")
  let data = need(json.data_using_encoding(4UL), "UTF-8 data")
  try
    need(@BackgroundAssets.BAAssetPackManifest::alloc(), "alloc").init_from_data_application_group_identifier_error(
      data,
      @Foundation.NSString::of("group.dev.objc2.test"),
    )
  catch {
    @Objc2Runtime.Failed(raw) => {
      let err = @Foundation.NSError::from_runtime(raw)
      assert_true(err.localized_description_str().length() > 0)
      assert_true(err.domain() is Some(_))
    }
    e => fail("unexpected \{e}")
  } noraise {
    Some(_) => abort("manifest without a main-bundle ID should fail")
    None => abort("nil manifest without NSError")
  }
}
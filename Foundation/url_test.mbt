// URLs and URL sessions.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "url: roundtrip" {
  for p in ["/abc/def", "/\u{0008}"] {
    let url = need(@Foundation.NSURL::file_path(p), p)
    assert_true(url.is_file_url())
    assert_eq(url.path_str(), Some(p))
  }
  let url = need(@Foundation.NSURL::file_path("/abc/def"), "fsrep")
  assert_eq(url.file_system_representation(), b"/abc/def")
}

///|
test "NSURL get_resource_value_for_key_error with Out[NSObject] and @sym key" {
  let key = need(@Foundation.nsurl_is_directory_key(), "NSURLIsDirectoryKey")
  let dir_url = need(@Foundation.NSURL::dir_path("/private/tmp"), "/private/tmp url")
  let out : @Objc2Runtime.Out[@Foundation.NSObject] = @Objc2Runtime.Out::new()
  dir_url.get_resource_value_for_key_error(out, key)
  let val = need(out.val, "resource value")
  let num : @Foundation.NSNumber = need(@Objc2Runtime.cast(val), "NSNumber")
  assert_true(num.as_bool())
}

///|
test "NSURLRequest NSMutableURLRequest and offline NSURLSession task properties" {
  let url = need(
    @Foundation.NSURL::parse("https://example.com/api/v1/items?limit=10"),
    "url",
  )
  let req = need(@Foundation.NSURLRequest::request_with_url(url), "NSURLRequest")
  let req_url = need(req.url(), "req.url")
  assert_eq(
    req_url.absolute_str(),
    Some("https://example.com/api/v1/items?limit=10"),
  )
  let http_method = need(req.http_method(), "req.http_method")
  assert_eq(http_method.to_str(), "GET")

  let mreq = need(
    @Foundation.NSMutableURLRequest::request_with_url(url),
    "NSMutableURLRequest",
  )
  mreq.set_http_method(@Foundation.NSString::of("POST"))
  mreq.set_timeout_interval(15.0)
  mreq.set_value_for_http_header_field(
    Some(@Foundation.NSString::of("application/json")),
    @Foundation.NSString::of("Content-Type"),
  )
  let body = need(@Foundation.NSData::from_bytes(b"{\"ok\":true}"), "body")
  mreq.set_http_body(Some(body))

  let as_req = mreq.as_nsurlrequest()
  assert_eq(need(as_req.http_method(), "POST").to_str(), "POST")
  assert_eq(as_req.timeout_interval(), 15.0)
  assert_eq(
    need(
      as_req.value_for_http_header_field(@Foundation.NSString::of("Content-Type")),
      "Content-Type header",
    ).to_str(),
    "application/json",
  )
  assert_eq(need(as_req.http_body(), "http_body").to_bytes(), b"{\"ok\":true}")

  // Offline NSURLSession task inspection (created suspended; never resumed)
  let cfg = need(
    @Foundation.NSURLSessionConfiguration::ephemeral_session_configuration(),
    "ephemeral config",
  )
  let session = need(
    @Foundation.NSURLSession::session_with_configuration(cfg),
    "ephemeral session",
  )
  let task = need(session.data_task_with_request(as_req), "dataTask")
  let base_task = task.as_nsurlsessiontask()
  // NSURLSessionTaskStateSuspended == 1
  assert_eq(base_task.state(), 1L)
  let orig = need(base_task.original_request(), "originalRequest")
  assert_eq(need(orig.http_method(), "orig method").to_str(), "POST")
  assert_eq(
    need(orig.url(), "orig url").absolute_str(),
    Some("https://example.com/api/v1/items?limit=10"),
  )
  base_task.cancel()
  session.invalidate_and_cancel()
}

///|
test "NSURLSession data_from_url_async data: URL" {
  @Objc2Runtime.run_async(() => {
    let session = match @Foundation.NSURLSession::shared_session() {
      Some(s) => s
      None => abort("shared_session")
    }
    let url = match @Foundation.NSURL::parse(
      "data:text/plain;charset=utf-8,Hello%20from%20objc2%20NSURLSession",
    ) {
      Some(u) => u
      None => abort("parse data url")
    }
    let (data, response) = session.data_from_url_async(url)
    let payload = data.to_bytes()
    let expected = b"Hello from objc2 NSURLSession"
    assert_eq(payload, expected)
    match response.mime_type() {
      Some(mime) => assert_eq(mime.to_str(), "text/plain")
      None => abort("missing mime_type")
    }
  })
}

///|
test "NSURLSession data_with_request_async file: URL" {
  @Objc2Runtime.run_async(() => {
    // Write a temporary file
    let content_bytes = b"objc2 async file test payload 12345"
    let content_data = match @Foundation.NSData::from_bytes(content_bytes) {
      Some(d) => d
      None => abort("NSData::from_bytes")
    }
    let path_str = @Foundation.NSString::of(
      "/tmp/objc2_async_urlsession_test.txt",
    )
    ignore(content_data.write_to_file_atomically(path_str, true))
    // Fetch via NSURLRequest + file URL
    let file_url = match @Foundation.NSURL::file_path(
      "/tmp/objc2_async_urlsession_test.txt",
    ) {
      Some(u) => u
      None => abort("file_path")
    }
    let req = match @Foundation.NSURLRequest::request_with_url(file_url) {
      Some(r) => r
      None => abort("request_with_url")
    }
    let session = match @Foundation.NSURLSession::shared_session() {
      Some(s) => s
      None => abort("shared_session")
    }
    let (data, _response) = session.data_with_request_async(req)
    assert_eq(data.to_bytes(), content_bytes)
    // Clean up temp file
    let fm = match @Foundation.NSFileManager::default() {
      Some(f) => f
      None => abort("NSFileManager::default")
    }
    fm.remove_item_at_path_error(path_str) catch { _ => () }
  })
}

///|
test "NSURLSession data_from_url_async unsupported scheme returns NSError" {
  @Objc2Runtime.run_async(() => {
    let session = match @Foundation.NSURLSession::shared_session() {
      Some(s) => s
      None => abort("shared_session")
    }
    let url = match @Foundation.NSURL::parse(
      "objc2-invalid-scheme://example/path",
    ) {
      Some(u) => u
      None => abort("parse invalid url")
    }
    try session.data_from_url_async(url) catch {
      @Objc2Runtime.Failed(err) =>
        assert_true(@Foundation.NSError::from_runtime(err).code() != 0L)
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected error for unsupported scheme")
    }
  })
}

///|
test "all_async 8 concurrent data_from_url_async + NSOperationQueue barrier" {
  @Objc2Runtime.run_async(() => {
    let session = match @Foundation.NSURLSession::shared_session() {
      Some(s) => s
      None => abort("shared_session")
    }
    let tasks : Array[async () -> Bytes] = []
    let mut i = 0
    while i < 8 {
      let idx = i
      tasks.push(() => {
        let url_str = "data:application/octet-stream,item-" + idx.to_string()
        let url = match @Foundation.NSURL::parse(url_str) {
          Some(u) => u
          None => abort("parse url " + idx.to_string())
        }
        let (data, _) = session.data_from_url_async(url)
        data.to_bytes()
      })
      i = i + 1
    }
    let results = @Objc2Runtime.all_async(tasks[:])
    // Verify all 8 responses match expected payloads in order
    let mut j = 0
    while j < 8 {
      let expected_str = "item-" + j.to_string()
      let expected = @Foundation.NSString::of(expected_str).to_bytes()
      assert_eq(results[j], expected)
      j = j + 1
    }
    // Also verify NSOperationQueue::wait_barrier_async
    let q = match @Foundation.NSOperationQueue::new() {
      Some(q) => q
      None => abort("NSOperationQueue::new")
    }
    let counter = Ref(0)
    let mut m = 0
    while m < 4 {
      let blk = match @Objc2Runtime.block_void(fn() { counter.val = counter.val + 1 }) {
        Some(b) => b
        None => abort("block_void")
      }
      q.add_operation_with_block_raw(blk)
      m = m + 1
    }
    q.wait_barrier_async()
    assert_eq(counter.val, 4)
  })
}

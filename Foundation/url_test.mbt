// URLs and URL sessions.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "url: roundtrip" {
  for p in ["/abc/def", "/\u{0008}"] {
    let url = @Foundation.NSURL::file_path(p)
    assert_true(url.is_file_url())
    assert_eq(url.path_str(), Some(p))
  }
  let url = @Foundation.NSURL::file_path("/abc/def")
  assert_eq(url.file_system_representation(), "/abc/def")
}

///|
test "NSURL get_resource_value_for_key_error with Out[NSObject] and @sym key" {
  let key = need(@Foundation.nsurl_is_directory_key(), "NSURLIsDirectoryKey")
  let dir_url = @Foundation.NSURL::dir_path("/private/tmp")
  let out : @Objc2Runtime.Out[@Foundation.NSObject] = @Objc2Runtime.Out::new()
  dir_url.get_resource_value(out, for_key=key)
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
  let req = @Foundation.NSURLRequest::request_with_url(url)
  let req_url = need(req.url(), "req.url")
  assert_eq(
    req_url.absolute_str(),
    Some("https://example.com/api/v1/items?limit=10"),
  )
  let http_method = need(req.http_method(), "req.http_method")
  assert_eq(http_method, "GET")

  let mreq = @Foundation.NSMutableURLRequest::request_with_url(url)
  mreq.set_http_method("POST")
  mreq.set_timeout_interval(15.0)
  mreq.set_value(
    Some(@Foundation.NSString::of("application/json")),
    for_http_header_field=@Foundation.NSString::of("Content-Type"),
  )
  let body = @Foundation.NSData::from_bytes(b"{\"ok\":true}")
  mreq.set_http_body(Some(body))

  let as_req = mreq.as_nsurlrequest()
  assert_eq(need(as_req.http_method(), "POST"), "POST")
  assert_eq(as_req.timeout_interval(), 15.0)
  assert_eq(
    need(
      as_req.value_for_http_header_field("Content-Type"),
      "Content-Type header",
    ),
    "application/json",
  )
  assert_eq(need(as_req.http_body(), "http_body").to_bytes(), b"{\"ok\":true}")

  // Offline NSURLSession task inspection (created suspended; never resumed)
  let cfg = @Foundation.NSURLSessionConfiguration::ephemeral_session_configuration()
  let session = @Foundation.NSURLSession::session_with_configuration(cfg)
  let task = session.data_task_with_request(as_req)
  let base_task = task.as_nsurlsessiontask()
  // NSURLSessionTaskStateSuspended == 1
  assert_eq(base_task.state(), 1L)
  let orig = need(base_task.original_request(), "originalRequest")
  assert_eq(need(orig.http_method(), "orig method"), "POST")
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
    let session = @Foundation.NSURLSession::shared_session()
    let url = match
      @Foundation.NSURL::parse(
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
      Some(mime) => assert_eq(mime, "text/plain")
      None => abort("missing mime_type")
    }
  })
}

///|
test "NSURLSession data_with_request_async file: URL" {
  @Objc2Runtime.run_async(() => {
    // Write a temporary file
    let content_bytes = b"objc2 async file test payload 12345"
    let content_data = @Foundation.NSData::from_bytes(content_bytes)
    let path_str = @Foundation.NSString::of(
      "/tmp/objc2_async_urlsession_test.txt",
    )
    ignore(content_data.write_to_file_atomically(path_str, true))
    // Fetch via NSURLRequest + file URL
    let file_url = {
      let u = @Foundation.NSURL::file_path(
        "/tmp/objc2_async_urlsession_test.txt",
      )
      u
    }
    let req = @Foundation.NSURLRequest::request_with_url(file_url)
    let session = @Foundation.NSURLSession::shared_session()
    let (data, _response) = session.data_with_request_async(req)
    assert_eq(data.to_bytes(), content_bytes)
    // Clean up temp file
    let fm = @Foundation.NSFileManager::default()
    fm.remove_item_at_path(path_str) catch {
      _ => ()
    }
  })
}

///|
test "NSURLSession data_from_url_async unsupported scheme returns NSError" {
  @Objc2Runtime.run_async(() => {
    let session = @Foundation.NSURLSession::shared_session()
    let url = match
      @Foundation.NSURL::parse("objc2-invalid-scheme://example/path") {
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
    let session = @Foundation.NSURLSession::shared_session()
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
    let q = @Foundation.NSOperationQueue::new()
    let counter = Ref(0)
    let mut m = 0
    while m < 4 {
      // Runs on an NSOperationQueue worker and is awaited by the barrier:
      // AnyThread, or the MainOnly default would hop to main and race it.
      let blk = match
        @Objc2Runtime.with_any_thread_block(fn() {
          @Objc2Runtime.block_void(fn() { counter.val = counter.val + 1 })
        }) {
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

///|
test "NSURL resource_value, is_directory, file_size, and bookmark roundtrip" {
  let fm = @Foundation.NSFileManager::default()
  let path = "/tmp/objc2_w15_bookmark_test.txt"
  let payload = b"Wave15 bookmark test"
  assert_true(@Foundation.NSData::from_bytes(payload).write_to_file(path))
  defer (fm.remove_item_at_path(path) catch { _ => () })

  let file_url = @Foundation.NSURL::file_path(path)
  assert_false(file_url.is_directory())
  assert_eq(file_url.file_size(), Some(payload.length().to_int64()))

  let dir_url = @Foundation.NSURL::dir_path("/private/tmp")
  assert_true(dir_url.is_directory())

  let bm = file_url.create_bookmark_data()
  assert_true(bm.length() > 0)
  let (resolved, stale) = need(
    @Foundation.NSURL::resolve_bookmark_data(bm),
    "resolve_bookmark_data",
  )
  assert_false(stale)
  assert_true(
    resolved.path_str().unwrap_or("").has_suffix("objc2_w15_bookmark_test.txt"),
  )
  let scoped_size = resolved.with_security_scoped_access(fn(u) { u.file_size() })
  assert_eq(scoped_size, Some(payload.length().to_int64()))

  // Empty / invalid bookmark bytes
  assert_true(@Foundation.NSURL::resolve_bookmark_data(b"") is None)
}

///|
/// Generated `*_async` companions with cancellation, against a local
/// NWListener HTTP server: `/ok` answers, `/hang` never does. Cancelling
/// the awaiting coroutine (`with_timeout_ms`) cancels the NSURLSessionTask,
/// which closes its connection.

///|
test "NSURLSession::data_task_with_url_async: result, and timeout cancels the task" {
  let q = @Network.main_queue()
  let params = @Network.NWParameters::from_object(
    need(@Network.nw_tcp_plain_parameters(), "tcp params"),
  )
  params.set_local_endpoint(
    Some(need(@Network.NWEndpoint::host("127.0.0.1", "0"), "local endpoint")),
  )
  let listener = need(@Network.NWListener::new(params), "NWListener::new")
  listener.set_queue(q)
  let ready = Ref(false)
  let hang_closed = Ref(false)
  let accepted : Array[@Network.NWConnection] = []
  listener.set_state_changed_handler(fn(state, _err) {
    if state.reinterpret_as_uint() == @Network.nw_listener_state_ready {
      ready.val = true
    }
  })
  listener.set_new_connection_handler(fn(conn) {
    accepted.push(conn)
    conn.set_queue(q)
    conn.start()
    conn.receive(1, 65536, fn(content, _ctx, _complete, _err) {
      let request = match content {
        Some(d) => @Network.nw_data_to_bytes(d)
        None => b""
      }
      let ok = b"GET /ok"
      let is_ok = request.length() >= ok.length() &&
        request[0:ok.length()] == ok[:]
      if is_ok {
        conn.send(
          Some(
            @Network.nw_data_of_bytes(
              b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nhi",
            ),
          ),
          @Network.NWContentContext::default_message(),
          true,
          fn(_err) { () },
        )
      } else {
        // Never answer; the next receive ends when the client goes away.
        conn.receive(1, 65536, fn(_c, _ctx, complete, err) {
          if complete || err is Some(_) {
            hang_closed.val = true
          }
        })
      }
    })
  })
  listener.start()
  pump_until(fn() { ready.val }, "listener ready")
  let port = listener.port()
  let session = need(@Foundation.NSURLSession::shared_session(), "session")
  let base = "http://127.0.0.1:\{port}"
  let got_body : Ref[Bytes] = Ref(b"")
  let timed_out = Ref(false)
  @Objc2Runtime.run_async(() => {
    // Bounded: a broken server or wake-up path fails here, never hangs.
    let ok = @Objc2Runtime.with_timeout_ms(10000, () => {
      session.data_task_with_url_async(
        need(@Foundation.NSURL::parse(base + "/ok"), "ok url"),
      )
    }) catch {
      e => abort("ok request failed: \{e}")
    }
    let (data, response) = match ok {
      Some(r) => r
      None => abort("ok request timed out")
    }
    assert_true(response is Some(_)) catch { _ => abort("response") }
    match data {
      Some(d) => got_body.val = d.to_bytes()
      None => ()
    }
    let r = @Objc2Runtime.with_timeout_ms(300, () => {
      ignore(
        session.data_task_with_url_async(
          need(@Foundation.NSURL::parse(base + "/hang"), "hang url"),
        ),
      ) catch {
        _ => ()
      }
      1
    })
    timed_out.val = r is None
  })
  assert_eq(got_body.val, b"hi")
  assert_true(timed_out.val)
  // -cancel on the task closed its connection to the server.
  pump_until(fn() { hang_closed.val }, "hang connection closed")
  for c in accepted {
    c.cancel()
  }
  listener.cancel()
  @Objc2Runtime.pump_main_run_loop_ms(20)
}
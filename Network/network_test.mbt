///|
/// Black-box Network. Spec: `src/endpoint.rs` host/URL/Bonjour endpoint
/// inspection plus offline `nw_parameters_t` and `nw_path_monitor_t` setup.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "nw_endpoint_create_host" {
  let ep = need(
    @Network.nw_endpoint_host(b"127.0.0.1", b"80"),
    "nw_endpoint_host",
  )
  assert_eq(@Network.nw_endpoint_get_port(ep), 80)
  assert_eq(@Network.nw_endpoint_port_bytes(ep), b"80")
}

///|
test "nw_endpoint_host DNS hostname, port, and type inspection" {
  let ep = need(
    @Network.nw_endpoint_host(b"example.com", b"443"),
    "nw_endpoint_host example.com:443",
  )
  assert_eq(
    @Network.nw_endpoint_get_type(ep).reinterpret_as_uint(),
    @Network.nw_endpoint_type_host,
  )
  assert_eq(@Network.nw_endpoint_get_port(ep), 443)
  assert_eq(@Network.nw_endpoint_hostname(ep), b"example.com")
  assert_eq(@Network.nw_endpoint_hostname_str(ep), "example.com")
  assert_eq(@Network.nw_endpoint_port_bytes(ep), b"443")
  assert_eq(@Network.nw_endpoint_port_str(ep), "443")

  let ep_str = need(
    @Network.nw_endpoint_host_str("api.example.org", "8080"),
    "nw_endpoint_host_str",
  )
  assert_eq(@Network.nw_endpoint_get_port(ep_str), 8080)
  assert_eq(@Network.nw_endpoint_hostname_str(ep_str), "api.example.org")
}

///|
test "nw_endpoint_url_of URL parsing, port, and hostname" {
  let url_bytes = b"https://example.com:8443/path"
  let ep = need(@Network.nw_endpoint_url_of(url_bytes), "nw_endpoint_url_of")
  assert_eq(
    @Network.nw_endpoint_get_type(ep).reinterpret_as_uint(),
    @Network.nw_endpoint_type_url,
  )
  assert_eq(@Network.nw_endpoint_get_port(ep), 8443)
  assert_eq(@Network.nw_endpoint_hostname(ep), b"example.com")
  assert_eq(@Network.nw_endpoint_hostname_str(ep), "example.com")
  assert_eq(@Network.nw_endpoint_url_bytes(ep), url_bytes)
  assert_eq(
    @Network.nw_endpoint_url_string(ep),
    "https://example.com:8443/path",
  )

  let ep_default_https = need(
    @Network.nw_endpoint_url_str("https://example.com/resource"),
    "nw_endpoint_url_str default https port",
  )
  assert_eq(@Network.nw_endpoint_get_port(ep_default_https), 443)
  assert_eq(@Network.nw_endpoint_hostname_str(ep_default_https), "example.com")
}

///|
test "nw_endpoint_bonjour service fields" {
  let ep = need(
    @Network.nw_endpoint_bonjour(b"MyService", b"_http._tcp", b"local."),
    "nw_endpoint_bonjour",
  )
  assert_eq(
    @Network.nw_endpoint_get_type(ep).reinterpret_as_uint(),
    @Network.nw_endpoint_type_bonjour_service,
  )
  assert_eq(@Network.nw_endpoint_bonjour_name(ep), b"MyService")
  assert_eq(@Network.nw_endpoint_bonjour_type(ep), b"_http._tcp")
  assert_eq(@Network.nw_endpoint_bonjour_domain(ep), b"local.")
}

///|
test "nw_parameters_create and TCP/UDP parameter covers offline" {
  let params = need(@Network.nw_default_parameters(), "nw_default_parameters")
  assert_false(@Network.nw_parameters_get_prohibit_expensive(params))
  @Network.nw_parameters_set_prohibit_expensive(params, true)
  assert_true(@Network.nw_parameters_get_prohibit_expensive(params))
  @Network.nw_parameters_set_local_only(params, true)
  assert_true(@Network.nw_parameters_get_local_only(params))

  let tls_params = need(
    @Network.nw_tcp_tls_parameters(),
    "nw_tcp_tls_parameters",
  )
  @Network.nw_parameters_set_reuse_local_address(tls_params, true)
  assert_true(@Network.nw_parameters_get_reuse_local_address(tls_params))

  let tcp_params = need(
    @Network.nw_tcp_plain_parameters(),
    "nw_tcp_plain_parameters",
  )
  let local_ep = need(
    @Network.nw_endpoint_host(b"127.0.0.1", b"0"),
    "local endpoint",
  )
  @Network.nw_parameters_set_local_endpoint(tcp_params, Some(local_ep))

  let udp_dtls = need(
    @Network.nw_udp_dtls_parameters(),
    "nw_udp_dtls_parameters",
  )
  let udp_plain = need(
    @Network.nw_udp_plain_parameters(),
    "nw_udp_plain_parameters",
  )
  ignore(udp_dtls)
  ignore(udp_plain)
}

///|
test "nw_path_monitor offline creation and interface filter" {
  let monitor = need(@Network.nw_path_monitor(), "nw_path_monitor")
  @Network.nw_path_monitor_prohibit_interface_type(
    monitor,
    @Network.nw_interface_type_cellular.reinterpret_as_int(),
  )

  let wifi_monitor = need(
    @Network.nw_path_monitor_for_interface(
      @Network.nw_interface_type_wifi.reinterpret_as_int(),
    ),
    "nw_path_monitor_for_interface wifi",
  )
  ignore(wifi_monitor)
}

///|
fn concat_bytes(a : Bytes, b : Bytes) -> Bytes {
  let out : Array[Byte] = []
  for byte in a {
    out.push(byte)
  }
  for byte in b {
    out.push(byte)
  }
  Bytes::from_array(out[:])
}

///|
test "NWListener::tcp_loopback and 4 concurrent NWConnection::connect_tcp clients echo binary payloads" {
  assert_true(@Network.NWListener::tcp_loopback(port=-1) is None)
  assert_true(@Network.NWListener::tcp_loopback(port=70000) is None)
  assert_true(@Network.NWConnection::connect_tcp("", 80) is None)
  assert_true(@Network.NWConnection::connect_tcp("127.0.0.1", 0) is None)

  @Objc2Runtime.run_async(() => {
    let listener = need(
      @Network.NWListener::tcp_loopback(),
      "NWListener::tcp_loopback",
    )
    defer listener.cancel()

    let port = match listener.start_async() {
      Ok(p) => p
      Err(code) => abort("NWListener::start_async failed with code \{code}")
    }
    assert_true(port > 0)
    assert_eq(listener.port(), port)

    let payloads : Array[Bytes] = [b"ping-0", b"ping-1", b"ping-2", b"ping-3"]
    let expected : Array[Bytes] = [
      b"pong:ping-0",
      b"pong:ping-1",
      b"pong:ping-2",
      b"pong:ping-3",
    ]

    let tasks : Array[async () -> Bytes] = []

    // Task 0: accept 4 inbound TCP connections and echo `pong:<payload>` concurrently.
    tasks.push(() => {
      let peers : Array[@Network.NWConnection] = []
      while peers.length() < 4 {
        let peer = need(listener.accept_async(), "NWListener::accept_async")
        peers.push(peer)
      }
      let echo_tasks : Array[async () -> Unit] = []
      for peer in peers {
        let conn = peer
        echo_tasks.push(() => {
          defer conn.cancel()
          assert_eq(conn.start_async(), Ok(()))
          let (req, _) = match conn.receive_async(min_len=6, max_len=64) {
            Ok(pair) => pair
            Err(code) => abort("server receive_async failed: \{code}")
          }
          let reply = concat_bytes(b"pong:", req)
          assert_eq(conn.send_async(reply, is_complete=true), Ok(()))
        })
      }
      ignore(@Objc2Runtime.all_async(echo_tasks[:]))
      b"server-ok"
    })

    // Tasks 1..4: 4 concurrent TCP clients exchanging binary request/response payloads.
    let mut i = 0
    while i < 4 {
      let idx = i
      tasks.push(() => {
        let client = need(
          @Network.NWConnection::connect_tcp("127.0.0.1", port),
          "NWConnection::connect_tcp",
        )
        defer client.cancel()
        assert_eq(client.start_async(), Ok(()))
        assert_eq(client.send_async(payloads[idx]), Ok(()))

        let mut acc : Bytes = b""
        let mut eof = false
        while !eof {
          match client.receive_async(min_len=1, max_len=64) {
            Ok((chunk, is_complete)) => {
              if chunk.length() > 0 {
                acc = concat_bytes(acc, chunk)
              }
              if is_complete {
                eof = true
              }
            }
            Err(code) => abort("client \{idx} receive_async failed: \{code}")
          }
        }
        acc
      })
      i = i + 1
    }

    let results = need(
      @Objc2Runtime.with_timeout_ms(5000, () => {
        @Objc2Runtime.all_async(tasks[:])
      }),
      "TCP loopback all_async timed out",
    )
    assert_eq(results.length(), 5)
    assert_eq(results[0], b"server-ok")
    assert_eq(results[1], expected[0])
    assert_eq(results[2], expected[1])
    assert_eq(results[3], expected[2])
    assert_eq(results[4], expected[3])

    listener.cancel()
    assert_true(listener.accept_async() is None)
  })
}

///|
test "NWListener::udp_loopback and NWConnection::connect_udp datagram echo" {
  @Objc2Runtime.run_async(() => {
    let listener = need(
      @Network.NWListener::udp_loopback(),
      "NWListener::udp_loopback",
    )
    defer listener.cancel()

    let port = match listener.start_async() {
      Ok(p) => p
      Err(code) => abort("UDP NWListener::start_async failed: \{code}")
    }
    assert_true(port > 0)

    let done = need(
      @Objc2Runtime.with_timeout_ms(5000, () => {
        let tasks : Array[async () -> Bytes] = [
          () => {
            let server_conn = need(
              listener.accept_async(),
              "UDP listener accept_async",
            )
            defer server_conn.cancel()
            assert_eq(server_conn.start_async(), Ok(()))
            let (dgram, complete) = match server_conn.receive_message_async() {
              Ok(v) => v
              Err(code) => abort("UDP server receive_message_async: \{code}")
            }
            assert_true(complete)
            let reply = concat_bytes(b"udp-ack:", dgram)
            assert_eq(server_conn.send_async(reply, is_complete=true), Ok(()))
            dgram
          },
          () => {
            let client = need(
              @Network.NWConnection::connect_udp("127.0.0.1", port),
              "NWConnection::connect_udp",
            )
            defer client.cancel()
            assert_eq(client.start_async(), Ok(()))
            assert_eq(
              client.send_async(b"datagram-42", is_complete=true),
              Ok(()),
            )
            let (resp, complete) = match client.receive_message_async() {
              Ok(v) => v
              Err(code) => abort("UDP client receive_message_async: \{code}")
            }
            assert_true(complete)
            resp
          },
        ]
        @Objc2Runtime.all_async(tasks[:])
      }),
      "UDP loopback timed out",
    )
    assert_eq(done[0], b"datagram-42")
    assert_eq(done[1], b"udp-ack:datagram-42")
    listener.cancel()
  })
}
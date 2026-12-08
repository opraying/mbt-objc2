///|
test "EndpointSecurity: es_new_client needs the entitlement" {
  // Unentitled test binaries get ES_NEW_CLIENT_RESULT_ERR_NOT_ENTITLED (or
  // NOT_PRIVILEGED), which surfaces as CocoaError; an entitled root run gets
  // a client, which is deleted again.
  let created = try @EndpointSecurity.es_new_client(fn(_c, _m) {  }) catch {
    _ => None
  } noraise {
    c => Some(c)
  }
  match created {
    Some(c) => assert_eq(@EndpointSecurity.es_delete_client(Some(c)), 0)
    None => ()
  }
}

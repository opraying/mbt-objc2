///|
test "xpc dictionary round trip" {
  let d = @XPC.xpc_dictionary_create_empty()
  @XPC.xpc_dictionary_set_int64(d.as_object(), "answer", 42L)
  inspect(@XPC.xpc_dictionary_get_int64(d.as_object(), "answer"), content="42")
  inspect(@XPC.xpc_dictionary_get_count(d.as_object()), content="1")
  let s = @XPC.xpc_string_create("hi")
  inspect(@XPC.xpc_string_get_length(s.as_object()), content="2")
}

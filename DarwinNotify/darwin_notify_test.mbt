///|
test "notify state round trip and post" {
  let name = "dev.opraying.objc2.test.notify"
  let token = Ref::new(0)
  inspect(@DarwinNotify.notify_register_check(name, token), content="0")
  inspect(@DarwinNotify.notify_is_valid_token(token.val), content="true")
  inspect(@DarwinNotify.notify_set_state(token.val, 42UL), content="0")
  let state = Ref::new(0UL)
  inspect(@DarwinNotify.notify_get_state(token.val, state), content="0")
  inspect(state.val, content="42")
  inspect(@DarwinNotify.notify_post(name), content="0")
  inspect(@DarwinNotify.notify_cancel(token.val), content="0")
}

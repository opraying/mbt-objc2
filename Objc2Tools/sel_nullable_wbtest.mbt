///|
test "nullable SEL arguments are Sel?" {
  let out = sp_out()
  let has = fn(s : String) { out.mbt.contains(s) }
  inspect(
    has("fn Host::set_action(self : Host, action : Sel?) -> Unit"),
    content="true",
  )
  inspect(has("action.unwrap_or(@Objc2Runtime.Sel::null())"), content="true")
  inspect(
    has("fn Host::set_double_action(self : Host, action : Sel) -> Unit"),
    content="true",
  )
  inspect(
    has(
      "item_with_title_action_key_code(tag : Int32, action : Sel?, code : Int32)",
    ),
    content="true",
  )
}

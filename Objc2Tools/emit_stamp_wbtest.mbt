///|
test "emit_stamp_digest is stable" {
  let a = emit_stamp_digest("hello\nworld")
  let b = emit_stamp_digest("hello\nworld")
  let c = emit_stamp_digest("hello\nWORLD")
  inspect(a == b, content="true")
  inspect(a != c, content="true")
}

///|
test "current_platform is stable and printable" {
  let p = @Objc2Runtime.current_platform()
  assert_eq(p, @Objc2Runtime.current_platform())
  assert_true("\{p}" != "")
  if p == MacOS {
    assert_false(@Objc2Runtime.is_simulator())
  }
}

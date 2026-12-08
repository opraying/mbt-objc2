///|
test "aa_header create / destroy" {
  let h = @AppleArchive.aa_header_create()
  inspect(@AppleArchive.aa_header_get_field_count(h), content="0")
  @AppleArchive.aa_header_destroy(Some(h))
}

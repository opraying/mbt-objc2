///|
test "NSLocale current_locale_identifier" {
  let id = @Foundation.current_locale_identifier()
  assert_true(id.length() > 0)
}

///|
test "NSData write_to_file" {
  let tmp = "/tmp/objc2_nsdata_write_test.bin"
  let payload = b"\x01\x02\x03objc2"
  let data = @Foundation.NSData::from_bytes(payload)
  assert_true(data.write_to_file(tmp))
  let read_back = @Foundation.NSData::data_with_contents_of_file(tmp).unwrap()
  assert_eq(read_back.to_bytes(), payload)
  try
    @Foundation.NSFileManager::default_manager().remove_item_at_path(tmp)
    |> ignore
  catch {
    _ => ()
  }
}

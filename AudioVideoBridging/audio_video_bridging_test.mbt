///|
test "AudioVideoBridging: supported Ethernet interfaces are BSD names" {
  match @AudioVideoBridging.AVBEthernetInterface::supported_interfaces() {
    None => ()
    Some(names) =>
      for name in names.iter() {
        assert_true(name.to_string().length() > 0)
      }
  }
}

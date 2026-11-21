///|
/// Black-box UniformTypeIdentifiers tests (`UTType` lookup, conformance,
/// preferred tags, equality & hashing).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : Bytes) -> @Foundation.NSString {
  need(@Foundation.NSString::from_str(s), "NSString")
}

///|
test "UTType identifier round-trip" {
  let id = ns(b"public.png")
  let t = need(
    @UniformTypeIdentifiers.UTType::type_with_identifier(id),
    "UTType",
  )
  let got = need(t.identifier(), "identifier")
  assert_true(got.is_equal(id))
  assert_true(t.is_declared())
  let jpeg = need(
    @UniformTypeIdentifiers.UTType::type_with_identifier(ns(b"public.jpeg")),
    "jpeg",
  )
  assert_false(t.conforms_to_type(jpeg))
}

///|
test "UTType from_identifier public.json conformance and preferred tags" {
  let json = need(
    @UniformTypeIdentifiers.UTType::from_identifier("public.json"),
    "public.json",
  )
  assert_eq(json.identifier_str(), "public.json")
  assert_true(json.is_declared())
  assert_true(json.is_public_type())
  assert_false(json.is_dynamic())
  assert_eq(json.preferred_filename_extension_str(), Some("json"))
  assert_eq(json.preferred_mime_type_str(), Some("application/json"))

  let text = need(
    @UniformTypeIdentifiers.UTType::from_identifier("public.text"),
    "public.text",
  )
  let data = need(
    @UniformTypeIdentifiers.UTType::from_identifier("public.data"),
    "public.data",
  )
  let image = need(
    @UniformTypeIdentifiers.UTType::from_identifier("public.image"),
    "public.image",
  )
  assert_true(json.conforms_to_type(text))
  assert_true(json.conforms_to_type(data))
  assert_true(json.is_subtype_of_type(text))
  assert_true(text.is_supertype_of_type(json))
  assert_false(json.conforms_to_type(image))
}

///|
test "UTType from_extension png and from_mime_type text/plain" {
  let png = need(
    @UniformTypeIdentifiers.UTType::from_extension("png"),
    "png extension",
  )
  let image = need(@UniformTypeIdentifiers.ut_type_image(), "UTTypeImage")
  let data = need(@UniformTypeIdentifiers.ut_type_data(), "UTTypeData")
  assert_eq(png.identifier_str(), "public.png")
  assert_eq(png.preferred_filename_extension_str(), Some("png"))
  assert_eq(png.preferred_mime_type_str(), Some("image/png"))
  assert_true(png.conforms_to_type(image))
  assert_true(png.conforms_to_type(data))

  let plain = need(
    @UniformTypeIdentifiers.UTType::from_mime_type("text/plain"),
    "text/plain MIME",
  )
  let text = need(@UniformTypeIdentifiers.ut_type_text(), "UTTypeText")
  assert_true(plain.conforms_to_type(text))
  assert_eq(plain.preferred_filename_extension_str(), Some("txt"))
}

///|
test "UTType equality and hashing" {
  let json_by_id = need(
    @UniformTypeIdentifiers.UTType::from_identifier("public.json"),
    "json by id",
  )
  let json_by_ext = need(
    @UniformTypeIdentifiers.UTType::from_extension("json"),
    "json by ext",
  )
  let json_const = need(@UniformTypeIdentifiers.ut_type_json(), "UTTypeJSON")
  let png = need(@UniformTypeIdentifiers.ut_type_png(), "UTTypePNG")

  assert_true(json_by_id == json_by_ext)
  assert_true(json_by_id == json_const)
  assert_true(json_by_id != png)
  assert_eq(Hash::hash(json_by_id), Hash::hash(json_by_ext))
  assert_eq(Hash::hash(json_by_id), Hash::hash(json_const))

  let map = Map::from_array([(json_by_id, "JSON"), (png, "PNG")])
  assert_eq(map.get(json_by_ext), Some("JSON"))
  assert_eq(map.get(png), Some("PNG"))
}

///|
/// Tests for algebraic `ObjCValueView` (`sum-view`), zero-copy `StringView`
/// `ToNSString`, `raise?` `NSArrayOf` higher-order combinators, and
/// `NSDictionaryOf::get_str` / `iter2`.

///|
suberror ValueViewTestError {
  BadItem(String)
}

///|
test "ObjCValueView JSON round-trip distinguishes Bool vs Int vs Float and supports match" {
  let raw = @Foundation.NSData::of(
    b"{\"flag\":true,\"off\":false,\"one\":1,\"zero\":0,\"pi\":3.5,\"name\":\"moonbit\",\"nil\":null,\"nums\":[10,20,30]}",
  )
  let view = raw.parse_json()
  assert_eq(view["flag"], Some(@Foundation.Bool(true)))
  assert_eq(view["off"], Some(@Foundation.Bool(false)))
  // Crucial Apple runtime check: @(1) is Int(1L), NOT Bool(true); @(0) is Int(0L), NOT Bool(false)
  assert_eq(view["one"], Some(@Foundation.Int(1L)))
  assert_eq(view["zero"], Some(@Foundation.Int(0L)))
  assert_eq(view["pi"], Some(@Foundation.Float(3.5)))
  assert_eq(view["name"], Some(@Foundation.Str("moonbit")))
  assert_eq(view["nil"], Some(@Foundation.Null))
  assert_true(view["missing"] is None)

  // Idiomatic MoonBit nested structural pattern matching
  let matched = match view {
    Dict(m) =>
      match (m.get("name"), m.get("flag"), m.get("nums")) {
        (
          Some(Str(name)),
          Some(Bool(true)),
          Some(Array([Int(a), Int(b), Int(c)])),
        ) => "\{name}:\{a + b + c}"
        _ => "mismatch"
      }
    _ => "not-dict"
  }
  assert_eq(matched, "moonbit:60")
  assert_eq(view["nums"].bind(fn(a) { a.at(1) }), Some(@Foundation.Int(20L)))
  assert_true(view["nums"].bind(fn(a) { a.at(99) }) is None)
  assert_eq(view["flag"].bind(fn(v) { v.as_bool() }), Some(true))
  assert_eq(view["one"].bind(fn(v) { v.as_int() }), Some(1L))
  assert_eq(view["pi"].bind(fn(v) { v.as_float() }), Some(3.5))
  assert_eq(view["one"].bind(fn(v) { v.as_float() }), Some(1.0))
  assert_eq(view["name"].bind(fn(v) { v.as_str() }), Some("moonbit"))

  // Serialize back to JSON and re-parse
  let json_str = view.to_json_string(pretty=true)
  assert_true(json_str.contains("\"moonbit\""))
  let reparsed = view.to_json_data().parse_json()
  assert_eq(reparsed, view)
}

///|
test "ObjCValueView binary and XML plist round-trip with Data and Date" {
  let payload : @Foundation.ObjCValueView = Dict(
    Map([
      ("enabled", Bool(true)),
      ("count", Int(42L)),
      ("ratio", Float(0.25)),
      ("label", Str("objc2-plist")),
      ("blob", Data(b"\xDE\xAD\xBE\xEF")),
      ("when", Date(1_700_000_000.0)),
      ("tags", Array([Str("macos"), Str("ios")])),
    ]),
  )
  let bin_data = payload.to_plist_data(binary=true)
  let from_bin = bin_data.parse_plist()
  assert_eq(from_bin, payload)
  assert_eq(
    from_bin["blob"].bind(fn(v) { v.as_bytes() }),
    Some(b"\xDE\xAD\xBE\xEF"),
  )

  let xml_data = payload.to_plist_data(binary=false)
  let from_xml = xml_data.parse_plist()
  assert_eq(from_xml, payload)
  assert_true(from_xml.to_string().contains("Dict("))

  // Fallback preserves unknown NSObject subclasses
  let custom = @Foundation.NSObject::new()
  match custom.to_value_view() {
    Object(o) => assert_true(o == custom)
    other => fail("expected Object fallback, got \{other}")
  }
}

///|
test "StringView ToNSString zero-copy works with ASCII tagged, CJK, and emoji slices" {
  let ascii = "prefix-hello-suffix"
  let slice : StringView = ascii[7:12]
  let ns = @Foundation.NSString::from_view(slice)
  assert_eq(ns.to_string(), "hello")

  // Works anywhere [S : ToNSString] is accepted
  let url_text = "  https://example.com/path  "
  let trimmed : StringView = url_text.trim()
  let url = @Foundation.NSURL::url_with_string(trimmed).unwrap()
  assert_eq(url.host().unwrap(), "example.com")

  let multi = "前缀-你好🚀世界-后缀"
  // UTF-16 slice covering "你好🚀世界" (offset 3, length 6 code units: 2 + 2 + 2)
  let mv : StringView = multi[3:9]
  assert_eq(@Foundation.NSString::from_view(mv).to_string(), "你好🚀世界")
  assert_eq(@Foundation.NSString::from_view(ascii[5:5]).to_string(), "")
}

///|
test "NSArrayOf::map, filter, filter_map support both non-raising and raising closures" {
  let arr = @Foundation.NSArrayOf::from_array([
    @Foundation.NSString::of("10"),
    @Foundation.NSString::of("skip"),
    @Foundation.NSString::of("25"),
  ])
  let lengths = arr.map(fn(s) { s.len().to_int() })
  assert_eq(lengths, [2, 4, 2])

  let short_items = arr.filter(fn(s) { s.len() <= 2L })
  assert_eq(short_items.length(), 2)

  let parsed = arr.filter_map(fn(s) {
    let txt = s.to_string()
    if txt == "skip" {
      None
    } else {
      Some("v=" + txt)
    }
  })
  assert_eq(parsed, ["v=10", "v=25"])

  // Error-polymorphic propagation (`raise?`)
  let raised : Result[Array[String], ValueViewTestError] = Ok(
    arr.map(fn(s) raise ValueViewTestError {
      let t = s.to_string()
      if t == "skip" {
        raise BadItem(t)
      }
      t
    }),
  ) catch {
    e => Err(e)
  }
  match raised {
    Err(BadItem(msg)) => assert_eq(msg, "skip")
    Ok(_) => fail("expected BadItem error")
  }
}

///|
test "NSDictionaryOf::get_str and iter2 work with String and StringView keys" {
  let d = @Foundation.NSDictionaryOf::from_pairs([
    (@Foundation.NSString::of("alpha"), @Foundation.NSNumber::new_i64(1L)),
    (@Foundation.NSString::of("beta"), @Foundation.NSNumber::new_i64(2L)),
  ])
  assert_eq(d.get_str("alpha").map(fn(n) { n.as_i64() }), Some(1L))
  let key_src = "xx_beta_yy"
  let key_view : StringView = key_src[3:7]
  assert_eq(d.get_str_view(key_view).map(fn(n) { n.as_i64() }), Some(2L))
  assert_true(d.get_str("missing") is None)

  let mut sum = 0L
  for k, v in d.iter2() {
    if k.to_string() == "alpha" || k.to_string() == "beta" {
      sum = sum + v.as_i64()
    }
  }
  assert_eq(sum, 3L)

  // NSDictionary::to_value_map converts directly to Map[String, ObjCValueView]
  let vm = d.as_nsdictionary().to_value_map()
  assert_eq(vm.get("alpha"), Some(@Foundation.Int(1L)))
  assert_eq(vm.get("beta"), Some(@Foundation.Int(2L)))
}

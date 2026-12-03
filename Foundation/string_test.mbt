// Strings and attributed strings.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "attributed_string: test_new" {
  assert_eq(port_attr_str(@Foundation.NSAttributedString::new()), "")
}

///|
test "attributed_string: test_string_bound_to_attributed" {
  let attr_s = {
    let source = need(@Foundation.NSString::from_utf8(b"Hello world!"), "src")
    @Foundation.NSAttributedString::alloc().init_with_string(source)
  }
  assert_eq(attr_s.string().length(), 12)
}

///|
test "attributed_string: test_from_nsstring" {
  assert_eq(port_attr_str(port_attr("abc")), "abc")
}

///|
test "attributed_string: test_copy" {
  let s1 = port_attr("abc")
  let s2 = need(s1.as_nsobject().copy(), "copy")
  assert_true(s2.is_kind_of_class(@Foundation.NSAttributedString::class()))
  let s3 = need(s1.as_nsobject().mutable_copy(), "mutableCopy")
  assert_true(
    s3.is_kind_of_class(@Foundation.NSMutableAttributedString::class()),
  )
  assert_false(port_same(s1.as_nsobject(), s3))
  let m = @Foundation.NSMutableAttributedString::from_object(s3.as_object())
  m.replace_characters_in_range_with_string(
    @Foundation.NSRange::new(0UL, 1UL),
    port_ns("X"),
  )
  assert_eq(port_attr_str(m.as_nsattributedstring()), "Xbc")
  assert_eq(port_attr_str(s1), "abc")
}

///|
test "attributed_string: test_new_mutable" {
  let s = @Foundation.NSMutableAttributedString::new()
  assert_eq(port_attr_str(s.as_nsattributedstring()), "")
}

///|
test "attributed_string: test_copy_mutable" {
  let s1 = @Foundation.NSMutableAttributedString::new()
  s1.replace_characters_in_range_with_string(
    @Foundation.NSRange::new(0UL, 0UL),
    port_ns("abc"),
  )
  let s2 = need(s1.as_nsobject().copy(), "copy")
  assert_false(port_same(s1.as_nsobject(), s2))
  assert_true(s2.is_kind_of_class(@Foundation.NSAttributedString::class()))
  let s3 = need(s1.as_nsobject().mutable_copy(), "mutableCopy")
  assert_false(port_same(s1.as_nsobject(), s3))
  assert_true(
    s3.is_kind_of_class(@Foundation.NSMutableAttributedString::class()),
  )
  s1.replace_characters_in_range_with_string(
    @Foundation.NSRange::new(0UL, 1UL),
    port_ns("Z"),
  )
  assert_eq(port_attr_str(s1.as_nsattributedstring()), "Zbc")
  assert_eq(
    port_attr_str(@Foundation.NSAttributedString::from_object(s2.as_object())),
    "abc",
  )
  assert_eq(
    port_attr_str(@Foundation.NSAttributedString::from_object(s3.as_object())),
    "abc",
  )
}

// ------------------------------------------------------------- string.rs

///|
test "string: display_debug" {
  let s = need(@Foundation.NSString::from_utf8(b"xyz\"123"), "s")
  assert_eq(s.to_string(), "xyz\"123")
  assert_eq(s.to_string(), "xyz\"123")
}

///|
test "string: test_utf8" {
  let expected = "ประเทศไทย中华Việt Nam"
  let s = port_ns(expected)
  // UTF-8 byte length: 9 Thai x 3 + 2 Han x 3 + "Việt Nam" (7 ASCII + 1 x 3)
  assert_eq(s.len(), 43L)
  assert_eq(s.to_string(), expected)
  assert_eq(s.to_string(), expected)
}

///|
test "string: test_nul" {
  let s = need(@Foundation.NSString::from_utf8(b"\x00"), "nul")
  assert_eq(s.len(), 1L)
  assert_eq(s.to_string(), "\u{0000}")
}

///|
test "string: test_copy" {
  let s1 = need(@Foundation.NSString::from_utf8(b"abc"), "s1")
  let s2 = need(s1.as_nsobject().copy(), "copy")
  // NSString copy is the same object (immutable optimisation).
  assert_true(port_same(s1.as_nsobject(), s2))
  assert_true(s2.is_kind_of_class(@Foundation.NSString::class()))
  let s3 = need(s1.as_nsobject().mutable_copy(), "mutableCopy")
  assert_false(port_same(s1.as_nsobject(), s3))
  assert_true(s3.is_kind_of_class(@Foundation.NSMutableString::class()))
}

///|
test "string: test_copy_nsstring_is_same" {
  let s1 = need(@Foundation.NSString::from_utf8(b"Hello, world!"), "s1")
  let s2 = need(s1.as_nsobject().copy(), "copy")
  assert_true(port_same(s1.as_nsobject(), s2))
}

///|
test "string: test_strips_first_leading_zero_width_no_break_space" {
  let bom = need(@Foundation.NSString::from_utf8(b"\xEF\xBB\xBF"), "bom")
  assert_eq(bom.to_string(), "")
  assert_eq(bom.len(), 0L)
  let s = need(
    @Foundation.NSString::from_utf8(b"\xEF\xBB\xBF\xEF\xBB\xBFa\xEF\xBB\xBF"),
    "s",
  )
  assert_eq(s.to_string(), "\u{feff}a\u{feff}")
  assert_eq(s.len(), 7L)
}

///|
test "string: test_hash" {
  let s1 = need(
    @Foundation.NSString::from_utf8(b"example string goes here"),
    "s1",
  )
  let s2 = need(
    @Foundation.NSString::from_utf8(b"example string goes here"),
    "s2",
  )
  assert_eq(s1.hash(), s2.hash())
  let map : Map[@Foundation.NSString, Int32] = Map([])
  map.set(s1, 1)
  assert_eq(map.get(s2), Some(1))
}

///|
test "string: test_prefix_suffix" {
  let s = port_ns("abcdef")
  let prefix = port_ns("abc")
  let suffix = port_ns("def")
  assert_true(s.has_prefix(prefix))
  assert_true(s.has_suffix(suffix))
  assert_false(s.has_prefix(suffix))
  assert_false(s.has_suffix(prefix))
}

///|
test "string: test_cmp" {
  assert_true(
    port_ns("aa").compare_to(port_ns("aa")) ==
    @Foundation.NSComparisonResult::ordered_same(),
  )
  assert_true(port_lt("aa", "ab"))
  assert_false(port_lt("ab", "aa"))
  assert_true(port_lt("aa", "ba"))
  assert_false(port_lt("ba", "aa"))
  assert_true(port_lt("ab", "ba"))
  assert_false(port_lt("ba", "ab"))
  assert_true(
    port_ns("abc").compare_to(port_ns("a")) ==
    @Foundation.NSComparisonResult::ordered_descending(),
  )
  assert_true(port_lt("abc", "abcdef"))
}

///|
test "string: test_append" {
  let msg = port_ns("Error: ").string_by_appending_string(
    port_ns("premature end of file."),
  )
  assert_eq(msg, "Error: premature end of file.")
  let ext = port_ns("scratch.tiff")
  let join = fn(base : String) {
    port_ns(base).string_by_appending_path_component(ext)
  }
  assert_eq(join("/tmp"), "/tmp/scratch.tiff")
  assert_eq(join("/tmp/"), "/tmp/scratch.tiff")
  assert_eq(join("/"), "/scratch.tiff")
  assert_eq(join(""), "scratch.tiff")
}

///|
test "string: test_macro" {
  let cases = [
    "", "asdf", "🦀", "🏳️‍🌈", "𝄞music", "abcd【e】fg", "abcd⒠fg",
    "ääääh", "lööps, bröther?", "\u{fffd} \u{fffd} \u{fffd}", "讓每個人都能打造出。",
    "\u{0000}", "\u{0000}\u{0001}\u{0002}\u{0003}\u{0004}\u{0005}\u{0006}\u{0007}\u{0008}\u{0009}",
  ]
  for c in cases {
    let s1 = port_ns(c)
    let s2 = port_ns(c)
    assert_true(s1 == s1)
    assert_true(s1 == s2)
    assert_eq(s1.to_string(), c)
    assert_eq(s1.len_utf16(), c.length().to_int64())
  }
}

///|
test "string: class_cluster_and_init_method" {
  let sel = @Objc2Runtime.sel_register(b"initWithBytes:length:encoding:")
  assert_false(@Foundation.NSString::instances_respond_to_selector(sel))
  assert_false(port_ns("foo").as_nsobject().responds_to_selector(sel))
  let allocated = @Foundation.NSString::alloc()
  assert_true(allocated.as_nsobject().responds_to_selector(sel))
}

// ----------------------------------------------------- mutable_string.rs

///|
test "mutable_string: display_debug" {
  let s = need(@Foundation.NSMutableString::from_utf8(b"test\"123"), "s")
  assert_eq(s.to_string(), "test\"123")
}

///|
test "mutable_string: test_from_nsstring" {
  let s = @Foundation.NSMutableString::string_with_string(port_ns("abc"))
  assert_eq(s.to_string(), "abc")
}

///|
test "mutable_string: test_append" {
  let s = need(@Foundation.NSMutableString::from_utf8(b"abc"), "s")
  s.append_string(port_ns("def"))
  s.append_string(port_ns("ghi"))
  assert_eq(s.to_string(), "abcdefghi")
}

///|
test "mutable_string: test_with_capacity" {
  let s = @Foundation.NSMutableString::string_with_capacity(3UL)
  s.append_string(port_ns("abc"))
  s.append_string(port_ns("def"))
  assert_eq(s.to_string(), "abcdef")
}

///|
test "mutable_string: test_copy" {
  let s1 = need(@Foundation.NSMutableString::from_utf8(b"abc"), "s1")
  let s2 = need(s1.as_nsobject().copy(), "copy")
  assert_false(port_same(s1.as_nsobject(), s2))
  assert_true(s2.is_kind_of_class(@Foundation.NSString::class()))
  let s3 = need(s1.as_nsobject().mutable_copy(), "mutableCopy")
  assert_false(port_same(s1.as_nsobject(), s3))
  assert_true(s3.is_kind_of_class(@Foundation.NSMutableString::class()))
  s1.append_string(port_ns("!"))
  assert_eq(
    @Foundation.NSString::from_object(s2.as_object()).to_string(),
    "abc",
  )
  assert_eq(
    @Foundation.NSString::from_object(s3.as_object()).to_string(),
    "abc",
  )
}

///|
test "mutable_string: append_same_string" {
  let s = need(@Foundation.NSMutableString::from_utf8(b"foo"), "s")
  let mut expected = "foo"
  for _ in 0..<3 {
    s.append_string(s.as_nsstring())
    expected = expected + expected
    assert_eq(s.to_string(), expected)
  }
}

// ----------------------------------------------------------- misc tests/*.rs

///|
test "copying: copy and copy_mutable" {
  let obj = @Foundation.NSString::new()
  let c = need(obj.as_nsobject().copy(), "copy")
  assert_true(c.is_kind_of_class(@Foundation.NSString::class()))
  let m = need(obj.as_nsobject().mutable_copy(), "mutableCopy")
  assert_true(m.is_kind_of_class(@Foundation.NSMutableString::class()))
  @Foundation.NSMutableString::from_object(m.as_object()).append_string(
    port_ns("x"),
  )
  assert_eq(@Foundation.NSString::from_object(m.as_object()).to_string(), "x")
  assert_eq(obj.to_string(), "")
}

///|
test "string: toll_free_bridging" {
  let string = port_ns("foo")
  let cf_string = @Objc2Runtime.bridge_to_cf(string)
  assert_eq(@Objc2Runtime.cfstring_to_string(cf_string.raw()), "foo")
  let back : @Foundation.NSString = need(
    @Objc2Runtime.bridge_from_cf(cf_string.raw()),
    "CFString as NSString",
  )
  assert_true(back == string)
  assert_eq(back.to_string(), string.to_string())
  // A CFString is not an NSArray.
  let wrong : @Foundation.NSArray? = @Objc2Runtime.bridge_from_cf(
    cf_string.raw(),
  )
  assert_true(wrong is None)
}

///|
test "NSString equality" {
  let s1 = need(@Foundation.NSString::from_utf8(b"abc"), "s1")
  let s2 = need(@Foundation.NSString::from_utf8(b"abc"), "s2")
  let s3 = need(@Foundation.NSString::from_utf8(b"def"), "s3")
  assert_true(s1.is_equal(s1))
  assert_true(s1.is_equal(s2))
  assert_false(s1.is_equal(s3))
}

///|
test "NSString empty" {
  let s1 = need(@Foundation.NSString::from_utf8(b""), "from_str empty")
  let s2 = @Foundation.NSString::new()
  assert_eq(s1.len(), 0L)
  assert_eq(s2.len(), 0L)
  assert_true(s1.is_empty())
  assert_true(s1.is_equal(s2))
}

///|
test "NSString utf8 length vs utf16 length" {
  let s = need(@Foundation.NSString::from_utf8(b"hello, objc2"), "s")
  assert_eq(s.len(), 12L)
  assert_eq(s.len_utf16(), 12L)
  let han = need(@Foundation.NSString::from_utf8(b"\xE4\xB8\xAD"), "han")
  assert_eq(han.len(), 3L)
  assert_eq(han.len_utf16(), 1L)
}

///|
test "NSString from_str keeps interior NUL" {
  let s = need(@Foundation.NSString::from_utf8(b"Hello\x00World"), "nul")
  assert_eq(s.len_utf16(), 11L)
  assert_eq(s.len(), 11L)
}

///|
test "NSString has_prefix and copy" {
  let s = need(@Foundation.NSString::from_utf8(b"abc"), "s")
  let ab = need(@Foundation.NSString::from_utf8(b"ab"), "ab")
  let z = need(@Foundation.NSString::from_utf8(b"z"), "z")
  assert_true(s.has_prefix(ab))
  assert_false(s.has_prefix(z))
  let copied = need(s.as_nsobject().copy(), "copy")
  assert_true(@Foundation.NSString::from_object(copied.as_object()).is_equal(s))
}

///|
test "NSString compare_to" {
  let a = need(@Foundation.NSString::from_utf8(b"a"), "a")
  let b = need(@Foundation.NSString::from_utf8(b"b"), "b")
  // Raw constants match the newtype's payload.
  match a.compare_to(a).0 {
    @Foundation.NSOrderedSame => ()
    _ => abort("eq")
  }
  match a.compare_to(b).0 {
    @Foundation.NSOrderedAscending => ()
    _ => abort("lt")
  }
  match b.compare_to(a).0 {
    @Foundation.NSOrderedDescending => ()
    _ => abort("gt")
  }
  inspect(a.compare_to(b), content="NSComparisonResult(-1)")
}

///|
test "NSMutableString from_str append and set" {
  let s = need(@Foundation.NSMutableString::from_utf8(b"abc"), "s")
  s.append_string(need(@Foundation.NSString::from_utf8(b"def"), "def"))
  assert_eq(s.as_nsstring().len_utf16(), 6L)
  s.set_string(need(@Foundation.NSString::from_utf8(b"x"), "x"))
  assert_eq(s.as_nsstring().len_utf16(), 1L)
}

///|
test "NSString get_characters_range (^S scalar pointer) and NSData::__bytes ptr_read_bytes" {
  let s = need(@Foundation.NSString::from_utf8(b"Az"), "s")
  let utf16 = Bytes::make(4, b'\x00')
  s.get_characters_range(utf16, @Foundation.NSRange::new(0UL, 2UL))
  // Little-endian UTF-16 on Apple Silicon / x86_64: 'A' (0x0041), 'z' (0x007A)
  assert_eq(utf16[0], b'\x41')
  assert_eq(utf16[1], b'\x00')
  assert_eq(utf16[2], b'\x7A')
  assert_eq(utf16[3], b'\x00')

  let data = @Foundation.NSData::from_bytes(b"hello")
  let ptr = data.__bytes()
  assert_false(@Objc2Runtime.ptr_is_null(ptr))
  let got = @Objc2Runtime.ptr_read_bytes(ptr, 5)
  assert_true(@Objc2Runtime.retain_count(data) >= 1L)
  assert_eq(got, b"hello")
}

///|
test "NSString::of and to_string UTF-16 roundtrip with CJK emoji and interior NUL" {
  let cjk = @Foundation.NSString::of("你好，MoonBit 🚀")
  assert_eq(cjk.to_string(), "你好，MoonBit 🚀")
  let nul = @Foundation.NSString::of("A\u{0000}B")
  assert_eq(nul.len_utf16(), 3L)
  assert_eq(nul.to_string(), "A\u{0000}B")
}

///|
test "ToNSString: generated NSString parameters take String, NSString, NSMutableString" {
  let base = @Foundation.NSString::of("objc2")
  // String literal, no NSString::of.
  assert_true(base.has_prefix("obj"))
  assert_false(base.has_prefix("xyz"))
  // NSString passes through unchanged.
  assert_true(base.has_prefix(@Foundation.NSString::of("ob")))
  let joined = base.string_by_appending_string("-rt")
  assert_eq(joined, "objc2-rt")
  // NSMutableString both as receiver and as argument.
  let m = @Foundation.NSMutableString::of("ab")
  m.append_string("cd")
  m.append_string(base)
  assert_eq(m.to_string(), "abcdobjc2")
  assert_eq(base.string_by_appending_string(m), "objc2abcdobjc2")
  // The trait itself.
  let s : &@Foundation.ToNSString = "dyn"
  assert_eq(s.to_nsstring().to_string(), "dyn")
}

///|
test "NSString::is_empty checks UTF-16 length (handles lone surrogates)" {
  assert_true(@Foundation.NSString::new().is_empty())
  assert_true(@Foundation.NSString::of("").is_empty())
  assert_false(@Foundation.NSString::of("a").is_empty())
  assert_false(@Foundation.NSString::of("\u{0000}").is_empty())

  // Lone UTF-16 high surrogate U+D800: UTF-8 lengthOfBytesUsingEncoding: returns 0,
  // but the NSString has 1 UTF-16 code unit and is NOT empty.
  let lone_high = need(
    @Foundation.NSString::alloc().init_with_bytes(
      b"\x00\xD8",
      length=2UL,
      encoding=@Foundation.NSStringEncoding(
        @Foundation.NSUTF16LittleEndianStringEncoding,
      ),
    ),
    "lone high surrogate",
  )
  assert_eq(lone_high.len_utf16(), 1L)
  assert_eq(lone_high.len(), 0L)
  assert_false(lone_high.is_empty())

  // Lone UTF-16 low surrogate U+DC00.
  let lone_low = need(
    @Foundation.NSString::alloc().init_with_bytes(
      b"\x00\xDC",
      length=2UL,
      encoding=@Foundation.NSStringEncoding(
        @Foundation.NSUTF16LittleEndianStringEncoding,
      ),
    ),
    "lone low surrogate",
  )
  assert_eq(lone_low.len_utf16(), 1L)
  assert_false(lone_low.is_empty())
}

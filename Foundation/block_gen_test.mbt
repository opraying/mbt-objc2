// Block parameters whose shape has no hand-written runtime builder: the
// translator emits a per-package builder (Objc2Tools/emit_block_gen.mbt).
// These call Apple APIs that invoke the Block synchronously, so they check
// the generated C ABI (struct lanes, BOOL *stop, value returns).

///|
test "generated Block: NSIndexSet enumerate_indexes (NSUInteger, BOOL *stop)" {
  let set = need(
    @Foundation.NSIndexSet::index_set_with_indexes_in_range(
      @Foundation.NSRange::new(3UL, 5UL),
    ),
    "set",
  )
  let seen : Array[UInt64] = []
  set.enumerate_indexes_using_block(fn(i) {
    seen.push(i)
    i == 5UL
  })
  assert_eq(seen, [3UL, 4UL, 5UL])
}

///|
test "generated Block: NSIndexSet enumerate_ranges (NSRange by value, BOOL *stop)" {
  let set = need(@Foundation.NSMutableIndexSet::new(), "set")
  set.add_indexes_in_range(@Foundation.NSRange::new(1UL, 2UL))
  set.add_indexes_in_range(@Foundation.NSRange::new(10UL, 3UL))
  set.add_indexes_in_range(@Foundation.NSRange::new(20UL, 1UL))
  let seen : Array[(UInt64, UInt64)] = []
  set.as_nsindexset().enumerate_ranges_using_block(fn(r) {
    seen.push((r.location, r.length))
    seen.length() == 2
  })
  assert_eq(seen, [(1UL, 2UL), (10UL, 3UL)])
}

///|
test "generated Block: NSString enumerate_substrings (id, NSRange, NSRange, BOOL *stop)" {
  let s = port_ns("alpha beta gamma")
  let words : Array[String] = []
  let ranges : Array[(UInt64, UInt64)] = []
  s.enumerate_substrings_in_range_options_using_block(
    @Foundation.NSRange::new(0UL, 16UL),
    @Foundation.NSStringEnumerationOptions::by_words(),
    fn(sub, range, _enclosing) {
      words.push(port_str_of(sub.map(fn(x) { x.as_nsobject() })))
      ranges.push((range.location, range.length))
      words.length() == 2
    },
  )
  assert_eq(words, ["alpha", "beta"])
  assert_eq(ranges, [(0UL, 5UL), (6UL, 4UL)])
}

///|
test "generated Block: NSString enumerate_lines (id, BOOL *stop)" {
  let s = port_ns("one\ntwo\nthree")
  let lines : Array[String] = []
  s.enumerate_lines_using_block(fn(line) {
    lines.push(port_str_of(Some(line.as_nsobject())))
    false
  })
  assert_eq(lines, ["one", "two", "three"])
}

///|
test "generated Block: NSPredicate predicate_with_block (BOOL return)" {
  let p = need(
    @Foundation.NSPredicate::predicate_with_block(fn(obj, _bindings) {
      match obj {
        Some(o) =>
          @Foundation.NSNumber::from_object(o).long_long_value() > 10L
        None => false
      }
    }),
    "predicate",
  )
  assert_true(p.evaluate_with_object(Some(port_i32(42).as_nsobject())))
  assert_false(p.evaluate_with_object(Some(port_i32(7).as_nsobject())))
}

///|
test "generated Block: NSExpression expression_for_block (id return)" {
  let arg = need(
    @Foundation.NSExpression::expression_for_constant_value(
      Some(port_i32(5).as_nsobject()),
    ),
    "arg",
  )
  let e = need(
    @Foundation.NSExpression::expression_for_block_arguments(
      fn(_obj, exprs, _ctx) {
        // Arguments arrive evaluated: [5] → 5 * 7.
        let n = @Foundation.NSNumber::from_object(
          need(exprs.first_object(), "first").as_object(),
        )
        Some(
          need(
            @Foundation.NSNumber::number_with_long_long(n.long_long_value() * 7L),
            "result",
          ).as_object(),
        )
      },
      Some(@Foundation.NSArrayOf::from_array([arg])),
    ),
    "expr",
  )
  let v = need(e.expression_value_with_object_context(None, None), "value")
  assert_eq(@Foundation.NSNumber::from_object(v.as_object()).long_long_value(), 35L)
}
///|
test "generated Block: NSArray index_of_object_passing_test (BOOL return + stop)" {
  let arr = port_sample_number_array(6)
  let found = arr.index_of_object_passing_test(fn(o, _idx, _stop) {
    @Foundation.NSNumber::from_object(o).long_long_value() > 2L
  })
  assert_eq(found, 3UL)
  // Setting the stop flag ends the scan before any match: NSNotFound.
  let visited : Array[UInt64] = []
  let none = arr.index_of_object_passing_test(fn(_o, idx, stop) {
    visited.push(idx)
    if idx == 1UL {
      stop.val = true
    }
    false
  })
  assert_eq(visited, [0UL, 1UL])
  assert_eq(none, 0x7fffffffffffffffUL)
}

///|
test "generated main-queue Block: NSItemProvider in-place load completion runs on the main thread" {
  assert_true(@Objc2Runtime.is_main_thread())
  let path = port_ns("/tmp/objc2-blk-main-test.txt")
  port_ns("hello").write_to_file_atomically_encoding_error(path, true, 4UL) // UTF-8
  let url = need(@Foundation.NSURL::file_url_with_path(path), "url")
  let provider = need(@Foundation.NSItemProvider::new_with_contents_of_url(url), "provider")
  let uti = port_ns("public.plain-text")
  // The provider calls back on a background queue: an inline runtime Block
  // (`(id, BOOL)` prefix of the `(NSURL *, BOOL, NSError *)` handler) sees it.
  let raw_done = Ref(false)
  let raw_on_main = Ref(true)
  let raw = need(
    @Objc2Runtime.block_id_bool(fn(_url, _in_place) {
      raw_on_main.val = @Objc2Runtime.is_main_thread()
      raw_done.val = true
    }),
    "raw block",
  )
  let _ = provider.load_in_place_file_representation_for_type_identifier_completion_handler_raw(
    uti, raw,
  )
  let mut spins = 0
  while !raw_done.val && spins < 1000 {
    @Objc2Runtime.pump_main_run_loop_ms(5)
    spins = spins + 1
  }
  assert_true(raw_done.val)
  assert_false(raw_on_main.val)
  // The typed form (generated `objc2_blk_main_v_of_id_bool_id`) hops to the
  // main queue before the closure runs.
  let done = Ref(false)
  let on_main = Ref(false)
  let got_url = Ref("")
  let _ = provider.load_in_place_file_representation_for_type_identifier_completion_handler(
    uti,
    fn(u, _in_place, err) {
      on_main.val = @Objc2Runtime.is_main_thread()
      got_url.val = match u {
        Some(x) => port_str_of(x.path().map(fn(p) { p.as_nsobject() }))
        None => "nil: " + err.map(fn(e) { e.to_string() }).unwrap_or("")
      }
      done.val = true
    },
  )
  spins = 0
  while !done.val && spins < 1000 {
    @Objc2Runtime.pump_main_run_loop_ms(5)
    spins = spins + 1
  }
  assert_true(done.val)
  assert_true(on_main.val)
  // The provider may hand over a temporary copy (`in_place` false).
  assert_true(got_url.val.has_suffix(".txt"))
}

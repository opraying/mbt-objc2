///|
/// Black-box ClassKit. No objc2 `src/tests` (thin `lib.rs`).
/// Offline `CLSContext` tree (type, title, topic, ranges, child contexts,
/// progress capabilities), activity items (`CLSScoreItem`, `CLSBinaryItem`,
/// `CLSQuantityItem`), and SDK enum / string constants. `CLSDataStore`
/// save / fetch need the ClassKit entitlement and are not called.
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn context(type_ : Int64, id : String, title : String) -> @ClassKit.CLSContext {
  need(
    need(@ClassKit.CLSContext::alloc(), "alloc").init_with_type_identifier_title(
      type_,
      ns(id),
      ns(title),
    ),
    "CLSContext \{id}",
  )
}

///|
test "CLSDataStore shared" {
  let a = need(@ClassKit.CLSDataStore::shared(), "shared")
  let b = need(@ClassKit.CLSDataStore::shared(), "shared again")
  assert_true(a.as_nsobject().is_equal(b.as_nsobject()))
}

///|
test "CLSContext properties round-trip" {
  let ctx = context(@ClassKit.CLSContextTypeQuiz, "quiz-1", "Fractions Quiz")
  assert_eq(need(ctx.identifier(), "identifier").to_str(), "quiz-1")
  assert_eq(need(ctx.title(), "title").to_str(), "Fractions Quiz")
  assert_eq(ctx.type_(), @ClassKit.CLSContextTypeQuiz)
  ctx.set_title(ns("Fractions Quiz II"))
  assert_eq(need(ctx.title(), "title").to_str(), "Fractions Quiz II")
  ctx.set_display_order(4L)
  assert_eq(ctx.display_order(), 4L)
  ctx.set_assignable(true)
  assert_true(ctx.is_assignable())
  ctx.set_summary(Some(ns("Adding and subtracting fractions")))
  assert_eq(
    need(ctx.summary(), "summary").to_str(),
    "Adding and subtracting fractions",
  )
  let math = need(@ClassKit.cls_context_topic_math(), "CLSContextTopicMath")
  ctx.set_topic(Some(math))
  assert_true(need(ctx.topic(), "topic").is_equal(math))
  ctx.set_suggested_age(@Foundation.NSRange::new(8UL, 3UL))
  assert_eq(ctx.suggested_age(), @Foundation.NSRange::new(8UL, 3UL))
  ctx.set_suggested_completion_time(@Foundation.NSRange::new(10UL, 20UL))
  assert_eq(ctx.suggested_completion_time(), @Foundation.NSRange::new(10UL, 20UL))
  let url = need(@Foundation.NSURL::parse("https://example.com/quiz/1"), "url")
  ctx.set_universal_link_url(Some(url))
  assert_eq(
    need(need(ctx.universal_link_url(), "universalLinkURL").absolute_str(), "s"),
    "https://example.com/quiz/1",
  )
  ctx.set_type(@ClassKit.CLSContextTypeCustom)
  ctx.set_custom_type_name(Some(ns("Drill")))
  assert_eq(ctx.type_(), @ClassKit.CLSContextTypeCustom)
  assert_eq(need(ctx.custom_type_name(), "customTypeName").to_str(), "Drill")
}

///|
test "CLSContext activity and progress capabilities" {
  // Parent / child links and identifierPath are only filled in once the
  // contexts are managed by CLSDataStore (nil in plain ObjC too), so this
  // checks the unmanaged activity and capability surface.
  let book = context(@ClassKit.CLSContextTypeBook, "book", "Algebra")
  assert_true(book.parent() is None)
  let activity = need(book.create_new_activity(), "createNewActivity")
  // Progress writes are dropped without a managed store (0.0 in plain ObjC
  // too), so only the initial state is checked.
  assert_eq(activity.progress(), 0.0)
  assert_true(!activity.is_started())
  // Activity item / progress mutations are likewise dropped until the
  // context is saved through CLSDataStore (entitlement), so they are not
  // asserted here.

  let cap = need(
    need(@ClassKit.CLSProgressReportingCapability::alloc(), "alloc").init_with_kind_details(
      @ClassKit.CLSProgressReportingCapabilityKindScore,
      details=ns("out of 10"),
    ),
    "CLSProgressReportingCapability",
  )
  assert_eq(cap.kind(), @ClassKit.CLSProgressReportingCapabilityKindScore)
  assert_eq(need(cap.details(), "details").to_str(), "out of 10")
  book.add_progress_reporting_capabilities(
    @Foundation.NSSetOf::from_array([cap]),
  )
  let caps = need(book.progress_reporting_capabilities(), "capabilities")
  assert_true(caps.count() >= 1UL)
}

///|
test "CLSScoreItem, CLSBinaryItem, CLSQuantityItem" {
  let score = need(
    need(@ClassKit.CLSScoreItem::alloc(), "alloc").init_with_identifier_title_score_max_score(
      ns("score"),
      ns("Total"),
      7.0,
      10.0,
    ),
    "CLSScoreItem",
  )
  assert_eq(score.score(), 7.0)
  assert_eq(score.max_score(), 10.0)
  score.set_score(9.5)
  assert_eq(score.score(), 9.5)
  assert_eq(
    need(score.as_clsactivityitem().identifier(), "identifier").to_str(),
    "score",
  )
  assert_eq(need(score.as_clsactivityitem().title(), "title").to_str(), "Total")

  let bin = need(
    need(@ClassKit.CLSBinaryItem::alloc(), "alloc").init_with_identifier_title_type(
      ns("passed"),
      ns("Passed"),
      @ClassKit.CLSBinaryValueTypePassFail,
    ),
    "CLSBinaryItem",
  )
  assert_eq(bin.value_type(), @ClassKit.CLSBinaryValueTypePassFail)
  bin.set_value(true)
  assert_true(bin.value())

  let qty = need(
    need(@ClassKit.CLSQuantityItem::alloc(), "alloc").init_with_identifier_title(
      ns("hints"),
      ns("Hints used"),
    ),
    "CLSQuantityItem",
  )
  qty.set_quantity(3.0)
  assert_eq(qty.quantity(), 3.0)
  qty.as_clsactivityitem().set_title(ns("Hints"))
  assert_eq(need(qty.as_clsactivityitem().title(), "title").to_str(), "Hints")
}

///|
test "ClassKit constants" {
  assert_eq(@ClassKit.CLSContextTypeCourse, 16L)
  assert_eq(@ClassKit.CLSContextTypeCustom, 17L)
  assert_eq(@ClassKit.CLSErrorCodeInvalidAccountCredentials, 10L)
  assert_eq(@ClassKit.CLSBinaryValueTypeCorrectIncorrect, 3L)
  assert_eq(
    need(@ClassKit.cls_error_code_domain(), "CLSErrorCodeDomain").to_str(),
    "com.apple.ClassKit",
  )
  let math = need(@ClassKit.cls_context_topic_math(), "math")
  let sci = need(@ClassKit.cls_context_topic_science(), "science")
  assert_true(!math.is_equal(sci))
  assert_eq(
    need(@ClassKit.cls_predicate_key_path_title(), "title").to_str(),
    "title",
  )
}
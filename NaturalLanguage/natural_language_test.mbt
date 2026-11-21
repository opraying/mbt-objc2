///|
/// Black-box NaturalLanguage. Offline language recognition and word/sentence
/// tokenization.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "NLLanguageRecognizer English" {
  let rec = need(
    @NaturalLanguage.NLLanguageRecognizer::new(),
    "NLLanguageRecognizer",
  )
  let s = need(
    @Foundation.NSString::from_str(b"Hello, how are you today?"),
    "string",
  )
  rec.process_string(s)
  match rec.dominant_language() {
    None => abort("dominantLanguage")
    Some(lang_obj) => {
      let tag = @Foundation.NSString::from_object(lang_obj.as_object()).to_str()
      assert_eq(tag, "en")
    }
  }
}

///|
test "dominant_language_for_string recognizes English and Chinese offline" {
  let en_text = @Foundation.NSString::of(
    "The quick brown fox jumps over the lazy dog every morning.",
  )
  let en_lang_obj = need(
    @NaturalLanguage.NLLanguageRecognizer::dominant_language_for_string(en_text),
    "dominant_language_for_string English",
  )
  let en_expected = need(
    @NaturalLanguage.nl_language_english(),
    "nl_language_english",
  )
  assert_eq(
    @Foundation.NSString::from_object(en_lang_obj.as_object()).to_str(),
    en_expected.to_str(),
  )
  assert_eq(
    @NaturalLanguage.detect_language(
      "The quick brown fox jumps over the lazy dog every morning.",
    ),
    Some("en"),
  )

  let zh_str = "自然语言处理是人工智能和计算机科学领域的重要分支。"
  let zh_lang_obj = need(
    @NaturalLanguage.NLLanguageRecognizer::dominant_language_for_string(
      @Foundation.NSString::of(zh_str),
    ),
    "dominant_language_for_string Chinese",
  )
  let zh_expected = need(
    @NaturalLanguage.nl_language_simplified_chinese(),
    "nl_language_simplified_chinese",
  )
  assert_eq(
    @Foundation.NSString::from_object(zh_lang_obj.as_object()).to_str(),
    zh_expected.to_str(),
  )
  assert_eq(@NaturalLanguage.detect_language(zh_str), Some("zh-Hans"))
}

///|
test "NLLanguageRecognizer hypotheses and reset" {
  let hyps = @NaturalLanguage.language_hypotheses(
    "This sentence is written clearly in standard English for offline recognition.",
    max_count=3,
  )
  assert_true(hyps.length() >= 1)
  let mut found_en = false
  for pair in hyps {
    let (lang, prob) = pair
    if lang == "en" && prob > 0.5 {
      found_en = true
    }
  }
  assert_true(found_en)

  let rec = need(
    @NaturalLanguage.NLLanguageRecognizer::new(),
    "NLLanguageRecognizer",
  )
  rec.process_string(
    @Foundation.NSString::of("Offline deterministic language test in English."),
  )
  assert_true(rec.dominant_language() != None)
  rec.reset()
  assert_true(rec.dominant_language() == None)
}

///|
test "NLTokenizer word tokenization token_range_at_index and tokens_for_range" {
  let sentence = "MoonBit bindings for Apple!"
  let ns = @Foundation.NSString::of(sentence)
  let raw = need(@NaturalLanguage.NLTokenizer::alloc(), "NLTokenizer alloc")
  let tok = need(
    raw.init_with_unit(@NaturalLanguage.NLTokenUnitWord),
    "NLTokenizer init_with_unit",
  )
  assert_eq(tok.unit(), @NaturalLanguage.NLTokenUnitWord)
  tok.set_string(Some(ns))

  // Index 2 falls inside "MoonBit" -> (0, 7)
  assert_eq(tok.token_range_at_index(2UL), @Foundation.NSRange::new(0UL, 7UL))

  // Index 10 falls inside "bindings" -> (8, 8)
  assert_eq(tok.token_range_at_index(10UL), @Foundation.NSRange::new(8UL, 8UL))

  let ns_tokens = need(
    tok.tokens_for_range(@Foundation.NSRange::new(0UL, ns.length())),
    "tokens_for_range",
  )
  assert_eq(ns_tokens.len(), 4)

  let ranges = @NaturalLanguage.tokenize_words(sentence)
  assert_eq(ranges, [
    @Foundation.NSRange::new(0UL, 7UL),
    @Foundation.NSRange::new(8UL, 8UL),
    @Foundation.NSRange::new(17UL, 3UL),
    @Foundation.NSRange::new(21UL, 5UL),
  ])
  assert_eq(@NaturalLanguage.word_tokens(sentence), [
    "MoonBit", "bindings", "for", "Apple",
  ])
}

///|
test "NLTokenizer sentence tokenization" {
  let paragraph = "First sentence here. Second sentence follows!"
  let sent_ranges = @NaturalLanguage.tokenize_sentences(paragraph)
  assert_eq(sent_ranges.length(), 2)
  let s0 = sent_ranges[0]
  let s1 = sent_ranges[1]
  assert_eq(s0.location, 0UL)
  assert_true(s0.length >= 20UL)
  assert_true(s1.location >= 20UL)
  assert_true(s1.length >= 24UL)
}

///|
test "NLTagger request_assets_for_language_tag_scheme_async and NLGazetteer dictionary round-trip" {
  let label_prog = @Foundation.NSString::of("PROGRAMMING_LANG")
  let terms = @Foundation.NSArray::of([
    @Foundation.NSString::of("MoonBit"),
    @Foundation.NSString::of("Objective-C"),
  ])
  let dict = @Foundation.NSDictionary::of_pairs([(label_prog, terms)])
  let en = need(@NaturalLanguage.nl_language_english(), "nl_language_english")
  let gaz_alloc = need(
    @NaturalLanguage.NLGazetteer::alloc(),
    "NLGazetteer::alloc",
  )
  let gaz = need(
    gaz_alloc.init_with_dictionary_language_error(dict, Some(en)),
    "NLGazetteer nil",
  )
  let got_lbl = need(
    gaz.label_for_string(@Foundation.NSString::of("MoonBit")),
    "label_for_string(MoonBit)",
  )
  assert_eq(got_lbl.to_str(), "PROGRAMMING_LANG")
  assert_true(gaz.label_for_string(@Foundation.NSString::of("UnknownWord")) is None)

  @Objc2Runtime.run_async(() => {
    let scheme = need(
      @NaturalLanguage.nl_tag_scheme_token_type(),
      "nl_tag_scheme_token_type",
    )
    try
      @NaturalLanguage.NLTagger::request_assets_for_language_tag_scheme_async(
        en,
        scheme,
      )
    catch {
      @Objc2Runtime.Failed(_) as e => assert_true(e.domain().length() > 0)
      e => fail("unexpected \{e}")
    } noraise {
      result => assert_true(result >= 0L && result <= 2L)
    }
  })
}
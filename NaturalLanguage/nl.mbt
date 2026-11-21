///|
/// Idiomatic MoonBit `String`-based covers for `NaturalLanguage`
/// (`NLLanguageRecognizer` and `NLTokenizer`).

///|
/// Detect the dominant BCP-47 language tag (e.g. `"en"`, `"zh-Hans"`, `"ja"`)
/// for `text` (`+[NLLanguageRecognizer dominantLanguageForString:]`).
/// Returns `None` if the language cannot be determined (`nil` or `"und"`).
pub fn detect_language(text : String) -> String? {
  match
    NLLanguageRecognizer::dominant_language_for_string(
      @Foundation.NSString::of(text),
    ) {
    None => None
    Some(obj) => {
      let tag = @Foundation.NSString::from_object(obj.as_object()).to_str()
      if tag == "" || tag == "und" {
        None
      } else {
        Some(tag)
      }
    }
  }
}

///|
/// Return up to `max_count` `(language_tag, probability)` hypotheses for `text`
/// (`-[NLLanguageRecognizer languageHypothesesWithMaximum:]`).
pub fn language_hypotheses(
  text : String,
  max_count? : Int = 4,
) -> Array[(String, Double)] {
  let out : Array[(String, Double)] = []
  match NLLanguageRecognizer::new() {
    None => out
    Some(rec) => {
      rec.process_string(@Foundation.NSString::of(text))
      match rec.language_hypotheses_with_maximum(max_count.to_uint64()) {
        None => out
        Some(dict) => {
          for pair in dict.to_array() {
            let (lang_ns, num) = pair
            out.push((lang_ns.to_str(), num.as_f64()))
          }
          out
        }
      }
    }
  }
}

///|
/// Tokenize `text` into UTF-16 `NSRange`s at `unit`
/// (`NLTokenUnitWord`, `NLTokenUnitSentence`, `NLTokenUnitParagraph`, …).
pub fn tokenize(text : String, unit : Int64) -> Array[@Foundation.NSRange] {
  let out : Array[@Foundation.NSRange] = []
  let raw = match NLTokenizer::alloc() {
    Some(t) => t
    None => return out
  }
  let tok = match raw.init_with_unit(unit) {
    Some(t) => t
    None => return out
  }
  let ns = @Foundation.NSString::of(text)
  tok.set_string(Some(ns))
  match tok.tokens_for_range(@Foundation.NSRange::new(0UL, ns.length())) {
    None => out
    Some(arr) => {
      let n = arr.len()
      let mut i = 0
      while i < n {
        let v : @Foundation.NSValue? = arr.get_as(i)
        match v {
          Some(nsval) => out.push(nsval.range_value())
          None => ()
        }
        i = i + 1
      }
      out
    }
  }
}

///|
/// Tokenize `text` into word UTF-16 `NSRange`s
/// (`NLTokenizer` with `NLTokenUnitWord`).
pub fn tokenize_words(text : String) -> Array[@Foundation.NSRange] {
  tokenize(text, NLTokenUnitWord)
}

///|
/// Tokenize `text` into sentence UTF-16 `NSRange`s
/// (`NLTokenizer` with `NLTokenUnitSentence`).
pub fn tokenize_sentences(text : String) -> Array[@Foundation.NSRange] {
  tokenize(text, NLTokenUnitSentence)
}

///|
/// Extract word token substrings from `text` using `NLTokenizer` (`NLTokenUnitWord`).
pub fn word_tokens(text : String) -> Array[String] {
  let out : Array[String] = []
  let ns = @Foundation.NSString::of(text)
  for r in tokenize_words(text) {
    match ns.substring_with_range(r) {
      Some(sub) => out.push(sub.to_str())
      None => ()
    }
  }
  out
}
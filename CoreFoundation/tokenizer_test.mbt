///|
test "CFStringTokenizer segment_utf16 word, sentence, word_boundary, empty" {
  assert_eq(@CoreFoundation.segment_utf16(""), [])

  let words = @CoreFoundation.segment_utf16(
    "Hello, world!",
    unit=@CoreFoundation.TOKENIZER_UNIT_WORD,
    locale="en_US",
  )
  assert_eq(words.length(), 2)
  assert_eq((words[0].0, words[0].1), (0, 5))
  assert_eq((words[1].0, words[1].1), (7, 5))

  let sentences = @CoreFoundation.segment_utf16(
    "First sentence. Second sentence.",
    unit=@CoreFoundation.TOKENIZER_UNIT_SENTENCE,
    locale="en_US",
  )
  assert_eq(sentences.length(), 2)
  assert_eq((sentences[0].0, sentences[0].1), (0, 16))
  assert_eq((sentences[1].0, sentences[1].1), (16, 16))

  let bounds = @CoreFoundation.segment_utf16(
    "Hi there",
    unit=@CoreFoundation.TOKENIZER_UNIT_WORD_BOUNDARY,
    locale="en_US",
  )
  assert_true(bounds.length() >= 3)
}

///|
/// Black-box Speech. Offline `SFSpeechRecognizer` (supportedLocales,
/// initWithLocale, defaultTaskHint, authorizationStatus),
/// `SFSpeechLanguageModelConfiguration`, `SFSpeechURLRecognitionRequest`, and
/// `SFSpeechAudioBufferRecognitionRequest`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "SFSpeechRecognizer supportedLocales, initWithLocale, and properties" {
  let locales = need(
    @Speech.SFSpeechRecognizer::supported_locales(),
    "supportedLocales",
  )
  assert_true(locales.len() > 0)

  let status = @Speech.SFSpeechRecognizer::authorization_status()
  assert_true(status.0 >= 0L && status.0 <= 3L)

  let en_us = need(
    @Foundation.NSLocale::locale_with_locale_identifier(
      @Foundation.NSString::of("en-US"),
    ),
    "NSLocale en-US",
  )
  let rec_alloc = need(
    @Speech.SFSpeechRecognizer::alloc(),
    "SFSpeechRecognizer::alloc",
  )
  let rec = need(rec_alloc.init_with_locale(en_us), "init_with_locale")
  let got_loc = need(rec.locale(), "rec.locale")
  let ident = need(got_loc.locale_identifier(), "localeIdentifier")
  assert_true(ident.to_str().contains("en"))

  // SFSpeechRecognitionTaskHintDictation == 1
  rec.set_default_task_hint(1L)
  assert_eq(rec.default_task_hint(), 1L)
  ignore(rec.supports_on_device_recognition())
  assert_true(rec.queue() is Some(_))
}

///|
test "SFSpeechLanguageModelConfiguration and SFSpeechURLRecognitionRequest round-trip" {
  let lm_url = need(
    @Foundation.NSURL::file_url_with_path(
      @Foundation.NSString::of("/tmp/objc2_speech_lm.bin"),
    ),
    "lm_url",
  )
  let vocab_url = need(
    @Foundation.NSURL::file_url_with_path(
      @Foundation.NSString::of("/tmp/objc2_speech_vocab.bin"),
    ),
    "vocab_url",
  )
  let weight = need(@Foundation.NSNumber::new_f64(0.75), "weight")

  let cfg_alloc = need(
    @Speech.SFSpeechLanguageModelConfiguration::alloc(),
    "SFSpeechLanguageModelConfiguration::alloc",
  )
  let cfg = need(
    cfg_alloc.init_with_language_model_vocabulary_weight(
      lm_url,
      vocabulary=vocab_url,
      weight=weight,
    ),
    "init_with_language_model_vocabulary_weight",
  )
  assert_eq(
    need(need(cfg.language_model(), "cfg.language_model").path(), "lm.path").to_str(),
    "/tmp/objc2_speech_lm.bin",
  )
  assert_eq(
    need(need(cfg.vocabulary(), "cfg.vocabulary").path(), "vocab.path").to_str(),
    "/tmp/objc2_speech_vocab.bin",
  )
  assert_eq(need(cfg.weight(), "cfg.weight").as_f64(), 0.75)

  let audio_url = need(
    @Foundation.NSURL::file_url_with_path(
      @Foundation.NSString::of("/tmp/objc2_sample.wav"),
    ),
    "audio_url",
  )
  let req_alloc = need(
    @Speech.SFSpeechURLRecognitionRequest::alloc(),
    "SFSpeechURLRecognitionRequest::alloc",
  )
  let url_req = need(req_alloc.init_with_url(audio_url), "init_with_url")
  assert_eq(
    need(need(url_req.url(), "url_req.url").path(), "url.path").to_str(),
    "/tmp/objc2_sample.wav",
  )

  let base = url_req.as_sfspeechrecognitionrequest()
  base.set_task_hint(2L) // SFSpeechRecognitionTaskHintSearch
  base.set_should_report_partial_results(false)
  base.set_adds_punctuation(true)
  let w1 = @Foundation.NSString::of("MoonBit")
  let w2 = @Foundation.NSString::of("Objective-C")
  base.set_contextual_strings(@Foundation.NSArrayOf::from_array([w1, w2]))
  base.set_customized_language_model(Some(cfg))

  assert_eq(base.task_hint(), 2L)
  assert_false(base.should_report_partial_results())
  assert_true(base.adds_punctuation())
  assert_eq(need(base.contextual_strings(), "contextual_strings").count(), 2UL)
  let got_cfg = need(
    base.customized_language_model(),
    "customized_language_model",
  )
  assert_eq(need(got_cfg.weight(), "got_cfg.weight").as_f64(), 0.75)
}

///|
test "SFSpeechAudioBufferRecognitionRequest nativeAudioFormat and endAudio" {
  let buf_req = need(
    @Speech.SFSpeechAudioBufferRecognitionRequest::new(),
    "SFSpeechAudioBufferRecognitionRequest::new",
  )
  let fmt = need(buf_req.native_audio_format(), "native_audio_format")
  assert_true(fmt.sample_rate() > 0.0)
  assert_true(fmt.channel_count() >= 1)
  buf_req.end_audio()
}
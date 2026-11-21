///|
/// Black-box Intents. No objc2 `src/tests`. Offline value objects:
/// `INSpeakableString`, `INPersonHandle` / `INPerson`, `INSendMessageIntent`
/// (plus NSSecureCoding round-trip), `INInteraction` (not donated),
/// `INCurrencyAmount`, `INDateComponentsRange`.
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
fn make_person(handle : String, given : String) -> @Intents.INPerson {
  let h = need(
    need(@Intents.INPersonHandle::alloc(), "alloc").init_with_value_type(
      Some(ns(handle)),
      @Intents.INPersonHandleTypeEmailAddress,
    ),
    "INPersonHandle",
  )
  let names = need(@Foundation.NSPersonNameComponents::new(), "name components")
  names.set_given_name(Some(ns(given)))
  need(
    need(@Intents.INPerson::alloc(), "alloc").init_with_person_handle_name_components_display_name_image_contact_identifier_custom_identifier(
      h,
      Some(names),
      Some(ns(given + " Display")),
      None,
      None,
      Some(ns("custom-" + given)),
    ),
    "INPerson",
  )
}

///|
test "INIntent new" {
  let intent = need(@Intents.INIntent::new(), "INIntent")
  assert_true(intent.identifier() is Some(_))
  let other = need(@Intents.INIntent::new(), "INIntent 2")
  // Each intent gets a fresh identifier.
  assert_false(
    need(intent.identifier(), "id").to_str() == need(other.identifier(), "id").to_str(),
  )
}

///|
test "INVocabulary shared" {
  // iOS requires the com.apple.developer.siri entitlement (throws otherwise);
  // the macOS test host needs none.
  let env = need(
    need(@Foundation.NSProcessInfo::process_info(), "processInfo").environment(),
    "environment",
  )
  let sim_udid : @Foundation.NSString? = env.get_str("SIMULATOR_UDID")
  if sim_udid is Some(_) {
    return
  }
  let a = need(@Intents.INVocabulary::shared_vocabulary(), "INVocabulary")
  let b = need(@Intents.INVocabulary::shared_vocabulary(), "INVocabulary again")
  assert_true(a.as_object() == b.as_object())
}

///|
test "INSpeakableString via the INSpeakable protocol" {
  let s = need(
    need(@Intents.INSpeakableString::alloc(), "alloc").init_with_vocabulary_identifier_spoken_phrase_pronunciation_hint(
      ns("vocab-1"),
      ns("Grocery List"),
      Some(ns("grow-sir-ee")),
    ),
    "INSpeakableString",
  )
  let sp = @Intents.INSpeakable::from_object(s.as_object())
  assert_eq(need(sp.spoken_phrase(), "spokenPhrase").to_str(), "Grocery List")
  assert_eq(need(sp.vocabulary_identifier(), "vocabularyIdentifier").to_str(), "vocab-1")
  assert_eq(need(sp.pronunciation_hint(), "pronunciationHint").to_str(), "grow-sir-ee")
  let plain = need(
    need(@Intents.INSpeakableString::alloc(), "alloc").init_with_spoken_phrase(ns("Hello")),
    "initWithSpokenPhrase:",
  )
  let psp = @Intents.INSpeakable::from_object(plain.as_object())
  assert_eq(need(psp.spoken_phrase(), "spokenPhrase").to_str(), "Hello")
  assert_true(psp.pronunciation_hint() is None)
}

///|
test "INPersonHandle and INPerson round-trip" {
  let p = make_person("bob@example.com", "Bob")
  let h = need(p.person_handle(), "personHandle")
  assert_eq(need(h.value(), "value").to_str(), "bob@example.com")
  assert_eq(h.type_(), @Intents.INPersonHandleTypeEmailAddress)
  assert_eq(need(p.display_name(), "displayName").to_str(), "Bob Display")
  assert_eq(need(p.custom_identifier(), "customIdentifier").to_str(), "custom-Bob")
  assert_eq(
    need(need(p.name_components(), "nameComponents").given_name(), "givenName").to_str(),
    "Bob",
  )
  assert_true(p.contact_identifier() is None)
  assert_false(p.is_me())
}

///|
test "INSendMessageIntent fields and NSSecureCoding round-trip" {
  let bob = make_person("bob@example.com", "Bob")
  let alice = make_person("alice@example.com", "Alice")
  let group = need(
    need(@Intents.INSpeakableString::alloc(), "alloc").init_with_spoken_phrase(ns("Team")),
    "group",
  )
  let intent = need(
    need(@Intents.INSendMessageIntent::alloc(), "alloc").init_with_recipients_outgoing_message_type_content_speakable_group_name_conversation_identifier_service_name_sender(
      Some(@Foundation.NSArrayOf::from_array([bob])),
      @Intents.INOutgoingMessageTypeOutgoingMessageText,
      Some(ns("Lunch at noon?")),
      Some(group),
      Some(ns("conv-42")),
      None,
      Some(alice),
    ),
    "INSendMessageIntent",
  )
  assert_eq(need(intent.content(), "content").to_str(), "Lunch at noon?")
  assert_eq(intent.outgoing_message_type(), @Intents.INOutgoingMessageTypeOutgoingMessageText)
  assert_eq(need(intent.conversation_identifier(), "conversationIdentifier").to_str(), "conv-42")
  assert_eq(need(intent.recipients(), "recipients").len(), 1)
  assert_eq(
    need(need(intent.sender(), "sender").display_name(), "sender name").to_str(),
    "Alice Display",
  )
  assert_eq(
    need(@Intents.INSpeakable::from_object(need(intent.speakable_group_name(), "group").as_object()).spoken_phrase(), "phrase").to_str(),
    "Team",
  )

  let data = match
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      intent.as_nsobject(),
      true,
    ) {
    Some(d) => d
    None => abort("archive INSendMessageIntent")
  }
  assert_true(data.len() > 0L)
  let back = match
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
      need(@Intents.INSendMessageIntent::static_class(), "class"),
      data,
    ) {
    Some(o) => @Intents.INSendMessageIntent::from_object(o.as_object())
    None => abort("unarchive INSendMessageIntent")
  }
  assert_eq(need(back.content(), "content").to_str(), "Lunch at noon?")
  assert_eq(need(back.conversation_identifier(), "conv").to_str(), "conv-42")
  assert_eq(
    need(
      @Intents.INPerson::from_object(
        need(need(back.recipients(), "recipients").get(0), "bob").as_object(),
      ).display_name(),
      "name",
    ).to_str(),
    "Bob Display",
  )
}

///|
test "INInteraction wraps an intent and response" {
  let intent = need(
    need(@Intents.INSendMessageIntent::alloc(), "alloc").init_with_recipients_outgoing_message_type_content_speakable_group_name_conversation_identifier_service_name_sender(
      None,
      @Intents.INOutgoingMessageTypeUnknown,
      Some(ns("hi")),
      None,
      None,
      None,
      None,
    ),
    "intent",
  )
  let response = need(
    need(@Intents.INSendMessageIntentResponse::alloc(), "alloc").init_with_code_user_activity(
      @Intents.INSendMessageIntentResponseCodeSuccess,
      None,
    ),
    "response",
  )
  assert_eq(response.code(), @Intents.INSendMessageIntentResponseCodeSuccess)
  let interaction = need(
    need(@Intents.INInteraction::alloc(), "alloc").init_with_intent_response(
      intent.as_inintent(),
      Some(response.as_inintentresponse()),
    ),
    "INInteraction",
  )
  // INInteraction copies the intent and response.
  let got = @Intents.INSendMessageIntent::from_object(
    need(interaction.intent(), "intent").as_object(),
  )
  assert_eq(need(got.content(), "content").to_str(), "hi")
  let got_resp = @Intents.INSendMessageIntentResponse::from_object(
    need(interaction.intent_response(), "response").as_object(),
  )
  assert_eq(got_resp.code(), @Intents.INSendMessageIntentResponseCodeSuccess)
  interaction.set_direction(@Intents.INInteractionDirectionOutgoing)
  assert_eq(interaction.direction(), @Intents.INInteractionDirectionOutgoing)
  interaction.set_identifier(ns("interaction-1"))
  assert_eq(need(interaction.identifier(), "identifier").to_str(), "interaction-1")
  interaction.set_group_identifier(Some(ns("group-1")))
  assert_eq(need(interaction.group_identifier(), "groupIdentifier").to_str(), "group-1")
}

///|
test "INCurrencyAmount and INDateComponentsRange" {
  let amount = need(
    need(@Intents.INCurrencyAmount::alloc(), "alloc").init_with_amount_currency_code(
      need(@Foundation.NSDecimalNumber::decimal_number_with_string(Some(ns("12.50"))), "decimal"),
      ns("EUR"),
    ),
    "INCurrencyAmount",
  )
  assert_eq(need(amount.currency_code(), "currencyCode").to_str(), "EUR")
  assert_eq(need(amount.amount(), "amount").double_value(), 12.5)

  let start = need(@Foundation.NSDateComponents::new(), "start")
  start.set_year(2024L)
  start.set_month(3L)
  let range = need(
    need(@Intents.INDateComponentsRange::alloc(), "alloc").init_with_start_date_components_end_date_components(
      Some(start),
      None,
    ),
    "INDateComponentsRange",
  )
  let s = need(range.start_date_components(), "startDateComponents")
  assert_eq(s.year(), 2024L)
  assert_eq(s.month(), 3L)
  assert_true(range.end_date_components() is None)
}
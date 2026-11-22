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
  let h = @Intents.INPersonHandle::alloc().init_with_value_type(
      Some(ns(handle)),
      @Intents.INPersonHandleTypeEmailAddress,
    )
  let names = @Foundation.NSPersonNameComponents::new()
  names.set_given_name(Some(ns(given)))
  @Intents.INPerson::alloc().init_with_person_handle(
      h,
      name_components=names,
      display_name=ns(given + " Display"),
      custom_identifier=ns("custom-" + given),
    )
}

///|
test "INIntent new" {
  let intent = @Intents.INIntent::new()
  assert_true(intent.identifier() is Some(_))
  let other = @Intents.INIntent::new()
  // Each intent gets a fresh identifier.
  assert_false(
    need(intent.identifier(), "id") == need(other.identifier(), "id"),
  )
}

///|
test "INVocabulary shared" {
  // iOS requires the com.apple.developer.siri entitlement (throws otherwise);
  // the macOS test host needs none.
  let env = @Foundation.NSProcessInfo::process_info().environment()
  let sim_udid : @Foundation.NSString? = env.get_str("SIMULATOR_UDID")
  if sim_udid is Some(_) {
    return
  }
  let a = @Intents.INVocabulary::shared_vocabulary()
  let b = @Intents.INVocabulary::shared_vocabulary()
  assert_true(a.as_object() == b.as_object())
}

///|
test "INSpeakableString via the INSpeakable protocol" {
  let s = @Intents.INSpeakableString::alloc().init_with_vocabulary_identifier(
      ns("vocab-1"),
      spoken_phrase=ns("Grocery List"),
      pronunciation_hint=ns("grow-sir-ee"),
    )
  let sp = @Intents.INSpeakable::from_object(s.as_object())
  assert_eq(sp.spoken_phrase(), "Grocery List")
  assert_eq(need(sp.vocabulary_identifier(), "vocabularyIdentifier"), "vocab-1")
  assert_eq(need(sp.pronunciation_hint(), "pronunciationHint"), "grow-sir-ee")
  let plain = @Intents.INSpeakableString::alloc().init_with_spoken_phrase(ns("Hello"))
  let psp = @Intents.INSpeakable::from_object(plain.as_object())
  assert_eq(psp.spoken_phrase(), "Hello")
  assert_true(psp.pronunciation_hint() is None)
}

///|
test "INPersonHandle and INPerson round-trip" {
  let p = make_person("bob@example.com", "Bob")
  let h = need(p.person_handle(), "personHandle")
  assert_eq(need(h.value(), "value"), "bob@example.com")
  assert_eq(h.type_(), @Intents.INPersonHandleTypeEmailAddress)
  assert_eq(p.display_name(), "Bob Display")
  assert_eq(need(p.custom_identifier(), "customIdentifier"), "custom-Bob")
  assert_eq(
    need(need(p.name_components(), "nameComponents").given_name(), "givenName"),
    "Bob",
  )
  assert_true(p.contact_identifier() is None)
  assert_false(p.is_me())
}

///|
test "INSendMessageIntent fields and NSSecureCoding round-trip" {
  let bob = make_person("bob@example.com", "Bob")
  let alice = make_person("alice@example.com", "Alice")
  let group = @Intents.INSpeakableString::alloc().init_with_spoken_phrase(ns("Team"))
  let intent = @Intents.INSendMessageIntent::alloc().init_with_recipients_outgoing_message_type(
      Some(@Foundation.NSArrayOf::from_array([bob])),
      @Intents.INOutgoingMessageTypeOutgoingMessageText,
      content=ns("Lunch at noon?"),
      speakable_group_name=group,
      conversation_identifier=ns("conv-42"),
      sender=alice,
    )
  assert_eq(need(intent.content(), "content"), "Lunch at noon?")
  assert_eq(intent.outgoing_message_type(), @Intents.INOutgoingMessageTypeOutgoingMessageText)
  assert_eq(need(intent.conversation_identifier(), "conversationIdentifier"), "conv-42")
  assert_eq(need(intent.recipients(), "recipients").len(), 1)
  assert_eq(
    need(intent.sender(), "sender").display_name(),
    "Alice Display",
  )
  assert_eq(
    @Intents.INSpeakable::from_object(need(intent.speakable_group_name(), "group").as_object()).spoken_phrase(),
    "Team",
  )

  let data = @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding(
      intent.as_nsobject(),
      true,
    )
  assert_true(data.len() > 0L)
  let back = {
  let o = @Foundation.NSKeyedUnarchiver::unarchived_object_of_class(
      need(@Intents.INSendMessageIntent::static_class(), "class"),
      from_data=data,
    )
  @Intents.INSendMessageIntent::from_object(o.as_object())
}
  assert_eq(need(back.content(), "content"), "Lunch at noon?")
  assert_eq(need(back.conversation_identifier(), "conv"), "conv-42")
  assert_eq(
    @Intents.INPerson::from_object(
        need(need(back.recipients(), "recipients").get(0), "bob").as_object(),
      ).display_name(),
    "Bob Display",
  )
}

///|
test "INInteraction wraps an intent and response" {
  let intent = @Intents.INSendMessageIntent::alloc().init_with_recipients_outgoing_message_type(
      None,
      @Intents.INOutgoingMessageTypeUnknown,
      content=ns("hi"),
    )
  let response = @Intents.INSendMessageIntentResponse::alloc().init_with_code(
      @Intents.INSendMessageIntentResponseCodeSuccess,
    )
  assert_eq(response.code(), @Intents.INSendMessageIntentResponseCodeSuccess)
  let interaction = @Intents.INInteraction::alloc().init_with_intent(
      intent.as_inintent(),
      response=response.as_inintentresponse(),
    )
  // INInteraction copies the intent and response.
  let got = @Intents.INSendMessageIntent::from_object(
    interaction.intent().as_object(),
  )
  assert_eq(need(got.content(), "content"), "hi")
  let got_resp = @Intents.INSendMessageIntentResponse::from_object(
    need(interaction.intent_response(), "response").as_object(),
  )
  assert_eq(got_resp.code(), @Intents.INSendMessageIntentResponseCodeSuccess)
  interaction.set_direction(@Intents.INInteractionDirectionOutgoing)
  assert_eq(interaction.direction(), @Intents.INInteractionDirectionOutgoing)
  interaction.set_identifier(ns("interaction-1"))
  assert_eq(interaction.identifier(), "interaction-1")
  interaction.set_group_identifier(Some(ns("group-1")))
  assert_eq(need(interaction.group_identifier(), "groupIdentifier"), "group-1")
}

///|
test "INCurrencyAmount and INDateComponentsRange" {
  let amount = @Intents.INCurrencyAmount::alloc().init_with_amount(
      @Foundation.NSDecimalNumber::decimal_number_with_string(number_value=ns("12.50")),
      currency_code=ns("EUR"),
    )
  assert_eq(need(amount.currency_code(), "currencyCode"), "EUR")
  assert_eq(need(amount.amount(), "amount").double_value(), 12.5)

  let start = @Foundation.NSDateComponents::new()
  start.set_year(2024L)
  start.set_month(3L)
  let range = @Intents.INDateComponentsRange::alloc().init_with_start_date_components_end_date_components(
      start_date_components=start,
    )
  let s = need(range.start_date_components(), "startDateComponents")
  assert_eq(s.year(), 2024L)
  assert_eq(s.month(), 3L)
  assert_true(range.end_date_components() is None)
}
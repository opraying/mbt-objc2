///|
/// Black-box UserNotifications. Offline `UNMutableNotificationContent`,
/// `UNNotificationAction`, `UNTextInputNotificationAction`,
/// `UNNotificationCategory`, `UNTimeIntervalNotificationTrigger`,
/// `UNCalendarNotificationTrigger`, `UNNotificationRequest`, and
/// `UNNotificationAttachment` error handling.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "UNMutableNotificationContent properties, sound, userInfo, and copy round-trip" {
  let content = need(
    @UserNotifications.UNMutableNotificationContent::new(),
    "UNMutableNotificationContent",
  )
  content.set_title(@Foundation.NSString::of("Build Complete"))
  content.set_subtitle(@Foundation.NSString::of("objc2 native target"))
  content.set_body(@Foundation.NSString::of("All 196 framework bindings compiled."))
  content.set_category_identifier(@Foundation.NSString::of("BUILD_STATUS"))
  content.set_thread_identifier(@Foundation.NSString::of("ci-thread-1"))
  content.set_target_content_identifier(Some(@Foundation.NSString::of("target-42")))
  content.set_badge(need(Some(@Foundation.NSNumber::new_i64(3L)), "badge 3"))
  content.set_interruption_level(1UL) // UNNotificationInterruptionLevelActive
  content.set_relevance_score(0.85)

  let sound = need(
    @UserNotifications.UNNotificationSound::default_sound(),
    "default_sound_cls",
  )
  content.set_sound(Some(sound))

  let info = @Foundation.NSDictionary::of_pairs([
    (@Foundation.NSString::of("job"), @Foundation.NSString::of("macos-arm64")),
  ])
  content.set_user_info(info)

  assert_eq(need(content.title(), "title").to_str(), "Build Complete")
  assert_eq(need(content.subtitle(), "subtitle").to_str(), "objc2 native target")
  assert_eq(
    need(content.body(), "body").to_str(),
    "All 196 framework bindings compiled.",
  )
  assert_eq(
    need(content.category_identifier(), "category_identifier").to_str(),
    "BUILD_STATUS",
  )
  assert_eq(
    need(content.thread_identifier(), "thread_identifier").to_str(),
    "ci-thread-1",
  )
  assert_eq(
    need(content.target_content_identifier(), "target_content_identifier").to_str(),
    "target-42",
  )
  assert_eq(need(content.badge(), "badge").as_i64(), 3L)
  assert_eq(content.interruption_level(), 1UL)
  assert_eq(content.relevance_score(), 0.85)
  assert_true(content.sound() is Some(_))
  let got_info = need(content.user_info(), "user_info")
  let got_job : @Foundation.NSString = need(
    got_info.get_str("job"),
    "user_info[job]",
  )
  assert_eq(got_job.to_str(), "macos-arm64")

  // Copy produces an immutable UNNotificationContent with identical fields
  let copied_obj = need(content.as_nsobject().copy(), "content.copy")
  let imm : @UserNotifications.UNNotificationContent = need(
    @Objc2Runtime.cast(copied_obj),
    "cast to UNNotificationContent",
  )
  assert_eq(need(imm.title(), "imm.title").to_str(), "Build Complete")
  assert_eq(need(imm.badge(), "imm.badge").as_i64(), 3L)
}

///|
test "UNNotificationAction, UNTextInputNotificationAction, and UNNotificationCategory" {
  let icon = need(
    @UserNotifications.UNNotificationActionIcon::icon_with_system_image_name(
      @Foundation.NSString::of("checkmark.circle"),
    ),
    "icon_with_system_image_name",
  )
  let act1 = need(
    @UserNotifications.UNNotificationAction::action_with_identifier_title_options_icon(
      @Foundation.NSString::of("APPROVE_ACTION"),
      @Foundation.NSString::of("Approve"),
      @Objc2Runtime.Bitflags::new(4L), // UNNotificationActionOptionForeground
      Some(icon),
    ),
    "UNNotificationAction",
  )
  assert_eq(need(act1.identifier(), "act1.identifier").to_str(), "APPROVE_ACTION")
  assert_eq(need(act1.title(), "act1.title").to_str(), "Approve")
  assert_eq(act1.options().bits(), 4L)
  assert_true(act1.icon() is Some(_))

  let reply_act = need(
    @UserNotifications.UNTextInputNotificationAction::action_with_identifier_title_options_text_input_button_title_text_input_placeholder(
      @Foundation.NSString::of("REPLY_ACTION"),
      @Foundation.NSString::of("Reply"),
      @Objc2Runtime.Bitflags::new(0L),
      @Foundation.NSString::of("Send"),
      @Foundation.NSString::of("Type your message..."),
    ),
    "UNTextInputNotificationAction",
  )
  assert_eq(
    need(reply_act.text_input_button_title(), "button_title").to_str(),
    "Send",
  )
  assert_eq(
    need(reply_act.text_input_placeholder(), "placeholder").to_str(),
    "Type your message...",
  )

  let cat = need(
    @UserNotifications.UNNotificationCategory::category_with_identifier_actions_intent_identifiers_hidden_previews_body_placeholder_options(
      @Foundation.NSString::of("MESSAGE_CATEGORY"),
      @Foundation.NSArrayOf::from_array([act1, reply_act.as_unnotificationaction()]),
      @Foundation.NSArrayOf::from_array([@Foundation.NSString::of("INSendMessageIntent")]),
      @Foundation.NSString::of("New Message"),
      @Objc2Runtime.Bitflags::new(1L),
    ),
    "UNNotificationCategory",
  )
  assert_eq(need(cat.identifier(), "cat.identifier").to_str(), "MESSAGE_CATEGORY")
  assert_eq(need(cat.actions(), "cat.actions").count(), 2UL)
  assert_eq(need(cat.intent_identifiers(), "cat.intent_identifiers").count(), 1UL)
  assert_eq(
    need(cat.hidden_previews_body_placeholder(), "placeholder").to_str(),
    "New Message",
  )
  assert_eq(cat.options().bits(), 1L)
}

///|
test "UNTimeIntervalNotificationTrigger, UNCalendarNotificationTrigger, UNNotificationRequest, and attachment error" {
  let trig = need(
    @UserNotifications.UNTimeIntervalNotificationTrigger::trigger_with_time_interval_repeats(
      120.0,
      false,
    ),
    "UNTimeIntervalNotificationTrigger",
  )
  assert_eq(trig.time_interval(), 120.0)
  assert_false(trig.as_unnotificationtrigger().repeats())
  let next_date = need(trig.next_trigger_date(), "next_trigger_date")
  assert_true(next_date.time_interval_since_now() > 0.0)

  let comps = need(@Foundation.NSDateComponents::new(), "NSDateComponents")
  comps.set_hour(9L)
  comps.set_minute(30L)
  let cal_trig = need(
    @UserNotifications.UNCalendarNotificationTrigger::trigger_with_date_matching_components_repeats(
      comps,
      true,
    ),
    "UNCalendarNotificationTrigger",
  )
  assert_true(cal_trig.as_unnotificationtrigger().repeats())
  let got_comps = need(cal_trig.date_components(), "date_components")
  assert_eq(got_comps.hour(), 9L)
  assert_eq(got_comps.minute(), 30L)

  let content = need(
    @UserNotifications.UNMutableNotificationContent::new(),
    "UNMutableNotificationContent",
  )
  content.set_title(@Foundation.NSString::of("Reminder"))
  let req = need(
    @UserNotifications.UNNotificationRequest::request_with_identifier_content_trigger(
      @Foundation.NSString::of("req-001"),
      content.as_unnotificationcontent(),
      Some(trig.as_unnotificationtrigger()),
    ),
    "UNNotificationRequest",
  )
  assert_eq(need(req.identifier(), "req.identifier").to_str(), "req-001")
  assert_eq(
    need(need(req.content(), "req.content").title(), "req.content.title").to_str(),
    "Reminder",
  )
  assert_true(req.trigger() is Some(_))

  // Invalid attachment URL raises Failed(NSError)
  let bad_url = need(
    @Foundation.NSURL::file_url_with_path(
      @Foundation.NSString::of("/nonexistent/objc2_missing_attachment.xyz"),
    ),
    "bad_url",
  )
  let empty_opts = need(
    @Foundation.NSDictionary::dictionary(),
    "empty NSDictionary",
  )
  try
    @UserNotifications.UNNotificationAttachment::attachment_with_identifier_url_options_error(
      @Foundation.NSString::of("att-1"),
      bad_url,
      Some(empty_opts),
    )
  catch {
    @Objc2Runtime.Failed(_) as e => assert_true(e.domain().length() > 0)
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected an NSError for missing/unrecognized attachment")
  }
}

///|
test "UNUserNotificationCenter::current_checked is None without a bundle identifier (no abort)" {
  let bundled = @UserNotifications.main_bundle_has_identifier()
  let center = @UserNotifications.UNUserNotificationCenter::current_checked()
  // `moon test` runs an unbundled executable: the generated
  // current_notification_center() would terminate the process here.
  assert_eq(center is Some(_), bundled)
}
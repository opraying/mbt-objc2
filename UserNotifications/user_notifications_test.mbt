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
  let content = @UserNotifications.UNMutableNotificationContent::new()
  content.set_title("Build Complete")
  content.set_subtitle("objc2 native target")
  content.set_body("All 196 framework bindings compiled.")
  content.set_category_identifier("BUILD_STATUS")
  content.set_thread_identifier("ci-thread-1")
  content.set_target_content_identifier(Some(@Foundation.NSString::of("target-42")))
  content.set_badge(need(Some(Some(@Foundation.NSNumber::new_i64(3L))), "badge 3"))
  content.set_interruption_level(1UL) // UNNotificationInterruptionLevelActive
  content.set_relevance_score(0.85)

  let sound = @UserNotifications.UNNotificationSound::default_sound()
  content.set_sound(Some(sound))

  let info = @Foundation.NSDictionary::of_pairs([
    (@Foundation.NSString::of("job"), @Foundation.NSString::of("macos-arm64")),
  ])
  content.set_user_info(info)

  assert_eq(content.title(), "Build Complete")
  assert_eq(content.subtitle(), "objc2 native target")
  assert_eq(
    content.body(),
    "All 196 framework bindings compiled.",
  )
  assert_eq(
    content.category_identifier(),
    "BUILD_STATUS",
  )
  assert_eq(
    content.thread_identifier(),
    "ci-thread-1",
  )
  assert_eq(
    need(content.target_content_identifier(), "target_content_identifier"),
    "target-42",
  )
  assert_eq(need(content.badge(), "badge").as_i64(), 3L)
  assert_eq(content.interruption_level(), 1UL)
  assert_eq(content.relevance_score(), 0.85)
  assert_true(content.sound() is Some(_))
  let got_info = content.user_info()
  let got_job : @Foundation.NSString = need(
    got_info.get_str("job"),
    "user_info[job]",
  )
  assert_eq(got_job.to_string(), "macos-arm64")

  // Copy produces an immutable UNNotificationContent with identical fields
  let copied_obj = need(content.as_nsobject().copy(), "content.copy")
  let imm : @UserNotifications.UNNotificationContent = need(
    @Objc2Runtime.cast(copied_obj),
    "cast to UNNotificationContent",
  )
  assert_eq(imm.title(), "Build Complete")
  assert_eq(need(imm.badge(), "imm.badge").as_i64(), 3L)
}

///|
test "UNNotificationAction, UNTextInputNotificationAction, and UNNotificationCategory" {
  let icon = @UserNotifications.UNNotificationActionIcon::icon_with_system_image_name(
      @Foundation.NSString::of("checkmark.circle"),
    )
  let act1 = @UserNotifications.UNNotificationAction::action_with_identifier(
      @Foundation.NSString::of("APPROVE_ACTION"),
      title=@Foundation.NSString::of("Approve"),
      // UNNotificationActionOptionForeground
      options=@Objc2Runtime.Bitflags::new(4L),
      icon~,
    )
  assert_eq(act1.identifier(), "APPROVE_ACTION")
  assert_eq(act1.title(), "Approve")
  assert_eq(act1.options().bits(), 4L)
  assert_true(act1.icon() is Some(_))

  let reply_act = @UserNotifications.UNTextInputNotificationAction::action_with_identifier_title_options_text_input_button_title_text_input_placeholder(
      @Foundation.NSString::of("REPLY_ACTION"),
      @Foundation.NSString::of("Reply"),
      @Objc2Runtime.Bitflags::new(0L),
      @Foundation.NSString::of("Send"),
      @Foundation.NSString::of("Type your message..."),
    )
  assert_eq(
    reply_act.text_input_button_title(),
    "Send",
  )
  assert_eq(
    reply_act.text_input_placeholder(),
    "Type your message...",
  )

  let cat = @UserNotifications.UNNotificationCategory::category_with_identifier_actions(
      @Foundation.NSString::of("MESSAGE_CATEGORY"),
      @Foundation.NSArrayOf::from_array([act1, reply_act.as_unnotificationaction()]),
      intent_identifiers=@Foundation.NSArrayOf::from_array([@Foundation.NSString::of("INSendMessageIntent")]),
      hidden_previews_body_placeholder=@Foundation.NSString::of("New Message"),
      options=@Objc2Runtime.Bitflags::new(1L),
    )
  assert_eq(cat.identifier(), "MESSAGE_CATEGORY")
  assert_eq(cat.actions().count(), 2UL)
  assert_eq(cat.intent_identifiers().count(), 1UL)
  assert_eq(
    cat.hidden_previews_body_placeholder(),
    "New Message",
  )
  assert_eq(cat.options().bits(), 1L)
}

///|
test "UNTimeIntervalNotificationTrigger, UNCalendarNotificationTrigger, UNNotificationRequest, and attachment error" {
  let trig = @UserNotifications.UNTimeIntervalNotificationTrigger::trigger_with_time_interval(
      120.0,
      repeats=false,
    )
  assert_eq(trig.time_interval(), 120.0)
  assert_false(trig.as_unnotificationtrigger().repeats())
  let next_date = need(trig.next_trigger_date(), "next_trigger_date")
  assert_true(next_date.time_interval_since_now() > 0.0)

  let comps = @Foundation.NSDateComponents::new()
  comps.set_hour(9L)
  comps.set_minute(30L)
  let cal_trig = @UserNotifications.UNCalendarNotificationTrigger::trigger_with_date_matching_components(
      comps,
      repeats=true,
    )
  assert_true(cal_trig.as_unnotificationtrigger().repeats())
  let got_comps = cal_trig.date_components()
  assert_eq(got_comps.hour(), 9L)
  assert_eq(got_comps.minute(), 30L)

  let content = @UserNotifications.UNMutableNotificationContent::new()
  content.set_title("Reminder")
  let req = @UserNotifications.UNNotificationRequest::request_with_identifier(
      @Foundation.NSString::of("req-001"),
      content=content.as_unnotificationcontent(),
      trigger=trig.as_unnotificationtrigger(),
    )
  assert_eq(req.identifier(), "req-001")
  assert_eq(
    req.content().title(),
    "Reminder",
  )
  assert_true(req.trigger() is Some(_))

  // Invalid attachment URL raises Failed(NSError)
  let bad_url = @Foundation.NSURL::file_url_with_path(
      @Foundation.NSString::of("/nonexistent/objc2_missing_attachment.xyz"),
    )
  let empty_opts = @Foundation.NSDictionary::dictionary()
  try
    @UserNotifications.UNNotificationAttachment::attachment_with_identifier(
      @Foundation.NSString::of("att-1"),
      url=bad_url,
      options=empty_opts,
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
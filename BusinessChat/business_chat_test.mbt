///|
/// Black-box BusinessChat. No objc2 `src/tests` (lib.rs only). Offline:
/// `BCChatAction` class, the `BCParameterName*` keys, the button style
/// enum, and constructing a `BCChatButton` (an `NSControl`) on the main
/// thread. `openTranscript:intentParameters:` launches Messages and is not
/// called.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "BCChatAction new" {
  let action = need(@BusinessChat.BCChatAction::new(), "BCChatAction")
  assert_true(
    action
    .as_nsobject()
    .is_kind_of_class(@BusinessChat.BCChatAction::class()),
  )
  assert_true(
    @BusinessChat.BCChatAction::static_class() is Some(_),
  )
}

///|
test "BCParameterName runtime keys and BCChatButtonStyle values" {
  assert_eq(need(@BusinessChat.bc_parameter_name_intent(), "intent").to_str(), "biz-intent-id")
  assert_eq(need(@BusinessChat.bc_parameter_name_group(), "group").to_str(), "biz-group-id")
  assert_eq(need(@BusinessChat.bc_parameter_name_body(), "body").to_str(), "body")
  assert_eq(@BusinessChat.BCChatButtonStyleLight, 0L)
  assert_eq(@BusinessChat.BCChatButtonStyleDark, 1L)
  // The keys build the intent-parameters dictionary for openTranscript.
  let params = @Foundation.NSDictionary::of_pairs([
    (need(@BusinessChat.bc_parameter_name_intent(), "k1"), @Foundation.NSString::of("order")),
    (need(@BusinessChat.bc_parameter_name_group(), "k2"), @Foundation.NSString::of("support")),
  ])
  assert_eq(params.count(), 2UL)
}

///|
test "BCChatButton initWithStyle: (an enabled NSControl on macOS)" {
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  let light = need(
    need(@BusinessChat.BCChatButton::alloc_on_main(mtm), "alloc").init_with_style(
      @BusinessChat.BCChatButtonStyleLight,
    ),
    "initWithStyle: light",
  )
  let dark = need(
    need(@BusinessChat.BCChatButton::alloc_on_main(mtm), "alloc").init_with_style(
      @BusinessChat.BCChatButtonStyleDark,
    ),
    "initWithStyle: dark",
  )
  assert_true(
    @Foundation.NSObject::from_object(dark.as_object()).is_kind_of_class(
      @BusinessChat.BCChatButton::class(),
    ),
  )
  assert_true(light.as_object() != dark.as_object())
  // On iOS the superclass is UIControl, but the union binding only knows
  // the macOS NSControl upcast (translator hole), so stop here off macOS.
  guard @AppKit.NSControl::static_class() is Some(_) else { return }
  let control = dark.as_nscontrol()
  assert_true(
    control.as_nsobject().is_kind_of_class(@AppKit.NSControl::class()),
  )
  assert_true(control.is_enabled())
  control.set_enabled(false)
  assert_false(control.is_enabled())
}
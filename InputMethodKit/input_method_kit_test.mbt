///|
/// Black-box InputMethodKit. No objc2 `src/tests` (thin `lib.rs`).
/// An `IMKServer` registered under a private connection name, an
/// `IMKCandidates` panel bound to it (panel type, selection keys,
/// attributes, auto-dismiss round-trips; never shown), and the IMK
/// Info.plist key / panel constants.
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
fn make_server(name : String) -> @InputMethodKit.IMKServer {
  let raw = need(
    need(@InputMethodKit.IMKServer::alloc(), "alloc").init_with_name(
      ns(name),
      bundle_identifier=ns("com.example.objc2.imk"),
    ),
    "initWithName:bundleIdentifier:",
  )
  need(@Objc2Runtime.cast(raw), "cast IMKServer")
}

///|
test "IMKCandidates class" {
  assert_true(@InputMethodKit.IMKCandidates::hash() != 0UL)
  assert_true(@InputMethodKit.IMKServer::hash() != 0UL)
  assert_true(
    @InputMethodKit.IMKInputController::is_subclass_of_class(
      @Foundation.NSObject::class_cls(),
    ),
  )
}

///|
test "IMKServer and IMKCandidates panel settings" {
  guard @Objc2Runtime.MainThreadMarker::obtain() is Some(_) else { return }
  let server = make_server("objc2_imk_test_Connection")
  assert_true(!server.palette_will_terminate())
  assert_true(!server.last_key_event_was_dead_key())
  let raw = need(
    need(@InputMethodKit.IMKCandidates::alloc(), "alloc").init_with_server(
      server,
      panel_type=@InputMethodKit.kIMKSingleColumnScrollingCandidatePanel.to_uint64(),
    ),
    "initWithServer:panelType:",
  )
  let cands : @InputMethodKit.IMKCandidates = need(
    @Objc2Runtime.cast(raw),
    "cast IMKCandidates",
  )
  assert_eq(
    cands.panel_type(),
    @InputMethodKit.kIMKSingleColumnScrollingCandidatePanel.to_uint64(),
  )
  cands.set_panel_type(@InputMethodKit.kIMKScrollingGridCandidatePanel.to_uint64())
  assert_eq(cands.panel_type(), @InputMethodKit.kIMKScrollingGridCandidatePanel.to_uint64())
  assert_true(!cands.is_visible())
  cands.set_dismisses_automatically(false)
  assert_true(!cands.dismisses_automatically())
  cands.set_dismisses_automatically(true)
  assert_true(cands.dismisses_automatically())
  let keys = @Foundation.NSArray::of([
    need(@Foundation.NSNumber::new_i64(18L), "1"),
    need(@Foundation.NSNumber::new_i64(19L), "2"),
    need(@Foundation.NSNumber::new_i64(20L), "3"),
  ])
  cands.set_selection_keys(keys)
  assert_eq(need(cands.selection_keys(), "selectionKeys").count(), 3UL)
  let opacity = need(
    @InputMethodKit.imk_candidates_opacity_attribute_name(),
    "IMKCandidatesOpacityAttributeName",
  )
  cands.set_attributes(
    @Foundation.NSDictionary::of_pairs([
      (opacity, need(@Foundation.NSNumber::new_f64(0.5), "0.5")),
    ]),
  )
  let attrs = need(cands.attributes(), "attributes")
  let o : @Foundation.NSNumber = need(
    @Objc2Runtime.cast(need(attrs.get(opacity.as_nsobject()), "opacity")),
    "cast opacity",
  )
  assert_eq(o.as_f64(), 0.5)
}

///|
test "InputMethodKit constants" {
  assert_eq(@InputMethodKit.kIMKSingleRowSteppingCandidatePanel, 3U)
  assert_eq(@InputMethodKit.kIMKSubList, 2U)
  assert_eq(@InputMethodKit.kIMKLocateCandidatesRightHint, 4U)
  assert_eq(
    need(@InputMethodKit.imk_controller_class(), "IMKControllerClass").to_str(),
    "InputMethodServerControllerClass",
  )
  assert_eq(
    need(@InputMethodKit.imk_delegate_class(), "IMKDelegateClass").to_str(),
    "IMKKeyboardServiceDelegate",
  )
  assert_eq(
    need(@InputMethodKit.imk_mode_dictionary(), "IMKModeDictionary").to_str(),
    "InputMethodServerModeDictionary",
  )
}
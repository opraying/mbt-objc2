///|
/// Black-box GameKit. No objc2 `src/tests`. Offline value objects only:
/// `GKMatchRequest`, `GKAchievement`, `GKScore`, anonymous guest
/// `GKPlayer`, plus error / timeout constants. Never sets
/// `GKLocalPlayer.authenticateHandler` (Game Center sign-in UI) and never
/// reports / loads anything from the server.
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
test "GameKit constants" {
  assert_eq(@GameKit.GKErrorUnknown, 1L)
  assert_eq(@GameKit.GKErrorCancelled, 2L)
  assert_eq(@GameKit.GKErrorNotAuthenticated, 6L)
  assert_eq(@GameKit.GKMatchTypePeerToPeer, 0UL)
  assert_eq(@GameKit.GKMatchTypeHosted, 1UL)
  assert_eq(@GameKit.GKMatchTypeTurnBased, 2UL)
  assert_eq(@GameKit.GKLeaderboardTimeScopeAllTime, 2L)
  assert_eq(need(@GameKit.gk_error_domain(), "GKErrorDomain").to_str(), "GKErrorDomain")
  // GKTurnTimeoutDefault is one week; GKTurnTimeoutNone is 0.
  assert_eq(@GameKit.gk_turn_timeout_default(), 604800.0)
  assert_eq(@GameKit.gk_turn_timeout_none(), 0.0)
  assert_true(@GameKit.gk_exchange_timeout_default() > 0.0)
}

///|
test "GKMatchRequest properties round-trip" {
  let req = need(@GameKit.GKMatchRequest::new(), "GKMatchRequest")
  req.set_min_players(2UL)
  req.set_max_players(4UL)
  assert_eq(req.min_players(), 2UL)
  assert_eq(req.max_players(), 4UL)
  req.set_default_number_of_players(3UL)
  assert_eq(req.default_number_of_players(), 3UL)
  req.set_player_group(77UL)
  assert_eq(req.player_group(), 77UL)
  req.set_player_attributes(0xFF00)
  assert_eq(req.player_attributes(), 0xFF00)
  // inviteMessage is deprecated and ignored by the setter (nil natively too).
  req.set_restrict_to_automatch(true)
  assert_true(req.restrict_to_automatch())
  req.set_queue_name(Some(ns("com.example.queue")))
  assert_eq(need(req.queue_name(), "queueName").to_str(), "com.example.queue")
  let max_p2p = @GameKit.GKMatchRequest::max_players_allowed_for_match_of_type(
    @GameKit.GKMatchTypePeerToPeer,
  )
  let max_hosted = @GameKit.GKMatchRequest::max_players_allowed_for_match_of_type(
    @GameKit.GKMatchTypeHosted,
  )
  assert_true(max_p2p >= 2UL)
  assert_true(max_hosted >= max_p2p)
}

///|
test "GKAchievement progress round-trip" {
  let ach = need(
    need(@GameKit.GKAchievement::alloc(), "alloc").init_with_identifier(
      Some(ns("first_blood")),
    ),
    "initWithIdentifier:",
  )
  assert_eq(need(ach.identifier(), "identifier").to_str(), "first_blood")
  assert_eq(ach.percent_complete(), 0.0)
  assert_false(ach.is_completed())
  ach.set_percent_complete(42.5)
  assert_eq(ach.percent_complete(), 42.5)
  assert_false(ach.is_completed())
  ach.set_percent_complete(100.0)
  assert_true(ach.is_completed())
  ach.set_shows_completion_banner(true)
  assert_true(ach.shows_completion_banner())
  ach.set_identifier(Some(ns("second")))
  assert_eq(need(ach.identifier(), "identifier").to_str(), "second")
}

///|
test "GKScore value and context round-trip" {
  let score = need(
    need(@GameKit.GKScore::alloc(), "alloc").init_with_leaderboard_identifier(
      ns("high_scores"),
    ),
    "initWithLeaderboardIdentifier:",
  )
  assert_eq(need(score.leaderboard_identifier(), "leaderboardIdentifier").to_str(), "high_scores")
  score.set_value(123456L)
  assert_eq(score.value(), 123456L)
  score.set_context(0xDEADUL)
  assert_eq(score.context(), 0xDEADUL)
  score.set_should_set_default_leaderboard(true)
  assert_true(score.should_set_default_leaderboard())
  assert_true(score.date() is Some(_))
}

///|
test "GKPlayer anonymous guest player" {
  let guest = need(
    @GameKit.GKPlayer::anonymous_guest_player_with_identifier(ns("guest-1")),
    "anonymousGuestPlayerWithIdentifier:",
  )
  assert_eq(need(guest.guest_identifier(), "guestIdentifier").to_str(), "guest-1")
  let other = need(
    @GameKit.GKPlayer::anonymous_guest_player_with_identifier(ns("guest-2")),
    "guest-2",
  )
  assert_eq(need(other.guest_identifier(), "guestIdentifier").to_str(), "guest-2")
  // A guest is never a friend and has a non-empty display name.
  assert_false(guest.is_friend())
  assert_true(need(guest.display_name(), "displayName").length() > 0UL)
  // gamePlayerID is derived from the guest identifier.
  let id1 = need(guest.game_player_id(), "gamePlayerID").to_str()
  let id2 = need(other.game_player_id(), "gamePlayerID").to_str()
  assert_true(id1.length() > 0)
  assert_true(id1 != id2)
}
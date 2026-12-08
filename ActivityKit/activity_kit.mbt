///|
/// - **Overlay**: swift-bridge (activity_kit_bridge.swift)
///
/// Live Activities (ActivityKit) for MoonBit. ActivityKit is Swift-only and
/// iOS-only; elsewhere `support` is `Unsupported` and the calls raise
/// `CocoaError` (domain `objc2.ActivityKit`).
///
/// Every activity uses the `Objc2ActivityAttributes` Swift type: a `kind`
/// (which of your designs to draw), static `attributes` and a changing
/// content `state`, both string maps. The SwiftUI side lives in the app's
/// widget extension, which must compile `Objc2ActivityAttributes.swift` from
/// this package unchanged and draw `ActivityConfiguration(for:
/// Objc2ActivityAttributes.self)` by `context.attributes.kind`.
///
/// ```mbt nocheck
/// let a = LiveActivity::request("delivery", attributes={"order": "42"},
///   state={"eta": "10 min"})
/// a.update({"eta": "2 min"}, alert=("Almost there", "Your order is 2 min away"))
/// a.end(state={"eta": "delivered"}, dismissal=After(now + 600.0))
/// ```

///|
/// Whether this device can show Live Activities for the app.
#derive(Eq, Debug)
pub(all) enum Support {
  Enabled
  /// The user turned Live Activities off for this app.
  Disabled
  /// Not iOS: no ActivityKit.
  Unsupported
}

///|
/// `ActivityState`.
#derive(Eq, Debug)
pub(all) enum ActivityState {
  Active
  Ended
  Dismissed
  Stale
  Pending
  OtherState
}

///|
fn activity_state_of(code : Int32) -> ActivityState {
  match code {
    0 => Active
    1 => Ended
    2 => Dismissed
    3 => Stale
    4 => Pending
    _ => OtherState
  }
}

///|
/// When an ended activity leaves the Lock Screen (`ActivityUIDismissalPolicy`).
#derive(Eq, Debug)
pub(all) enum Dismissal {
  /// The system default (up to four hours).
  Default
  Immediate
  /// At this time, seconds since 1970.
  After(Double)
}

///|
/// What `LiveActivity::observe` reports.
pub(all) enum ActivityEvent {
  StateChanged(ActivityState)
  ContentChanged(Map[String, String])
  /// A new APNs push token (hex) for updating this activity remotely.
  PushToken(String)
}

///|
/// A running Live Activity (`Activity<Objc2ActivityAttributes>`).
pub struct LiveActivity {
  priv obj : @Objc2Runtime.Object
}

///|
/// Stops a `LiveActivity::observe` / `observe_push_to_start` stream;
/// `cancel` or dropping the last reference stops it.
pub struct Observer {
  priv obj : @Objc2Runtime.Object
}

// ---- bridge externs (activity_kit_bridge.swift) ----

///|
extern "C" fn ak_enabled() -> Int32 = "objc2_ak_enabled"

///|
extern "C" fn ak_frequent_pushes_enabled() -> Bool = "objc2_ak_frequent_pushes_enabled"

///|
#borrow(kind, attributes, state, done)
extern "C" fn ak_request(
  kind : @Objc2Runtime.Object,
  attributes : @Objc2Runtime.Object,
  state : @Objc2Runtime.Object,
  stale : Double,
  relevance : Double,
  push : Bool,
  done : @Objc2Runtime.Block,
) -> Unit = "objc2_ak_request"

///|
extern "C" fn ak_activities() -> @Objc2Runtime.NullableObject = "objc2_ak_activities"

///|
#borrow(a)
extern "C" fn ak_activity_string(
  a : @Objc2Runtime.Object,
  field : Int32,
) -> @Objc2Runtime.NullableObject = "objc2_ak_activity_string"

///|
#borrow(a)
extern "C" fn ak_activity_state(a : @Objc2Runtime.Object) -> Int32 = "objc2_ak_activity_state"

///|
#borrow(a, state, alert_title, alert_body, done)
extern "C" fn ak_update(
  a : @Objc2Runtime.Object,
  state : @Objc2Runtime.Object,
  stale : Double,
  relevance : Double,
  alert_title : @Objc2Runtime.Object,
  alert_body : @Objc2Runtime.Object,
  done : @Objc2Runtime.Block,
) -> Unit = "objc2_ak_update"

///|
#borrow(a, state, done)
extern "C" fn ak_end(
  a : @Objc2Runtime.Object,
  state : @Objc2Runtime.Object,
  dismissal : Int32,
  at : Double,
  done : @Objc2Runtime.Block,
) -> Unit = "objc2_ak_end"

///|
#borrow(a, callback)
extern "C" fn ak_observe(
  a : @Objc2Runtime.Object,
  callback : @Objc2Runtime.Block,
) -> @Objc2Runtime.NullableObject = "objc2_ak_observe"

///|
#borrow(callback)
extern "C" fn ak_observe_push_to_start(
  callback : @Objc2Runtime.Block,
) -> @Objc2Runtime.NullableObject = "objc2_ak_observe_push_to_start"

///|
#borrow(o)
extern "C" fn ak_observer_cancel(o : @Objc2Runtime.Object) -> Unit = "objc2_ak_observer_cancel"

// ---- helpers ----

///|
fn map_json(m : Map[String, String]) -> @Objc2Runtime.Object {
  let fields : Map[String, Json] = Map([])
  for k, v in m {
    fields[k] = Json::string(v)
  }
  @Objc2Runtime.nsstring_from_string(Json::object(fields).stringify())
}

///|
fn map_of_json(s : String) -> Map[String, String] {
  let out : Map[String, String] = Map([])
  let json = @json.parse(s) catch { _ => return out }
  if json is Object(fields) {
    for k, v in fields {
      if v is String(s) {
        out[k] = s
      }
    }
  }
  out
}

///|
fn string_of(o : @Objc2Runtime.NullableObject) -> String? {
  @Objc2Runtime.adopt_object(o).map(@Objc2Runtime.nsstring_to_string)
}

///|
fn nan_or(t : Double?) -> Double {
  match t {
    Some(t) => t
    None => @double.not_a_number
  }
}

///|
fn observer_of(o : @Objc2Runtime.NullableObject) -> Observer {
  match @Objc2Runtime.adopt_object(o) {
    Some(obj) => { obj, }
    None => abort("ActivityKit bridge returned no observer")
  }
}

///|
fn event_block(f : (String, String) -> Unit) -> @Objc2Runtime.Block {
  match
    @Objc2Runtime.block_id_id(fn(event, value) {
      match (event, value) {
        (Some(e), Some(v)) =>
          f(
            @Objc2Runtime.nsstring_to_string(e),
            @Objc2Runtime.nsstring_to_string(v),
          )
        _ => ()
      }
    }) {
    Some(b) => b
    None => abort("ActivityKit: could not create callback block")
  }
}

// ---- API ----

///|
/// Whether Live Activities can be shown (`ActivityAuthorizationInfo`).
pub fn support() -> Support {
  match ak_enabled() {
    1 => Enabled
    0 => Disabled
    _ => Unsupported
  }
}

///|
/// Whether the user allows frequent push updates for this app.
pub fn frequent_pushes_enabled() -> Bool {
  ak_frequent_pushes_enabled()
}

///|
/// Start a Live Activity. `stale_at` (seconds since 1970) marks the content
/// out of date; `relevance` orders several activities; `push=true`
/// requests an APNs token (see `observe`). Raises ActivityKit's error
/// (disabled, too many activities, …).
pub async fn LiveActivity::request(
  kind : String,
  attributes~ : Map[String, String] = {},
  state~ : Map[String, String] = {},
  stale_at? : Double,
  relevance~ : Double = 0.0,
  push~ : Bool = false,
) -> LiveActivity raise @Objc2Runtime.CocoaError {
  let box = @Objc2Runtime.AsyncBox::new()
  ak_request(
    @Objc2Runtime.nsstring_from_string(kind),
    map_json(attributes),
    map_json(state),
    nan_or(stale_at),
    relevance,
    push,
    box.block_id_error(),
  )
  match box.wait_id_error() {
    Some(obj) => { obj, }
    // The bridge completes with an activity or an error, never neither.
    None => abort("ActivityKit bridge: no activity and no error")
  }
}

///|
/// This app's running activities (also those started by push).
pub fn LiveActivity::all() -> Array[LiveActivity] {
  match @Objc2Runtime.adopt_object(ak_activities()) {
    None => []
    Some(a) =>
      Array::makei(@Foundation.nsarray_len(a).to_int(), i => {
        obj: @Foundation.nsarray_at(a, i.to_int64()),
      })
  }
}

///|
pub fn LiveActivity::id(self : LiveActivity) -> String {
  string_of(ak_activity_string(self.obj, 0)).unwrap_or("")
}

///|
pub fn LiveActivity::kind(self : LiveActivity) -> String {
  string_of(ak_activity_string(self.obj, 1)).unwrap_or("")
}

///|
pub fn LiveActivity::attributes(self : LiveActivity) -> Map[String, String] {
  map_of_json(string_of(ak_activity_string(self.obj, 2)).unwrap_or("{}"))
}

///|
/// The current content state.
pub fn LiveActivity::state(self : LiveActivity) -> Map[String, String] {
  map_of_json(string_of(ak_activity_string(self.obj, 3)).unwrap_or("{}"))
}

///|
/// The APNs push token (hex), once the system issued one.
pub fn LiveActivity::push_token(self : LiveActivity) -> String? {
  string_of(ak_activity_string(self.obj, 4))
}

///|
pub fn LiveActivity::activity_state(self : LiveActivity) -> ActivityState {
  activity_state_of(ak_activity_state(self.obj))
}

///|
/// Replace the content state. `alert=(title, body)` also lights up the
/// screen / Dynamic Island with an alert.
pub async fn LiveActivity::update(
  self : LiveActivity,
  state : Map[String, String],
  stale_at? : Double,
  relevance~ : Double = 0.0,
  alert? : (String, String),
) -> Unit raise @Objc2Runtime.CocoaError {
  let (title, body) = match alert {
    Some((t, b)) =>
      (
        @Objc2Runtime.nsstring_from_string(t),
        @Objc2Runtime.nsstring_from_string(b),
      )
    None =>
      (@Objc2Runtime.object_or_none(None), @Objc2Runtime.object_or_none(None))
  }
  let box = @Objc2Runtime.AsyncBox::new()
  ak_update(
    self.obj,
    map_json(state),
    nan_or(stale_at),
    relevance,
    title,
    body,
    box.block_id_error(),
  )
  ignore(box.wait_id_error())
}

///|
/// End the activity, optionally with a final `state`.
pub async fn LiveActivity::end(
  self : LiveActivity,
  state? : Map[String, String],
  dismissal~ : Dismissal = Default,
) -> Unit raise @Objc2Runtime.CocoaError {
  let (code, at) = match dismissal {
    Default => (0, 0.0)
    Immediate => (1, 0.0)
    After(t) => (2, t)
  }
  let box = @Objc2Runtime.AsyncBox::new()
  ak_end(
    self.obj,
    @Objc2Runtime.object_or_none(state.map(map_json)),
    code,
    at,
    box.block_id_error(),
  )
  ignore(box.wait_id_error())
}

///|
/// Follow state changes, content changes and push-token rotations;
/// `on_event` runs on the main thread. Keep the observer alive.
pub fn LiveActivity::observe(
  self : LiveActivity,
  on_event : (ActivityEvent) -> Unit,
) -> Observer {
  let cb = event_block(fn(event, value) {
    match event {
      "state" =>
        on_event(
          StateChanged(
            activity_state_of(
              match value {
                "0" => 0
                "1" => 1
                "2" => 2
                "3" => 3
                "4" => 4
                _ => 5
              },
            ),
          ),
        )
      "content" => on_event(ContentChanged(map_of_json(value)))
      "push_token" => on_event(PushToken(value))
      _ => ()
    }
  })
  observer_of(ak_observe(self.obj, cb))
}

///|
/// Push-to-start tokens (iOS 17.2+): let your server start activities. The
/// hex token arrives on the main thread whenever it changes.
pub fn observe_push_to_start(on_token : (String) -> Unit) -> Observer {
  observer_of(ak_observe_push_to_start(event_block(fn(_e, v) { on_token(v) })))
}

///|
pub fn Observer::cancel(self : Observer) -> Unit {
  ak_observer_cancel(self.obj)
}

///|
/// Black-box Carbon. No objc2 `src/tests`. Carbon Event Manager
/// (`CreateEvent` / `CopyEvent` / `CopyEventAs` class+kind, event time,
/// retain counts, posting to and removing from the current event queue),
/// Appearance `GetThemeMetric` through a `SInt32 *` out-param, and Text
/// Input Sources (`TISCopyCurrentKeyboardInputSource` + a CFString property).
/// EventRef uses ReleaseEvent, not CFRelease. No `/* skip */` in the emit.
/// `SetEventParameter` / `GetEventParameter` data buffers are `void *`
/// typed `CFType`, so a parameter round-trip is not expressible yet.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn new_event(
  class_ : UInt32,
  kind : UInt32,
  when : Double,
) -> @Carbon.Event raise {
  need(
    @Carbon.adopt_event(
      @Carbon.create_event(
        @CoreFoundation.cf_null(),
        class_,
        kind,
        when,
        @Carbon.kEventAttributeUserEvent,
      ),
    ),
    "CreateEvent",
  )
}

///|
test "CreateEvent copy class kind" {
  // kEventClassMouse = 'mous', kEventMouseDown = 1
  assert_eq(@Carbon.kEventClassMouse, 1836021107U)
  assert_eq(@Carbon.kEventMouseDown, 1U)
  let ev = new_event(@Carbon.kEventClassMouse, @Carbon.kEventMouseDown, 0.0)
  assert_eq(@Carbon.get_event_class(ev), 1836021107)
  assert_eq(@Carbon.get_event_kind(ev), 1)
  let copy = need(@Carbon.adopt_event(@Carbon.copy_event(ev)), "CopyEvent")
  assert_eq(@Carbon.get_event_class(copy), 1836021107)
  assert_eq(@Carbon.get_event_kind(copy), 1)
  @Carbon.release_event(copy)
  @Carbon.release_event(ev)
}

///|
test "CopyEventAs, event time, and retain count" {
  let ev = new_event(@Carbon.kEventClassMouse, @Carbon.kEventMouseDown, 12.5)
  assert_eq(@Carbon.get_event_time(ev), 12.5)
  @Carbon.set_event_time(ev, 99.25)
  assert_eq(@Carbon.get_event_time(ev), 99.25)

  // kEventClassKeyboard = 'keyb', kEventRawKeyDown = 1
  let as_key = need(
    @Carbon.adopt_event(
      @Carbon.copy_event_as(
        @CoreFoundation.cf_null(),
        ev,
        @Carbon.kEventClassKeyboard,
        @Carbon.kEventRawKeyDown,
      ),
    ),
    "CopyEventAs",
  )
  assert_eq(@Carbon.get_event_class(as_key), 1801812322)
  assert_eq(@Carbon.get_event_kind(as_key), 1)
  assert_eq(@Carbon.get_event_time(as_key), 99.25)

  assert_eq(@Carbon.get_event_retain_count(ev), 1UL)
  let again = @Carbon.retain_event(ev)
  assert_eq(@Carbon.get_event_retain_count(ev), 2UL)
  @Carbon.release_event(again)
  assert_eq(@Carbon.get_event_retain_count(ev), 1UL)

  @Carbon.release_event(as_key)
  @Carbon.release_event(ev)
}

///|
test "PostEventToQueue, IsEventInQueue, RemoveEventFromQueue" {
  let queue = need(
    @Carbon.adopt_eventqueue(@Carbon.get_current_event_queue()),
    "GetCurrentEventQueue",
  )
  let ev = new_event(@Carbon.kEventClassMouse, @Carbon.kEventMouseDown, 0.0)
  assert_false(@Carbon.is_event_in_queue(queue, ev))
  let before = @Carbon.get_num_events_in_queue(queue)
  @Carbon.post_event_to_queue(
    queue,
    ev,
    @Carbon.kEventPriorityStandard.reinterpret_as_int(),
  )
  assert_true(@Carbon.is_event_in_queue(queue, ev))
  assert_eq(@Carbon.get_num_events_in_queue(queue), before + 1UL)
  @Carbon.remove_event_from_queue(queue, ev)
  assert_false(@Carbon.is_event_in_queue(queue, ev))
  assert_eq(@Carbon.get_num_events_in_queue(queue), before)
  // A failing status raises StatusError carrying the OSStatus.
  let code = try {
    @Carbon.remove_event_from_queue(queue, ev)
    0
  } catch {
    @Objc2Runtime.StatusError(_, c) => c
    _ => -1
  }
  assert_eq(code, @Carbon.eventNotInQueueErr)
  @Carbon.release_event(ev)
}

///|
test "GetThemeMetric writes SInt32 out-param" {
  let metric = @Carbon.get_theme_metric(@Carbon.kThemeMetricCheckBoxWidth)
  assert_true(metric > 0 && metric < 64)
}

///|
test "TISCopyCurrentKeyboardInputSource input source id" {
  let src = need(
    @Carbon.tis_copy_current_keyboard_input_source(),
    "TISCopyCurrentKeyboardInputSource",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(src.as_cftype()),
    @Carbon.tis_input_source_get_type_id(),
  )
  let key = need(
    @Carbon.k_tis_property_input_source_id(),
    "kTISPropertyInputSourceID",
  )
  // Get rule: the property is owned by the input source.
  let id = need(
    @CoreFoundation.adopt_cftype(
      @Objc2Runtime.cftype_from_ptr(
        @Carbon.tis_get_input_source_property(src.raw(), key),
      ),
    ),
    "TISGetInputSourceProperty",
  )
  let s = @Objc2Runtime.cfstring_to_string(id)
  assert_true(s.length() > 0)
  assert_true(s.contains("."))
  src.release()
}

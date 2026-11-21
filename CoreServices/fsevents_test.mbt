///|
test "FSEventWatcher reports a file created in a watched directory" {
  if !fsevents_available() {
    println("skip: FSEvents is macOS-only")
    return
  }
  let fm = @Foundation.NSFileManager::default_manager().unwrap()
  let tmp = match @Foundation.ns_temporary_directory() {
    Some(s) => s.to_str()
    None => "/tmp"
  }
  let dir = tmp +
    "/objc2-fsevents-\{@Foundation.NSProcessInfo::process_info().unwrap().process_identifier()}"
  try
    fm.create_directory_at_path_with_intermediate_directories_attributes_error(
      @Foundation.NSString::of(dir),
      true,
      None,
    )
    |> ignore
  catch {
    e => abort("mkdir \{dir}: \{e}")
  }
  assert_true(
    @CoreServices.FSEventWatcher::new(
      [],
      0.05,
      0U,
      @Dispatch.DispatchQueue::global(),
      fn(_) { () },
    )
    is None,
  )
  let events : Array[@CoreServices.FSEvent] = []
  let on_main = Ref(true)
  let watcher = @CoreServices.FSEventWatcher::new(
    [dir],
    0.05,
    @CoreServices.kFSEventStreamCreateFlagFileEvents |
    @CoreServices.kFSEventStreamCreateFlagNoDefer,
    @Dispatch.DispatchQueue::serial("com.objc2.fsevents.test"),
    fn(batch) {
      on_main.val = @Objc2Runtime.is_main_thread()
      for e in batch {
        events.push(e)
      }
    },
  ).unwrap()
  assert_true(watcher.is_valid())
  assert_false(watcher.is_started())
  assert_true(watcher.start())
  assert_true(watcher.is_started())
  let file = dir + "/fsevents-new-file.txt"
  let seen = fn() {
    events.iter().any(fn(e) { e.path.has_suffix("/fsevents-new-file.txt") })
  }
  @Objc2Runtime.run_async(() => {
    // FSEvents can miss changes made in the first instant after start.
    @Objc2Runtime.sleep_ms(200)
    try
      @Foundation.NSString::of("hello fsevents").write_to_file_atomically_encoding_error(
        @Foundation.NSString::of(file),
        false,
        @Foundation.NSUTF8StringEncoding,
      )
      |> ignore
    catch {
      e => abort("write \{file}: \{e}")
    }
    let mut spins = 0
    while !seen() && spins < 1000 {
      @Objc2Runtime.pump_main_run_loop_ms(5)
      spins = spins + 1
    }
  })
  watcher.flush_sync()
  let hit = events.iter().find_first(fn(e) {
    e.path.has_suffix("/fsevents-new-file.txt")
  })
  assert_true(hit is Some(_))
  let e = hit.unwrap()
  assert_true(e.has(@CoreServices.kFSEventStreamEventFlagItemIsFile))
  assert_true(
    e.has(@CoreServices.kFSEventStreamEventFlagItemCreated) ||
    e.has(@CoreServices.kFSEventStreamEventFlagItemModified),
  )
  assert_true(e.id > 0UL)
  assert_false(on_main.val)
  assert_true(watcher.latest_event_id() >= e.id)
  watcher.stop()
  assert_false(watcher.is_started())
  watcher.invalidate()
  watcher.invalidate() // idempotent
  assert_false(watcher.is_valid())
  assert_false(watcher.start())
  try fm.remove_item_at_path_error(@Foundation.NSString::of(dir)) |> ignore catch {
    _ => ()
  }
}
///|
/// FSEvents exists only on macOS; elsewhere `FSEventWatcher::new` is `None`.
fn fsevents_available() -> Bool {
  @CoreServices.FSEventWatcher::new(
    ["/tmp"],
    1.0,
    0U,
    @Dispatch.DispatchQueue::global(),
    fn(_) { () },
  )
  is Some(_)
}

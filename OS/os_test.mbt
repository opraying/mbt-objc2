///|
test "unified logging and signposts do not crash" {
  let log = @OS.Logger::new("dev.opraying.objc2.test", "os")
  log.info("hello from MoonBit")
  log.log(Debug, "debug line")
  let id = log.signpost_id()
  log.interval_begin(id, "work")
  log.event(id, "midpoint")
  log.interval_end(id, "work")
  @OS.Logger::default().error("default log error line")
}

///|
test "os_unfair_lock" {
  let l = @OS.UnfairLock::new()
  inspect(l.try_lock(), content="true")
  inspect(l.try_lock(), content="false")
  l.unlock()
  inspect(l.locked(fn() { 42 }), content="42")
}

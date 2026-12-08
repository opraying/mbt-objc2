///|
/// - **Overlay**: higher-order
///
/// Ergonomic unified logging, signposts and `os_unfair_lock` over the
/// generated `usr/include/os` bindings. `os_log` / `os_signpost_*` are C
/// macros (literal format, `__dso_handle`), so messages go through fixed
/// `%{public}s` wrappers in `os_helpers.c`; signpost intervals are named
/// `mbt` and carry the message.

///|
/// `os_log_type_t`.
#derive(Eq, Debug)
pub(all) enum LogLevel {
  Default
  Info
  Debug
  Error
  Fault
}

///|
fn LogLevel::raw(self : LogLevel) -> Int32 {
  match self {
    Default => 0x00
    Info => 0x01
    Debug => 0x02
    Error => 0x10
    Fault => 0x11
  }
}

///|
/// A unified-logging handle (`os_log_t`). `Logger::default()` is
/// `OS_LOG_DEFAULT`; `Logger::new` wraps `os_log_create` (cached by the
/// system per subsystem/category, never freed).
pub struct Logger {
  priv raw : @Objc2Runtime.Ptr
}

///|
extern "C" fn objc2_os_log_default() -> @Objc2Runtime.Ptr = "objc2_os_log_default"

///|
#borrow(msg)
extern "C" fn objc2_os_log_message(
  log : @Objc2Runtime.Ptr,
  level : Int32,
  msg : Bytes,
) = "objc2_os_log_message"

///|
#borrow(msg)
extern "C" fn objc2_os_signpost(
  log : @Objc2Runtime.Ptr,
  kind : Int32,
  id : UInt64,
  msg : Bytes,
) = "objc2_os_signpost"

///|
#borrow(subsystem, category)
extern "C" fn objc2_os_log_create_raw(
  subsystem : Bytes,
  category : Bytes,
) -> @Objc2Runtime.Ptr = "os_log_create"

///|
extern "C" fn objc2_os_signpost_id_generate(log : @Objc2Runtime.Ptr) -> UInt64 = "os_signpost_id_generate"

///|
/// `OS_LOG_DEFAULT`.
pub fn Logger::default() -> Logger {
  { raw: objc2_os_log_default(), }
}

///|
/// `os_log_create(subsystem, category)`, e.g.
/// `Logger::new("com.example.app", "network")`.
pub fn Logger::new(subsystem : String, category : String) -> Logger {
  {
    raw: objc2_os_log_create_raw(
      @Objc2Runtime.cstring(subsystem),
      @Objc2Runtime.cstring(category),
    ),
  }
}

///|
/// Log `message` at `level` (`os_log_with_type`, shown as public).
pub fn Logger::log(self : Logger, level : LogLevel, message : String) -> Unit {
  objc2_os_log_message(self.raw, level.raw(), @Objc2Runtime.cstring(message))
}

///|
/// `Logger::log(Info, …)`.
pub fn Logger::info(self : Logger, message : String) -> Unit {
  self.log(Info, message)
}

///|
/// `Logger::log(Error, …)`.
pub fn Logger::error(self : Logger, message : String) -> Unit {
  self.log(Error, message)
}

///|
/// A fresh signpost id for this log (`os_signpost_id_generate`).
pub fn Logger::signpost_id(self : Logger) -> UInt64 {
  objc2_os_signpost_id_generate(self.raw)
}

///|
/// Begin an Instruments interval (`os_signpost_interval_begin`).
pub fn Logger::interval_begin(
  self : Logger,
  id : UInt64,
  message : String,
) -> Unit {
  objc2_os_signpost(self.raw, 0, id, @Objc2Runtime.cstring(message))
}

///|
/// End the interval begun with the same `id`.
pub fn Logger::interval_end(
  self : Logger,
  id : UInt64,
  message : String,
) -> Unit {
  objc2_os_signpost(self.raw, 1, id, @Objc2Runtime.cstring(message))
}

///|
/// A point-in-time signpost (`os_signpost_event_emit`).
pub fn Logger::event(self : Logger, id : UInt64, message : String) -> Unit {
  objc2_os_signpost(self.raw, 2, id, @Objc2Runtime.cstring(message))
}

///|
/// `os_unfair_lock`: a 32-bit word the lock functions take by address.
/// The `FixedArray` is the storage (MoonBit never moves it).
pub struct UnfairLock {
  priv word : FixedArray[UInt32]
}

///|
#borrow(word)
extern "C" fn objc2_unfair_lock(word : FixedArray[UInt32]) = "os_unfair_lock_lock"

///|
#borrow(word)
extern "C" fn objc2_unfair_unlock(word : FixedArray[UInt32]) = "os_unfair_lock_unlock"

///|
#borrow(word)
extern "C" fn objc2_unfair_trylock(word : FixedArray[UInt32]) -> Bool = "os_unfair_lock_trylock"

///|
/// `OS_UNFAIR_LOCK_INIT`.
pub fn UnfairLock::new() -> UnfairLock {
  { word: FixedArray::make(1, 0U), }
}

///|
/// `os_unfair_lock_lock`.
pub fn UnfairLock::lock(self : UnfairLock) -> Unit {
  objc2_unfair_lock(self.word)
}

///|
/// `os_unfair_lock_unlock` (must be called by the owning thread).
pub fn UnfairLock::unlock(self : UnfairLock) -> Unit {
  objc2_unfair_unlock(self.word)
}

///|
/// `os_unfair_lock_trylock`.
pub fn UnfairLock::try_lock(self : UnfairLock) -> Bool {
  objc2_unfair_trylock(self.word)
}

///|
/// Run `f` with the lock held.
pub fn[T] UnfairLock::locked(self : UnfairLock, f : () -> T) -> T {
  self.lock()
  let r = f()
  self.unlock()
  r
}

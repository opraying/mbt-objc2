///|
/// - **Overlay**: raii-async
///
/// Global system-wide keyboard hotkey registration (`RegisterEventHotKey` /
/// `UnregisterEventHotKey` dynamically resolved via HIToolbox/Carbon on macOS).

///|
/// Carbon `cmdKey` modifier bit (`1 << 8 = 256`).
pub const HOTKEY_MOD_CMD : UInt = 256U

///|
/// Carbon `shiftKey` modifier bit (`1 << 9 = 512`).
pub const HOTKEY_MOD_SHIFT : UInt = 512U

///|
/// Carbon `alphaLock` (Caps Lock) modifier bit (`1 << 10 = 1024`).
pub const HOTKEY_MOD_CAPS_LOCK : UInt = 1024U

///|
/// Carbon `optionKey` modifier bit (`1 << 11 = 2048`).
pub const HOTKEY_MOD_OPTION : UInt = 2048U

///|
/// Carbon `controlKey` modifier bit (`1 << 12 = 4096`).
pub const HOTKEY_MOD_CONTROL : UInt = 4096U

///|
/// Common macOS ANSI virtual keycodes (`kVK_*`).
pub const HOTKEY_KEY_A : UInt = 0x00U

///|
pub const HOTKEY_KEY_S : UInt = 0x01U

///|
pub const HOTKEY_KEY_D : UInt = 0x02U

///|
pub const HOTKEY_KEY_F : UInt = 0x03U

///|
pub const HOTKEY_KEY_H : UInt = 0x04U

///|
pub const HOTKEY_KEY_G : UInt = 0x05U

///|
pub const HOTKEY_KEY_Z : UInt = 0x06U

///|
pub const HOTKEY_KEY_X : UInt = 0x07U

///|
pub const HOTKEY_KEY_C : UInt = 0x08U

///|
pub const HOTKEY_KEY_V : UInt = 0x09U

///|
pub const HOTKEY_KEY_K : UInt = 0x28U

///|
pub const HOTKEY_KEY_P : UInt = 0x23U

///|
pub const HOTKEY_KEY_RETURN : UInt = 0x24U

///|
pub const HOTKEY_KEY_TAB : UInt = 0x30U

///|
pub const HOTKEY_KEY_SPACE : UInt = 0x31U

///|
pub const HOTKEY_KEY_DELETE : UInt = 0x33U

///|
pub const HOTKEY_KEY_ESCAPE : UInt = 0x35U

///|
pub const HOTKEY_KEY_F1 : UInt = 0x7AU

///|
pub const HOTKEY_KEY_F2 : UInt = 0x78U

///|
pub const HOTKEY_KEY_F3 : UInt = 0x63U

///|
pub const HOTKEY_KEY_F4 : UInt = 0x76U

///|
pub const HOTKEY_KEY_F5 : UInt = 0x60U

///|
pub const HOTKEY_KEY_F6 : UInt = 0x61U

///|
pub const HOTKEY_KEY_F7 : UInt = 0x62U

///|
pub const HOTKEY_KEY_F8 : UInt = 0x64U

///|
pub const HOTKEY_KEY_F9 : UInt = 0x65U

///|
pub const HOTKEY_KEY_F10 : UInt = 0x6DU

///|
pub const HOTKEY_KEY_F11 : UInt = 0x67U

///|
pub const HOTKEY_KEY_F12 : UInt = 0x6FU

///|
/// Build a Carbon hotkey modifier mask from individual modifier booleans.
pub fn hotkey_modifiers(
  cmd? : Bool = false,
  shift? : Bool = false,
  option? : Bool = false,
  control? : Bool = false,
) -> UInt {
  let mut mask = 0U
  if cmd {
    mask = mask | HOTKEY_MOD_CMD
  }
  if shift {
    mask = mask | HOTKEY_MOD_SHIFT
  }
  if option {
    mask = mask | HOTKEY_MOD_OPTION
  }
  if control {
    mask = mask | HOTKEY_MOD_CONTROL
  }
  mask
}

///|
priv type RawHotKeyHandle

///|
priv struct HotKeyBox {
  on_press : () -> Unit
}

///|
#borrow(h)
extern "C" fn objc2_appkit_hotkey_is_null(h : NullableObject) -> Bool = "objc2_is_null"

///|
#borrow(h)
extern "C" fn objc2_assume_hotkey(h : NullableObject) -> RawHotKeyHandle = "objc2_assume_object"

///|
#borrow(box)
extern "C" fn objc2_appkit_hotkey_register(
  keycode : UInt,
  modifiers : UInt,
  box : HotKeyBox,
  invoke : FuncRef[(HotKeyBox, UInt) -> Unit],
) -> NullableObject = "objc2_appkit_hotkey_register"

///|
#borrow(handle)
extern "C" fn objc2_appkit_hotkey_id(handle : RawHotKeyHandle) -> UInt = "objc2_appkit_hotkey_id"

///|
#borrow(handle)
extern "C" fn objc2_appkit_hotkey_is_active(handle : RawHotKeyHandle) -> Bool = "objc2_appkit_hotkey_is_active"

///|
#borrow(handle)
extern "C" fn objc2_appkit_hotkey_unregister(handle : RawHotKeyHandle) -> Unit = "objc2_appkit_hotkey_unregister"

///|
/// Registered system-wide macOS hotkey handle (`RegisterEventHotKey`).
/// Automatically unregisters on GC finalization or when `unregister()` is
/// called.
pub struct GlobalHotKey {
  priv handle : RawHotKeyHandle
  priv keycode_ : UInt
  priv modifiers_ : UInt
}

///|
/// Register a system-wide global hotkey for `(keycode, modifiers)` invoking
/// `on_press` whenever pressed. Returns `None` if registration fails or on
/// non-macOS platforms.
pub fn GlobalHotKey::register(
  keycode : UInt,
  modifiers : UInt,
  on_press : () -> Unit,
) -> GlobalHotKey? {
  let box : HotKeyBox = { on_press, }
  let raw = objc2_appkit_hotkey_register(keycode, modifiers, box, fn(b, _id) {
    (b.on_press)()
  })
  if objc2_appkit_hotkey_is_null(raw) {
    None
  } else {
    Some({
      handle: objc2_assume_hotkey(raw),
      keycode_: keycode,
      modifiers_: modifiers,
    })
  }
}

///|
/// Unique non-zero hotkey ID assigned by `GlobalHotKey::register` (0 if
/// unregistered).
pub fn GlobalHotKey::id(self : GlobalHotKey) -> UInt {
  objc2_appkit_hotkey_id(self.handle)
}

///|
/// Virtual keycode passed at registration.
pub fn GlobalHotKey::keycode(self : GlobalHotKey) -> UInt {
  self.keycode_
}

///|
/// Carbon modifier mask passed at registration.
pub fn GlobalHotKey::modifiers(self : GlobalHotKey) -> UInt {
  self.modifiers_
}

///|
/// `true` while the hotkey remains registered and active.
pub fn GlobalHotKey::is_active(self : GlobalHotKey) -> Bool {
  objc2_appkit_hotkey_is_active(self.handle)
}

///|
/// Unregister this hotkey (`UnregisterEventHotKey`) and release its callback
/// closure. Idempotent.
pub fn GlobalHotKey::unregister(self : GlobalHotKey) -> Unit {
  objc2_appkit_hotkey_unregister(self.handle)
}

///|
/// Wrap `self` as a `@Objc2Runtime.Subscription` whose `cancel()` calls
/// `unregister()`.
pub fn GlobalHotKey::as_subscription(
  self : GlobalHotKey,
) -> @Objc2Runtime.Subscription {
  @Objc2Runtime.Subscription::with_active(
    fn() { self.unregister() },
    fn() { self.is_active() },
  )
}

///|
/// Register a global hotkey and return its lifecycle `Subscription`, or `None`
/// if registration failed.
pub fn register_global_hotkey(
  keycode : UInt,
  modifiers : UInt,
  on_press : () -> Unit,
) -> @Objc2Runtime.Subscription? {
  GlobalHotKey::register(keycode, modifiers, on_press).map(fn(hk) {
    hk.as_subscription()
  })
}

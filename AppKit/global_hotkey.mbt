///|
/// - **Overlay**: raii-async
///
/// Global system-wide keyboard hotkey registration (`RegisterEventHotKey` /
/// `UnregisterEventHotKey` dynamically resolved via HIToolbox/Carbon on macOS).

///|
/// Carbon `cmdKey` modifier bit (`1 << 8 = 256`).
pub const HOTKEY_MOD_CMD : UInt32 = 256U

///|
/// Carbon `shiftKey` modifier bit (`1 << 9 = 512`).
pub const HOTKEY_MOD_SHIFT : UInt32 = 512U

///|
/// Carbon `alphaLock` (Caps Lock) modifier bit (`1 << 10 = 1024`).
pub const HOTKEY_MOD_CAPS_LOCK : UInt32 = 1024U

///|
/// Carbon `optionKey` modifier bit (`1 << 11 = 2048`).
pub const HOTKEY_MOD_OPTION : UInt32 = 2048U

///|
/// Carbon `controlKey` modifier bit (`1 << 12 = 4096`).
pub const HOTKEY_MOD_CONTROL : UInt32 = 4096U

///|
/// Common macOS ANSI virtual keycodes (`kVK_*`).
pub const HOTKEY_KEY_A : UInt32 = 0x00U

///|
pub const HOTKEY_KEY_S : UInt32 = 0x01U

///|
pub const HOTKEY_KEY_D : UInt32 = 0x02U

///|
pub const HOTKEY_KEY_F : UInt32 = 0x03U

///|
pub const HOTKEY_KEY_H : UInt32 = 0x04U

///|
pub const HOTKEY_KEY_G : UInt32 = 0x05U

///|
pub const HOTKEY_KEY_Z : UInt32 = 0x06U

///|
pub const HOTKEY_KEY_X : UInt32 = 0x07U

///|
pub const HOTKEY_KEY_C : UInt32 = 0x08U

///|
pub const HOTKEY_KEY_V : UInt32 = 0x09U

///|
pub const HOTKEY_KEY_B : UInt32 = 0x0BU

///|
pub const HOTKEY_KEY_Q : UInt32 = 0x0CU

///|
pub const HOTKEY_KEY_W : UInt32 = 0x0DU

///|
pub const HOTKEY_KEY_E : UInt32 = 0x0EU

///|
pub const HOTKEY_KEY_R : UInt32 = 0x0FU

///|
pub const HOTKEY_KEY_Y : UInt32 = 0x10U

///|
pub const HOTKEY_KEY_T : UInt32 = 0x11U

///|
pub const HOTKEY_KEY_O : UInt32 = 0x1FU

///|
pub const HOTKEY_KEY_U : UInt32 = 0x20U

///|
pub const HOTKEY_KEY_I : UInt32 = 0x22U

///|
pub const HOTKEY_KEY_L : UInt32 = 0x25U

///|
pub const HOTKEY_KEY_J : UInt32 = 0x26U

///|
pub const HOTKEY_KEY_N : UInt32 = 0x2DU

///|
pub const HOTKEY_KEY_M : UInt32 = 0x2EU

///|
pub const HOTKEY_KEY_K : UInt32 = 0x28U

///|
pub const HOTKEY_KEY_P : UInt32 = 0x23U

///|
pub const HOTKEY_KEY_RETURN : UInt32 = 0x24U

///|
pub const HOTKEY_KEY_TAB : UInt32 = 0x30U

///|
pub const HOTKEY_KEY_SPACE : UInt32 = 0x31U

///|
pub const HOTKEY_KEY_DELETE : UInt32 = 0x33U

///|
pub const HOTKEY_KEY_ESCAPE : UInt32 = 0x35U

///|
pub const HOTKEY_KEY_F1 : UInt32 = 0x7AU

///|
pub const HOTKEY_KEY_F2 : UInt32 = 0x78U

///|
pub const HOTKEY_KEY_F3 : UInt32 = 0x63U

///|
pub const HOTKEY_KEY_F4 : UInt32 = 0x76U

///|
pub const HOTKEY_KEY_F5 : UInt32 = 0x60U

///|
pub const HOTKEY_KEY_F6 : UInt32 = 0x61U

///|
pub const HOTKEY_KEY_F7 : UInt32 = 0x62U

///|
pub const HOTKEY_KEY_F8 : UInt32 = 0x64U

///|
pub const HOTKEY_KEY_F9 : UInt32 = 0x65U

///|
pub const HOTKEY_KEY_F10 : UInt32 = 0x6DU

///|
pub const HOTKEY_KEY_F11 : UInt32 = 0x67U

///|
pub const HOTKEY_KEY_F12 : UInt32 = 0x6FU

///|
/// Build a Carbon hotkey modifier mask from individual modifier booleans.
pub fn hotkey_modifiers(
  cmd~ : Bool = false,
  shift~ : Bool = false,
  option~ : Bool = false,
  control~ : Bool = false,
) -> UInt32 {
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
  on_release : (() -> Unit)?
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
  keycode : UInt32,
  modifiers : UInt32,
  has_release : Int32,
  box : HotKeyBox,
  invoke : FuncRef[(HotKeyBox, UInt32, UInt32) -> Unit],
) -> NullableObject = "objc2_appkit_hotkey_register"

///|
#borrow(handle)
extern "C" fn objc2_appkit_hotkey_id(handle : RawHotKeyHandle) -> UInt32 = "objc2_appkit_hotkey_id"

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
  priv keycode_ : UInt32
  priv modifiers_ : UInt32
}

///|
/// Register a system-wide global hotkey for `(keycode, modifiers)` invoking
/// `on_press` whenever pressed and optionally `on_release` whenever released
/// (`kEventHotKeyReleased`, e.g. for push-to-talk). Returns `None` if
/// registration fails or on non-macOS platforms.
pub fn GlobalHotKey::register(
  keycode : UInt32,
  modifiers : UInt32,
  on_press : () -> Unit,
  on_release? : () -> Unit,
) -> GlobalHotKey? {
  let box : HotKeyBox = { on_press, on_release, }
  let has_release : Int32 = match on_release {
    Some(_) => 1
    None => 0
  }
  let raw = objc2_appkit_hotkey_register(
    keycode,
    modifiers,
    has_release,
    box,
    fn(b, _id, is_release) {
    if is_release != 0U {
      match b.on_release {
        Some(f) => f()
        None => ()
      }
    } else {
      (b.on_press)()
    }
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
pub fn GlobalHotKey::id(self : GlobalHotKey) -> UInt32 {
  objc2_appkit_hotkey_id(self.handle)
}

///|
/// Virtual keycode passed at registration.
pub fn GlobalHotKey::keycode(self : GlobalHotKey) -> UInt32 {
  self.keycode_
}

///|
/// Carbon modifier mask passed at registration.
pub fn GlobalHotKey::modifiers(self : GlobalHotKey) -> UInt32 {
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
  @Objc2Runtime.Subscription::with_active(fn() { self.unregister() }, fn() {
    self.is_active()
  })
}

///|
/// Register a global hotkey and return its lifecycle `Subscription`, or `None`
/// if registration failed.
pub fn register_global_hotkey(
  keycode : UInt32,
  modifiers : UInt32,
  on_press : () -> Unit,
  on_release? : () -> Unit,
) -> @Objc2Runtime.Subscription? {
  GlobalHotKey::register(keycode, modifiers, on_press, on_release?).map(fn(hk) {
    hk.as_subscription()
  })
}

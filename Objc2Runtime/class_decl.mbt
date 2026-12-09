///|
/// Declarative Objective-C class defined from MoonBit.
///
/// Generated packages add typed methods with `P::on_<method>` (protocols
/// and subclassable classes), the selector and `@encode` taken from the SDK:
///
/// ```moonbit nocheck
/// let delegate = @Objc2Runtime.ClassDecl::new("MyWindowDelegate")
///   |> @AppKit.NSWindowDelegate::on_window_will_close(fn(_me, _note) { … })
///   |> @AppKit.NSWindowDelegate::on_window_should_close(fn(_me, _sender) { true })
/// let obj = delegate.instance().unwrap()
/// ```
///
/// - **Storage**: each instance keeps its own method closures (the
///   `Methods` host is stored in the `_mbt` ivar, `incref`ed by
///   `instance`, `decref`ed by `dealloc`), so per-instance state is what the
///   closures capture. Use the `me` argument instead of capturing the
///   instance itself (that would be a retain cycle).
/// - **Threads**: a class is **MainOnly** by default (§22.2 R3): it holds no
///   GIL source, and an IMP invoked off the main thread either hops to the
///   main queue (void methods whose arguments are objects / scalars / plain
///   structs, including `-forwardInvocation:` ones) or is an affinity
///   violation (value results, pointer / out-slot arguments: returns
///   nil / 0 / NO, aborts under `OBJC2_AFFINITY_ABORT=1`). A last release
///   off the main thread queues the host decref for the main thread. Use
///   `ClassDecl::any_thread` for delegates the system calls on its own
///   queue and that must answer there (they take the GIL and count as a
///   source).
/// - **Classes**: `register` creates the class once per name; a later
///   declaration with the same name adds its missing methods and protocols
///   to the existing class (keep one method shape per selector).
pub struct ClassDecl {
  priv name : String
  priv superclass : Class?
  priv methods : Methods
  priv protocols : Array[String]
  priv super_missing : Bool
  priv factory : ((Object) -> Methods)?
  priv anon : Bool
  priv any_thread : Bool
  priv const_bools : Array[(String, Bool)]
}

///|
let anon_class_cache : Map[String, Class] = Map([])

///|
let anon_class_seq : Ref[Int32] = { val: 0, }

///|
fn anon_fnv1a64_hex(s : String) -> String {
  let mut h : UInt64 = 0xcbf29ce484222325UL
  for c in s {
    let cp = c.to_int().to_uint64()
    h = (h ^ (cp & 0xffUL)) * 0x100000001b3UL
    if cp > 0xffUL {
      h = (h ^ ((cp >> 8) & 0xffUL)) * 0x100000001b3UL
    }
  }
  let hex_digits = b"0123456789abcdef"
  let buf = StringBuilder()
  for shift = 60; shift >= 0; shift = shift - 4 {
    let nib = ((h >> shift) & 0xfUL).to_int()
    match hex_digits[nib].to_int().to_char() {
      Some(ch) => buf.write_char(ch)
      None => buf.write_char('0')
    }
  }
  buf.to_string()
}

///|
/// A class `name` deriving from `superclass` (`NSObject` by default).
pub fn ClassDecl::new(name : String, superclass? : Class) -> ClassDecl {
  {
    name,
    superclass,
    methods: Methods::new(),
    protocols: [],
    super_missing: false,
    factory: None,
    anon: false,
    any_thread: false,
    const_bools: [],
  }
}

///|
/// An anonymous class deriving from `superclass` (`NSObject` by default).
/// Identical `(superclass, protocols, selector+encoding)` shapes reuse a single
/// canonical Objective-C class, giving exact `-respondsToSelector:` per optional
/// method subset with zero per-instance class metadata leaks.
pub fn ClassDecl::anonymous(superclass? : Class) -> ClassDecl {
  {
    name: "",
    superclass,
    methods: Methods::new(),
    protocols: [],
    super_missing: false,
    factory: None,
    anon: true,
    any_thread: false,
    const_bools: [],
  }
}

///|
/// A class `name` deriving from `superclass`, which may be absent on this
/// platform (`UIViewController` on macOS): then `register` / `instance`
/// return `None` instead of falling back to `NSObject`. The generated
/// `C::subclass(name)` calls this.
pub fn ClassDecl::deriving(name : String, superclass : Class?) -> ClassDecl {
  {
    name,
    superclass,
    methods: Methods::new(),
    protocols: [],
    super_missing: superclass is None,
    factory: None,
    anon: false,
    any_thread: false,
    const_bools: [],
  }
}

///|
/// An anonymous class deriving from an optional `superclass` (`None` if the
/// superclass is absent on this platform). The generated
/// `C::subclass_anonymous()` calls this.
pub fn ClassDecl::deriving_anonymous(superclass : Class?) -> ClassDecl {
  {
    name: "",
    superclass,
    methods: Methods::new(),
    protocols: [],
    super_missing: superclass is None,
    factory: None,
    anon: true,
    any_thread: false,
    const_bools: [],
  }
}

///|
pub fn ClassDecl::name(self : ClassDecl) -> String {
  self.name
}

///|
/// The superclass (`NSObject` when none was given).
pub fn ClassDecl::superclass(self : ClassDecl) -> Class {
  match self.superclass {
    Some(c) => c
    None => class_get_str("NSObject")
  }
}

///|
/// Adopt the protocol `protocol` (`class_addProtocol` at registration;
/// skipped when the runtime does not know it).
pub fn ClassDecl::conform(self : ClassDecl, protocol : String) -> ClassDecl {
  if self.protocols.contains(protocol) {
    return self
  }
  let protocols = self.protocols.copy()
  protocols.push(protocol)
  { ..self, protocols, }
}

///|
/// Add methods with the `Methods` builders (untyped escape hatch; the
/// generated `on_*` functions call this).
pub fn ClassDecl::with_methods(
  self : ClassDecl,
  f : (Methods) -> Methods,
) -> ClassDecl {
  { ..self, methods: f(self.methods), }
}

///|
/// Register a lazy per-instance factory for Objective-C-instantiated objects
/// (`+alloc/-init` from nibs, `UIApplicationMain`, etc.). Declare method shapes
/// on `ClassDecl` with `on_*` / `with_methods` before registering; the first
/// dispatched message on an unattached instance invokes `f(me)` and caches its
/// `ClassHost` in the `_mbt` ivar.
pub fn ClassDecl::with_factory(
  self : ClassDecl,
  f : (Object) -> Methods,
) -> ClassDecl {
  { ..self, factory: Some(f), }
}

///|
#borrow(cls, sel)
extern "C" fn objc2_class_set_const_bool(
  cls : Class,
  sel : Sel,
  value : Int32,
) -> Int32 = "objc2_class_set_const_bool"

///|
/// Implement the argument-less `BOOL` method `name` (`"isFlipped"`,
/// `"isOpaque"`, `"mouseDownCanMoveWindow"`) as a constant answered by a
/// pure C IMP: no MoonBit call, no allocation, safe on any thread. Use it
/// instead of `on_<method>(fn(_) { true })` for answers that never change;
/// AppKit asks `-isFlipped` once per ancestor on every coordinate conversion.
/// A closure registered for the same selector on this declaration is ignored.
pub fn ClassDecl::with_const_bool(
  self : ClassDecl,
  name : String,
  value : Bool,
) -> ClassDecl {
  let const_bools = self.const_bools.filter(fn(e) { e.0 != name })
  const_bools.push((name, value))
  { ..self, const_bools, }
}

///|
/// Mark the class **AnyThread** (§22.2 R3): its IMPs run MoonBit on whatever
/// thread calls them (under the GIL), and each live instance / class host
/// counts as a GIL source. Only for delegates the system calls on its own
/// queue that must answer there (a value result, a synchronous callback);
/// the default MainOnly class hops void callbacks to the main queue. Fixed
/// when the class is created: re-declaring an existing MainOnly class with
/// `any_thread` aborts.
pub fn ClassDecl::any_thread(self : ClassDecl) -> ClassDecl {
  { ..self, any_thread: true, }
}

///|
/// Whether the declaration was marked `any_thread`.
pub fn ClassDecl::is_any_thread(self : ClassDecl) -> Bool {
  self.any_thread
}

///|
#borrow(cls)
extern "C" fn objc2_class_set_any_thread(cls : Class) -> Int32 = "objc2_class_set_any_thread"

///|
#borrow(cls)
extern "C" fn objc2_class_is_any_thread_ffi(cls : Class) -> Int32 = "objc2_class_is_any_thread_ext"

///|
/// Whether `cls` (or a superclass) is an AnyThread MoonBit-defined class.
pub fn class_is_any_thread(cls : Class) -> Bool {
  objc2_class_is_any_thread_ffi(cls) != 0
}

///|
pub fn ClassDecl::methods(self : ClassDecl) -> Methods {
  self.methods
}

///|
fn ClassDecl::install_class_hooks(self : ClassDecl, cls : Class) -> Unit {
  bind_class_imps()
  objc2_class_register_default(cls, self.methods.host(), 0)
  match self.factory {
    Some(f) => objc2_class_set_factory(cls, { call: fn(o) { f(o).host() }, })
    None => ()
  }
}

///|
/// The Objective-C class: created and registered on first use, else the
/// existing one with this declaration's missing methods and protocols added.
/// Also stores `self.methods` as the class's default host when none is set yet
/// (anonymous classes never register a class-level default host unless
/// `register_default` is explicitly called).
pub fn ClassDecl::register(self : ClassDecl) -> Class? {
  let cls = self.register_class()
  if !self.const_bools.is_empty() {
    match cls {
      Some(c) =>
        for e in self.const_bools {
          ignore(
            objc2_class_set_const_bool(
              c,
              sel_named(e.0),
              if e.1 {
                1
              } else {
                0
              },
            ),
          )
        }
      None => ()
    }
  }
  cls
}

///|
fn ClassDecl::register_class(self : ClassDecl) -> Class? {
  if self.super_missing {
    return None
  }
  if self.anon {
    let sup = self.superclass()
    let sorted_protos = self.protocols.copy()
    sorted_protos.sort()
    let proto_key = sorted_protos.join(",")
    let meth_key = self.methods.signature_key()
    let affinity = if self.any_thread { "|any" } else { "" }
    let consts = StringBuilder()
    for e in self.const_bools {
      consts.write_string("|=")
      consts.write_string(e.0)
      consts.write_string(if e.1 { "1" } else { "0" })
    }
    let key = "\{sup.name_str()}|\{proto_key}|\{meth_key}\{affinity}\{consts.to_string()}"
    match anon_class_cache.get(key) {
      Some(existing) => {
        bind_class_imps()
        match self.factory {
          Some(f) =>
            objc2_class_set_factory(existing, { call: fn(o) { f(o).host() }, })
          None => ()
        }
        return Some(existing)
      }
      None => ()
    }
    let hex = anon_fnv1a64_hex(key)
    let mut seq = anon_class_seq.val
    let mut candidate = "MbtObjc2Anon_\{hex}_\{seq}"
    while Class::lookup_str(candidate) is Some(_) {
      seq = seq + 1
      candidate = "MbtObjc2Anon_\{hex}_\{seq}"
    }
    anon_class_seq.val = seq + 1
    let c = match define_class(cstring(candidate), sup) {
      Some(c) => c
      None => return None
    }
    if self.any_thread {
      ignore(objc2_class_set_any_thread(c))
    }
    if !self.methods.install(c) {
      return None
    }
    for p in sorted_protos {
      match protocol_get_str(p) {
        Some(proto) => ignore(class_add_protocol(c, proto))
        None => ()
      }
    }
    register_class_pair(c)
    bind_class_imps()
    match self.factory {
      Some(f) => objc2_class_set_factory(c, { call: fn(o) { f(o).host() }, })
      None => ()
    }
    anon_class_cache.set(key, c)
    return Some(c)
  }
  let cls = match Class::lookup_str(self.name) {
    Some(existing) => {
      // Affinity is fixed when the class is created (instances already
      // made would otherwise unbalance the GIL source count).
      if self.any_thread && !class_is_any_thread(existing) {
        abort(
          "ClassDecl::any_thread: class \{self.name} already exists as MainOnly",
        )
      }
      ignore(self.methods.install(existing))
      existing
    }
    None => {
      let c = match define_class(cstring(self.name), self.superclass()) {
        Some(c) => c
        None => return None
      }
      if self.any_thread {
        ignore(objc2_class_set_any_thread(c))
      }
      if !self.methods.install(c) {
        return None
      }
      for p in self.protocols {
        match protocol_get_str(p) {
          Some(proto) => ignore(class_add_protocol(c, proto))
          None => ()
        }
      }
      register_class_pair(c)
      self.install_class_hooks(c)
      return Some(c)
    }
  }
  for p in self.protocols {
    match protocol_get_str(p) {
      Some(proto) => ignore(class_add_protocol(cls, proto))
      None => ()
    }
  }
  self.install_class_hooks(cls)
  Some(cls)
}

///|
/// Register the class and unconditionally set `self.methods` as its class-level
/// default host so system-instantiated objects (`[[Cls alloc] init]`, nibs,
/// `UIApplicationMain`) dispatch to MoonBit even without an `_mbt` ivar.
pub fn ClassDecl::register_default(self : ClassDecl) -> Class? {
  match self.register() {
    None => None
    Some(cls) => {
      bind_class_imps()
      objc2_class_register_default(cls, self.methods.host(), 1)
      Some(cls)
    }
  }
}

///|
/// A new instance (`alloc` + `init`) whose methods run this
/// declaration's closures. `None` if the class cannot be registered.
pub fn ClassDecl::instance(self : ClassDecl) -> Object? {
  match self.factory {
    Some(_) =>
      self.instance_with(fn(o) {
        msg_send_id_object(o, sel_register(b"init"), Init)
      })
    None =>
      match self.register() {
        Some(cls) => class_new(cls, self.methods.host())
        None => None
      }
  }
}

///|
fn sel_retain_family(sel : String) -> RetainFamily {
  let ident = match sel.find(":") {
    None => sel
    Some(i) => sel[:i].to_owned()
  }
  let has = fn(prefix : String) {
    if !ident.has_prefix(prefix) {
      false
    } else if ident.length() == prefix.length() {
      true
    } else {
      !ident.to_array()[prefix.length()].is_ascii_lowercase()
    }
  }
  if has("init") {
    Init
  } else if has("copy") {
    Copy
  } else if has("mutableCopy") {
    MutableCopy
  } else if has("new") {
    New
  } else if has("alloc") {
    Alloc
  } else {
    Other
  }
}

///|
/// `[super sel]` for an override with no arguments and no result
/// (`viewDidLoad`, `awakeFromNib`): `me` is the instance, `decl` its
/// declaration.
pub fn ClassDecl::call_super(
  self : ClassDecl,
  me : Object,
  sel : String,
) -> Unit {
  msg_send_super_void(me, self.superclass(), sel_register(cstring(sel)))
}

///|
pub fn ClassDecl::call_super_void_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
) -> Unit {
  msg_send_super_void_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_void_id_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  a : Object?,
  b : Object?,
) -> Unit {
  msg_send_super_void_id_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(a),
    object_or_none(b),
  )
}

///|
pub fn ClassDecl::call_super_void_bool(
  self : ClassDecl,
  me : Object,
  sel : String,
  v : Bool,
) -> Unit {
  msg_send_super_void_bool(me, self.superclass(), sel_register(cstring(sel)), v)
}

///|
pub fn ClassDecl::call_super_void_i64(
  self : ClassDecl,
  me : Object,
  sel : String,
  x : Int64,
) -> Unit {
  msg_send_super_void_i64(me, self.superclass(), sel_register(cstring(sel)), x)
}

///|
pub fn ClassDecl::call_super_void_f64(
  self : ClassDecl,
  me : Object,
  sel : String,
  x : Double,
) -> Unit {
  msg_send_super_void_f64(me, self.superclass(), sel_register(cstring(sel)), x)
}

///|
pub fn ClassDecl::call_super_void_d2(
  self : ClassDecl,
  me : Object,
  sel : String,
  d0 : Double,
  d1 : Double,
) -> Unit {
  msg_send_super_void_d2(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    d0,
    d1,
  )
}

///|
pub fn ClassDecl::call_super_void_d4(
  self : ClassDecl,
  me : Object,
  sel : String,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
) -> Unit {
  msg_send_super_void_d4(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    d0,
    d1,
    d2,
    d3,
  )
}

///|
pub fn ClassDecl::call_super_void_id_bool(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
  v : Bool,
) -> Unit {
  msg_send_super_void_id_bool(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
    v,
  )
}

///|
pub fn ClassDecl::call_super_void_d4_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
  arg : Object?,
) -> Unit {
  msg_send_super_void_d4_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    d0,
    d1,
    d2,
    d3,
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_bool(
  self : ClassDecl,
  me : Object,
  sel : String,
) -> Bool {
  msg_send_super_bool(me, self.superclass(), sel_register(cstring(sel)))
}

///|
pub fn ClassDecl::call_super_bool_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
) -> Bool {
  msg_send_super_bool_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_bool_sel(
  self : ClassDecl,
  me : Object,
  sel : String,
  sel_arg : Sel,
) -> Bool {
  msg_send_super_bool_sel(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    sel_arg,
  )
}

///|
pub fn ClassDecl::call_super_bool_sel_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  sel_arg : Sel,
  arg : Object?,
) -> Bool {
  msg_send_super_bool_sel_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    sel_arg,
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_bool_d2_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  d0 : Double,
  d1 : Double,
  arg : Object?,
) -> Bool {
  msg_send_super_bool_d2_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    d0,
    d1,
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_bool_id_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  a : Object?,
  b : Object?,
) -> Bool {
  msg_send_super_bool_id_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(a),
    object_or_none(b),
  )
}

///|
pub fn ClassDecl::call_super_bool_i64(
  self : ClassDecl,
  me : Object,
  sel : String,
  x : Int64,
) -> Bool {
  msg_send_super_bool_i64(me, self.superclass(), sel_register(cstring(sel)), x)
}

///|
pub fn ClassDecl::call_super_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  family? : RetainFamily,
) -> Object? {
  let fam = match family {
    Some(f) => f
    None => sel_retain_family(sel)
  }
  msg_send_super_id(me, self.superclass(), sel_register(cstring(sel)), fam)
}

///|
pub fn ClassDecl::call_super_id_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
  family? : RetainFamily,
) -> Object? {
  let fam = match family {
    Some(f) => f
    None => sel_retain_family(sel)
  }
  msg_send_super_id_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
    fam,
  )
}

///|
pub fn ClassDecl::call_super_id_id_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  a : Object?,
  b : Object?,
  family? : RetainFamily,
) -> Object? {
  let fam = match family {
    Some(f) => f
    None => sel_retain_family(sel)
  }
  msg_send_super_id_id_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(a),
    object_or_none(b),
    fam,
  )
}

///|
pub fn ClassDecl::call_super_id_d2(
  self : ClassDecl,
  me : Object,
  sel : String,
  d0 : Double,
  d1 : Double,
  family? : RetainFamily,
) -> Object? {
  let fam = match family {
    Some(f) => f
    None => sel_retain_family(sel)
  }
  msg_send_super_id_d2(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    d0,
    d1,
    fam,
  )
}

///|
pub fn ClassDecl::call_super_id_d4(
  self : ClassDecl,
  me : Object,
  sel : String,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
  family? : RetainFamily,
) -> Object? {
  let fam = match family {
    Some(f) => f
    None => sel_retain_family(sel)
  }
  msg_send_super_id_d4(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    d0,
    d1,
    d2,
    d3,
    fam,
  )
}

///|
pub fn ClassDecl::call_super_id_d2_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  d0 : Double,
  d1 : Double,
  arg : Object?,
  family? : RetainFamily,
) -> Object? {
  let fam = match family {
    Some(f) => f
    None => sel_retain_family(sel)
  }
  msg_send_super_id_d2_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    d0,
    d1,
    object_or_none(arg),
    fam,
  )
}

///|
pub fn ClassDecl::call_super_id_i64(
  self : ClassDecl,
  me : Object,
  sel : String,
  x : Int64,
  family? : RetainFamily,
) -> Object? {
  let fam = match family {
    Some(f) => f
    None => sel_retain_family(sel)
  }
  msg_send_super_id_i64(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    x,
    fam,
  )
}

///|
pub fn ClassDecl::call_super_id_id_sel(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
  sel_arg : Sel,
  family? : RetainFamily,
) -> Object? {
  let fam = match family {
    Some(f) => f
    None => sel_retain_family(sel)
  }
  msg_send_super_id_id_sel(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
    sel_arg,
    fam,
  )
}

///|
pub fn ClassDecl::call_super_i64(
  self : ClassDecl,
  me : Object,
  sel : String,
) -> Int64 {
  msg_send_super_i64(me, self.superclass(), sel_register(cstring(sel)))
}

///|
pub fn ClassDecl::call_super_i64_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
) -> Int64 {
  msg_send_super_i64_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_f64(
  self : ClassDecl,
  me : Object,
  sel : String,
) -> Double {
  msg_send_super_f64(me, self.superclass(), sel_register(cstring(sel)))
}

///|
pub fn ClassDecl::call_super_f64_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
) -> Double {
  msg_send_super_f64_id(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_d2(
  self : ClassDecl,
  me : Object,
  sel : String,
) -> (Double, Double) {
  msg_send_super_d2_tuple(me, self.superclass(), sel_register(cstring(sel)))
}

///|
pub fn ClassDecl::call_super_d2_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
) -> (Double, Double) {
  msg_send_super_d2_id_tuple(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_d4(
  self : ClassDecl,
  me : Object,
  sel : String,
) -> (Double, Double, Double, Double) {
  msg_send_super_d4_tuple(me, self.superclass(), sel_register(cstring(sel)))
}

///|
pub fn ClassDecl::call_super_d4_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
) -> (Double, Double, Double, Double) {
  msg_send_super_d4_id_tuple(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
  )
}

///|
pub fn ClassDecl::call_super_d4_d4(
  self : ClassDecl,
  me : Object,
  sel : String,
  d0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
) -> (Double, Double, Double, Double) {
  msg_send_super_d4_d4_tuple(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    d0,
    d1,
    d2,
    d3,
  )
}

///|
pub fn ClassDecl::call_super_q2(
  self : ClassDecl,
  me : Object,
  sel : String,
) -> (Int64, Int64) {
  msg_send_super_q2_tuple(me, self.superclass(), sel_register(cstring(sel)))
}

///|
pub fn ClassDecl::call_super_q2_id(
  self : ClassDecl,
  me : Object,
  sel : String,
  arg : Object?,
) -> (Int64, Int64) {
  msg_send_super_q2_id_tuple(
    me,
    self.superclass(),
    sel_register(cstring(sel)),
    object_or_none(arg),
  )
}

///|
#borrow(obj, host)
extern "C" fn objc2_class_attach_host(obj : Object, host : ClassHost) -> Bool = "objc2_class_attach_host"

///|
/// Like `instance`, with a custom initializer: `init` gets the `+alloc`ed
/// object and returns the initialized one (`initWithFrame:`, `initWithNibName:bundle:`
/// through the generated `init_*` wrappers). The methods host is attached to
/// the allocated instance before `init` runs so overridden methods invoked
/// during initialization already dispatch to MoonBit (and re-attached if
/// `init` returns a distinct replacement object).
///
/// ```moonbit nocheck
/// let view = @AppKit.NSView::subclass("MyView")
///   |> @AppKit.NSView::on_draw_rect(fn(me, dirty) { … })
///   |> @Objc2Runtime.ClassDecl::instance_with(fn(o) {
///     @AppKit.NSView::from_object(o).init_with_frame(frame).map(fn(v) { v.as_object() })
///   })
/// ```
pub fn ClassDecl::instance_with(
  self : ClassDecl,
  init : (Object) -> Object?,
) -> Object? {
  let cls = match self.register() {
    Some(c) => c
    None => return None
  }
  let allocated = match msg_send_id(cls, sel_register(b"alloc"), Alloc) {
    Some(o) => o
    None => return None
  }
  let host = match self.factory {
    Some(f) => f(allocated).host()
    None => self.methods.host()
  }
  bind_class_imps()
  ignore(objc2_class_attach_host(allocated, host))
  match init(allocated) {
    None => None
    Some(obj) => {
      ignore(objc2_class_attach_host(obj, host))
      Some(obj)
    }
  }
}

///|
/// Add an app-defined target-action method `name` (`"refresh:"`,
/// `- (void)refresh:(id)sender`), the one shape the SDK cannot describe:
/// menu items, buttons, timers and sliders use it with `set_action`.
pub fn ClassDecl::action(
  self : ClassDecl,
  name : String,
  f : (Object, Object?) -> Unit,
) -> ClassDecl {
  self.with_methods(fn(m) { m.add_void_id(name, f) })
}

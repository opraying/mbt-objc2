///|
/// Declarative Objective-C class defined from MoonBit.
///
/// Generated packages add typed methods with `P::on_<method>` (protocols
/// and subclassable classes), the selector and `@encode` taken from the SDK:
///
/// ```moonbit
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
/// - **Threads**: the IMPs enter the runtime GIL before running MoonBit, so
///   callbacks on background queues (`NSURLSession` delegates) are safe.
/// - **Classes**: `register` creates the class once per name; a later
///   declaration with the same name adds its missing methods and protocols
///   to the existing class (keep one method shape per selector).
pub struct ClassDecl {
  priv name : String
  priv superclass : Class?
  priv methods : Methods
  priv protocols : Array[String]
  priv super_missing : Bool
}

///|
/// A class `name` deriving from `superclass` (`NSObject` by default).
pub fn ClassDecl::new(name : String, superclass? : Class) -> ClassDecl {
  { name, superclass, methods: Methods::new(), protocols: [], super_missing: false }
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
  { ..self, methods: f(self.methods) }
}

///|
pub fn ClassDecl::methods(self : ClassDecl) -> Methods {
  self.methods
}

///|
/// The Objective-C class: created and registered on first use, else the
/// existing one with this declaration's missing methods and protocols added.
pub fn ClassDecl::register(self : ClassDecl) -> Class? {
  if self.super_missing {
    return None
  }
  let cls = match Class::lookup_str(self.name) {
    Some(existing) => {
      ignore(self.methods.install(existing))
      existing
    }
    None => {
      let c = match define_class(cstring(self.name), self.superclass()) {
        Some(c) => c
        None => return None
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
      return Some(c)
    }
  }
  for p in self.protocols {
    match protocol_get_str(p) {
      Some(proto) => ignore(class_add_protocol(cls, proto))
      None => ()
    }
  }
  Some(cls)
}

///|
/// A new instance (`alloc` + `init`) whose methods run this
/// declaration's closures. `None` if the class cannot be registered.
pub fn ClassDecl::instance(self : ClassDecl) -> Object? {
  match self.register() {
    Some(cls) => class_new(cls, self.methods.host())
    None => None
  }
}

///|
/// `[super sel]` for an override with no arguments and no result
/// (`viewDidLoad`, `awakeFromNib`): `me` is the instance, `decl` its
/// declaration.
pub fn ClassDecl::call_super(self : ClassDecl, me : Object, sel : String) -> Unit {
  msg_send_super_void(me, self.superclass(), sel_register(cstring(sel)))
}
///|
#borrow(obj, host)
extern "C" fn objc2_class_attach_host(obj : Object, host : ClassHost) -> Bool = "objc2_class_attach_host"

///|
/// Like `instance`, with a custom initializer: `init` gets the `+alloc`ed
/// object and returns the initialized one (`initWithFrame:`, `initWithNibName:bundle:`
/// through the generated `init_*` wrappers). The methods are attached after
/// `init` returns, so overrides the initializer itself calls run the
/// superclass behaviour.
///
/// ```moonbit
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
  match init(allocated) {
    None => None
    Some(obj) => {
      bind_class_imps()
      ignore(objc2_class_attach_host(obj, self.methods.host()))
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

///|
/// `NSFastEnumeration` cursor (objc2 `iter.rs` `FastEnumeratorHelper`).
/// Holds the `NSFastEnumerationState`, a 16-slot item buffer, and a retained
/// collection in one C payload; `countByEnumeratingWithState:objects:count:`
/// is sent from C inside `@try`. Mutation tracking follows objc2: the first
/// `*mutationsPtr` is remembered and every later item re-checks it.
/// Not `#external`: the pointer is a MoonBit external-object payload.
pub type FastEnumerator

///|
/// Why `FastEnumerator::try_next` stopped early.
pub suberror FastEnumerationError {
  /// `*mutationsPtr` changed: the collection was mutated while enumerating.
  MutationDetected
  /// The collection returned items with a NULL `itemsPtr`.
  ItemsPtrNull
  /// `countByEnumeratingWithState:objects:count:` raised an ObjC exception.
  Raised(Exception)
}

///|
#borrow(collection)
extern "C" fn objc2_fast_enum_new(collection : Object) -> FastEnumerator = "objc2_fast_enum_new"

///|
#borrow(e)
extern "C" fn objc2_fast_enum_advance(e : FastEnumerator) -> Int32 = "objc2_fast_enum_advance"

///|
#borrow(e)
extern "C" fn objc2_fast_enum_current(e : FastEnumerator) -> NullableObject = "objc2_fast_enum_current"

///|
/// Start enumerating `collection` (any `NSFastEnumeration` conformer:
/// `NSArray`, `NSSet`, `NSDictionary` keys, `NSEnumerator`, …).
pub fn FastEnumerator::new(collection : Object) -> FastEnumerator {
  objc2_fast_enum_new(collection)
}

///|
/// Next item, or `None` when exhausted. Raises instead of aborting.
pub fn FastEnumerator::try_next(
  self : FastEnumerator,
) -> Object? raise FastEnumerationError {
  match objc2_fast_enum_advance(self) {
    1 => adopt_object(objc2_fast_enum_current(self))
    0 => None
    -1 => raise MutationDetected
    -2 => raise ItemsPtrNull
    _ =>
      match take_exception() {
        Some(exc) => raise Raised(exc)
        None => None
      }
  }
}

///|
/// Next item, or `None` when exhausted. Like objc2, a mutation of the
/// collection during enumeration is a programmer error and aborts with
/// `mutation detected during enumeration`.
pub fn FastEnumerator::next(self : FastEnumerator) -> Object? {
  self.try_next() catch {
    MutationDetected => abort("mutation detected during enumeration")
    ItemsPtrNull =>
      abort("`itemsPtr` was NULL, likely due to mutation during iteration")
    Raised(_) => abort("ObjC exception during fast enumeration")
  }
}

///|
/// MoonBit `Iter` over the remaining items (aborts on mutation; see `next`).
pub fn FastEnumerator::iter(self : FastEnumerator) -> Iter[Object] {
  Iter(fn() { self.next() })
}

///|
/// `for (id x in collection)`: fast-enumerate `collection` as a MoonBit `Iter`.
pub fn fast_enumerate(collection : Object) -> Iter[Object] {
  FastEnumerator::new(collection).iter()
}

///|
/// Stock C IMPs for root classes (`define_root_class`). IMPs are
/// hand-written in the runtime; MoonBit never hands C a function pointer.
pub(all) enum RootImp {
  /// `+new` → `class_createInstance(cls, 0)` (added to the metaclass).
  ClassNew
  /// `-doesNotRecognizeSelector:` → throws `NSInvalidArgumentException`
  /// `does not recognize: -[Cls sel]`.
  DoesNotRecognizeSelector
  /// `-forwardInvocation:` → same exception, selector from the invocation.
  ForwardInvocation
  /// `-release` → `object_dispose` (no reference count).
  ReleaseDisposes
  /// `-retain` / `-autorelease` → `self`.
  RetainSelf
  /// `-hash` → the object pointer.
  IdentityHash
  /// `-isEqual:` → pointer equality.
  IdentityIsEqual
  /// `-copyWithZone:` → `class_createInstance([self class], 0)`.
  CopyCreateInstance
  /// `-copyWithZone:` → `[[self class] new]`.
  CopySendNew
}

///|
fn RootImp::code(self : RootImp) -> Int32 {
  match self {
    ClassNew => 0
    DoesNotRecognizeSelector => 1
    ForwardInvocation => 2
    ReleaseDisposes => 3
    IdentityHash => 4
    IdentityIsEqual => 5
    CopyCreateInstance => 6
    CopySendNew => 7
    RetainSelf => 8
  }
}

///|
#borrow(name)
extern "C" fn objc2_root_class_allocate(name : Bytes) -> Class = "objc2_root_class_allocate"

///|
extern "C" fn objc2_root_class_add_stock(
  cls : Class,
  sel : Sel,
  which : Int32,
) -> Bool = "objc2_root_class_add_stock"

///|
extern "C" fn objc2_class_create_instance(cls : Class) -> NullableObject = "objc2_class_create_instance"

///|
/// objc2 `ClassBuilder::root`: `objc_allocateClassPair(Nil, name, 0)` with a
/// no-op `+initialize`. The class has **no** NSObject behaviour (no
/// retain/release, no forwarding); add what it needs with
/// `root_class_add_method`, then `register_class_pair`. `None` if the name
/// is taken.
pub fn define_root_class(name : Bytes) -> Class? {
  adopt_class(objc2_root_class_allocate(name))
}

///|
/// `class_addMethod(cls, sel, <stock IMP>)`. The selector is the caller's
/// choice (`RetainSelf` can back both `retain` and `autorelease`).
pub fn root_class_add_method(cls : Class, sel : Sel, imp : RootImp) -> Bool {
  objc2_root_class_add_stock(cls, sel, imp.code())
}

///|
/// `[cls new]` adopted as +1: a plain instance with no per-instance MoonBit
/// host. For registered classes whose overrides are all constant C IMPs
/// (`ClassDecl::with_const_bool`); classes with MoonBit methods go through
/// `ClassDecl::instance`.
pub fn class_new_plain(cls : Class) -> Object? {
  msg_send_id(cls, sel_register(b"new"), New)
}

///|
/// `class_createInstance(cls, 0)` adopted as +1 (no `-retain` is sent, so it
/// is safe for root classes). The finalizer sends `-release`.
pub fn class_create_instance(cls : Class) -> Object? {
  adopt_object(objc2_class_create_instance(cls))
}

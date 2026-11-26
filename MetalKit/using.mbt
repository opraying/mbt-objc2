///|
/// Runtime types used by generated facades. Metal types appear in emit
/// (`MTLRenderPassDescriptor`); re-export `MTLDevice` for callers.
pub using @Objc2Runtime {type Object, type NullableObject, type Class, type Sel}

///|
pub using @CoreFoundation {type CFType}

///|
pub using @Metal {type MTLDevice}

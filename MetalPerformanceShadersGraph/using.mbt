///|
/// Runtime types used by generated facades. Metal device is an `NSObject`
/// in emit; re-export `MTLDevice` for callers.
pub using @Objc2Runtime {type Object, type NullableObject, type Class, type Sel}

///|
pub using @Metal {type MTLDevice}

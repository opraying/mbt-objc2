///|
/// A plain C enum (`NS_ENUM` / `CF_ENUM` / `typedef enum {…} T`) published by
/// the translator as a newtype over its integer type
/// (`pub(all) struct NSApplicationActivationPolicy(Int64)`), so a case and a
/// count cannot be swapped silently. `to_raw` / `from_raw` move the value
/// through the signed FFI scalar whatever the payload type is (`Int64`,
/// `UInt64`, `Int`, `UInt`, `UInt16`); a package that uses another
/// package's enum does not need to know which.
pub(open) trait CEnum {
  fn to_raw(Self) -> Int64
  fn from_raw(Int64) -> Self
}

///|
/// Enum value → 64-bit FFI scalar (`NSInteger` / `NSUInteger` enums).
pub fn[T : CEnum] enum_to_i64(v : T) -> Int64 {
  T::to_raw(v)
}

///|
/// Enum value → 32-bit FFI scalar (`int` / `uint32_t` enums).
pub fn[T : CEnum] enum_to_i32(v : T) -> Int32 {
  T::to_raw(v).to_int()
}

///|
/// 64-bit FFI scalar → enum value.
pub fn[T : CEnum] enum_from_i64(raw : Int64) -> T {
  T::from_raw(raw)
}

///|
/// 32-bit FFI scalar → enum value.
pub fn[T : CEnum] enum_from_i32(raw : Int32) -> T {
  T::from_raw(raw.to_int64())
}

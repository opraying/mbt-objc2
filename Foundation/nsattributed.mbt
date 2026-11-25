///|
/// - **Overlay**: builder-values
///
/// objc2 `attributed_string.rs` `from_nsstring` is `alloc` +
/// `initWithString:`. That is Init-family in-place (same as `NSUUID`):
/// wrapping the alloc payload then wrapping the init return double-releases
/// when they are the same instance. Skip until runtime Init reuse is fixed.
/// Generated `NSAttributedString::new` / `init_with_string` stay available.

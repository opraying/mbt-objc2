# opraying/objc2 — Consumer Guide

## Architecture

`opraying/objc2` binds Apple's Objective-C runtime and system frameworks on `native` targets (macOS, iOS, tvOS, watchOS, visionOS, Mac Catalyst). `Objc2Runtime` provides C/ObjC trampolines, `ObjCObject` and `IsCFType`/`CFRetained[T]` ownership, Objective-C blocks, `CocoaError`/`StatusError` bridging, and a scoped GIL protecting MoonBit's reference counter. Framework packages pair generated selector bindings with typed MoonBit overlays, while module prebuild emits `-framework` and `-l` link flags per `MBT_TARGET` or `OBJC2_TARGET`.

## Packages

- Core runtime & system: `Objc2Runtime`, `Objc2Encode`, `Darwin`, `Dispatch`, `Sqlite3`, `OS`, `XPC`, `Security`, `Network`, `CryptoKit`
- Foundation & Core: `Foundation`, `CoreFoundation`, `CoreGraphics`, `CoreText`, `CoreImage`, `CoreVideo`, `CoreMedia`, `CoreAudio`, `IOSurface`, `ImageIO`, `Accelerate`
- UI & GPU: `AppKit`, `UIKit`, `QuartzCore`, `Metal`, `MetalKit`, `WebKit`, `WidgetKit`, `ActivityKit`
- Media & services: `AVFoundation`, `AVFAudio`, `AudioToolbox`, `ARKit`, `ScreenCaptureKit`, `Vision`, `StoreKit`, `CloudKit`, plus remaining Apple SDK frameworks

## Common Usage Patterns

```moonbit
fn demo_objc2() -> Unit raise @Objc2Runtime.CocoaError {
  let text = @Foundation.NSString::of("hello, objc2")
  let data = @Foundation.NSData::from_bytes(b"payload")
  let _ = data.with_bytes_raw(fn(ptr, len) { (ptr, len) })

  let color = @AppKit.NSColor::color_with_srgb_red(0.8, green=0.2, blue=0.4, alpha=1.0)
  let layer = @QuartzCore.CAMetalLayer::new().as_calayer()
  color.with_cg_color(fn(cg) { layer.set_border_color(Some(cg)) })

  let _ = @Foundation.NSArray::of([text])
}
```

- Downcast dynamically via `@Foundation.NSString::cast(obj)` or `@Objc2Runtime.cast(obj)`.
- Wrap transient Cocoa allocations in `@Objc2Runtime.autoreleasepool(fn() { ... })`.

## Consumer Invariants & Pitfalls

- **Perceus interior-pointer UAF**: Never extract an unretained raw `#external` pointer (`.cg_color()`, `.cg_image()`, `.cg_path()`, `.bitmap_data()`) from a temporary or last-use owner without keeping the owner alive. Always use scoped/owned helpers (`with_cg_color`, `retained_cg_color`, `with_cg_image`, `retained_cg_image`, `to_rgba_bytes`, `with_bytes_raw`, `with_bitmap_data_raw`, `CALayer::set_border_color_rgba`) or `defer @Objc2Runtime.keep_alive(owner)`.
- **Real-time thread GIL ban**: Never invoke MoonBit closures or acquire the scoped GIL from Mach real-time audio threads (`@Objc2Runtime.is_realtime_thread()`). Set `OBJC2_ABORT_ON_RT_GIL=1` in tests to catch violations.
- **Availability floors**: APIs above the active floor (default macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, visionOS 1.0, Mac Catalyst 17.0) guard with `@Objc2Runtime.require_os` and raise `CocoaError` at runtime instead of crashing.
- **Target selection**: Set `OBJC2_TARGET` or `MBT_TARGET` (`macos`, `ios`, `ios-sim`, `tvos-sim`, `watchos-sim`, `visionos-sim`, `maccatalyst`) when building for non-host Apple slices.
- **App packaging (`mx`)**: Use **`mx`** (`opraying/xtool`) with `mx.toml` for `.app`/`.dmg`/`.pkg`/`macos-universal`/`.ipa` packaging, zero-config iOS `UIScene` bundling, code signing, notarization, and Simulator/device launch (`mx pack`, `mx run`, `mx dev`, `mx check`).

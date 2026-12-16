# opraying/objc2

MoonBit bindings to Apple's Objective-C runtime and system frameworks for `native` targets: macOS, iOS, tvOS, watchOS, visionOS, and Mac Catalyst. A hand-written C/ObjC runtime supplies objects, blocks, class registration, error bridging, and a scoped GIL around Objective-C calls, while framework packages provide generated selectors paired with MoonBit-ergonomic typed helpers.

## Supported Targets & Environment

- **Target**: `native` (macOS 14.0+, iOS 17.0+, tvOS 17.0+, watchOS 10.0+, visionOS 1.0+, Mac Catalyst 17.0+ by default).
- **Target selection**: Set `MBT_TARGET` or `OBJC2_TARGET` (`macos`, `ios`, `ios-sim`, `tvos`, `tvos-sim`, `watchos`, `watchos-sim`, `visionos`, `visionos-sim`, `maccatalyst`). Framework link flags (`-framework ...`, `-lobjc`) are emitted automatically per imported package.
- **Deployment floor overrides**: `OBJC2_MIN_MACOS`, `OBJC2_MIN_IOS`, `OBJC2_MIN_TVOS`, `OBJC2_MIN_WATCHOS`, `OBJC2_MIN_VISIONOS`, `OBJC2_MIN_MACCATALYST`.

## Packages

`opraying/objc2` ships 207 consumer packages organized into layers:

- **Core Runtime & System Primitives**: `Objc2Runtime` (`ObjCObject`, `IsCFType`, `CFRetained`, `Block`, `CocoaError`, `StatusError`, `WeakRef`, `require_os`, `is_realtime_thread`, `keep_alive`), `Objc2Encode`, `Darwin`, `Dispatch`, `Sqlite3`, `OS`, `DarwinNotify`, `XPC`, `Compression`, `AppleArchive`, `CryptoKit`, `CryptoTokenKit`, `Security`, `LocalAuthentication`, `DNSSD`, `Network`
- **Foundation & Core Frameworks**: `Foundation`, `CoreFoundation`, `CoreGraphics`, `CoreText`, `CoreImage`, `CoreVideo`, `CoreMedia`, `CoreAudio`, `CoreAudioTypes`, `CoreMIDI`, `CoreData`, `CoreLocation`, `CoreML`, `CoreMotion`, `CoreBluetooth`, `CoreServices`, `IOSurface`, `ImageIO`, `Accelerate`, `UniformTypeIdentifiers`
- **UI & GPU Frameworks**: `AppKit`, `UIKit`, `QuartzCore`, `Metal`, `MetalKit`, `MetalFX`, `MetalPerformanceShaders`, `MetalPerformanceShadersGraph`, `SceneKit`, `SpriteKit`, `WebKit`, `PDFKit`, `WidgetKit`, `ActivityKit`
- **Media, Intelligence & Platform Frameworks**: `AVFoundation`, `AVFAudio`, `AVKit`, `AudioToolbox`, `ARKit`, `ScreenCaptureKit`, `Vision`, `VisionKit`, `Speech`, `NaturalLanguage`, `FoundationModels`, `StoreKit`, `CloudKit`, `UserNotifications`, `GameController`, `GameKit`, and remaining Apple SDK framework packages (`Accessibility`, `CFNetwork`, `Contacts`, `EventKit`, `MapKit`, `Photos`, `Virtualization`, etc.).

## Usage

Add `opraying/objc2` to `moon.mod`:

```json
{
  "deps": {
    "opraying/objc2": "0.9.9"
  }
}
```

Example using `Foundation`, `CoreFoundation`, and `QuartzCore`:

```moonbit
fn main {
  let hello = @Foundation.NSString::of("hello, objc2")
  println("length=\{hello.length()} text=\{hello.to_string()}")

  let data = @Foundation.NSData::from_bytes(b"objc2")
  println("bytes=\{data.length()}")

  let arr = @Foundation.NSArray::of([hello])
  if arr.get_as(0) is Some(item) {
    let s : @Foundation.NSString = item
    println("first=\{s.to_string()}")
  }

  let layer = @QuartzCore.CAMetalLayer::new()
  layer.set_drawable_size(@CoreGraphics.CGSize::new(128.0, 64.0))
  layer.as_calayer().set_border_color_rgba(0.2, 0.4, 0.8, 1.0)
}
```

## Runtime & Platform Notes

- **Ownership & Errors**: Objective-C classes implement `@Objc2Runtime.ObjCObject`; CoreFoundation types implement `@Objc2Runtime.IsCFType` (`@Objc2Runtime.CFRetained[T]`). `NSError **` out-parameters and Objective-C exceptions raise `@Objc2Runtime.CocoaError`. APIs newer than the active deployment floor emit `@Objc2Runtime.require_os` checks and raise `CocoaError` on older OS versions.
- **Perceus Interior-Pointer Safety**: Never call unretained interior-pointer getters (such as raw `cg_color`, `cg_image`, `cg_path`, `cg_color_space`, or `bitmap_data`) on temporary expressions or last-use owners, because Perceus RC may release the owner before the raw pointer is consumed. Prefer scoped/owned helpers (`with_cg_color`, `retained_cg_color`, `with_cg_image`, `retained_cg_image`, `to_rgba_bytes`, `with_cg_path`, `with_bytes_raw`, `with_bitmap_data_raw`, `CALayer::set_border_color_rgba`) or guard with `defer @Objc2Runtime.keep_alive(owner)`.
- **Real-Time Threads**: MoonBit's native reference-counting runtime uses a scoped GIL in `Objc2Runtime` and must **never** be entered from a Mach real-time thread (`THREAD_TIME_CONSTRAINT_POLICY`, such as CoreAudio or AudioUnit render callbacks). Use `@Objc2Runtime.is_realtime_thread()` to detect RT threads, keep render callbacks in lock-free C/ObjC, and set `OBJC2_ABORT_ON_RT_GIL=1` during testing to trap any RT GIL acquisition.
- **App Building & Packaging**: For end-user macOS and iOS apps (`.app`, `.dmg`, `.pkg`, `macos-universal`, `.ipa`, code signing, notarization, Simulator/device deploy, and live watch-restart), declare `mx.toml` and use **`mx`** (`opraying/xtool`: `mx pack -t macos-arm64|macos-universal|ios-sim-arm64|ios-arm64`, `mx run`, `mx dev`, `mx check`).

## Changelog & License

See [CHANGELOG.md](CHANGELOG.md) for release notes and [LICENSE](LICENSE) for license details (Apache-2.0).

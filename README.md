# opraying/objc2

Apple platforms for MoonBit: macOS, iOS, tvOS, watchOS, visionOS, and Mac Catalyst. Generated packages cover the system frameworks. A hand-written runtime supplies objects, blocks, and a scoped lock around calls into the Objective-C runtime.

## Scripts

`./scripts/objc2-build.sh` is the entry point: `generate`, `check`, and `test`. `./scripts/ci.sh` is the full gate. `./scripts/new-app.sh` scaffolds an example. Commands and invariants are in `AGENTS.md`.

## Design

Frameworks are generated from the Apple SDK. The layering follows the Rust objc2 project: a runtime, a generated raw layer, and a typed overlay where strings and errors should be MoonBit values. The deployment floor is enforced by `scripts/min-os.env`. An API newer than that floor fails with `CocoaError` instead of crashing.

## Example

`examples/hello` is a headless Foundation smoke test. It builds a string, a data blob, and an array:

```moonbit
fn main {
  let hello = @Foundation.NSString::of("hello, objc2")
  println("length=\{hello.length()} text=\{hello.to_string()}")
  let data = @Foundation.NSData::from_bytes(b"objc2")
  println("bytes=\{data.length()}")
  let arr = @Foundation.NSArray::of([hello])
  println("count=\{arr.count()}")
}
```

`examples/showcase` opens a window with AppKit controls and a Metal view. `examples/menubar` is a menu-bar app. `examples/counter` and `examples/habits` are small interactive apps.

## Layers

`Objc2Runtime` is the runtime: objects, blocks, dispatch, and errors. Generated framework packages are the raw selectors and C functions. Typed helpers, such as `NSString::of`, accept and return MoonBit strings.

## Hand-written sources

Most top-level framework directories are generated bindings linked from the [`generated/`](generated/) submodule (`opraying/mbt-generated`, branch `objc2`). Focus edits on the hand-written core and generator:

- [Objc2Encode/](Objc2Encode/) — Objective-C type encoding (`@encode`).
- [Objc2Runtime/](Objc2Runtime/) — runtime spine: objects, blocks, class declaration, `CocoaError`, and async bridges.
- [Objc2Tools/](Objc2Tools/) — libclang IR parser and MoonBit/Objective-C binding generator (`TRANSLATOR.md`).
- [Dispatch/](Dispatch/) and [Sqlite3/](Sqlite3/) — hand-written GCD and SQLite wrappers.
- Primary typed overlays (non-`*.generated.*` files): [Foundation/](Foundation/), [AppKit/](AppKit/), [UIKit/](UIKit/), [CoreFoundation/](CoreFoundation/), [CoreGraphics/](CoreGraphics/), [CoreText/](CoreText/), [CoreVideo/](CoreVideo/), [IOSurface/](IOSurface/), [QuartzCore/](QuartzCore/), [Security/](Security/), [Network/](Network/).
- [scripts/](scripts/) — build/CI entry points ([`objc2-build.sh`](scripts/objc2-build.sh), [`prebuild.mjs`](scripts/prebuild.mjs), [`min-os.env`](scripts/min-os.env)).

## License

Apache-2.0. Copyright the opraying contributors.

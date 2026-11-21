# opraying/objc2

MoonBit bindings to Apple's Objective-C runtime and system frameworks (`libobjc` + SDK-generated facades).

## Platform requirements

- macOS with Xcode (links Apple frameworks via `scripts/prebuild.py`)
- MoonBit toolchain (`moon`) and Python 3
- Cross-builds and tests for iOS, tvOS, watchOS, and visionOS Simulators as well as Mac Catalyst

## Quick Start

Add `opraying/objc2` in your `moon.mod` (or resolve a local checkout / unpacked SDK via `moon.work`):

```
// moon.mod
import {
  "opraying/objc2@0.1.0",
}
```

```
// moon.pkg
import {
  "opraying/objc2/Objc2Runtime",
  "opraying/objc2/Foundation",
}
pkgtype(kind: "executable")
supported_targets = "native"
```

Run the included smoke example or scaffold a new example app:

```bash
moon run examples/hello --target native
./scripts/new-app.sh my-app
```

## Key packages

Each framework package links to its reference in the [Apple Developer Documentation](https://developer.apple.com/documentation/):

- [Foundation](Foundation/README.md) — [Apple Documentation](https://developer.apple.com/documentation/foundation)
- [AppKit](AppKit/README.md) — [Apple Documentation](https://developer.apple.com/documentation/appkit)
- [UIKit](UIKit/README.md) — [Apple Documentation](https://developer.apple.com/documentation/uikit)
- [Metal](Metal/README.md) — [Apple Documentation](https://developer.apple.com/documentation/metal)

## Examples

- [hello](examples/hello) — headless macOS smoke test (Foundation, CoreFoundation, CoreGraphics, QuartzCore, Metal, CoreVideo, IOSurface).
- [showcase](examples/showcase) — macOS window with AppKit controls and a Metal shader view.
- [menubar](examples/menubar) — macOS menu-bar utility using AppKit, IOKit, Dispatch, and UserNotifications.
- [sdk-consumer](examples/sdk-consumer) — minimal workspace consumer app importing `opraying/objc2`.

## Documentation

- [BUILD.md](BUILD.md) — generate, test, simulator, and SDK packaging guide
- [Objc2Tools/TRANSLATOR.md](Objc2Tools/TRANSLATOR.md) — header translator internals and skip triage
- [AGENTS.md](AGENTS.md) — repository layout and contributor / agent notes

## License

[Apache-2.0](LICENSE)

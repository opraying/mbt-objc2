// MoonBit Objective-C runtime. C/ObjC talks to libobjc; generated
// framework facades come from Objc2Tools. No Rust dependency.
//
// Shipping: BUILD.md ("Shipping"). Packaging filter: .moonignore.

name = "opraying/objc2"

version = "0.9.8"

repository = "https://github.com/opraying/mbt-objc2"

readme = "README.md"

license = "Apache-2.0"

keywords = [ "objc", "objective-c", "moonbit", "macos" ]

preferred_target = "native"

// Records compatibility. Does not select the default (`preferred_target` does).

supported_targets = "native"

description = "libobjc runtime + generated ObjC facades for MoonBit"

// Per-platform framework link flags (OBJC2_TARGET). See scripts/prebuild.mbtx.

options(
  "--moonbit-unstable-prebuild": "scripts/prebuild.mbtx",
)

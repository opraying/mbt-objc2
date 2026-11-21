// MoonBit Objective-C runtime. C/ObjC talks to libobjc; generated
// framework facades come from Objc2Tools. No Rust dependency.
//
// Shipping: BUILD.md ("Shipping"). Packaging filter: .moonignore.
//
// TODO(publish): registry name must become `author/objc2` before
// `moon publish` or `moon add`. Do not rename yet — every `"objc2/..."`
// import changes with it.
// TODO(publish): set `repository` to the public git URL. `moon package`
// rejects an empty repository. Do not invent a URL.

name = "objc2"

version = "0.1.0"

readme = "README.md"

license = "Apache-2.0"

keywords = [ "objc", "objective-c", "moonbit", "macos" ]

preferred_target = "native"

// Records compatibility. Does not select the default (`preferred_target` does).
supported_targets = "native"

description = "libobjc runtime + generated ObjC facades for MoonBit"

// Per-platform framework link flags (OBJC2_TARGET). See scripts/prebuild.py.

options(
  "--moonbit-unstable-prebuild": "scripts/prebuild.py",
)

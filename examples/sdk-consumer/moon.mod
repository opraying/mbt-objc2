// Minimal app inside the opraying/objc2 workspace.
// moon.work resolves "opraying/objc2" from the repo root (version pin is ignored).

name = "demo/sdk-consumer"

version = "0.1.0"

import {
  "opraying/objc2@0.1.0",
}

preferred_target = "native"

supported_targets = "native"

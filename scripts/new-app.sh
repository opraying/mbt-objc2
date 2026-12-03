#!/usr/bin/env bash
# Scaffold a minimal runnable AppKit counter app under examples/<name>/.
# Usage: ./scripts/new-app.sh <name>
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ $# -ne 1 ]]; then
  echo "Usage: ./scripts/new-app.sh <name>" >&2
  exit 1
fi

NAME="$1"
if [[ ! "${NAME}" =~ ^[a-zA-Z0-9_-]+$ ]]; then
  echo "error: app name must match ^[a-zA-Z0-9_-]+$ (got '${NAME}')" >&2
  exit 1
fi

DIR="examples/${NAME}"
if [[ -e "${DIR}" ]]; then
  echo "error: ${DIR} already exists" >&2
  exit 1
fi

mkdir -p "${DIR}"

cat > "${DIR}/moon.pkg" <<'EOF'
import {
  "opraying/objc2/Objc2Runtime",
  "opraying/objc2/Foundation",
  "opraying/objc2/CoreGraphics",
  "opraying/objc2/AppKit",
}

pkgtype(kind: "executable")

supported_targets = "native"
EOF

cat > "${DIR}/main.mbt" <<EOF
///|
fn smoke_requested() -> Bool {
  let info = @Foundation.NSProcessInfo::process_info()
  let mut by_arg = false
  for s in info.arguments().iter() {
    if s.to_string() == "--smoke" {
      by_arg = true
    }
  }
  let by_env = match info.environment().get(@Foundation.NSString::of("OBJC2_SMOKE")) {
    Some(v) => v.to_string() == "1"
    None => false
  }
  by_arg || by_env
}

///|
fn main {
  let count = Ref(0)
  let sub_ref : Ref[@Objc2Runtime.Subscription?] = Ref(None)
  @AppKit.run_app(
    on_launch=fn(mtm) {
      let style = @AppKit.NSWindowStyleMask::titled() |
        @AppKit.NSWindowStyleMask::closable()
      let win = @AppKit.NSWindow::buffered_rect_on_main(
        mtm,
        @CoreGraphics.CGRect::new(0.0, 0.0, 320.0, 160.0),
        style,
      )
      win.set_title("${NAME}")
      let root = @AppKit.NSView::with_frame_on_main(
        mtm,
        @CoreGraphics.CGRect::new(0.0, 0.0, 320.0, 160.0),
      )
      let label = @AppKit.NSTextField::label("Count: 0")
      label.as_nsview().set_frame(@CoreGraphics.CGRect::new(24.0, 96.0, 272.0, 28.0))
      let button = @AppKit.NSButton::button_with_title("Increment")
      button.as_nsview().set_frame(@CoreGraphics.CGRect::new(24.0, 44.0, 140.0, 32.0))
      let sub = button.as_nscontrol().on_action(fn(_sender) {
        count.val += 1
        label.as_nscontrol().set_string_value("Count: \{count.val}")
      })
      sub_ref.val = Some(sub)
      root.add_subview(label.as_nsview())
      root.add_subview(button.as_nsview())
      win.set_content_view(Some(root))
      if smoke_requested() {
        button.as_nscontrol().perform_click()
        button.as_nscontrol().perform_click()
        let text = label.as_nscontrol().string_value()
        if text != "Count: 2" {
          abort("${NAME} smoke expected Count: 2, got: \{text}")
        }
        println("${NAME} smoke: ok (\{text})")
        @Objc2Runtime.dispatch_main(fn() { @AppKit.ns_app().stop_and_wake() })
      } else {
        win.make_key_and_order_front()
      }
    },
    on_terminate=fn() {
      match sub_ref.val {
        Some(s) => s.cancel()
        None => ()
      }
      sub_ref.val = None
    },
    activation_policy=@AppKit.NSApplicationActivationPolicy::regular(),
  )
}
EOF

echo "Created ${DIR}/ (run: ./scripts/objc2-build.sh run ${DIR}; bundle .app: ./scripts/objc2-build.sh bundle ${DIR} --run)"

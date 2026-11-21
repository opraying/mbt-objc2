# examples/menubar

A macOS menu-bar utility written against the generated bindings and
`Objc2Runtime` only (no hand-written C, no translator changes). It exists to
validate the bindings in a real app.

## What it does

An `NSStatusItem` titled `objc2 <uptime>` (updated every second by an
`NSTimer` Block) with an `NSMenu`:

| Item | APIs |
| --- | --- |
| Host, macOS, Uptime, Memory, CPU, Thermal, Low power | `NSProcessInfo`, `NSDateComponentsFormatter`, `NSByteCountFormatter` |
| Power (battery %, charging, time left) | IOKit `IOPSCopyPowerSourcesInfo` / `IOPSCopyPowerSourcesList` / `IOPSGetPowerSourceDescription`, toll-free bridged to `NSDictionary` |
| Refresh | re-reads the rows (also on `menuWillOpen:`, `NSMenuDelegate`) |
| Copy info | `NSPasteboard` (general pasteboard; smoke mode uses a private unique one) |
| Watch ~/Downloads | `@Dispatch.DispatchSource::watch_path` (vnode source, main queue) + `NSFileManager` listing diff; each new file posts a local notification via `UserNotifications` (denied permission is tolerated) |
| Open Activity Monitor | `NSWorkspace` `URLForApplicationWithBundleIdentifier:` + `openApplicationAtURL:configuration:completionHandler:` |
| Quit | `-[NSApplication terminate:]` |

Every action item targets one `define_class`'d `NSObject` subclass
(`Obc2MenubarController`) whose IMPs are MoonBit closures (`Methods`);
it is also the menu's `NSMenuDelegate`. Completion handlers are typed
MoonBit closures (the generated method builds a `block_main_*` Block, so the
callback runs on the main queue); smoke mode uses the generated `*_async`
companions under `run_async_with_runloop`.

## Run

```bash
# interactive: look for "objc2 ..." in the menu bar, Quit from its menu
moon run examples/menubar --target native

# headless smoke: builds the whole UI, drives each action once through the
# real target-action path (-[NSMenu performActionForItemAtIndex:]), then
# runs NSApplication.run for 1.5 s, prints results, exits 0 (non-zero on a
# failed check)
moon run examples/menubar --target native -- --smoke
OBJC2_SMOKE=1 moon run examples/menubar --target native
```

Smoke-mode details:

- Copy info writes to a unique pasteboard, so your clipboard is untouched.
- Watch runs against a fresh temp directory (vnode source), writes a file and
  expects the watcher to report it. `~/Downloads` is only listed.
- Activity Monitor is resolved, not launched. `OBJC2_MENUBAR_OPEN=1` also
  launches it in the background through the completion-handler path (and
  closes it again if smoke started it).
- Quit records the request instead of calling `terminate:`.

## Notifications need a bundle

`+[UNUserNotificationCenter currentNotificationCenter]` throws inside a
`dispatch_once` when the process has no bundle identifier, which kills the
process. `moon run` builds a bare executable, so the app
uses `UNUserNotificationCenter::current_checked()` (`None` there) and only
logs them. To exercise them, wrap the
binary in a minimal bundle:

```bash
exe=_build/native/debug/build/opraying/objc2/examples/menubar/menubar.exe
app=/tmp/ObjC2Menubar.app
mkdir -p $app/Contents/MacOS && cp $exe $app/Contents/MacOS/menubar
cat > $app/Contents/Info.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.objc2.menubar</string>
<key>CFBundleExecutable</key><string>menubar</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
EOF
codesign -s - --force $app
$app/Contents/MacOS/menubar --smoke
```

An ad-hoc-signed bundle is refused (`UNErrorDomain(1): Notifications are not
allowed for this application`); the app reports "permission denied" and
carries on. `OBJC2_MENUBAR_FORCE_UN=1` calls the raw `current_notification_center()` (crashes when
unbundled, by design of the finding).

Link flags come from `scripts/prebuild.py` (imports: Objc2Runtime,
Foundation, CoreFoundation, AppKit, Dispatch, IOKit, UserNotifications);
`moon.pkg` carries none.

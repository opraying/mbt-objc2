// Swift bridge for WidgetKit's app-side API (Swift-only): ask the system to
// reload widget timelines / controls and list the widgets the user added.
// The widgets themselves are SwiftUI in the app's widget extension (out of
// scope here). Compiled by scripts/prebuild.mbtx into
// $MOON_BUILD_DIR/swift/<target>/libWidgetKitSwift.a; WidgetKit autolinks where it
// exists (not on tvOS), weak-linked (visionOS 26+).

import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

@_silgen_name("objc2_unwrap")
func objc2_unwrap(_ handle: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer?

typealias Objc2Done = @convention(block) (AnyObject?, NSError?) -> Void

private func string(_ handle: UnsafeMutableRawPointer?) -> String? {
  guard let raw = objc2_unwrap(handle) else { return nil }
  return (Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue() as? NSString).map { $0 as String }
}

private func block(_ handle: UnsafeMutableRawPointer?) -> Objc2Done? {
  guard let raw = objc2_unwrap(handle) else { return nil }
  let obj = Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue()
  return unsafeBitCast(obj, to: Objc2Done.self)
}

@_cdecl("objc2_wk_supported")
public func objc2_wk_supported() -> Bool {
  #if canImport(WidgetKit)
  if #available(visionOS 26.0, *) { return true }
  return false
  #else
  return false
  #endif
}

/// `kind` null: reload every timeline.
@_cdecl("objc2_wk_reload_timelines")
public func objc2_wk_reload_timelines(_ kind: UnsafeMutableRawPointer?) {
  #if canImport(WidgetKit)
  if #available(visionOS 26.0, *) {
    if let k = string(kind) {
      WidgetCenter.shared.reloadTimelines(ofKind: k)
    } else {
      WidgetCenter.shared.reloadAllTimelines()
    }
  }
  #endif
}

@_cdecl("objc2_wk_invalidate_recommendations")
public func objc2_wk_invalidate_recommendations() {
  #if canImport(WidgetKit) && !os(macOS)
  if #available(visionOS 26.0, *) {
    WidgetCenter.shared.invalidateConfigurationRecommendations()
  }
  #endif
}

/// Controls (Control Center / Lock Screen / Action button, iOS 18+).
/// `kind` null: reload all. Returns false where controls do not exist.
@_cdecl("objc2_wk_reload_controls")
public func objc2_wk_reload_controls(_ kind: UnsafeMutableRawPointer?) -> Bool {
  #if canImport(WidgetKit) && (os(iOS) || os(macOS) || os(watchOS))
  if #available(iOS 18.0, macOS 26.0, watchOS 26.0, *) {
    if let k = string(kind) {
      ControlCenter.shared.reloadControls(ofKind: k)
    } else {
      ControlCenter.shared.reloadAllControls()
    }
    return true
  }
  #endif
  return false
}

/// `WidgetCenter.currentConfigurations()`: completes with a JSON string
/// `[{"kind": ..., "family": ...}]`.
@_cdecl("objc2_wk_current_configurations")
public func objc2_wk_current_configurations(_ done: UnsafeMutableRawPointer?) {
  guard let done = block(done) else { return }
  #if canImport(WidgetKit)
  if #available(visionOS 26.0, *) {
    WidgetCenter.shared.getCurrentConfigurations { result in
      switch result {
      case .success(let infos):
        let list = infos.map { ["kind": $0.kind, "family": String(describing: $0.family)] }
        let data = (try? JSONSerialization.data(withJSONObject: list)) ?? Data("[]".utf8)
        done(String(decoding: data, as: UTF8.self) as NSString, nil)
      case .failure(let error):
        done(nil, error as NSError)
      }
    }
    return
  }
  #endif
  done("[]" as NSString, nil)
}
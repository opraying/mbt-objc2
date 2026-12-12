// Swift bridge for ActivityKit (Live Activities, Swift-only, iOS).
// Compiled by scripts/prebuild.mbtx into $MOON_BUILD_DIR/swift/<target>/
// libActivityKitSwift.a. ActivityKit (iOS 16.2 API) is below the iOS
// floor; on every other platform the bridge reports "unsupported".
//
// Activities use `Objc2ActivityAttributes` (Objc2ActivityAttributes.swift);
// maps cross as JSON strings (`[String: String]`). Conventions as in the
// other bridges (BUILD.md, "Swift-only frameworks"): handles via
// objc2_unwrap / objc2_wrap_claimed, async work completes an AsyncBox
// `(id, NSError *)` block, repeating callbacks arrive on the main queue.

import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

@_silgen_name("objc2_unwrap")
func objc2_unwrap(_ handle: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer?

@_silgen_name("objc2_wrap_claimed")
func objc2_wrap_claimed(_ owned: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer?

typealias Objc2Done = @convention(block) (AnyObject?, NSError?) -> Void

private func object<T: AnyObject>(_ handle: UnsafeMutableRawPointer?, as _: T.Type) -> T? {
  guard let raw = objc2_unwrap(handle) else { return nil }
  return Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue() as? T
}

private func block(_ handle: UnsafeMutableRawPointer?) -> Objc2Done? {
  guard let raw = objc2_unwrap(handle) else { return nil }
  let obj = Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue()
  return unsafeBitCast(obj, to: Objc2Done.self)
}

private func wrap(_ obj: AnyObject?) -> UnsafeMutableRawPointer? {
  guard let obj else { return objc2_wrap_claimed(nil) }
  return objc2_wrap_claimed(Unmanaged.passRetained(obj).toOpaque())
}

private func string(_ handle: UnsafeMutableRawPointer?) -> String? {
  object(handle, as: NSString.self).map { $0 as String }
}

private func error(_ code: Int, _ message: String) -> NSError {
  NSError(domain: "objc2.ActivityKit", code: code, userInfo: [NSLocalizedDescriptionKey: message])
}

private func decodeMap(_ handle: UnsafeMutableRawPointer?) -> [String: String]? {
  guard let s = string(handle), let data = s.data(using: .utf8) else { return nil }
  return try? JSONDecoder().decode([String: String].self, from: data)
}

private func encodeMap(_ m: [String: String]) -> NSString {
  let data = (try? JSONEncoder().encode(m)) ?? Data("{}".utf8)
  return String(decoding: data, as: UTF8.self) as NSString
}

private func hex(_ data: Data) -> NSString {
  data.map { String(format: "%02x", $0) }.joined() as NSString
}

private func date(_ seconds: Double) -> Date? {
  seconds.isNaN ? nil : Date(timeIntervalSince1970: seconds)
}

final class Objc2LiveActivity: NSObject, @unchecked Sendable {
  let activity: Any
  init(_ activity: Any) { self.activity = activity }
}

final class Objc2ActivityObserver: NSObject {
  var tasks: [Task<Void, Never>] = []
  deinit { tasks.forEach { $0.cancel() } }
}

#if canImport(ActivityKit) && os(iOS)
typealias Objc2Activity = Activity<Objc2ActivityAttributes>

private func activity(_ handle: UnsafeMutableRawPointer?) -> Objc2Activity? {
  object(handle, as: Objc2LiveActivity.self)?.activity as? Objc2Activity
}

private func stateCode(_ s: ActivityState) -> Int32 {
  switch s {
  case .active: return 0
  case .ended: return 1
  case .dismissed: return 2
  case .stale: return 3
  case .pending: return 4
  @unknown default: return 5
  }
}
#endif

/// -1 unsupported platform, 0 disabled by the user, 1 enabled.
@_cdecl("objc2_ak_enabled")
public func objc2_ak_enabled() -> Int32 {
  #if canImport(ActivityKit) && os(iOS)
  return ActivityAuthorizationInfo().areActivitiesEnabled ? 1 : 0
  #else
  return -1
  #endif
}

@_cdecl("objc2_ak_frequent_pushes_enabled")
public func objc2_ak_frequent_pushes_enabled() -> Bool {
  #if canImport(ActivityKit) && os(iOS)
  return ActivityAuthorizationInfo().frequentPushesEnabled
  #else
  return false
  #endif
}

/// Start a Live Activity. `stale` is seconds since 1970 (NaN: none);
/// `push` requests an APNs push token. Completes with an activity box.
@_cdecl("objc2_ak_request")
public func objc2_ak_request(
  _ kind: UnsafeMutableRawPointer?, _ attributes: UnsafeMutableRawPointer?,
  _ state: UnsafeMutableRawPointer?, _ stale: Double, _ relevance: Double, _ push: Bool,
  _ done: UnsafeMutableRawPointer?
) {
  guard let done = block(done) else { return }
  #if canImport(ActivityKit) && os(iOS)
  let attrs = Objc2ActivityAttributes(kind: string(kind) ?? "", values: decodeMap(attributes) ?? [:])
  let content = ActivityContent(
    state: Objc2ActivityAttributes.ContentState(values: decodeMap(state) ?? [:]),
    staleDate: date(stale), relevanceScore: relevance)
  do {
    let a = try Objc2Activity.request(attributes: attrs, content: content, pushType: push ? .token : nil)
    done(Objc2LiveActivity(a), nil)
  } catch {
    done(nil, error as NSError)
  }
  #else
  done(nil, error(1, "Live Activities need iOS (ActivityKit)"))
  #endif
}

/// Every running activity of this app (`Activity.activities`): NSArray.
@_cdecl("objc2_ak_activities")
public func objc2_ak_activities() -> UnsafeMutableRawPointer? {
  #if canImport(ActivityKit) && os(iOS)
  return wrap(Objc2Activity.activities.map { Objc2LiveActivity($0) } as NSArray)
  #else
  return wrap(NSArray())
  #endif
}

/// String fields: 0 id, 1 kind, 2 attributes JSON, 3 content-state JSON,
/// 4 push token (hex) or null.
@_cdecl("objc2_ak_activity_string")
public func objc2_ak_activity_string(_ a: UnsafeMutableRawPointer?, _ field: Int32) -> UnsafeMutableRawPointer? {
  #if canImport(ActivityKit) && os(iOS)
  guard let a = activity(a) else { return wrap(nil) }
  switch field {
  case 0: return wrap(a.id as NSString)
  case 1: return wrap(a.attributes.kind as NSString)
  case 2: return wrap(encodeMap(a.attributes.values))
  case 3: return wrap(encodeMap(a.content.state.values))
  default: return wrap(a.pushToken.map(hex))
  }
  #else
  return wrap(nil)
  #endif
}

/// 0 active, 1 ended, 2 dismissed, 3 stale, 4 pending, 5 other.
@_cdecl("objc2_ak_activity_state")
public func objc2_ak_activity_state(_ a: UnsafeMutableRawPointer?) -> Int32 {
  #if canImport(ActivityKit) && os(iOS)
  return activity(a).map { stateCode($0.activityState) } ?? 5
  #else
  return 5
  #endif
}

/// Update the content state; `alert_title` / `alert_body` (both non-null)
/// light up the screen with an alert.
@_cdecl("objc2_ak_update")
public func objc2_ak_update(
  _ a: UnsafeMutableRawPointer?, _ state: UnsafeMutableRawPointer?, _ stale: Double,
  _ relevance: Double, _ alertTitle: UnsafeMutableRawPointer?, _ alertBody: UnsafeMutableRawPointer?,
  _ done: UnsafeMutableRawPointer?
) {
  guard let done = block(done) else { return }
  #if canImport(ActivityKit) && os(iOS)
  guard let a = activity(a) else {
    done(nil, error(2, "update: not a Live Activity"))
    return
  }
  let content = ActivityContent(
    state: Objc2ActivityAttributes.ContentState(values: decodeMap(state) ?? [:]),
    staleDate: date(stale), relevanceScore: relevance)
  var alert: AlertConfiguration? = nil
  if let t = string(alertTitle), let b = string(alertBody) {
    alert = AlertConfiguration(
      title: LocalizedStringResource(stringLiteral: t), body: LocalizedStringResource(stringLiteral: b),
      sound: .default)
  }
  Task.detached {
    await a.update(content, alertConfiguration: alert)
    done(nil, nil)
  }
  #else
  done(nil, error(1, "Live Activities need iOS (ActivityKit)"))
  #endif
}

/// End it. `state` JSON or null (keep the last content); `dismissal`
/// 0 default, 1 immediate, 2 after `at` (seconds since 1970).
@_cdecl("objc2_ak_end")
public func objc2_ak_end(
  _ a: UnsafeMutableRawPointer?, _ state: UnsafeMutableRawPointer?, _ dismissal: Int32,
  _ at: Double, _ done: UnsafeMutableRawPointer?
) {
  guard let done = block(done) else { return }
  #if canImport(ActivityKit) && os(iOS)
  guard let a = activity(a) else {
    done(nil, error(2, "end: not a Live Activity"))
    return
  }
  let content = decodeMap(state).map {
    ActivityContent(state: Objc2ActivityAttributes.ContentState(values: $0), staleDate: nil)
  }
  let policy: ActivityUIDismissalPolicy
  switch dismissal {
  case 1: policy = .immediate
  case 2: policy = .after(date(at) ?? Date())
  default: policy = .default
  }
  Task.detached {
    await a.end(content, dismissalPolicy: policy)
    done(nil, nil)
  }
  #else
  done(nil, error(1, "Live Activities need iOS (ActivityKit)"))
  #endif
}

/// Observe one activity: `callback(event, value)` on the main queue with
/// event "state" (value: the state code as a string), "content" (state
/// JSON) or "push_token" (hex). Returns an observer; dropping or cancelling
/// it stops observing.
@_cdecl("objc2_ak_observe")
public func objc2_ak_observe(_ a: UnsafeMutableRawPointer?, _ callback: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
  let observer = Objc2ActivityObserver()
  #if canImport(ActivityKit) && os(iOS)
  guard let a = activity(a), let raw = objc2_unwrap(callback) else { return wrap(observer) }
  let cbObj = Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue()
  let cb = unsafeBitCast(cbObj, to: (@convention(block) (AnyObject?, AnyObject?) -> Void).self)
  func send(_ event: String, _ value: NSString?) {
    DispatchQueue.main.async { cb(event as NSString, value) }
  }
  observer.tasks.append(Task.detached {
    for await s in a.activityStateUpdates { send("state", "\(stateCode(s))" as NSString) }
  })
  observer.tasks.append(Task.detached {
    for await c in a.contentUpdates { send("content", encodeMap(c.state.values)) }
  })
  observer.tasks.append(Task.detached {
    for await t in a.pushTokenUpdates { send("push_token", hex(t)) }
  })
  #endif
  return wrap(observer)
}

/// Push-to-start tokens (iOS 17.2+): `callback("push_to_start_token", hex)`
/// on the main queue whenever the token changes.
@_cdecl("objc2_ak_observe_push_to_start")
public func objc2_ak_observe_push_to_start(_ callback: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
  let observer = Objc2ActivityObserver()
  #if canImport(ActivityKit) && os(iOS)
  if #available(iOS 17.2, *), let raw = objc2_unwrap(callback) {
    let cbObj = Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue()
    let cb = unsafeBitCast(cbObj, to: (@convention(block) (AnyObject?, AnyObject?) -> Void).self)
    observer.tasks.append(Task.detached {
      for await t in Objc2Activity.pushToStartTokenUpdates {
        let h = hex(t) as String
        DispatchQueue.main.async { cb("push_to_start_token" as NSString, h as NSString) }
      }
    })
  }
  #endif
  return wrap(observer)
}

@_cdecl("objc2_ak_observer_cancel")
public func objc2_ak_observer_cancel(_ o: UnsafeMutableRawPointer?) {
  guard let observer = object(o, as: Objc2ActivityObserver.self) else { return }
  observer.tasks.forEach { $0.cancel() }
  observer.tasks = []
}
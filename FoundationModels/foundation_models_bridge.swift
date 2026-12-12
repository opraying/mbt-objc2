// Swift bridge for FoundationModels (Swift-only, macOS / iOS / visionOS 26+).
// Compiled by scripts/prebuild.mbtx into $MOON_BUILD_DIR/swift/<target>/
// libFoundationModelsSwift.a, weak-linked: every use is behind
// `if #available`, so the binary loads on the deployment floor.
//
// Conventions shared with the MoonBit side (foundation_models.mbt):
// - Objects cross as MoonBit Objc2Runtime handles (`Object` / `Block`);
//   `objc2_unwrap` turns one into the raw `id`, `objc2_wrap_claimed` turns a
//   +1 `id` into a new handle.
// - Async work completes an Objc2Runtime `AsyncBox` block
//   `(id _Nullable result, NSError * _Nullable error)`; MoonBit awaits it.

import Foundation
#if canImport(FoundationModels) && (os(macOS) || os(iOS) || os(visionOS))
import FoundationModels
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

private func unavailableError(_ what: String) -> NSError {
  NSError(
    domain: "objc2.FoundationModels", code: 1,
    userInfo: [NSLocalizedDescriptionKey: "\(what) requires FoundationModels (macOS / iOS / visionOS 26)"])
}

/// Holds a `LanguageModelSession` as an Objective-C object so MoonBit owns it
/// through an ordinary Objc2Runtime handle (released when dropped).
final class Objc2FMSession: NSObject {
  let session: AnyObject
  init(_ session: AnyObject) { self.session = session }
}

/// 0 available, 1 device not eligible, 2 Apple Intelligence not enabled,
/// 3 model not ready, 4 unavailable for another reason, 5 framework missing.
@_cdecl("objc2_fm_availability")
public func objc2_fm_availability() -> Int32 {
  #if canImport(FoundationModels) && (os(macOS) || os(iOS) || os(visionOS))
  if #available(macOS 26.0, iOS 26.0, visionOS 26.0, *) {
    switch SystemLanguageModel.default.availability {
    case .available: return 0
    case .unavailable(.deviceNotEligible): return 1
    case .unavailable(.appleIntelligenceNotEnabled): return 2
    case .unavailable(.modelNotReady): return 3
    case .unavailable: return 4
    }
  }
  #endif
  return 5
}

/// A new session (+1, wrapped), or a null handle when FoundationModels is
/// missing. `instructions` is an NSString handle or null.
@_cdecl("objc2_fm_session_new")
public func objc2_fm_session_new(_ instructions: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
  #if canImport(FoundationModels) && (os(macOS) || os(iOS) || os(visionOS))
  if #available(macOS 26.0, iOS 26.0, visionOS 26.0, *) {
    let text = object(instructions, as: NSString.self).map { $0 as String }
    let s = text.map { LanguageModelSession(instructions: $0) } ?? LanguageModelSession()
    let box = Objc2FMSession(s)
    return objc2_wrap_claimed(Unmanaged.passRetained(box).toOpaque())
  }
  #endif
  return objc2_wrap_claimed(nil)
}

@_cdecl("objc2_fm_session_is_responding")
public func objc2_fm_session_is_responding(_ session: UnsafeMutableRawPointer?) -> Bool {
  #if canImport(FoundationModels) && (os(macOS) || os(iOS) || os(visionOS))
  if #available(macOS 26.0, iOS 26.0, visionOS 26.0, *),
    let s = object(session, as: Objc2FMSession.self)?.session as? LanguageModelSession
  {
    return s.isResponding
  }
  #endif
  return false
}

/// `respond(to:)` on a Swift task; completes `done` with the reply text
/// (NSString) or the error. The returned `NSProgress`-like cancel target is
/// not exposed yet: cancelling the MoonBit await abandons the reply.
@_cdecl("objc2_fm_session_respond")
public func objc2_fm_session_respond(
  _ session: UnsafeMutableRawPointer?, _ prompt: UnsafeMutableRawPointer?,
  _ done: UnsafeMutableRawPointer?
) {
  guard let done = block(done) else { return }
  let text = object(prompt, as: NSString.self).map { $0 as String } ?? ""
  #if canImport(FoundationModels) && (os(macOS) || os(iOS) || os(visionOS))
  if #available(macOS 26.0, iOS 26.0, visionOS 26.0, *),
    let s = object(session, as: Objc2FMSession.self)?.session as? LanguageModelSession
  {
    Task.detached {
      do {
        let reply = try await s.respond(to: text)
        done(reply.content as NSString, nil)
      } catch {
        done(nil, error as NSError)
      }
    }
    return
  }
  #endif
  done(nil, unavailableError("LanguageModelSession.respond"))
}

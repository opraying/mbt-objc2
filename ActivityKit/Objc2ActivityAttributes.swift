// The ActivityAttributes type every MoonBit Live Activity uses.
//
// ActivityKit pairs an app's `Activity<T>` with the widget extension's
// `ActivityConfiguration(for: T.self)` by the type's name, so the widget
// extension (Swift + SwiftUI, owned by the app) must compile this same
// declaration: add this file to the widget extension target unchanged.
//
// `kind` says which of the app's Live Activity designs to draw; static
// attributes and the changing content state are string maps, set from
// MoonBit (`@ActivityKit.LiveActivity::request` / `update`).

#if canImport(ActivityKit) && os(iOS)
import ActivityKit

public struct Objc2ActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    public var values: [String: String]
    public init(values: [String: String]) { self.values = values }
  }

  public var kind: String
  public var values: [String: String]

  public init(kind: String, values: [String: String]) {
    self.kind = kind
    self.values = values
  }
}
#endif

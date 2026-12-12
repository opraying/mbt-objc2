// Swift bridge for StoreKit 2 (Product / Transaction / AppStore: Swift-only).
// Compiled by scripts/prebuild.mbtx into $MOON_BUILD_DIR/swift/<target>/
// libStoreKitSwift.a. StoreKit 2 is older than every deployment floor
// (iOS 15 / macOS 12), so it is linked normally (no weak linking).
//
// Conventions (shared with FoundationModels / CryptoKit, see BUILD.md):
// - Objects cross as Objc2Runtime handles; `objc2_unwrap` gives the raw
//   `id`, `objc2_wrap_claimed` turns a +1 `id` into a new handle.
// - Swift values (Product, VerificationResult<Transaction>) live in small
//   NSObject boxes so MoonBit owns them through ordinary handles.
// - Async calls complete an AsyncBox `(id, NSError *)` block.
// - Repeating callbacks (Transaction.updates) are delivered on the main
//   queue: MoonBit code only runs on the main thread.

import Foundation
import StoreKit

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
  NSError(domain: "objc2.StoreKit", code: code, userInfo: [NSLocalizedDescriptionKey: message])
}

private func typeCode(_ t: Product.ProductType) -> Int32 {
  switch t {
  case .consumable: return 0
  case .nonConsumable: return 1
  case .autoRenewable: return 2
  case .nonRenewable: return 3
  default: return 4
  }
}

final class Objc2SKProduct: NSObject, @unchecked Sendable {
  let product: Product
  init(_ product: Product) { self.product = product }
}

/// A `VerificationResult<Transaction>`: the transaction plus whether
/// StoreKit verified its JWS signature.
final class Objc2SKTransaction: NSObject, @unchecked Sendable {
  let transaction: Transaction
  let verificationError: String?
  init(_ result: VerificationResult<Transaction>) {
    switch result {
    case .verified(let t):
      transaction = t
      verificationError = nil
    case .unverified(let t, let e):
      transaction = t
      verificationError = String(describing: e)
    }
  }
}

/// `Product.PurchaseResult`: kind 0 success, 1 user cancelled, 2 pending.
final class Objc2SKPurchaseResult: NSObject, @unchecked Sendable {
  let kind: Int32
  let transaction: Objc2SKTransaction?
  init(kind: Int32, transaction: Objc2SKTransaction?) {
    self.kind = kind
    self.transaction = transaction
  }
}

final class Objc2SKListener: NSObject {
  var task: Task<Void, Never>?
  deinit { task?.cancel() }
}

// MARK: - Product

/// `Product.products(for:)`; `ids` is newline-separated. Completes with an
/// NSArray of product boxes (unknown ids are simply absent).
@_cdecl("objc2_sk2_products")
public func objc2_sk2_products(_ ids: UnsafeMutableRawPointer?, _ done: UnsafeMutableRawPointer?) {
  guard let done = block(done) else { return }
  let list = (string(ids) ?? "").split(separator: "\n").map(String.init)
  Task.detached {
    do {
      let products = try await Product.products(for: list)
      done(products.map { Objc2SKProduct($0) } as NSArray, nil)
    } catch {
      done(nil, error as NSError)
    }
  }
}

/// String fields: 0 id, 1 displayName, 2 description, 3 displayPrice,
/// 4 price (decimal), 5 currency code, 6 JSON representation.
@_cdecl("objc2_sk2_product_string")
public func objc2_sk2_product_string(_ p: UnsafeMutableRawPointer?, _ field: Int32) -> UnsafeMutableRawPointer? {
  guard let product = object(p, as: Objc2SKProduct.self)?.product else { return wrap(nil) }
  let s: String
  switch field {
  case 0: s = product.id
  case 1: s = product.displayName
  case 2: s = product.description
  case 3: s = product.displayPrice
  case 4: s = "\(product.price)"
  case 5: s = product.priceFormatStyle.currencyCode
  default: s = String(decoding: product.jsonRepresentation, as: UTF8.self)
  }
  return wrap(s as NSString)
}

@_cdecl("objc2_sk2_product_type")
public func objc2_sk2_product_type(_ p: UnsafeMutableRawPointer?) -> Int32 {
  guard let product = object(p, as: Objc2SKProduct.self)?.product else { return 4 }
  return typeCode(product.type)
}

/// Subscription period as `value * 8 + unit` (unit 0 day, 1 week,
/// 2 month, 3 year); -1 when the product is not a subscription.
@_cdecl("objc2_sk2_product_period")
public func objc2_sk2_product_period(_ p: UnsafeMutableRawPointer?) -> Int32 {
  guard let period = object(p, as: Objc2SKProduct.self)?.product.subscription?.subscriptionPeriod
  else { return -1 }
  let unit: Int32
  switch period.unit {
  case .day: unit = 0
  case .week: unit = 1
  case .month: unit = 2
  case .year: unit = 3
  @unknown default: return -1
  }
  return Int32(period.value) * 8 + unit
}

/// `product.purchase(options:)`. `token` is an app account token UUID
/// string or null. Completes with a purchase-result box.
@_cdecl("objc2_sk2_product_purchase")
public func objc2_sk2_product_purchase(
  _ p: UnsafeMutableRawPointer?, _ token: UnsafeMutableRawPointer?, _ done: UnsafeMutableRawPointer?
) {
  guard let done = block(done) else { return }
  guard let product = object(p, as: Objc2SKProduct.self)?.product else {
    done(nil, error(1, "purchase: not a product"))
    return
  }
  var options: Set<Product.PurchaseOption> = []
  if let token = string(token) {
    guard let uuid = UUID(uuidString: token) else {
      done(nil, error(2, "purchase: app account token is not a UUID: \(token)"))
      return
    }
    options.insert(.appAccountToken(uuid))
  }
  #if os(visionOS)
  done(nil, error(3, "purchase: visionOS needs purchase(confirmIn:); not bridged yet"))
  #else
  Task.detached {
    do {
      let result = try await product.purchase(options: options)
      switch result {
      case .success(let v):
        done(Objc2SKPurchaseResult(kind: 0, transaction: Objc2SKTransaction(v)), nil)
      case .userCancelled:
        done(Objc2SKPurchaseResult(kind: 1, transaction: nil), nil)
      case .pending:
        done(Objc2SKPurchaseResult(kind: 2, transaction: nil), nil)
      @unknown default:
        done(Objc2SKPurchaseResult(kind: 2, transaction: nil), nil)
      }
    } catch {
      done(nil, error as NSError)
    }
  }
  #endif
}

@_cdecl("objc2_sk2_purchase_result_kind")
public func objc2_sk2_purchase_result_kind(_ r: UnsafeMutableRawPointer?) -> Int32 {
  object(r, as: Objc2SKPurchaseResult.self)?.kind ?? 2
}

@_cdecl("objc2_sk2_purchase_result_transaction")
public func objc2_sk2_purchase_result_transaction(_ r: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
  wrap(object(r, as: Objc2SKPurchaseResult.self)?.transaction)
}

// MARK: - Transaction

/// String fields: 0 productID, 1 JSON representation, 2 app account token,
/// 3 verification error, 4 environment. Null when absent.
@_cdecl("objc2_sk2_transaction_string")
public func objc2_sk2_transaction_string(_ t: UnsafeMutableRawPointer?, _ field: Int32) -> UnsafeMutableRawPointer? {
  guard let box = object(t, as: Objc2SKTransaction.self) else { return wrap(nil) }
  let tx = box.transaction
  let s: String?
  switch field {
  case 0: s = tx.productID
  case 1: s = String(decoding: tx.jsonRepresentation, as: UTF8.self)
  case 2: s = tx.appAccountToken?.uuidString
  case 3: s = box.verificationError
  default: s = tx.environment.rawValue
  }
  return wrap(s.map { $0 as NSString })
}

/// 0 id, 1 originalID, 2 purchasedQuantity.
@_cdecl("objc2_sk2_transaction_u64")
public func objc2_sk2_transaction_u64(_ t: UnsafeMutableRawPointer?, _ field: Int32) -> UInt64 {
  guard let tx = object(t, as: Objc2SKTransaction.self)?.transaction else { return 0 }
  switch field {
  case 0: return tx.id
  case 1: return tx.originalID
  default: return UInt64(tx.purchasedQuantity)
  }
}

/// Seconds since 1970: 0 purchaseDate, 1 originalPurchaseDate,
/// 2 expirationDate, 3 revocationDate, 4 signedDate. NaN when absent.
@_cdecl("objc2_sk2_transaction_date")
public func objc2_sk2_transaction_date(_ t: UnsafeMutableRawPointer?, _ field: Int32) -> Double {
  guard let tx = object(t, as: Objc2SKTransaction.self)?.transaction else { return .nan }
  let d: Date?
  switch field {
  case 0: d = tx.purchaseDate
  case 1: d = tx.originalPurchaseDate
  case 2: d = tx.expirationDate
  case 3: d = tx.revocationDate
  default: d = tx.signedDate
  }
  return d?.timeIntervalSince1970 ?? .nan
}

@_cdecl("objc2_sk2_transaction_type")
public func objc2_sk2_transaction_type(_ t: UnsafeMutableRawPointer?) -> Int32 {
  guard let tx = object(t, as: Objc2SKTransaction.self)?.transaction else { return 4 }
  return typeCode(tx.productType)
}

@_cdecl("objc2_sk2_transaction_is_upgraded")
public func objc2_sk2_transaction_is_upgraded(_ t: UnsafeMutableRawPointer?) -> Bool {
  object(t, as: Objc2SKTransaction.self)?.transaction.isUpgraded ?? false
}

@_cdecl("objc2_sk2_transaction_finish")
public func objc2_sk2_transaction_finish(_ t: UnsafeMutableRawPointer?, _ done: UnsafeMutableRawPointer?) {
  guard let done = block(done) else { return }
  guard let tx = object(t, as: Objc2SKTransaction.self)?.transaction else {
    done(nil, error(1, "finish: not a transaction"))
    return
  }
  Task.detached {
    await tx.finish()
    done(nil, nil)
  }
}

/// `Transaction.currentEntitlements`, collected into an NSArray.
@_cdecl("objc2_sk2_current_entitlements")
public func objc2_sk2_current_entitlements(_ done: UnsafeMutableRawPointer?) {
  guard let done = block(done) else { return }
  Task.detached {
    var out: [Objc2SKTransaction] = []
    for await r in Transaction.currentEntitlements { out.append(Objc2SKTransaction(r)) }
    done(out as NSArray, nil)
  }
}

/// `Transaction.latest(for:)`: a transaction box or nil.
@_cdecl("objc2_sk2_latest_transaction")
public func objc2_sk2_latest_transaction(_ productID: UnsafeMutableRawPointer?, _ done: UnsafeMutableRawPointer?) {
  guard let done = block(done) else { return }
  let id = string(productID) ?? ""
  Task.detached {
    let r = await Transaction.latest(for: id)
    done(r.map { Objc2SKTransaction($0) }, nil)
  }
}

/// Listen to `Transaction.updates`; `callback` (an `(id, NSError *)`
/// block) gets each transaction box on the main queue. Returns a listener
/// handle; dropping it or `objc2_sk2_listener_cancel` stops listening.
@_cdecl("objc2_sk2_listen_updates")
public func objc2_sk2_listen_updates(_ callback: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
  let listener = Objc2SKListener()
  guard let cb = block(callback) else { return wrap(listener) }
  listener.task = Task.detached {
    for await r in Transaction.updates {
      if Task.isCancelled { break }
      let box = Objc2SKTransaction(r)
      DispatchQueue.main.async { cb(box, nil) }
    }
  }
  return wrap(listener)
}

@_cdecl("objc2_sk2_listener_cancel")
public func objc2_sk2_listener_cancel(_ l: UnsafeMutableRawPointer?) {
  guard let listener = object(l, as: Objc2SKListener.self) else { return }
  listener.task?.cancel()
  listener.task = nil
}

// MARK: - AppStore

@_cdecl("objc2_sk2_can_make_payments")
public func objc2_sk2_can_make_payments() -> Bool {
  AppStore.canMakePayments
}

/// `AppStore.sync()` (restore purchases; may ask the user to sign in).
@_cdecl("objc2_sk2_app_store_sync")
public func objc2_sk2_app_store_sync(_ done: UnsafeMutableRawPointer?) {
  guard let done = block(done) else { return }
  Task.detached {
    do {
      try await AppStore.sync()
      done(nil, nil)
    } catch {
      done(nil, error as NSError)
    }
  }
}
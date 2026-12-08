///|
/// - **Overlay**: swift-bridge (store_kit2_bridge.swift)
///
/// StoreKit 2 for MoonBit: `Product`, `Transaction` and App Store sync.
/// StoreKit 2 is Swift-only; the ObjC `SK*` types next to it are StoreKit 1
/// (deprecated by Apple). Every App Store call is an `async fn` that raises
/// `@Objc2Runtime.CocoaError` (`StoreKitError` / `Product.PurchaseError`,
/// or domain `objc2.StoreKit` for bridge-level misuse).
///
/// Typical flow:
/// ```mbt nocheck
/// let products = Product::fetch(["pro.monthly", "coins.100"])
/// match products[0].purchase() {
///   Purchased(tx) => { unlock(tx.product_id()); tx.finish() }
///   Unverified(tx, reason~) => log(reason)
///   UserCancelled | Pending => ()
/// }
/// let listener = Transaction::listen(fn(tx) { ... })   // keep it alive
/// ```

///|
/// `Product.ProductType`.
#derive(Eq, Debug)
pub(all) enum ProductKind {
  Consumable
  NonConsumable
  AutoRenewable
  NonRenewable
  /// A type this binding does not know yet.
  OtherKind
}

///|
fn product_kind_of(code : Int32) -> ProductKind {
  match code {
    0 => Consumable
    1 => NonConsumable
    2 => AutoRenewable
    3 => NonRenewable
    _ => OtherKind
  }
}

///|
/// `Product.SubscriptionPeriod.Unit`.
#derive(Eq, Debug)
pub(all) enum PeriodUnit {
  Day
  Week
  Month
  Year
}

///|
/// `Product.SubscriptionPeriod`: `value` × `unit` (e.g. 1 month).
#derive(Eq, Debug)
pub(all) struct SubscriptionPeriod {
  value : Int32
  unit : PeriodUnit
}

///|
/// A product configured in App Store Connect (or a StoreKit configuration
/// file). Get them with `Product::fetch`.
pub struct Product {
  priv obj : @Objc2Runtime.Object
}

///|
/// A signed App Store transaction (`VerificationResult<Transaction>`).
/// `is_verified` says whether StoreKit verified its JWS signature; only
/// grant content for verified transactions.
pub struct Transaction {
  priv obj : @Objc2Runtime.Object
}

///|
/// Outcome of `Product::purchase`.
pub(all) enum PurchaseResult {
  /// Paid and verified: deliver the content, then `finish` the transaction.
  Purchased(Transaction)
  /// Paid, but the signature did not verify.
  Unverified(Transaction, reason~ : String)
  UserCancelled
  /// Waiting for approval (Ask to Buy, SCA); it arrives later through
  /// `Transaction::listen`.
  Pending
}

///|
/// Keeps a `Transaction.updates` listener running; `cancel` (or dropping
/// the last reference) stops it.
pub struct TransactionListener {
  priv obj : @Objc2Runtime.Object
}

// ---- bridge externs (store_kit2_bridge.swift) ----

///|
#borrow(ids, done)
extern "C" fn sk2_products(
  ids : @Objc2Runtime.Object,
  done : @Objc2Runtime.Block,
) -> Unit = "objc2_sk2_products"

///|
#borrow(p)
extern "C" fn sk2_product_string(
  p : @Objc2Runtime.Object,
  field : Int32,
) -> @Objc2Runtime.NullableObject = "objc2_sk2_product_string"

///|
#borrow(p)
extern "C" fn sk2_product_type(p : @Objc2Runtime.Object) -> Int32 = "objc2_sk2_product_type"

///|
#borrow(p)
extern "C" fn sk2_product_period(p : @Objc2Runtime.Object) -> Int32 = "objc2_sk2_product_period"

///|
#borrow(p, token, done)
extern "C" fn sk2_product_purchase(
  p : @Objc2Runtime.Object,
  token : @Objc2Runtime.Object,
  done : @Objc2Runtime.Block,
) -> Unit = "objc2_sk2_product_purchase"

///|
#borrow(r)
extern "C" fn sk2_purchase_result_kind(r : @Objc2Runtime.Object) -> Int32 = "objc2_sk2_purchase_result_kind"

///|
#borrow(r)
extern "C" fn sk2_purchase_result_transaction(
  r : @Objc2Runtime.Object,
) -> @Objc2Runtime.NullableObject = "objc2_sk2_purchase_result_transaction"

///|
#borrow(t)
extern "C" fn sk2_transaction_string(
  t : @Objc2Runtime.Object,
  field : Int32,
) -> @Objc2Runtime.NullableObject = "objc2_sk2_transaction_string"

///|
#borrow(t)
extern "C" fn sk2_transaction_u64(
  t : @Objc2Runtime.Object,
  field : Int32,
) -> UInt64 = "objc2_sk2_transaction_u64"

///|
#borrow(t)
extern "C" fn sk2_transaction_date(
  t : @Objc2Runtime.Object,
  field : Int32,
) -> Double = "objc2_sk2_transaction_date"

///|
#borrow(t)
extern "C" fn sk2_transaction_type(t : @Objc2Runtime.Object) -> Int32 = "objc2_sk2_transaction_type"

///|
#borrow(t)
extern "C" fn sk2_transaction_is_upgraded(t : @Objc2Runtime.Object) -> Bool = "objc2_sk2_transaction_is_upgraded"

///|
#borrow(t, done)
extern "C" fn sk2_transaction_finish(
  t : @Objc2Runtime.Object,
  done : @Objc2Runtime.Block,
) -> Unit = "objc2_sk2_transaction_finish"

///|
#borrow(done)
extern "C" fn sk2_current_entitlements(done : @Objc2Runtime.Block) -> Unit = "objc2_sk2_current_entitlements"

///|
#borrow(id, done)
extern "C" fn sk2_latest_transaction(
  id : @Objc2Runtime.Object,
  done : @Objc2Runtime.Block,
) -> Unit = "objc2_sk2_latest_transaction"

///|
#borrow(callback)
extern "C" fn sk2_listen_updates(
  callback : @Objc2Runtime.Block,
) -> @Objc2Runtime.NullableObject = "objc2_sk2_listen_updates"

///|
#borrow(l)
extern "C" fn sk2_listener_cancel(l : @Objc2Runtime.Object) -> Unit = "objc2_sk2_listener_cancel"

///|
extern "C" fn sk2_can_make_payments() -> Bool = "objc2_sk2_can_make_payments"

///|
#borrow(done)
extern "C" fn sk2_app_store_sync(done : @Objc2Runtime.Block) -> Unit = "objc2_sk2_app_store_sync"

// ---- helpers ----

///|
fn string_of(o : @Objc2Runtime.NullableObject) -> String? {
  @Objc2Runtime.adopt_object(o).map(@Objc2Runtime.nsstring_to_string)
}

///|
fn date_of(seconds : Double) -> Double? {
  if seconds.is_nan() {
    None
  } else {
    Some(seconds)
  }
}

///|
fn transactions_of(array : @Objc2Runtime.Object?) -> Array[Transaction] {
  match array {
    None => []
    Some(a) => {
      let n = @Foundation.nsarray_len(a)
      Array::makei(n.to_int(), i => {
        obj: @Foundation.nsarray_at(a, i.to_int64()),
      })
    }
  }
}

// ---- Product ----

///|
/// Load products by id (`Product.products(for:)`). Ids App Store Connect
/// does not know are left out, so the result can be shorter than `ids`.
pub async fn Product::fetch(
  ids : ArrayView[String],
) -> Array[Product] raise @Objc2Runtime.CocoaError {
  let joined = ids
    .iter()
    .fold(init="", fn(acc, id) {
      if acc.is_empty() {
        id
      } else {
        acc + "\n" + id
      }
    })
  let box = @Objc2Runtime.AsyncBox::new()
  sk2_products(@Objc2Runtime.nsstring_from_string(joined), box.block_id_error())
  match box.wait_id_error() {
    None => []
    Some(a) => {
      let n = @Foundation.nsarray_len(a)
      Array::makei(n.to_int(), i => {
        obj: @Foundation.nsarray_at(a, i.to_int64()),
      })
    }
  }
}

///|
fn Product::field(self : Product, field : Int32) -> String {
  string_of(sk2_product_string(self.obj, field)).unwrap_or("")
}

///|
/// Product identifier.
pub fn Product::id(self : Product) -> String {
  self.field(0)
}

///|
/// Localized name.
pub fn Product::display_name(self : Product) -> String {
  self.field(1)
}

///|
/// Localized description.
pub fn Product::description(self : Product) -> String {
  self.field(2)
}

///|
/// Localized price with currency (`"$4.99"`), ready to show.
pub fn Product::display_price(self : Product) -> String {
  self.field(3)
}

///|
/// Price as a decimal string (`"4.99"`): exact, no float rounding.
pub fn Product::price(self : Product) -> String {
  self.field(4)
}

///|
/// ISO 4217 currency code of `price` (`"USD"`).
pub fn Product::currency_code(self : Product) -> String {
  self.field(5)
}

///|
/// The App Store's JSON for this product.
pub fn Product::json(self : Product) -> String {
  self.field(6)
}

///|
pub fn Product::kind(self : Product) -> ProductKind {
  product_kind_of(sk2_product_type(self.obj))
}

///|
/// Billing period of an auto-renewable subscription; `None` otherwise.
pub fn Product::subscription_period(self : Product) -> SubscriptionPeriod? {
  let packed = sk2_product_period(self.obj)
    .reinterpret_as_uint()
    .reinterpret_as_int()
  if packed < 0 {
    return None
  }
  let unit = match packed % 8 {
    0 => Day
    1 => Week
    2 => Month
    _ => Year
  }
  Some({ value: packed / 8, unit, })
}

///|
/// Buy the product (shows the App Store sheet). `app_account_token` is a
/// UUID string tying the transaction to your user account.
pub async fn Product::purchase(
  self : Product,
  app_account_token? : String,
) -> PurchaseResult raise @Objc2Runtime.CocoaError {
  let token = @Objc2Runtime.object_or_none(
    app_account_token.map(@Objc2Runtime.nsstring_from_string),
  )
  let box = @Objc2Runtime.AsyncBox::new()
  sk2_product_purchase(self.obj, token, box.block_id_error())
  guard box.wait_id_error() is Some(r) else { Pending }
  match sk2_purchase_result_kind(r) {
    0 =>
      match @Objc2Runtime.adopt_object(sk2_purchase_result_transaction(r)) {
        None => Pending
        Some(obj) => {
          let tx : Transaction = { obj, }
          match tx.verification_error() {
            None => Purchased(tx)
            Some(reason) => Unverified(tx, reason~)
          }
        }
      }
    1 => UserCancelled
    _ => Pending
  }
}

// ---- Transaction ----

///|
/// Transaction id.
pub fn Transaction::id(self : Transaction) -> UInt64 {
  sk2_transaction_u64(self.obj, 0)
}

///|
/// Id of the original purchase (stable across renewals and restores).
pub fn Transaction::original_id(self : Transaction) -> UInt64 {
  sk2_transaction_u64(self.obj, 1)
}

///|
pub fn Transaction::purchased_quantity(self : Transaction) -> Int32 {
  sk2_transaction_u64(self.obj, 2).to_int()
}

///|
pub fn Transaction::product_id(self : Transaction) -> String {
  string_of(sk2_transaction_string(self.obj, 0)).unwrap_or("")
}

///|
pub fn Transaction::product_kind(self : Transaction) -> ProductKind {
  product_kind_of(sk2_transaction_type(self.obj))
}

///|
/// The App Store's signed JSON payload (decoded JWS body).
pub fn Transaction::json(self : Transaction) -> String {
  string_of(sk2_transaction_string(self.obj, 1)).unwrap_or("")
}

///|
/// The app account token given to `Product::purchase`, if any.
pub fn Transaction::app_account_token(self : Transaction) -> String? {
  string_of(sk2_transaction_string(self.obj, 2))
}

///|
/// `"Production"`, `"Sandbox"` or `"Xcode"`.
pub fn Transaction::environment(self : Transaction) -> String {
  string_of(sk2_transaction_string(self.obj, 4)).unwrap_or("")
}

///|
/// Why StoreKit could not verify the signature; `None` when verified.
pub fn Transaction::verification_error(self : Transaction) -> String? {
  string_of(sk2_transaction_string(self.obj, 3))
}

///|
pub fn Transaction::is_verified(self : Transaction) -> Bool {
  self.verification_error() is None
}

///|
/// Purchase time, seconds since 1970.
pub fn Transaction::purchase_date(self : Transaction) -> Double {
  sk2_transaction_date(self.obj, 0)
}

///|
pub fn Transaction::original_purchase_date(self : Transaction) -> Double {
  sk2_transaction_date(self.obj, 1)
}

///|
/// When a subscription period ends; `None` for other products.
pub fn Transaction::expiration_date(self : Transaction) -> Double? {
  date_of(sk2_transaction_date(self.obj, 2))
}

///|
/// When the App Store refunded / revoked it; `None` while valid.
pub fn Transaction::revocation_date(self : Transaction) -> Double? {
  date_of(sk2_transaction_date(self.obj, 3))
}

///|
pub fn Transaction::signed_date(self : Transaction) -> Double {
  sk2_transaction_date(self.obj, 4)
}

///|
/// Whether a higher-level subscription in the same group replaced it.
pub fn Transaction::is_upgraded(self : Transaction) -> Bool {
  sk2_transaction_is_upgraded(self.obj)
}

///|
/// Tell the App Store the content was delivered. Unfinished transactions
/// are delivered again on every launch.
pub async fn Transaction::finish(
  self : Transaction,
) -> Unit raise @Objc2Runtime.CocoaError {
  let box = @Objc2Runtime.AsyncBox::new()
  sk2_transaction_finish(self.obj, box.block_id_error())
  ignore(box.wait_id_error())
}

///|
/// What the user is entitled to now: the latest transaction of every
/// non-consumable, active subscription and non-renewing subscription
/// (`Transaction.currentEntitlements`).
pub async fn Transaction::current_entitlements() -> Array[Transaction] raise @Objc2Runtime.CocoaError {
  let box = @Objc2Runtime.AsyncBox::new()
  sk2_current_entitlements(box.block_id_error())
  transactions_of(box.wait_id_error())
}

///|
/// The latest transaction for `product_id`, if the user ever bought it.
pub async fn Transaction::latest(
  product_id : String,
) -> Transaction? raise @Objc2Runtime.CocoaError {
  let box = @Objc2Runtime.AsyncBox::new()
  sk2_latest_transaction(
    @Objc2Runtime.nsstring_from_string(product_id),
    box.block_id_error(),
  )
  box.wait_id_error().map(obj => { obj, })
}

///|
/// Listen to `Transaction.updates` (renewals, refunds, Ask to Buy approvals,
/// purchases made on other devices). Start it at launch and keep the
/// listener; `on_update` runs on the main thread.
pub fn Transaction::listen(
  on_update : (Transaction) -> Unit,
) -> TransactionListener {
  let callback = @Objc2Runtime.block_id_id(fn(tx, _err) {
    match tx {
      Some(obj) => on_update({ obj, })
      None => ()
    }
  })
  let obj = match callback {
    Some(b) => @Objc2Runtime.adopt_object(sk2_listen_updates(b))
    None => None
  }
  { obj: obj.unwrap(), }
}

///|
pub fn TransactionListener::cancel(self : TransactionListener) -> Unit {
  sk2_listener_cancel(self.obj)
}

// ---- AppStore ----

///|
/// Whether this user may pay (`AppStore.canMakePayments`; false under
/// Screen Time purchase restrictions).
pub fn can_make_payments() -> Bool {
  sk2_can_make_payments()
}

///|
/// Restore purchases: sync transactions with the App Store
/// (`AppStore.sync()`). Only call it from an explicit user action: it may
/// ask the user to sign in.
pub async fn app_store_sync() -> Unit raise @Objc2Runtime.CocoaError {
  let box = @Objc2Runtime.AsyncBox::new()
  sk2_app_store_sync(box.block_id_error())
  ignore(box.wait_id_error())
}

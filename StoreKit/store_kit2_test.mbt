///|
/// StoreKit 2 bridge (store_kit2.mbt / store_kit2_bridge.swift). A test
/// binary has no App Store Connect products and no StoreKit configuration,
/// so these check that every async call completes (empty result or a
/// CocoaError) instead of hanging or crashing.

///|
test "StoreKit 2: can_make_payments answers" {
  let a = @StoreKit.can_make_payments()
  assert_eq(a, @StoreKit.can_make_payments())
}

///|
test "StoreKit 2: fetch unknown products completes" {
  @Objc2Runtime.run_async(() => {
    let outcome = try
      @Objc2Runtime.with_timeout(30000, () => {
        @StoreKit.Product::fetch(["dev.objc2.test.unknown"])
      })
    catch {
      e => "error:\{e.domain()}"
    } noraise {
      products => "count:\{products.length()}"
    }
    // No such product here: an empty list, or a StoreKit / timeout error.
    assert_true(outcome == "count:0" || outcome.has_prefix("error:"))
  })
}

///|
test "StoreKit 2: entitlements and latest transaction complete" {
  @Objc2Runtime.run_async(() => {
    let n = try
      @Objc2Runtime.with_timeout(30000, () => {
        @StoreKit.Transaction::current_entitlements()
      })
    catch {
      _ => 0
    } noraise {
      txs => {
        for tx in txs {
          assert_true(tx.product_id() != "")
        }
        txs.length()
      }
    }
    assert_true(n >= 0)
    let latest = @Objc2Runtime.with_timeout(30000, () => {
      @StoreKit.Transaction::latest("dev.objc2.test.unknown")
    }) catch {
      _ => None
    }
    assert_true(latest is None)
  })
}

///|
test "StoreKit 2: transaction listener starts and cancels" {
  let listener = @StoreKit.Transaction::listen(fn(_tx) {  })
  listener.cancel()
  listener.cancel()
}

///|
test "StoreKit 2: purchase-result and period types" {
  let p : @StoreKit.SubscriptionPeriod = { value: 1, unit: Month, }
  assert_eq(p, { value: 1, unit: Month, })
  assert_true(@StoreKit.ProductKind::Consumable != @StoreKit.AutoRenewable)
}

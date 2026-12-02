///|
/// Micro-benchmarks of the typed Foundation collection paths. Always runs
/// with a small iteration count so `moon test` stays fast; set
/// `OBJC2_BENCH=1` for the real numbers (ns/op):
///
///   OBJC2_BENCH=1 moon test -p opraying/objc2/Foundation --target native -F "bench*"

///|
extern "C" fn bench_uptime_ns() -> UInt64 = "objc2_uptime_ns"

///|
#borrow(name)
extern "C" fn bench_env_nonempty(name : Bytes) -> Bool = "objc2_env_nonempty"

///|
fn bench_case(
  verbose : Bool,
  label : String,
  n : Int32,
  f : () -> Unit,
) -> Unit {
  let t0 = bench_uptime_ns()
  for _ in 0..<n {
    f()
  }
  let dt = bench_uptime_ns() - t0
  if verbose {
    let per = dt.to_double() / n.to_double()
    let whole = per.to_int()
    let tenth = ((per - whole.to_double()) * 10.0).to_int()
    println("bench \{label}: \{whole}.\{tenth} ns/op (n=\{n})")
  }
}

///|
test "bench: typed collection iteration" {
  let verbose = bench_env_nonempty(b"OBJC2_BENCH")
  let n = if verbose { 2_000 } else { 20 }
  let items : Array[@Foundation.NSNumber] = []
  for i in 0..<1000 {
    items.push(@Foundation.NSNumber::number_with_integer(i.to_int64()))
  }
  let arr = @Foundation.NSArrayOf::from_array(items)
  let sink = Ref(0L)
  bench_case(verbose, "NSArrayOf(1000) to_array().iter() sum", n, fn() {
    for x in arr.to_array().iter() {
      sink.val = sink.val + x.integer_value()
    }
  })
  bench_case(verbose, "NSArrayOf(1000) fast_enumerate sum", n, fn() {
    let it = @Objc2Runtime.fast_enumerate(arr.as_object()).map(
      @Foundation.NSNumber::from_object,
    )
    for x in it {
      sink.val = sink.val + x.integer_value()
    }
  })
  bench_case(verbose, "NSArrayOf(1000) iter() sum", n, fn() {
    for x in arr.iter() {
      sink.val = sink.val + x.integer_value()
    }
  })
  bench_case(verbose, "NSArrayOf(1000) iter().take(3) (early exit)", n, fn() {
    for x in arr.iter().take(3) {
      sink.val = sink.val + x.integer_value()
    }
  })
  let oset = @Foundation.NSOrderedSetOf::from_array(items)
  bench_case(verbose, "NSOrderedSetOf(1000) iter() sum", n, fn() {
    for x in oset.iter() {
      sink.val = sink.val + x.integer_value()
    }
  })
  let pairs : Array[(@Foundation.NSNumber, @Foundation.NSNumber)] = []
  for x in items {
    pairs.push((x, x))
  }
  let dict = @Foundation.NSDictionaryOf::from_pairs(pairs)
  bench_case(verbose, "NSDictionaryOf(1000) iter2() sum", n, fn() {
    for _, v in dict.iter2() {
      sink.val = sink.val + v.integer_value()
    }
  })
  bench_case(verbose, "NSDictionaryOf(1000) to_array() sum", n, fn() {
    for kv in dict.to_array() {
      sink.val = sink.val + kv.1.integer_value()
    }
  })
  assert_true(sink.val > 0L)
}

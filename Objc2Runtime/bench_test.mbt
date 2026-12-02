///|
/// Micro-benchmarks of the hot runtime paths. Always runs with a small
/// iteration count so `moon test` stays fast; set `OBJC2_BENCH=1` to run
/// 200k iterations per case and print ns/op:
///
///   OBJC2_BENCH=1 moon test -p opraying/objc2/Objc2Runtime --target native -F "bench*"

///|
extern "C" fn bench_clock_ns(clock : Int32) -> UInt64 = "clock_gettime_nsec_np"

///|
#borrow(name)
extern "C" fn bench_getenv(name : Bytes) -> @Objc2Runtime.Ptr = "getenv"

///|
fn bench_now() -> UInt64 {
  bench_clock_ns(8) // CLOCK_UPTIME_RAW
}

///|
fn bench_case(
  verbose : Bool,
  label : String,
  n : Int32,
  f : () -> Unit,
) -> Unit {
  let t0 = bench_now()
  for _ in 0..<n {
    f()
  }
  let dt = bench_now() - t0
  if verbose {
    let per = dt.to_double() / n.to_double()
    let whole = per.to_int()
    let tenth = ((per - whole.to_double()) * 10.0).to_int()
    println("bench \{label}: \{whole}.\{tenth} ns/op (n=\{n})")
  }
}

///|
test "bench: runtime hot paths" {
  let verbose = !@Objc2Runtime.ptr_is_null(
    bench_getenv(@Objc2Runtime.cstring("OBJC2_BENCH")),
  )
  let n = if verbose { 200_000 } else { 2_000 }
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let o = need(
    @Objc2Runtime.msg_send_id(
      nso,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ),
    "obj",
  )
  let hash = @Objc2Runtime.sel_register(b"hash")
  let self_sel = @Objc2Runtime.sel_register(b"self")
  let sink = Ref(0L)
  bench_case(verbose, "sel_register(\"hash\")", n, fn() {
    ignore(@Objc2Runtime.sel_register(b"hash"))
  })
  bench_case(
    verbose,
    "sel_register(\"initWithBytesNoCopy:length:encoding:freeWhenDone:\")",
    n,
    fn() {
      ignore(
        @Objc2Runtime.sel_register(
          b"initWithBytesNoCopy:length:encoding:freeWhenDone:",
        ),
      )
    },
  )
  bench_case(verbose, "class_get(\"NSObject\")", n, fn() {
    ignore(@Objc2Runtime.class_get(b"NSObject"))
  })
  bench_case(verbose, "class_get(\"NSMutableAttributedString\")", n, fn() {
    ignore(@Objc2Runtime.class_get(b"NSMutableAttributedString"))
  })
  // Deployment-floor guard of a member introduced above the floor
  // (availability.mbt): one cached OS-version compare per call (the first
  // call reads NSProcessInfo; keep it out of the timing).
  ignore(@Objc2Runtime.os_version())
  bench_case(verbose, "require_os (passing guard)", n, fn() {
    @Objc2Runtime.require_os(
      "Bench::guarded", 140000, 170000, 170000, 100000, 10000, 170000,
    ) catch {
      _ => abort("guard")
    }
  })
  bench_case(verbose, "require_os + msg_send_i64 -hash (guarded member)", n, fn() {
    @Objc2Runtime.require_os(
      "Bench::guarded", 140000, 170000, 170000, 100000, 10000, 170000,
    ) catch {
      _ => abort("guard")
    }
    sink.val = sink.val + @Objc2Runtime.msg_send_i64(o, hash)
  })
  bench_case(verbose, "msg_send_i64 -hash (cached Sel)", n, fn() {
    sink.val = sink.val + @Objc2Runtime.msg_send_i64(o, hash)
  })
  bench_case(verbose, "msg_send_i64 -hash + sel_register per call", n, fn() {
    sink.val = sink.val +
      @Objc2Runtime.msg_send_i64(o, @Objc2Runtime.sel_register(b"hash"))
  })
  bench_case(verbose, "msg_send_id_object -self (retain + wrap + drop)", n, fn() {
    ignore(@Objc2Runtime.msg_send_id_object(o, self_sel, @Objc2Runtime.Other))
  })
  bench_case(verbose, "NSObject new + drop", n, fn() {
    ignore(
      @Objc2Runtime.msg_send_id(
        nso,
        @Objc2Runtime.sel_register(b"new"),
        @Objc2Runtime.New,
      ),
    )
  })
  let r = Ref(0xDEADBEEFU)
  bench_case(verbose, "ref_u32_buf + ref_u32_back", n, fn() {
    @Objc2Runtime.ref_u32_back(@Objc2Runtime.ref_u32_buf(r), r)
  })
  let d = Ref(1.25)
  bench_case(verbose, "ref_f64_buf + ref_f64_back", n, fn() {
    @Objc2Runtime.ref_f64_back(@Objc2Runtime.ref_f64_buf(d), d)
  })
  let text = "The quick brown fox jumps over the lazy dog 0123456789"
  let short_text = "hello42"
  bench_case(verbose, "nsstring_from_string (7 chars tagged)", n, fn() {
    ignore(@Objc2Runtime.nsstring_from_string(short_text))
  })
  bench_case(verbose, "nsstring_from_string (54 chars)", n, fn() {
    ignore(@Objc2Runtime.nsstring_from_string(text))
  })
  let ns = @Objc2Runtime.nsstring_from_string(text)
  bench_case(verbose, "nsstring_to_string (54 chars)", n, fn() {
    ignore(@Objc2Runtime.nsstring_to_string(ns))
  })
  let nss_cls = @Objc2Runtime.class_get(b"NSString")
  bench_case(verbose, "object_is_kind_of (objc_opt_isKindOfClass)", n, fn() {
    ignore(@Objc2Runtime.object_is_kind_of(ns, nss_cls))
  })
  bench_case(verbose, "symbol_cf(\"kCFBooleanTrue\") (cached)", n, fn() {
    ignore(@Objc2Runtime.symbol_cf(b"kCFBooleanTrue"))
  })
  bench_case(verbose, "symbol_id(\"NSRunLoopCommonModes\") (cached)", n, fn() {
    ignore(@Objc2Runtime.symbol_id(b"NSRunLoopCommonModes"))
  })
  let utf8 = b"The quick brown fox jumps over the lazy dog 0123456789"
  bench_case(verbose, "nsstring_from_utf8 (54 bytes)", n, fn() {
    ignore(@Objc2Runtime.nsstring_from_utf8(utf8))
  })
  bench_case(verbose, "cstring(String) (54 chars)", n, fn() {
    ignore(@Objc2Runtime.cstring(text))
  })
  ignore(sink.val)
}

///|
test "pack_version / version_text" {
  inspect(pack_version("15.4"), content="150400")
  inspect(pack_version("15.4.1"), content="150401")
  inspect(pack_version("1.0"), content="10000")
  inspect(pack_version("x"), content="0")
  inspect(version_text(150401), content="15.4.1")
  inspect(version_text(260000), content="26.0")
}

///|
test "parse_min_os_env: defaults, quotes, export" {
  let m = parse_min_os_env(
    "# c\nOBJC2_MIN_MACOS=${OBJC2_MIN_MACOS:-14.0}\nexport OBJC2_MIN_IOS=\"17.2\"\n",
  )
  inspect(m.get("OBJC2_MIN_MACOS") == Some("14.0"), content="true")
  inspect(m.get("OBJC2_MIN_IOS") == Some("17.2"), content="true")
}

///|
test "floor defaults and clang triples follow min-os" {
  inspect(
    min_os_text(),
    content="macos=14.0;ios=17.0;tvos=17.0;watchos=10.0;visionos=1.0;maccatalyst=17.0",
  )
  inspect(MacOS.clang_target("arm64"), content="arm64-apple-macos14.0")
  inspect(
    VisionOSSim.clang_target("arm64"),
    content="arm64-apple-xros1.0-simulator",
  )
  inspect(
    MacCatalyst.clang_target("arm64"),
    content="arm64-apple-ios17.0-macabi",
  )
}

///|
test "merge_avail keeps the first slice per platform and adds the rest" {
  inspect(
    merge_avail(
      "macos=150000,0,0;ios=180000,0,0", "ios=180000,0,0;tvos=180000,0,0",
    ),
    content="macos=150000,0,0;ios=180000,0,0;tvos=180000,0,0",
  )
}

///|
test "avail_req: above the floor, inference from iOS, deprecation" {
  let docs : Map[String, String] = Map([
    ("avail:method:A -new", "macos=150000,0,0;ios=180000,0,0"),
    ("avail:method:A -old", "macos=100000,101500,0;ios=20000,130000,0"),
    (
      "avail:method:A -floor", "macos=140000,0,0;ios=170000,0,0;visionos=10000,0,0",
    ),
    ("avail:method:A -tvonly", "tvos=180000,0,0;watchos=0,0,1"),
  ])
  let r = avail_req(docs, "method:A -new", None).unwrap()
  // macOS, iOS, tvOS (= iOS), watchOS (iOS 18 → 11), visionOS (→ 2), Catalyst (= iOS)
  inspect(
    r.need == [150000, 180000, 180000, 110000, 20000, 180000],
    content="true",
  )
  inspect(
    r.doc().unwrap(),
    content="Since: macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, visionOS 2.0 (floor macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, visionOS 1.0); older systems raise CocoaError (is_unavailable()).",
  )
  let o = avail_req(docs, "method:A -old", None).unwrap()
  inspect(o.guarded(), content="false")
  inspect(o.deprecated is Some(_), content="true")
  inspect(avail_req(docs, "method:A -floor", None) is None, content="true")
  let t = avail_req(docs, "method:A -tvonly", None).unwrap()
  inspect(t.need == [0, 0, 180000, 0, 0, 0], content="true")
  inspect(avail_req(docs, "method:A -missing", None) is None, content="true")
}

///|
test "guard_chunk adds raise + require_os to each public fn; keeps existing raise" {
  let req = avail_req_of(
    Map([("macos", { intro: 150000, dep: 0, unavail: false, })]),
  )
  let chunk = "///|\npub fn A::f(self : A) -> Int {\n  1\n}\n\npub fn A::g(self : A) -> Unit raise @Objc2Runtime.CocoaError {\n  ()\n}\nfn private() -> Unit {\n  ()\n}"
  inspect(
    guard_chunk(chunk, req),
    content=(
      #|///|
      #|pub fn A::f(self : A) -> Int raise @Objc2Runtime.CocoaError {
      #|  @Objc2Runtime.require_os("A::f", 150000, 0, 0, 0, 0, 0)
      #|  1
      #|}
      #|
      #|pub fn A::g(self : A) -> Unit raise @Objc2Runtime.CocoaError {
      #|  @Objc2Runtime.require_os("A::g", 150000, 0, 0, 0, 0, 0)
      #|  ()
      #|}
      #|fn private() -> Unit {
      #|  ()
      #|}
    ),
  )
  inspect(guard_chunk(chunk, None) == chunk, content="true")
  inspect(
    guard_status_forms(
      ["pub fn x() -> Unit raise @Objc2Runtime.StatusError {"],
      req,
    )[0],
    content="pub fn x() -> Unit raise {",
  )
}

///|
test "guard_chunk turns a direct pub extern binding into a guarded wrapper" {
  let req = avail_req_of(
    Map([("macos", { intro: 150000, dep: 0, unavail: false, })]),
  )
  inspect(
    guard_chunk(
      "///|\n/// Doc.\n#borrow(c)\npub extern \"C\" fn cg_x(c : CGContext, h : Double) -> Bool = \"objc2_CGX\"\n",
      req,
    ),
    content=(
      #|///|
      #|/// Doc.
      #|pub fn cg_x(c : CGContext, h : Double) -> Bool raise @Objc2Runtime.CocoaError {
      #|  @Objc2Runtime.require_os("cg_x", 150000, 0, 0, 0, 0, 0)
      #|  objc2_guarded_cg_x(c, h)
      #|}
      #|
      #|///|
      #|#borrow(c)
      #|extern "C" fn objc2_guarded_cg_x(c : CGContext, h : Double) -> Bool = "objc2_CGX"
      #|
    ),
  )
}

///|
test "O5: member inherits class floor, emits _available twin, and weak_fns raises CocoaError" {
  let docs : Map[String, String] = Map([
    ("avail:class:Box", "macos=150000,0,0;ios=180000,0,0"),
  ])
  let r = avail_req(docs, "method:Box -ping", Some("class:Box")).unwrap()
  inspect(
    r.need == [150000, 180000, 180000, 110000, 20000, 180000],
    content="true",
  )
  let src =
    #|///|
    #|/// Ping.
    #|/// Since: macOS 15.0 (floor macOS 14.0); older systems raise CocoaError (is_unavailable()).
    #|pub fn Box::ping(self : Box) -> Unit raise @Objc2Runtime.CocoaError {
    #|  @Objc2Runtime.require_os("Box::ping", 150000, 0, 0, 0, 0, 0)
    #|  ()
    #|}
    #|
    #|///|
    #|/// Weak C fn.
    #|pub fn weak_helper(x : Int) -> Int raise @Objc2Runtime.CocoaError {
    #|  @Objc2Runtime.require_symbol("weak_helper", b"weak_helper")
    #|  x
    #|}
  let out = add_available_twins(src, "")
  inspect(
    out.contains("pub fn Box::ping_available() -> Bool {"),
    content="true",
  )
  inspect(
    out.contains("@Objc2Runtime.os_available(150000, 0, 0, 0, 0, 0)"),
    content="true",
  )
  inspect(
    out.contains(
      "pub fn weak_helper_available() -> Bool {\n  @Objc2Runtime.symbol_available(b\"weak_helper\")\n}",
    ),
    content="true",
  )
}

///|
test "sdk_dep: full, partial, to-be-deprecated, platform-less, class member" {
  set_avail_pkg_platforms(["macos", "ios"])
  defer set_avail_pkg_platforms([])
  let docs : Map[String, String] = Map([
    ("avail:fn:Gone", "macos=100000,101400,0;ios=20000,120000,0"),
    ("depmsg:fn:Gone", "Use \"Metal\" instead"),
    ("avail:fn:MacOnly", "macos=100000,101400,0"),
    ("avail:fn:MacDepIosOut", "macos=100000,101400,0;ios=0,0,1"),
    ("avail:fn:Soon", "macos=100000,1000000000,0;ios=20000,1000000000,0"),
    ("depall:fn:Attr", "1"),
    ("avail:class:Old", "macos=100000,270000,0;ios=20000,270000,0"),
    ("depmsg:class:Old", "Use Network framework instead"),
    ("avail:method:Old -m", "macos=101000,0,0"),
  ])
  let gone = avail_req(docs, "fn:Gone", None).unwrap()
  inspect(
    gone.doc().unwrap(),
    content="Deprecated (SDK): macOS 10.14, iOS 12.0. Use \"Metal\" instead.",
  )
  // iOS has the function and does not deprecate it.
  let mac = avail_req(docs, "fn:MacOnly", None).unwrap().sdk_dep.unwrap()
  inspect(mac.full, content="false")
  inspect(
    mac.doc(),
    content="Deprecated on macOS 10.14; still current on the other platforms.",
  )
  inspect(
    avail_req(docs, "fn:MacDepIosOut", None).unwrap().sdk_dep.unwrap().full,
    content="true",
  )
  // API_TO_BE_DEPRECATED is not a deprecation yet.
  inspect(avail_req(docs, "fn:Soon", None) is None, content="true")
  inspect(
    avail_req(docs, "fn:Attr", None).unwrap().doc().unwrap(),
    content="Deprecated (SDK).",
  )
  // A member inherits its class's deprecation and message.
  inspect(
    avail_req(docs, "method:Old -m", Some("class:Old")).unwrap().doc().unwrap(),
    content=(
      #|Deprecated in macOS 27.0, iOS 27.0, newer than the minimum OS (no warning while older systems are supported). Use Network framework instead.
    ),
  )
  inspect(
    class_avail_doc(docs, "Old").unwrap(),
    content=(
      #|Deprecated in macOS 27.0, iOS 27.0, newer than the minimum OS (no warning while older systems are supported). Use Network framework instead.
    ),
  )
}

///|
test "apply_sdk_deprecations: #deprecated on documented public fns only" {
  let text =
    #|///|
    #|/// Draws.
    #|/// Deprecated (SDK): macOS 10.14. Use "Metal" \ now.
    #|#borrow(a)
    #|pub fn A::draw(self : A) -> Unit {
    #|  ()
    #|}
    #|
    #|///|
    #|/// Deprecated on macOS 10.14; still current on the other platforms.
    #|pub fn A::partial(self : A) -> Unit {
    #|  ()
    #|}
    #|
    #|///|
    #|/// Deprecated (SDK): iOS 12.0.
    #|#deprecated("Use `b` with labelled arguments.")
    #|pub fn a() -> Unit {
    #|  b()
    #|}
    #|
    #|///|
    #|/// Deprecated (SDK): macOS 13.0.
    #|///
    #|/// Docs: https://developer.apple.com/documentation/x/c_fn
    #|pub extern "C" fn c_fn() -> Int = "objc2_c_fn"
    #|
    #|///|
    #|pub fn plain() -> Unit {
    #|  ()
    #|}
  inspect(
    apply_sdk_deprecations(text),
    content=(
      #|///|
      #|/// Draws.
      #|/// Deprecated (SDK): macOS 10.14. Use "Metal" \ now.
      #|#borrow(a)
      #|#deprecated("Apple SDK: macOS 10.14. Use \"Metal\" \\ now.")
      #|pub fn A::draw(self : A) -> Unit {
      #|  ()
      #|}
      #|
      #|///|
      #|/// Deprecated on macOS 10.14; still current on the other platforms.
      #|pub fn A::partial(self : A) -> Unit {
      #|  ()
      #|}
      #|
      #|///|
      #|/// Deprecated (SDK): iOS 12.0.
      #|#deprecated("Use `b` with labelled arguments.")
      #|pub fn a() -> Unit {
      #|  b()
      #|}
      #|
      #|///|
      #|/// Deprecated (SDK): macOS 13.0.
      #|///
      #|/// Docs: https://developer.apple.com/documentation/x/c_fn
      #|#deprecated("Apple SDK: macOS 13.0.")
      #|pub extern "C" fn c_fn() -> Int = "objc2_c_fn"
      #|
      #|///|
      #|pub fn plain() -> Unit {
      #|  ()
      #|}
    ),
  )
}

///|
test "sdk_dep: a declaration absent from a platform's slice is not live there" {
  set_avail_pkg_platforms(["macos", "ios"])
  active_presence.val = Map([
    ("fn:MacOnly", ["macos"]),
    ("fn:Both", ["macos", "ios"]),
  ])
  active_presence_platforms.val = ["macos", "ios"]
  defer {
    set_avail_pkg_platforms([])
    active_presence.val = Map([])
    active_presence_platforms.val = []
  }
  let docs : Map[String, String] = Map([
    ("avail:fn:MacOnly", "macos=100000,101400,0"),
    ("avail:fn:Both", "macos=100000,101400,0"),
  ])
  inspect(
    avail_req(docs, "fn:MacOnly", None).unwrap().sdk_dep.unwrap().full,
    content="true",
  )
  inspect(
    avail_req(docs, "fn:Both", None).unwrap().sdk_dep.unwrap().full,
    content="false",
  )
}

///|
test "apply_pkg_deprecation marks every public fn once" {
  let text =
    #|///|
    #|#deprecated("Apple SDK: macOS 10.14.")
    #|pub fn a() -> Unit {
    #|  ()
    #|}
    #|
    #|///|
    #|#borrow(x)
    #|pub fn A::b(x : A) -> Unit {
    #|  ()
    #|}
    #|
    #|fn private() -> Unit {
    #|  ()
    #|}
  inspect(
    apply_pkg_deprecation(text, "iOS 27.0. Use AVSystemRouting instead."),
    content=(
      #|///|
      #|#deprecated("Apple SDK: macOS 10.14.")
      #|pub fn a() -> Unit {
      #|  ()
      #|}
      #|
      #|///|
      #|#borrow(x)
      #|#deprecated("Apple SDK: iOS 27.0. Use AVSystemRouting instead.")
      #|pub fn A::b(x : A) -> Unit {
      #|  ()
      #|}
      #|
      #|fn private() -> Unit {
      #|  ()
      #|}
    ),
  )
}

///|
test "apply_sdk_deprecations: new_with_* inherits its initializer's deprecation" {
  let text =
    #|///|
    #|/// Deprecated (SDK): macOS 10.14.
    #|pub fn L::init_with_layer(self : L, layer : O) -> L {
    #|  self
    #|}
    #|
    #|///|
    #|/// `L::alloc()` then `L::init_with_layer`.
    #|pub fn L::new_with_layer(layer : O) -> L {
    #|  L::init_with_layer(L::alloc(), layer)
    #|}
    #|
    #|///|
    #|/// `L::alloc()` then `L::init_fresh`.
    #|pub fn L::new_fresh() -> L {
    #|  L::init_fresh(L::alloc())
    #|}
  inspect(
    apply_sdk_deprecations(text),
    content=(
      #|///|
      #|/// Deprecated (SDK): macOS 10.14.
      #|#deprecated("Apple SDK: macOS 10.14.")
      #|pub fn L::init_with_layer(self : L, layer : O) -> L {
      #|  self
      #|}
      #|
      #|///|
      #|/// `L::alloc()` then `L::init_with_layer`.
      #|#deprecated("Apple SDK: macOS 10.14.")
      #|pub fn L::new_with_layer(layer : O) -> L {
      #|  L::init_with_layer(L::alloc(), layer)
      #|}
      #|
      #|///|
      #|/// `L::alloc()` then `L::init_fresh`.
      #|pub fn L::new_fresh() -> L {
      #|  L::init_fresh(L::alloc())
      #|}
    ),
  )
}

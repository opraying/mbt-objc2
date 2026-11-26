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

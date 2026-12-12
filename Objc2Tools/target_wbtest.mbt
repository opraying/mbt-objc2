///|
test "PlatformTarget parse, triples, SDK names, and config keys" {
  inspect(PlatformTarget::parse("macos") == Ok(MacOS), content="true")
  inspect(PlatformTarget::parse("macosx") == Ok(MacOS), content="true")
  inspect(PlatformTarget::parse("ios") == Ok(IOS), content="true")
  inspect(PlatformTarget::parse("iphoneos") == Ok(IOS), content="true")
  inspect(PlatformTarget::parse("ios-sim") == Ok(IOSSim), content="true")
  inspect(
    PlatformTarget::parse("iphonesimulator") == Ok(IOSSim),
    content="true",
  )
  inspect(PlatformTarget::parse("visionos") == Ok(VisionOS), content="true")
  inspect(PlatformTarget::parse("xros") == Ok(VisionOS), content="true")
  inspect(
    PlatformTarget::parse("visionos-sim") == Ok(VisionOSSim),
    content="true",
  )
  inspect(
    PlatformTarget::parse("xrsimulator") == Ok(VisionOSSim),
    content="true",
  )
  inspect(PlatformTarget::parse("tvos") == Ok(TvOS), content="true")
  inspect(PlatformTarget::parse("appletvos") == Ok(TvOS), content="true")
  inspect(PlatformTarget::parse("tvos-sim") == Ok(TvOSSim), content="true")
  inspect(
    PlatformTarget::parse("appletvsimulator") == Ok(TvOSSim),
    content="true",
  )
  inspect(
    PlatformTarget::parse("maccatalyst") == Ok(MacCatalyst),
    content="true",
  )
  inspect(PlatformTarget::parse("macabi") == Ok(MacCatalyst), content="true")
  inspect(
    match PlatformTarget::parse("android") {
      Err(_) => true
      Ok(_) => false
    },
    content="true",
  )
  inspect(MacOS.sdk_name(), content="macosx")
  inspect(IOS.sdk_name(), content="iphoneos")
  inspect(IOSSim.sdk_name(), content="iphonesimulator")
  inspect(VisionOS.sdk_name(), content="xros")
  inspect(VisionOSSim.sdk_name(), content="xrsimulator")
  inspect(TvOS.sdk_name(), content="appletvos")
  inspect(TvOSSim.sdk_name(), content="appletvsimulator")
  inspect(MacCatalyst.sdk_name(), content="macosx")
  inspect(IOSSim.config_key(), content="ios")
  inspect(VisionOSSim.config_key(), content="visionos")
  inspect(TvOSSim.config_key(), content="tvos")
  inspect(MacCatalyst.is_catalyst(), content="true")
  inspect(IOSSim.is_catalyst(), content="false")
  inspect(MacOS.clang_target("arm64"), content="arm64-apple-macos14.0")
  inspect(IOS.clang_target("x86_64"), content="arm64-apple-ios17.0")
  inspect(IOSSim.clang_target("arm64"), content="arm64-apple-ios17.0-simulator")
  inspect(
    IOSSim.clang_target("x86_64"),
    content="x86_64-apple-ios17.0-simulator",
  )
  inspect(
    VisionOSSim.clang_target("arm64"),
    content="arm64-apple-xros1.0-simulator",
  )
  inspect(
    TvOSSim.clang_target("arm64"),
    content="arm64-apple-tvos17.0-simulator",
  )
  inspect(WatchOS.clang_target("arm64"), content="arm64-apple-watchos10.0")
  inspect(
    WatchOSSim.clang_target("arm64"),
    content="arm64-apple-watchos10.0-simulator",
  )
  inspect(
    MacCatalyst.clang_target("arm64"),
    content="arm64-apple-ios17.0-macabi",
  )
}

///|
test "parse_cli_target CLI and OBJC2_TARGET precedence" {
  inspect(parse_cli_target(["Objc2Tools"], None) == Ok(MacOS), content="true")
  inspect(
    parse_cli_target(["Objc2Tools"], Some("ios-sim")) == Ok(IOSSim),
    content="true",
  )
  inspect(
    parse_cli_target(["Objc2Tools", "--target", "visionos-sim"], Some("macos")) ==
    Ok(VisionOSSim),
    content="true",
  )
  inspect(
    parse_cli_target(["Objc2Tools", "--target=tvos"], None) == Ok(TvOS),
    content="true",
  )
  inspect(
    parse_cli_target(["Objc2Tools", "-t", "maccatalyst"], None) ==
    Ok(MacCatalyst),
    content="true",
  )
  inspect(
    match parse_cli_target(["Objc2Tools", "--target"], None) {
      Err(_) => true
      Ok(_) => false
    },
    content="true",
  )
}

///|
test "TranslationConfig platform matrix and public-header defines" {
  let uikit = load_config_file("UIKit/translation-config.toml").unwrap()
  inspect(uikit.supports_target(MacOS), content="false")
  inspect(uikit.supports_target(IOS), content="true")
  inspect(uikit.supports_target(IOSSim), content="true")
  inspect(uikit.supports_target(VisionOS), content="true")
  inspect(uikit.supports_target(TvOS), content="true")
  inspect(uikit.supports_target(MacCatalyst), content="true")

  let appkit = load_config_file("AppKit/translation-config.toml").unwrap()
  inspect(appkit.supports_target(MacOS), content="true")
  inspect(appkit.supports_target(IOSSim), content="false")
  inspect(appkit.supports_target(VisionOS), content="false")
  inspect(appkit.supports_target(MacCatalyst), content="true")

  let arkit = load_config_file("ARKit/translation-config.toml").unwrap()
  inspect(arkit.supports_target(MacOS), content="false")
  inspect(arkit.supports_target(IOSSim), content="true")
  inspect(arkit.supports_target(VisionOS), content="true")
  inspect(
    arkit.header_defines() == ["-DUSE_ARKIT_PUBLIC_HEADERS=1"],
    content="true",
  )

  let passkit = load_config_file("PassKit/translation-config.toml").unwrap()
  inspect(
    passkit.header_defines() == ["-DPK_USE_PUBLIC_PASSKIT=1"],
    content="true",
  )

  let security = load_config_file("Security/translation-config.toml").unwrap()
  inspect(security.header_defines().length(), content="0")

  let fixture = TranslationConfig::empty()
  inspect(fixture.supports_target(MacOS), content="true")
  inspect(fixture.supports_target(IOSSim), content="true")
}

///|
test "scan_mbt_pkg_refs and platform-aware moon.pkg rewriting" {
  let valid : Map[String, Bool] = Map([
    ("Foundation", true),
    ("CoreFoundation", true),
    ("AppKit", true),
    ("UIKit", true),
    ("CoreAudioTypes", true),
    ("WebKit", true),
  ])
  let src =
    #|// @AppKit ignored in comment
    #|let s = "@AppKit ignored in string"
    #|pub fn f(x : @Foundation.NSString, v : @UIKit.UIView, w : @WebKit.WKWebView) -> Unit { () }
  inspect(
    scan_mbt_pkg_refs(src, "WebKit", valid) == ["UIKit", "Foundation"],
    content="true",
  )

  let wk_cfg = load_config_file("WebKit/translation-config.toml").unwrap()
  let pkg_cfgs : Map[String, TranslationConfig] = Map([
    (
      "Foundation",
      load_config_file("Foundation/translation-config.toml").unwrap(),
    ),
    (
      "CoreFoundation",
      load_config_file("CoreFoundation/translation-config.toml").unwrap(),
    ),
    (
      "CoreGraphics",
      load_config_file("CoreGraphics/translation-config.toml").unwrap(),
    ),
    ("AppKit", load_config_file("AppKit/translation-config.toml").unwrap()),
    ("UIKit", load_config_file("UIKit/translation-config.toml").unwrap()),
    ("WebKit", wk_cfg),
  ])
  let mac_imports = compute_pkg_imports(
    "WebKit",
    wk_cfg,
    "fn f(v : @AppKit.NSView) -> Unit { () }",
    "",
    pkg_cfgs,
    MacOS,
  )
  inspect(mac_imports.contains("AppKit"), content="true")
  inspect(mac_imports.contains("UIKit"), content="false")

  let ios_imports = compute_pkg_imports(
    "WebKit",
    wk_cfg,
    "fn f(v : @UIKit.UIView) -> Unit { () }",
    "",
    pkg_cfgs,
    IOSSim,
  )
  inspect(ios_imports.contains("UIKit"), content="true")
  inspect(ios_imports.contains("AppKit"), content="false")

  let existing_nw =
    #|// Network — hand-maintained C stub for dispatch/nw functions.
    #|
    #|import {
    #|  "opraying/objc2/Objc2Runtime",
    #|  "opraying/objc2/Foundation",
    #|}
    #|
    #|supported_targets = "native"
    #|
    #|options(
    #|  "native-stub": [ "network.generated.m", "nw_stub.c" ],
    #|  link: {
    #|    "native": {
    #|      "cc-link-flags": "-framework Network -framework Foundation -lobjc",
    #|    },
    #|  },
    #|)
  let rendered_nw = render_target_moon_pkg(
    "Network",
    existing_nw,
    "network.generated.m",
    ["Objc2Runtime", "Foundation", "CoreAudioTypes"],
  )
  inspect(
    rendered_nw.contains(
      "\"native-stub\": [ \"network.generated.m\", \"nw_stub.c\" ],",
    ),
    content="true",
  )
  inspect(
    rendered_nw.contains(
      "// Network — hand-maintained C stub for dispatch/nw functions.",
    ),
    content="true",
  )
  // Link flags are per-platform and come from scripts/prebuild.mbtx
  // (link_configs), so the rendered moon.pkg is identical on every target.
  inspect(rendered_nw.contains("cc-link-flags"), content="false")
  inspect(
    rendered_nw.contains("  \"opraying/objc2/CoreAudioTypes\",\n"),
    content="true",
  )
  let rendered_wk = render_target_moon_pkg(
    "WebKit", "", "web-kit.generated.m", ios_imports,
  )
  inspect(rendered_wk.contains("-framework"), content="false")
  inspect(
    rendered_wk.contains("\"native-stub\": [ \"web-kit.generated.m\" ],"),
    content="true",
  )
}

///|
test "uikit_unsupported_stub_mbt and seed_existing_opaques" {
  let stub = uikit_unsupported_stub_mbt()
  inspect(stub.contains("pub struct UIColor"), content="true")
  inspect(stub.contains("pub struct UIFont"), content="true")
  inspect(stub.contains("pub struct UIImage"), content="true")
  inspect(stub.contains("pub struct UIResponder"), content="true")
  inspect(stub.contains("pub struct UIView"), content="true")
  inspect(stub.contains("pub struct UILabel"), content="true")

  let opaques : Map[String, Bool] = Map([])
  let sample =
    #|pub type Drag
    #|pub type HIShape
    #|pub fn HIShape::as_cftype(self : HIShape) -> CFType {
  seed_existing_opaques(sample, opaques)
  inspect(opaques.get("Drag") == Some(false), content="true")
  inspect(opaques.get("HIShape") == Some(true), content="true")
}

///|
test "parse_header_with_target filters target-unavailable C functions and symbols" {
  let hdr =
    #|void mac_only_fn(int x) __attribute__((availability(ios, unavailable)));
    #|void shared_fn(int x);
  let ios_ir = parse_header_with_target(
    "AvailProbe.m",
    hdr,
    "",
    "arm64-apple-ios17.0-simulator",
    false,
    [],
  ).unwrap()
  inspect(ios_ir.function("mac_only_fn") == None, content="true")
  inspect(ios_ir.function("shared_fn") != None, content="true")

  let mac_ir = parse_header_with_target(
    "AvailProbe.m",
    hdr,
    "",
    "arm64-apple-macos14.0",
    false,
    [],
  ).unwrap()
  inspect(mac_ir.function("mac_only_fn") != None, content="true")
  inspect(mac_ir.function("shared_fn") != None, content="true")
}

///|
test "is_mbt_reserved escapes constructor/atomic and apply drops _-prefixed private classes" {
  inspect(mbt_safe_ident("constructor"), content="constructor_")
  inspect(mbt_safe_ident("atomic"), content="atomic_")
  let ir : HeaderIr = {
    classes: [
      {
        name: "_XCTSkipFailureException",
        super_name: Some("NSException"),
        framework: "XCTest",
        methods: [],
      },
      {
        name: "XCTestCase",
        super_name: Some("NSObject"),
        framework: "XCTest",
        methods: [],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let applied = TranslationConfig::empty().apply(ir)
  inspect(applied.classes.length(), content="1")
  inspect(applied.classes[0].name, content="XCTestCase")
}

///|
test "iPhoneSimulator SDK parses UIColor when Xcode iOS SDK is installed" {
  match sdk_root_for("iphonesimulator") {
    None => ()
    Some(sdk) => {
      let triple = IOSSim.clang_target(host_arch())
      let ir = parse_header_with_target(
        "UIColorProbe.m",
        "#import <UIKit/UIColor.h>\n",
        sdk,
        triple,
        false,
        [],
      ).unwrap()
      inspect(
        match ir.class("UIColor") {
          Some(c) => c.methods.length() > 5
          None => false
        },
        content="true",
      )
    }
  }
}

///|
test "render_target_moon_pkg keeps test-only imports" {
  let existing =
    #|// CoreVideo.
    #|
    #|import {
    #|  "opraying/objc2/Objc2Runtime",
    #|}
    #|
    #|import {
    #|  "opraying/objc2/Metal",
    #|} for "test"
    #|
    #|options(
    #|  "native-stub": [ "cv.generated.m" ],
    #|)
  let out = render_target_moon_pkg("CoreVideo", existing, "cv.generated.m", [
    "Objc2Runtime", "CoreFoundation", "Metal",
  ])
  inspect(
    out,
    content=(
      #|// CoreVideo.
      #|
      #|import {
      #|  "opraying/objc2/Objc2Runtime",
      #|  "opraying/objc2/CoreFoundation",
      #|}
      #|
      #|import {
      #|  "opraying/objc2/Metal",
      #|} for "test"
      #|
      #|supported_targets = "native"
      #|
      #|warnings = "-deprecated"
      #|
      #|options(
      #|  "native-stub": [ "cv.generated.m" ],
      #|)
      #|
    ),
  )
  // Once the generated library references it, it moves to the main imports.
  let moved = render_target_moon_pkg(
    "CoreVideo",
    existing,
    "cv.generated.m",
    ["Objc2Runtime", "CoreFoundation", "Metal"],
    lib_refs=["CoreFoundation", "Metal"],
  )
  assert_true(moved.contains("  \"opraying/objc2/Metal\",\n}"))
  assert_false(moved.contains("for \"test\""))
}

///|
test "render_target_moon_pkg emits and preserves stub-cc-flags for Foundation" {
  let rendered_fnd = render_target_moon_pkg(
    "Foundation",
    "",
    "foundation.generated.m",
    ["Objc2Runtime", "Dispatch", "CoreFoundation"],
  )
  assert_true(rendered_fnd.contains("\"stub-cc-flags\": \"-O2 -DNDEBUG\","))
  assert_true(rendered_fnd.contains("pkgtype(kind: \"library\")"))
  let preserved = render_target_moon_pkg(
    "Foundation",
    rendered_fnd,
    "foundation.generated.m",
    ["Objc2Runtime", "Dispatch", "CoreFoundation"],
  )
  assert_eq(preserved, rendered_fnd)
}

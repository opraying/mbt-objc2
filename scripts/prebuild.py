#!/usr/bin/env python3
"""objc2 pre-build config script (moon.mod: "--moonbit-unstable-prebuild").

moon runs this before every check/build/test, for this module and for any
module that depends on it. It prints one JSON object on stdout:

  link_configs: one entry per Apple package with the -framework flags that
                package needs on the selected platform. moon propagates
                these flags to every executable / test that (transitively)
                imports the package, so moon.pkg files carry no link flags.
  vars:         OBJC2_TARGET / OBJC2_SDKROOT (usable as undefined).

Platform: OBJC2_TARGET (macos | ios | ios-sim | visionos | visionos-sim |
tvos | tvos-sim | watchos | watchos-sim | maccatalyst). Default: macos. Frameworks missing from the
target SDK (AppKit on iOS, UIKit on macOS, header-only CoreAudioTypes, ...)
get no flag, so a package that is unavailable on a platform still compiles.
C functions missing from a platform the package supports are resolved at run
time by the generated stubs (Objc2Tools `weak_fns`), not linked.

Compiling for a non-host platform also needs MOON_CC=scripts/apple-cc/cc
(see scripts/objc2). Diagnostics go to stderr; stdout is JSON only.
"""
import json
import os
import re
import subprocess
import sys

PLATFORMS = {
    # name: (xcrun sdk, catalyst)
    "macos": ("macosx", False),
    "ios": ("iphoneos", False),
    "ios-sim": ("iphonesimulator", False),
    "visionos": ("xros", False),
    "visionos-sim": ("xrsimulator", False),
    "tvos": ("appletvos", False),
    "tvos-sim": ("appletvsimulator", False),
    "watchos": ("watchos", False),
    "watchos-sim": ("watchsimulator", False),
    "maccatalyst": ("macosx", True),
}
ALIASES = {
    "macosx": "macos",
    "iphoneos": "ios",
    "iphonesimulator": "ios-sim",
    "ios-simulator": "ios-sim",
    "xros": "visionos",
    "xrsimulator": "visionos-sim",
    "visionos-simulator": "visionos-sim",
    "appletvos": "tvos",
    "appletvsimulator": "tvos-sim",
    "tvos-simulator": "tvos-sim",
    "watchsimulator": "watchos-sim",
    "watchos-simulator": "watchos-sim",
    "catalyst": "maccatalyst",
    "macabi": "maccatalyst",
}

APPLE_MBT_TARGETS = {
    "macos": "macos",
    "macos-arm64": "macos",
    "macos-x86_64": "macos",
    "macosx": "macos",
    "ios": "ios",
    "ios-arm64": "ios",
    "iphoneos": "ios",
    "ios-sim": "ios-sim",
    "ios-sim-arm64": "ios-sim",
    "ios-sim-x86_64": "ios-sim",
    "iphonesimulator": "ios-sim",
    "ios-simulator": "ios-sim",
    "visionos": "visionos",
    "visionos-arm64": "visionos",
    "xros": "visionos",
    "visionos-sim": "visionos-sim",
    "visionos-sim-arm64": "visionos-sim",
    "visionos-sim-x86_64": "visionos-sim",
    "xrsimulator": "visionos-sim",
    "visionos-simulator": "visionos-sim",
    "tvos": "tvos",
    "tvos-arm64": "tvos",
    "appletvos": "tvos",
    "tvos-sim": "tvos-sim",
    "tvos-sim-arm64": "tvos-sim",
    "tvos-sim-x86_64": "tvos-sim",
    "appletvsimulator": "tvos-sim",
    "tvos-simulator": "tvos-sim",
    "watchos": "watchos",
    "watchos-arm64": "watchos",
    "watchos-sim": "watchos-sim",
    "watchos-sim-arm64": "watchos-sim",
    "watchos-sim-x86_64": "watchos-sim",
    "watchsimulator": "watchos-sim",
    "watchos-simulator": "watchos-sim",
    "maccatalyst": "maccatalyst",
    "maccatalyst-arm64": "maccatalyst",
    "maccatalyst-x86_64": "maccatalyst",
    "catalyst": "maccatalyst",
    "macabi": "maccatalyst",
}

# Packages whose framework flags come from somewhere other than
# translation-config.toml. Objc2Runtime links Foundation + libobjc once for
# everyone (every package imports it), so other packages never repeat them.
STATIC = {
    # -dead_strip: generated .m stubs are platform-neutral (no SDK headers),
    # so one object can reference C functions only some platforms export
    # (NSRectFill on macOS). Unreferenced stubs are stripped before ld64
    # resolves them; calling one on the wrong platform is still a link error.
    "Objc2Runtime": ["-Wl,-dead_strip", "-framework", "Foundation", "-lobjc"],
    "Darwin": [],
    "Dispatch": [],
    "Sqlite3": ["-lsqlite3"],
    # usr/include packages (framework = "usr:<name>"): libSystem except
    # libcompression.
    "Compression": ["-lcompression"],
    # Swift bridge; swiftc build + Swift runtime flags live in prebuild.mjs
    # only (moon.mod runs the .mjs).
    "CryptoKit": ["-framework", "CryptoKit"],
    "FoundationModels": [],
    "OS": [],
    "DarwinNotify": [],
    "XPC": [],
    "AppleArchive": ["-lAppleArchive"],
    "EndpointSecurity": ["-lEndpointSecurity"],
    "DNSSD": [],
}
PROVIDED_BY_RUNTIME = {"Foundation"}
# Extra frameworks a package's own stubs touch (beyond its own framework).
EXTRA = {
    "AVFoundation": ["CoreMedia", "CoreVideo", "IOSurface"],
    "AudioToolbox": ["AVFAudio", "CoreAudio"],
    "CoreGraphics": ["IOSurface"],
    "CoreVideo": ["Metal", "IOSurface"],
    "ScreenCaptureKit": ["CoreVideo", "IOSurface"],
}


def log(msg):
    sys.stderr.write("objc2-prebuild: %s\n" % msg)


def emit(obj):
    sys.stdout.write(json.dumps(obj))
    sys.stdout.write("\n")


def module_name(mod_path):
    try:
        with open(mod_path) as f:
            for line in f:
                m = re.match(r'\s*name\s*=\s*"([^"]+)"', line)
                if m:
                    return m.group(1)
    except OSError:
        pass
    return "opraying/objc2"


def sdk_path(sdk):
    try:
        out = subprocess.check_output(
            ["xcrun", "--sdk", sdk, "--show-sdk-path"], stderr=subprocess.DEVNULL
        )
        return out.decode().strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def fw_linkable(fw_dir, name):
    for rel in (name + ".tbd", "Versions/Current/" + name + ".tbd", name,
                "Versions/Current/" + name):
        if os.path.isfile(os.path.join(fw_dir, rel)):
            return True
    return False


def main():
    mbt_target = os.environ.get("MBT_TARGET", "").strip().lower()
    if mbt_target:
        if mbt_target not in APPLE_MBT_TARGETS:
            emit({"vars": {"OBJC2_TARGET": "inactive", "OBJC2_SDKROOT": ""}, "link_configs": []})
            return
        target = APPLE_MBT_TARGETS[mbt_target]
    else:
        raw = os.environ.get("OBJC2_TARGET", "").strip().lower() or "macos"
        target = ALIASES.get(raw, raw)
    if target not in PLATFORMS:
        log("unknown OBJC2_TARGET=%r (expected %s)" % (target, ", ".join(PLATFORMS)))
        sys.exit(1)
    if os.environ.get("MOON_BACKEND", "native") not in ("native", "llvm"):
        emit({"vars": {"OBJC2_TARGET": target}})
        return
    sdk_name, catalyst = PLATFORMS[target]
    sdk = sdk_path(sdk_name) if sys.platform == "darwin" else ""
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    mod = module_name(os.path.join(root, "moon.mod"))
    if not sdk:
        # Cloud / Linux: Objc2Encode and Objc2Tools need no Apple frameworks.
        log("no %s SDK; emitting no framework link flags" % sdk_name)
        emit({"vars": {"OBJC2_TARGET": target, "OBJC2_SDKROOT": ""}, "link_configs": []})
        return

    sys_fw = os.path.join(sdk, "System/Library/Frameworks")
    ios_support = os.path.join(sdk, "System/iOSSupport/System/Library/Frameworks")
    dev_fw = os.path.normpath(os.path.join(sdk, "../../Library/Frameworks"))

    def kind(fw):
        """0 absent/header-only, 1 system, 2 developer (XCTest), 3 iOSSupport."""
        if catalyst and fw_linkable(os.path.join(ios_support, fw + ".framework"), fw):
            return 3
        if fw_linkable(os.path.join(sys_fw, fw + ".framework"), fw):
            return 1
        if fw_linkable(os.path.join(dev_fw, fw + ".framework"), fw):
            return 2
        return 0

    configs = []
    used_ios_support = False
    for entry in sorted(os.listdir(root)):
        pkg_dir = os.path.join(root, entry)
        if not os.path.isfile(os.path.join(pkg_dir, "moon.pkg")):
            continue
        if entry in STATIC:
            flags = list(STATIC[entry])
        else:
            cfg = os.path.join(pkg_dir, "translation-config.toml")
            if not os.path.isfile(cfg):
                continue
            fw = entry
            with open(cfg) as f:
                for line in f:
                    m = re.match(r'\s*framework\s*=\s*"([^"]+)"', line)
                    if m:
                        fw = m.group(1)
                        break
            flags = []
            for name in [fw] + EXTRA.get(entry, []):
                if name in PROVIDED_BY_RUNTIME:
                    continue
                k = kind(name)
                if k == 0:
                    continue
                if k == 2:
                    flags += ["-F" + dev_fw, "-Wl,-rpath," + dev_fw]
                if k == 3:
                    used_ios_support = True
                flags += ["-framework", name]
            if entry == "Carbon" and "Carbon" in flags:
                flags += ["-undefined", "dynamic_lookup"]
        if flags:
            configs.append({"package": "%s/%s" % (mod, entry), "link_flags": " ".join(flags)})
    if used_ios_support:
        for c in configs:
            if c["package"] == mod + "/Objc2Runtime":
                c["link_flags"] = "-F" + ios_support + " " + c["link_flags"]
    emit({
        "vars": {"OBJC2_TARGET": target, "OBJC2_SDKROOT": sdk},
        "link_configs": configs,
    })


if __name__ == "__main__":
    main()
#!/usr/bin/env node
/**
 * objc2 pre-build config script (moon.mod: "--moonbit-unstable-prebuild").
 *
 * moon runs this before every check/build/test, for this module and for any
 * module that depends on it. It prints one JSON object on stdout:
 *   - vars: OBJC2_TARGET / OBJC2_SDKROOT
 *   - link_configs: per-package -framework flags on the selected Apple platform.
 */

import { execFileSync } from "node:child_process"
import { existsSync, mkdirSync, readdirSync, readFileSync, statSync } from "node:fs"
import { dirname, join, normalize, resolve } from "node:path"
import { fileURLToPath } from "node:url"

const PLATFORMS = {
  // name: [xcrun sdk, catalyst]
  macos: ["macosx", false],
  ios: ["iphoneos", false],
  "ios-sim": ["iphonesimulator", false],
  visionos: ["xros", false],
  "visionos-sim": ["xrsimulator", false],
  tvos: ["appletvos", false],
  "tvos-sim": ["appletvsimulator", false],
  watchos: ["watchos", false],
  "watchos-sim": ["watchsimulator", false],
  maccatalyst: ["macosx", true],
}

const ALIASES = {
  macosx: "macos",
  iphoneos: "ios",
  iphonesimulator: "ios-sim",
  "ios-simulator": "ios-sim",
  xros: "visionos",
  xrsimulator: "visionos-sim",
  "visionos-simulator": "visionos-sim",
  appletvos: "tvos",
  appletvsimulator: "tvos-sim",
  "tvos-simulator": "tvos-sim",
  watchsimulator: "watchos-sim",
  "watchos-simulator": "watchos-sim",
  catalyst: "maccatalyst",
  macabi: "maccatalyst",
}

const APPLE_MBT_TARGETS = {
  macos: "macos",
  "macos-arm64": "macos",
  "macos-x86_64": "macos",
  macosx: "macos",
  ios: "ios",
  "ios-arm64": "ios",
  iphoneos: "ios",
  "ios-sim": "ios-sim",
  "ios-sim-arm64": "ios-sim",
  "ios-sim-x86_64": "ios-sim",
  iphonesimulator: "ios-sim",
  "ios-simulator": "ios-sim",
  visionos: "visionos",
  "visionos-arm64": "visionos",
  xros: "visionos",
  "visionos-sim": "visionos-sim",
  "visionos-sim-arm64": "visionos-sim",
  "visionos-sim-x86_64": "visionos-sim",
  xrsimulator: "visionos-sim",
  "visionos-simulator": "visionos-sim",
  tvos: "tvos",
  "tvos-arm64": "tvos",
  appletvos: "tvos",
  "tvos-sim": "tvos-sim",
  "tvos-sim-arm64": "tvos-sim",
  "tvos-sim-x86_64": "tvos-sim",
  appletvsimulator: "tvos-sim",
  "tvos-simulator": "tvos-sim",
  watchos: "watchos",
  "watchos-arm64": "watchos",
  "watchos-sim": "watchos-sim",
  "watchos-sim-arm64": "watchos-sim",
  "watchos-sim-x86_64": "watchos-sim",
  watchsimulator: "watchos-sim",
  "watchos-simulator": "watchos-sim",
  maccatalyst: "maccatalyst",
  "maccatalyst-arm64": "maccatalyst",
  "maccatalyst-x86_64": "maccatalyst",
  catalyst: "maccatalyst",
  macabi: "maccatalyst",
}

// Packages whose framework flags come from somewhere other than
// translation-config.toml. Objc2Runtime links Foundation + libobjc once for
// everyone (every package imports it), so other packages never repeat them.
const STATIC = {
  Objc2Runtime: ["-Wl,-dead_strip", "-framework", "Foundation", "-lobjc"],
  Darwin: [],
  Dispatch: [],
  Sqlite3: ["-lsqlite3"],
  // usr/include packages (framework = "usr:<name>"): libSystem except
  // libcompression.
  Compression: ["-lcompression"],
  // Swift-only framework through a Swift bridge (swiftFlags below).
  CryptoKit: ["-framework", "CryptoKit"],
  // Weak-linked in swiftFlags (newer than the deployment floor).
  FoundationModels: [],
  // ActivityKit (iOS): the Swift bridge autolinks it on iOS only.
  ActivityKit: [],
  // WidgetKit app-side API (Swift-only); weak-linked in swiftFlags.
  WidgetKit: [],
  OS: [],
  DarwinNotify: [],
  XPC: [],
  AppleArchive: ["-lAppleArchive"],
  EndpointSecurity: ["-lEndpointSecurity"],
  DNSSD: [],
}

const PROVIDED_BY_RUNTIME = new Set(["Foundation"])

// Drop `-lX` when the target SDK has no libX (EndpointSecurity is macOS-only,
// libAppleArchive is missing from some slices), like framework flags are
// dropped when the framework is not linkable. An import of such a package
// then links on every target; calls raise via the generated availability
// guards instead of failing at link time.
function sdkPresent(flags, sdk) {
  if (!sdk) return flags
  return flags.filter((f) => {
    const m = /^-l(.+)$/.exec(f)
    if (!m || m[1] === "objc" || m[1] === "m") return true
    const lib = join(sdk, "usr/lib", `lib${m[1]}`)
    return [".tbd", ".dylib", ".a"].some((ext) => existsSync(lib + ext))
  })
}

// Extra frameworks a package's own stubs touch (beyond its own framework).
const EXTRA = {
  AVFoundation: ["CoreMedia", "CoreVideo", "IOSurface"],
  AudioToolbox: ["AVFAudio", "CoreAudio"],
  CoreGraphics: ["IOSurface"],
  CoreVideo: ["Metal", "IOSurface"],
  ScreenCaptureKit: ["CoreVideo", "IOSurface"],
}

function log(msg) {
  process.stderr.write(`objc2-prebuild: ${msg}\n`)
}

function emit(obj) {
  process.stdout.write(`${JSON.stringify(obj)}\n`)
}

function isFile(p) {
  try {
    return statSync(p).isFile()
  } catch {
    return false
  }
}

function moduleName(modPath) {
  try {
    const txt = readFileSync(modPath, "utf8")
    for (const line of txt.split(/\r?\n/)) {
      const m = line.match(/^\s*name\s*=\s*"([^"]+)"/)
      if (m) return m[1]
    }
  } catch {
    // Fallback to canonical module name.
  }
  return "opraying/objc2"
}

function sdkPath(sdk) {
  try {
    return execFileSync("xcrun", ["--sdk", sdk, "--show-sdk-path"], {
      encoding: "utf8",
      stdio: ["ignore", "pipe", "ignore"],
    }).trim()
  } catch {
    return ""
  }
}

function fwLinkable(fwDir, name) {
  for (const rel of [
    `${name}.tbd`,
    `Versions/Current/${name}.tbd`,
    name,
    `Versions/Current/${name}`,
  ]) {
    if (isFile(join(fwDir, rel))) return true
  }
  return false
}

// Swift bridges (Swift-only frameworks such as CryptoKit): every *.swift in a
// package directory is compiled with swiftc into
// _cache/swift/<target>/lib<Pkg>Swift.a (rebuilt when a source is newer) and
// linked into executables that import the package, with the OS Swift
// runtime (/usr/lib/swift). The @_cdecl functions are the package's C ABI.
const SWIFT_TRIPLES = {
  macos: (a, m) => `${a}-apple-macos${m.MACOS}`,
  ios: (_a, m) => `arm64-apple-ios${m.IOS}`,
  "ios-sim": (a, m) => `${a}-apple-ios${m.IOS}-simulator`,
  visionos: (_a, m) => `arm64-apple-xros${m.VISIONOS}`,
  "visionos-sim": (a, m) => `${a}-apple-xros${m.VISIONOS}-simulator`,
  tvos: (_a, m) => `arm64-apple-tvos${m.TVOS}`,
  "tvos-sim": (a, m) => `${a}-apple-tvos${m.TVOS}-simulator`,
  watchos: (_a, m) => `arm64_32-apple-watchos${m.WATCHOS}`,
  "watchos-sim": (a, m) => `${a}-apple-watchos${m.WATCHOS}-simulator`,
  maccatalyst: (a, m) => `${a}-apple-ios${m.MACCATALYST}-macabi`,
}

function minOs(root) {
  const m = { MACOS: "14.0", IOS: "17.0", TVOS: "17.0", WATCHOS: "10.0", VISIONOS: "1.0", MACCATALYST: "17.0" }
  try {
    for (const line of readFileSync(join(root, "scripts/min-os.env"), "utf8").split(/\r?\n/)) {
      const r = line.match(/^OBJC2_MIN_([A-Z]+)=\$\{OBJC2_MIN_[A-Z]+:-([0-9.]+)\}/)
      if (r) m[r[1]] = process.env[`OBJC2_MIN_${r[1]}`] || r[2]
    }
  } catch {
    // Defaults above.
  }
  return m
}

function mtime(p) {
  try {
    return statSync(p).mtimeMs
  } catch {
    return 0
  }
}

// Swift bridges whose framework is newer than the deployment floor: the
// bridge gates every use with `if #available`, autolinking is turned off for
// the framework, and it is linked weak, so the binary still loads on older
// systems (and on SDKs without it the bridge compiles its fallback branch).
const SWIFT_WEAK_FRAMEWORKS = {
  FoundationModels: ["FoundationModels"],
  WidgetKit: ["WidgetKit"],
}

function swiftFlags(root, pkgDir, entry, target, sdk) {
  const srcs = readdirSync(pkgDir)
    .filter((f) => f.endsWith(".swift"))
    .sort()
    .map((f) => join(pkgDir, f))
  if (srcs.length === 0) return []
  const arch = process.arch === "x64" ? "x86_64" : "arm64"
  const triple = SWIFT_TRIPLES[target](arch, minOs(root))
  const outDir = join(process.env.MOON_BUILD_DIR || join(root, "_cache"), "swift", target)
  const lib = join(outDir, `lib${entry}Swift.a`)
  const weak = (SWIFT_WEAK_FRAMEWORKS[entry] ?? []).filter((f) =>
    existsSync(join(sdk, "System/Library/Frameworks", `${f}.framework`)),
  )
  const noAutolink = weak.flatMap((f) => ["-Xfrontend", "-disable-autolink-framework", "-Xfrontend", f])
  const newest = Math.max(...srcs.map(mtime), mtime(fileURLToPath(import.meta.url)))
  if (mtime(lib) < newest) {
    mkdirSync(outDir, { recursive: true })
    try {
      execFileSync(
        "xcrun",
        ["swiftc", "-parse-as-library", "-emit-library", "-static", "-O",
          "-module-name", `Objc2${entry}Bridge`, "-target", triple, "-sdk", sdk,
          ...noAutolink, "-o", lib, ...srcs],
        { stdio: ["ignore", "ignore", "inherit"] },
      )
    } catch {
      log(`swiftc failed for ${entry} (${triple}); ${entry} will not link`)
      return []
    }
  }
  let toolLib = ""
  try {
    const swiftc = execFileSync("xcrun", ["--find", "swiftc"], {
      encoding: "utf8",
      stdio: ["ignore", "pipe", "ignore"],
    }).trim()
    const plat = (sdk.match(/([A-Za-z]+)[0-9.]*\.sdk\/?$/)?.[1] ?? "MacOSX").toLowerCase()
    toolLib = join(dirname(dirname(swiftc)), "lib/swift", plat)
  } catch {
    // Compatibility libraries are only needed below the floors used here.
  }
  return [
    lib,
    `-L${join(sdk, "usr/lib/swift")}`,
    ...(toolLib ? [`-L${toolLib}`] : []),
    "-Wl,-rpath,/usr/lib/swift",
    ...weak.map((f) => `-Wl,-weak_framework,${f}`),
  ]
}

function main() {
  const mbtTarget = (process.env.MBT_TARGET ?? "").trim().toLowerCase()
  let target
  if (mbtTarget) {
    if (!Object.prototype.hasOwnProperty.call(APPLE_MBT_TARGETS, mbtTarget)) {
      emit({
        vars: { OBJC2_TARGET: "inactive", OBJC2_SDKROOT: "" },
        link_configs: [],
      })
      return
    }
    target = APPLE_MBT_TARGETS[mbtTarget]
  } else {
    const raw = (process.env.OBJC2_TARGET ?? "").trim().toLowerCase() || "macos"
    target = ALIASES[raw] ?? raw
  }

  if (!Object.prototype.hasOwnProperty.call(PLATFORMS, target)) {
    log(
      `unknown OBJC2_TARGET=${JSON.stringify(target)} (expected ${Object.keys(PLATFORMS).join(", ")})`,
    )
    process.exit(1)
  }

  const backend = (process.env.MOON_BACKEND ?? "native").trim().toLowerCase()
  if (backend !== "native" && backend !== "llvm") {
    emit({ vars: { OBJC2_TARGET: target, OBJC2_SDKROOT: "" }, link_configs: [] })
    return
  }

  const verbose = process.env.OBJC2_PREBUILD_VERBOSE === "1"
  const [sdkName, catalyst] = PLATFORMS[target]
  if (process.platform !== "darwin") {
    if (verbose) {
      log(`non-darwin host (${process.platform}); emitting no framework link flags`)
    }
    emit({ vars: { OBJC2_TARGET: target, OBJC2_SDKROOT: "" }, link_configs: [] })
    return
  }

  const sdk = sdkPath(sdkName)
  if (!sdk) {
    if (verbose) {
      log(`no ${sdkName} SDK; emitting no framework link flags`)
    }
    emit({ vars: { OBJC2_TARGET: target, OBJC2_SDKROOT: "" }, link_configs: [] })
    return
  }

  const root = resolve(dirname(fileURLToPath(import.meta.url)), "..")
  const mod = moduleName(join(root, "moon.mod"))
  const sysFw = join(sdk, "System/Library/Frameworks")
  const iosSupport = join(sdk, "System/iOSSupport/System/Library/Frameworks")
  const devFw = normalize(join(sdk, "../../Library/Frameworks"))

  function kind(fw) {
    if (catalyst && fwLinkable(join(iosSupport, `${fw}.framework`), fw)) {
      return 3
    }
    if (fwLinkable(join(sysFw, `${fw}.framework`), fw)) {
      return 1
    }
    if (fwLinkable(join(devFw, `${fw}.framework`), fw)) {
      return 2
    }
    return 0
  }

  const configs = []
  let usedIosSupport = false
  const entries = readdirSync(root).sort()

  for (const entry of entries) {
    const pkgDir = join(root, entry)
    if (!existsSync(join(pkgDir, "moon.pkg")) || !isFile(join(pkgDir, "moon.pkg"))) {
      continue
    }
    let flags
    if (Object.prototype.hasOwnProperty.call(STATIC, entry)) {
      flags = [...sdkPresent(STATIC[entry], sdk), ...swiftFlags(root, pkgDir, entry, target, sdk)]
    } else {
      const cfg = join(pkgDir, "translation-config.toml")
      if (!isFile(cfg)) continue
      let fw = entry
      const cfgLines = readFileSync(cfg, "utf8").split(/\r?\n/)
      for (const line of cfgLines) {
        const m = line.match(/^\s*framework\s*=\s*"([^"]+)"/)
        if (m) {
          fw = m[1]
          break
        }
      }
      flags = []
      const extras = EXTRA[entry] ?? []
      for (const name of [fw, ...extras]) {
        if (PROVIDED_BY_RUNTIME.has(name)) continue
        const k = kind(name)
        if (k === 0) continue
        if (k === 2) {
          flags.push(`-F${devFw}`, `-Wl,-rpath,${devFw}`)
        }
        if (k === 3) {
          usedIosSupport = true
        }
        flags.push("-framework", name)
      }
      if (entry === "Carbon" && flags.includes("Carbon")) {
        flags.push("-undefined", "dynamic_lookup")
      }
      // Generated ObjC package with a hand-written Swift bridge next to it
      // (StoreKit 2 in StoreKit/): only where the framework links.
      if (flags.includes(fw)) {
        flags.push(...swiftFlags(root, pkgDir, entry, target, sdk))
      }
    }
    if (flags.length > 0) {
      configs.push({
        package: `${mod}/${entry}`,
        link_flags: flags.join(" "),
      })
    }
  }

  if (usedIosSupport) {
    for (const c of configs) {
      if (c.package === `${mod}/Objc2Runtime`) {
        c.link_flags = `-F${iosSupport} ${c.link_flags}`
      }
    }
  }

  emit({
    vars: { OBJC2_TARGET: target, OBJC2_SDKROOT: sdk },
    link_configs: configs,
  })
}

main()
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
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs"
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
  OS: [],
  DarwinNotify: [],
  XPC: [],
  AppleArchive: ["-lAppleArchive"],
  EndpointSecurity: ["-lEndpointSecurity"],
  DNSSD: [],
}

const PROVIDED_BY_RUNTIME = new Set(["Foundation"])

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
      flags = [...STATIC[entry]]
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

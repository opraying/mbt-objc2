// Info.plist helpers for scripts/bundle-app.sh.
//   node scripts/lib/info-plist.mjs app-name <stem>          # PascalCase display name
//   node scripts/lib/info-plist.mjs catalyst-min-os <ver>    # Catalyst 17.0 -> macOS 14.0
//   node scripts/lib/info-plist.mjs write <plist> <target> <exec> <bundle-id> <name> \
//        <version> <build> <min-os> <lsuielement 0|1> <icon-file|"">
// `write` emits an XML plist with sorted keys (the layout plutil / plistlib use).
import fs from "node:fs";

function appName(stem) {
  const parts = stem.split(/[^a-zA-Z0-9]+/).filter(Boolean);
  return parts.map((p) => p.slice(0, 1).toUpperCase() + p.slice(1)).join("") || "App";
}

function catalystMinOs(ver) {
  // LaunchServices validates LSMinimumSystemVersion against the macOS
  // version: iOS / Catalyst major N maps to macOS major N - 3.
  const p = ver.split(".");
  const n = p[0].trim();
  if (!/^[+-]?\d+$/.test(n)) throw new Error(`invalid OS version: ${ver}`);
  const maj = Math.max(11, Number.parseInt(n, 10) - 3);
  return p.length > 1 ? `${maj}.${p[1]}` : `${maj}.0`;
}

function escapeXml(s) {
  if (/[\x00-\x08\x0b\x0c\x0e-\x1f]/.test(s)) {
    throw new Error("strings can't contain control characters; use bytes instead");
  }
  return s
    .replace(/\r\n/g, "\n")
    .replace(/\r/g, "\n")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

function emit(value, indent, out) {
  const pad = "\t".repeat(indent);
  if (value === true) out.push(`${pad}<true/>`);
  else if (value === false) out.push(`${pad}<false/>`);
  else if (typeof value === "number") out.push(`${pad}<integer>${value}</integer>`);
  else if (typeof value === "string") out.push(`${pad}<string>${escapeXml(value)}</string>`);
  else if (Array.isArray(value)) {
    if (!value.length) out.push(`${pad}<array/>`);
    else {
      out.push(`${pad}<array>`);
      for (const v of value) emit(v, indent + 1, out);
      out.push(`${pad}</array>`);
    }
  } else {
    const keys = Object.keys(value).sort();
    if (!keys.length) out.push(`${pad}<dict/>`);
    else {
      out.push(`${pad}<dict>`);
      for (const k of keys) {
        out.push(`${pad}\t<key>${escapeXml(k)}</key>`);
        emit(value[k], indent + 1, out);
      }
      out.push(`${pad}</dict>`);
    }
  }
}

function plistXml(data) {
  const out = [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">',
    '<plist version="1.0">',
  ];
  emit(data, 0, out);
  out.push("</plist>");
  return out.join("\n") + "\n";
}

const PLATFORMS = {
  ios: "iPhoneOS",
  "ios-sim": "iPhoneSimulator",
  tvos: "AppleTVOS",
  "tvos-sim": "AppleTVSimulator",
  visionos: "XROS",
  "visionos-sim": "XRSimulator",
  watchos: "WatchOS",
  "watchos-sim": "WatchSimulator",
};

function infoPlist([target, execName, bundleId, name, version, buildNum, minOs, lsui, iconFile]) {
  const data = {
    CFBundleDevelopmentRegion: "en",
    CFBundleExecutable: execName,
    CFBundleIdentifier: bundleId,
    CFBundleInfoDictionaryVersion: "6.0",
    CFBundleName: name,
    CFBundleDisplayName: name,
    CFBundlePackageType: "APPL",
    CFBundleShortVersionString: version,
    CFBundleVersion: buildNum,
  };
  if (iconFile) data.CFBundleIconFile = iconFile;
  if (target === "macos" || target === "maccatalyst") {
    data.LSMinimumSystemVersion = minOs;
    data.NSHighResolutionCapable = true;
    data.NSSupportsAutomaticGraphicsSwitching = true;
    if (lsui === "1") data.LSUIElement = true;
    return data;
  }
  data.CFBundleSupportedPlatforms = [PLATFORMS[target] ?? "iPhoneSimulator"];
  data.MinimumOSVersion = minOs;
  if (target === "ios" || target === "ios-sim") {
    data.LSRequiresIPhoneOS = true;
    data.UIDeviceFamily = [1, 2];
    data.UILaunchScreen = {};
    data.UIApplicationSceneManifest = {
      UIApplicationSupportsMultipleScenes: false,
      UISceneConfigurations: {},
    };
    data.UISupportedInterfaceOrientations = [
      "UIInterfaceOrientationPortrait",
      "UIInterfaceOrientationLandscapeLeft",
      "UIInterfaceOrientationLandscapeRight",
    ];
    data["UISupportedInterfaceOrientations~ipad"] = [
      "UIInterfaceOrientationPortrait",
      "UIInterfaceOrientationPortraitUpsideDown",
      "UIInterfaceOrientationLandscapeLeft",
      "UIInterfaceOrientationLandscapeRight",
    ];
  } else if (target === "tvos" || target === "tvos-sim") {
    data.UIDeviceFamily = [3];
  } else if (target === "visionos" || target === "visionos-sim") {
    data.UIDeviceFamily = [7];
    data.UIApplicationSceneManifest = {
      UIApplicationPreferredDefaultSceneSessionRole: "UIWindowSceneSessionRoleApplication",
      UIApplicationSupportsMultipleScenes: true,
      UISceneConfigurations: {},
    };
  } else if (target === "watchos" || target === "watchos-sim") {
    data.UIDeviceFamily = [4];
    data.WKApplication = true;
  }
  return data;
}

const [cmd, ...args] = process.argv.slice(2);
switch (cmd) {
  case "app-name":
    console.log(appName(args[0] ?? ""));
    break;
  case "catalyst-min-os":
    console.log(catalystMinOs(args[0] ?? ""));
    break;
  case "write":
    if (args.length !== 10) {
      console.error(`info-plist.mjs write: expected 10 arguments, got ${args.length}`);
      process.exit(2);
    }
    fs.writeFileSync(args[0], plistXml(infoPlist(args.slice(1))));
    break;
  default:
    console.error("usage: info-plist.mjs app-name <stem> | catalyst-min-os <ver> | write <plist> ...");
    process.exit(2);
}

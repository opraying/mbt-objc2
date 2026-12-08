// Repository tree invariants (run from the repo root by scripts/check-tree.sh):
//   (a) Every */*.generated.{m,mbt} symlink resolves to an existing file under generated/.
//   (b) Every @Pkg. reference in hand-written *.mbt (excluding *.generated.mbt,
//       *_test.mbt, and *_wbtest.mbt) has a matching moon.pkg import.
//   (c) Frameworks Apple deprecated wholesale are not re-added.
import fs from "node:fs";
import path from "node:path";
import { exists, glob2, isFile, isLink, pySort, splitlines } from "./fsutil.mjs";

const root = path.resolve(".");
const generatedRoot = path.join(root, "generated");
const errors = [];

// (a)
let symlinkCount = 0;
for (const suffix of [".generated.m", ".generated.mbt"]) {
  for (const p of pySort(glob2("*", (n) => n.endsWith(suffix)))) {
    if (!isLink(p)) continue;
    symlinkCount += 1;
    let real = null;
    try {
      real = fs.realpathSync(p);
    } catch {
      real = null;
    }
    if (real === null || !isFile(real)) {
      errors.push(`broken generated symlink: ${p} -> ${fs.readlinkSync(p)}`);
      continue;
    }
    const rel = path.relative(generatedRoot, real);
    if (rel.startsWith("..") || path.isAbsolute(rel)) {
      errors.push(`generated symlink escapes generated/: ${p} -> ${real}`);
    }
  }
}

// (b)
function parseMoonPkgAliases(pkgFile) {
  const aliases = new Set();
  const text = fs.readFileSync(pkgFile, "utf8");
  // Non-test `import { ... }` blocks (skip `import { ... } for "test"` / `for "wbtest"`).
  for (const m of text.matchAll(/import\s*\{([\s\S]*?)\}(\s*for\s*"[^"]+")?/g)) {
    if (m[2]) continue;
    for (let line of splitlines(m[1])) {
      line = line.replace(/\/\/.*/, "").trim();
      if (!line) continue;
      // `"path/to/pkg" as @alias,` or `"path/to/pkg",`
      const am = /^"([^"]+)"\s+as\s+@?([A-Za-z_][A-Za-z0-9_]*)/.exec(line);
      if (am) {
        aliases.add(am[2]);
        continue;
      }
      const pm = /^"([^"]+)"/.exec(line);
      if (pm) aliases.add(pm[1].split("/").pop());
    }
  }
  return aliases;
}

function stripCommentsAndStrings(src) {
  const out = [];
  for (const line of splitlines(src)) {
    const stripped = line.trimStart();
    // MoonBit multiline string literals (#| or $|) and line comments.
    if (stripped.startsWith("#|") || stripped.startsWith("$|") || stripped.startsWith("//")) continue;
    // Remove // comments and string/char literals, tracking nested \{...}
    // interpolations inside double-quoted MoonBit strings.
    const res = [];
    const n = line.length;
    const interp = []; // open brace depths of active \{...} interpolations
    let inString = false;
    let i = 0;
    while (i < n) {
      const c = line[i];
      if (inString) {
        if (c === "\\" && i + 1 < n) {
          if (line[i + 1] === "{") {
            interp.push(1);
            inString = false;
            res.push(" ");
            i += 2;
            continue;
          }
          i += 2;
          continue;
        }
        if (c === '"') {
          inString = false;
          res.push(" ");
          i += 1;
          continue;
        }
        i += 1;
        continue;
      }
      if (c === "/" && i + 1 < n && line[i + 1] === "/") break;
      if (c === '"') {
        inString = true;
        res.push(" ");
        i += 1;
        continue;
      }
      if (c === "'") {
        i += 1;
        while (i < n) {
          if (line[i] === "\\") {
            i += 2;
            continue;
          }
          if (line[i] === "'") {
            i += 1;
            break;
          }
          i += 1;
        }
        res.push(" ");
        continue;
      }
      if (interp.length) {
        if (c === "{") {
          interp[interp.length - 1] += 1;
        } else if (c === "}") {
          interp[interp.length - 1] -= 1;
          if (interp[interp.length - 1] === 0) {
            interp.pop();
            inString = true;
            res.push(" ");
            i += 1;
            continue;
          }
        }
      }
      res.push(c);
      i += 1;
    }
    out.push(res.join(""));
  }
  return out.join("\n");
}

const pyList = (xs) => "[" + xs.map((s) => `'${s}'`).join(", ") + "]";

const allPkgFiles = pySort([
  ...glob2("*", (n) => n === "moon.pkg"),
  ...glob2("examples/*", (n) => n === "moon.pkg"),
]);

let checkedMbt = 0;
for (const pkgFile of allPkgFiles) {
  const pkgDir = path.dirname(pkgFile);
  const aliases = parseMoonPkgAliases(pkgFile);
  for (const mbt of pySort(glob2(pkgDir, (n) => n.endsWith(".mbt")))) {
    const base = path.basename(mbt);
    if (base.endsWith(".generated.mbt") || base.endsWith("_test.mbt") || base.endsWith("_wbtest.mbt")) continue;
    checkedMbt += 1;
    const cleaned = stripCommentsAndStrings(fs.readFileSync(mbt, "utf8"));
    const refs = new Set([...cleaned.matchAll(/(?<![A-Za-z0-9_])@([A-Za-z_][A-Za-z0-9_]*)\./g)].map((m) => m[1]));
    for (const ref of pySort(refs)) {
      if (!aliases.has(ref)) {
        errors.push(`missing moon.pkg import for @${ref}. in ${mbt} (imports: ${pyList(pySort(aliases))})`);
      }
    }
  }
}

// (c) Frameworks dropped because Apple deprecated them wholesale (0.3.0).
//     Do not re-add them as packages or under generated/.
const REMOVED_FRAMEWORKS = {
  Accounts: "macOS 10.13 / iOS 15; use a vendor SDK",
  BusinessChat: "macOS 13",
  ClockKit: "watchOS 9; use WidgetKit",
  ExposureNotification: "no longer supported",
  GLKit: "macOS 10.14 / iOS 12; use MetalKit",
  MLCompute: "macOS 14.3 / iOS 17.4; use MPSGraph or BNNS",
  NotificationCenter: "macOS 11 / iOS 14; use WidgetKit",
  AVRouting: "iOS 27; use AVSystemRouting",
  MultipeerConnectivity: "macOS / iOS / tvOS 27; use Network",
  OpenGL: "macOS 10.14; use Metal",
  OpenGLES: "iOS / tvOS 12; use Metal",
  Social: "macOS 10.13 / iOS 11; use a vendor SDK",
  TVMLKit: "tvOS 18; use SwiftUI or UIKit",
};
for (const name of pySort(Object.keys(REMOVED_FRAMEWORKS))) {
  for (const p of [name, path.join("generated", name)]) {
    if (exists(p)) errors.push(`removed framework is back: ${p} (deprecated by Apple: ${REMOVED_FRAMEWORKS[name]})`);
  }
}

if (errors.length) {
  for (const e of errors) console.error(`error: ${e}`);
  process.exit(1);
}
console.log(
  `check-tree: ok (${symlinkCount} generated symlinks, ${checkedMbt} hand-written .mbt files across ${allPkgFiles.length} packages)`,
);

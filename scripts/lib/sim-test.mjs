// Test-driver helpers for scripts/test-ios-sim.sh.
//   node scripts/lib/sim-test.mjs artifact-dir <moon-build-output> <rel-pkg>
//       Test artifact directory from `moon test --build-only` JSON lines
//       (the one named after <rel-pkg>; else the first). Empty if none.
//   node scripts/lib/sim-test.mjs driver <__generated_driver_for_*_test.mbt>
//       {"spec": "<file>:0-<n>/...", "meta": {file: {index: name}}} as JSON.
//   node scripts/lib/sim-test.mjs spec <driver-json>
//   node scripts/lib/sim-test.mjs summary <pkg> <exit-code> <driver-json> <raw-output>
//       Per-test lines, then "__SUMMARY__ <passed> <failed>".
import fs from "node:fs";
import { pyBasename, pyDirname, splitlines } from "./fsutil.mjs";

function artifactDir(buildOut, want) {
  for (const raw of splitlines(buildOut).reverse()) {
    const line = raw.trim();
    if (!line.startsWith("{")) continue;
    let obj;
    try {
      obj = JSON.parse(line);
    } catch {
      continue;
    }
    const paths = obj?.artifacts_path;
    if (Array.isArray(paths) && paths.length) {
      const dirs = paths.map(pyDirname);
      const exact = dirs.filter((d) => pyBasename(d) === pyBasename(want));
      return exact.length ? exact[0] : dirs[0];
    }
  }
  return null;
}

// Python's "unicode_escape" codec over the escape syntax a MoonBit string
// literal can carry: \\ \' \" \a \b \f \n \r \t \v \ooo \xhh \uXXXX
// \UXXXXXXXX; MoonBit's \u{h...} is accepted too. Unknown escapes are kept
// verbatim (backslash included).
function unescape(s) {
  const simple = { "\\": "\\", "'": "'", '"': '"', a: "\x07", b: "\b", f: "\f", n: "\n", r: "\r", t: "\t", v: "\v", "\n": "" };
  let out = "";
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c !== "\\") {
      out += c;
      continue;
    }
    if (i + 1 >= s.length) throw new Error("\\ at end of string");
    const e = s[i + 1];
    if (e in simple) {
      out += simple[e];
      i += 1;
      continue;
    }
    if (/[0-7]/.test(e)) {
      const m = /^[0-7]{1,3}/.exec(s.slice(i + 1));
      out += String.fromCodePoint(Number.parseInt(m[0], 8));
      i += m[0].length;
      continue;
    }
    const hex = { x: 2, u: 4, U: 8 }[e];
    if (hex) {
      const braced = e === "u" && s[i + 2] === "{" ? /^\{([0-9a-fA-F]{1,6})\}/.exec(s.slice(i + 2)) : null;
      if (braced) {
        out += String.fromCodePoint(Number.parseInt(braced[1], 16));
        i += 1 + braced[0].length;
        continue;
      }
      const digits = s.slice(i + 2, i + 2 + hex);
      if (!new RegExp(`^[0-9a-fA-F]{${hex}}$`).test(digits)) throw new Error(`truncated \\${e} escape in ${JSON.stringify(s)}`);
      out += String.fromCodePoint(Number.parseInt(digits, 16));
      i += 1 + hex;
      continue;
    }
    out += c + e;
    i += 1;
  }
  return out;
}

function driverInfo(driverPath) {
  const text = fs.readFileSync(driverPath, "utf8");
  // file -> test index -> name from MoonBit's generated test maps. Test names
  // may contain braces (`{?=[3C]}`): slice per file key instead of matching a
  // brace-free body.
  const files = new Map();
  const keys = [...text.matchAll(/"([^"]+\.mbt)"\s*:\s*\{/g)];
  keys.forEach((m, i) => {
    const end = i + 1 < keys.length ? keys[i + 1].index : text.length;
    const body = text.slice(m.index + m[0].length, end);
    const items = [...body.matchAll(/(\d+)\s*:\s*\([^,]+,\s*\["((?:\\[^\n]|[^"\\])*)"\]\)/g)];
    if (!items.length) return;
    if (!files.has(m[1])) files.set(m[1], new Map());
    const bucket = files.get(m[1]);
    for (const [, idx, name] of items) bucket.set(Number.parseInt(idx, 10), unescape(name));
  });
  const specs = [];
  const meta = {};
  for (const [fname, bucket] of files) {
    specs.push(`${fname}:0-${Math.max(...bucket.keys()) + 1}`);
    meta[fname] = Object.fromEntries([...bucket].map(([k, v]) => [String(k), v]));
  }
  return { spec: specs.join("/"), meta };
}

// A result field as text, "" when absent (JSON null prints as None, as the
// Python version of this script did).
function field(obj, key) {
  if (!(key in obj)) return "";
  const v = obj[key];
  if (v === null) return "None";
  if (typeof v === "boolean") return v ? "True" : "False";
  return typeof v === "object" ? JSON.stringify(v) : String(v);
}

function summary(pkg, rc, meta, raw) {
  const lines = [];
  let passed = 0;
  let failed = 0;
  const re = /----- BEGIN MOON TEST RESULT -----\r?\n([\s\S]*?)\r?\n----- END MOON TEST RESULT -----/g;
  for (const [, b] of raw.matchAll(re)) {
    let obj;
    try {
      obj = JSON.parse(b);
    } catch {
      // stdout/stderr of the test (NSLog, os_log) can interleave with the
      // result block; count it as a failure and show it.
      lines.push(`[${pkg}] unparsable result block:\n${b}`);
      failed += 1;
      continue;
    }
    if (obj?.type !== "result") continue;
    const fname = field(obj, "file");
    const idx = field(obj, "index");
    const msg = field(obj, "message");
    const tname = meta[fname]?.[idx] ?? `#${idx}`;
    if (msg === "" || msg === "skipped test") {
      lines.push(`[${pkg}] test ${fname}:${idx} ("${tname}") ok`);
      passed += 1;
    } else {
      lines.push(`[${pkg}] test ${fname}:${idx} ("${tname}") FAILED:\n${msg}`);
      failed += 1;
    }
  }
  // Tests that skip on this platform say so on stdout (`skip: <reason>`).
  for (const line of splitlines(raw)) if (line.startsWith("skip:")) lines.push(`[${pkg}] ${line}`);
  if (rc !== 0) {
    lines.push(`[${pkg}] process exited with code ${rc}:\n${raw}`);
    if (failed === 0) failed = 1;
  }
  lines.push(`__SUMMARY__ ${passed} ${failed}`);
  return lines.join("\n");
}

const [cmd, ...args] = process.argv.slice(2);
switch (cmd) {
  case "artifact-dir": {
    const dir = artifactDir(args[0] ?? "", args[1] ?? "");
    if (dir !== null) console.log(dir);
    break;
  }
  case "driver":
    console.log(JSON.stringify(driverInfo(args[0])));
    break;
  case "spec":
    console.log(JSON.parse(args[0]).spec);
    break;
  case "summary":
    console.log(summary(args[0], Number.parseInt(args[1], 10), JSON.parse(args[2]).meta, args[3] ?? ""));
    break;
  default:
    console.error("usage: sim-test.mjs artifact-dir|driver|spec|summary ...");
    process.exit(2);
}

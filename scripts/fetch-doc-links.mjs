#!/usr/bin/env node
// Build Objc2Tools/doc-links.tsv: Objective-C symbol -> developer.apple.com path.
//
// Reads Apple's public documentation navigator index (symbol names and page
// paths only, no documentation text) for every framework package in the repo:
//   https://developer.apple.com/tutorials/data/index/<framework>
//
// Keys match the translator's doc keys (Objc2Tools/doc.mbt):
//   class:NSWindow                    (classes, protocols, structs, enums, typedefs)
//   method:NSWindow -makeKeyAndOrderFront:   (+ for class methods)
//   prop:NSWindow title               (properties; getter / isX / setX: look it up)
//   fn:CGColorCreate / const:NSApp     (functions / variables, enum cases, macros)
// Value: the path after /documentation/ (e.g. appkit/nswindow).
//
// Usage: node scripts/fetch-doc-links.mjs [-j 16] [-o <out.tsv>]
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { pySort } from "./lib/fsutil.mjs";

const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const BASE = "https://developer.apple.com/tutorials/data/index/";
const SKIP = new Set(["Objc2Runtime", "Objc2Encode", "Objc2Tools", "generated", "examples", "scripts", "_build"]);
const TYPE_KINDS = new Set(["class", "protocol", "struct", "enum", "typealias", "union"]);
const GLOBAL_KINDS = { func: "fn", var: "const", case: "const", macro: "const", let: "const" };

// Indexes without a package of their own: NSObject (class + protocol) lives
// in the Objective-C runtime docs; every class inherits from it.
const EXTRA = ["ObjectiveC"];

function packages() {
  const out = [...EXTRA];
  for (const name of pySort(fs.readdirSync(ROOT))) {
    if (SKIP.has(name) || name.startsWith(".")) continue;
    try {
      if (fs.statSync(path.join(ROOT, name, "moon.pkg")).isFile()) out.push(name);
    } catch {}
  }
  return out;
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// The index JSON, or null when it cannot be fetched (404: no index).
async function fetchIndex(fw) {
  for (let attempt = 0; attempt < 4; attempt++) {
    try {
      const r = await fetch(BASE + fw.toLowerCase(), {
        headers: { "User-Agent": "objc2-doc-links" },
        signal: AbortSignal.timeout(60_000),
      });
      if (r.status === 404) return null;
      if (r.ok) return await r.json();
    } catch {}
    await sleep(1000 * (1 + attempt));
  }
  return null;
}

function entries(index) {
  const nodes = [];
  const walk = (n) => {
    for (const c of n.children ?? []) {
      if (c.path && !c.external) nodes.push(c);
      walk(c);
    }
  };
  for (const top of index.interfaceLanguages?.occ ?? []) walk(top);
  const pathTitle = new Map();
  for (const n of nodes) {
    if (TYPE_KINDS.has(n.type) && !pathTitle.has(n.path)) pathTitle.set(n.path, n.title);
  }
  const out = new Map();
  const put = (k, p) => {
    if (!out.has(k)) out.set(k, p.slice("/documentation/".length));
  };
  for (const n of nodes) {
    const t = n.type;
    const title = n.title ?? "";
    const p = n.path;
    if (!p.startsWith("/documentation/")) continue;
    if (TYPE_KINDS.has(t)) put(`class:${title}`, p);
    else if (Object.hasOwn(GLOBAL_KINDS, t)) put(`${GLOBAL_KINDS[t]}:${title}`, p);
    else if (t === "method" || t === "property" || t === "init" || t === "subscript") {
      const owner = pathTitle.get(p.slice(0, p.lastIndexOf("/") === -1 ? p.length : p.lastIndexOf("/")));
      if (owner === undefined) continue;
      if ((t === "method" || t === "init") && (title.startsWith("- ") || title.startsWith("+ "))) {
        put(`method:${owner} ${title[0]}${title.slice(2)}`, p);
      } else if (t === "property" && title && /^\p{L}/u.test(title)) {
        // The translator maps getters / isX / setX: back to this.
        put(`prop:${owner} ${title}`, p);
      }
    }
  }
  return out;
}

async function main() {
  const argv = process.argv.slice(2);
  const opt = (flag, dflt) => (argv.includes(flag) ? argv[argv.indexOf(flag) + 1] : dflt);
  const jobs = Number.parseInt(opt("-j", "16"), 10);
  const outPath = opt("-o", path.join(ROOT, "Objc2Tools", "doc-links.tsv")); // gitignored cache
  const fws = packages();
  const results = new Array(fws.length);
  let next = 0;
  await Promise.all(
    Array.from({ length: Math.max(1, jobs) }, async () => {
      while (next < fws.length) {
        const i = next++;
        results[i] = await fetchIndex(fws[i]);
      }
    }),
  );
  // Merge in package order: the first framework to name a key wins.
  const merged = new Map();
  const missing = [];
  fws.forEach((fw, i) => {
    if (results[i] === null) {
      missing.push(fw);
      return;
    }
    for (const [k, p] of entries(results[i])) if (!merged.has(k)) merged.set(k, p);
  });
  let text = "# key\tpath under https://developer.apple.com/documentation/ (scripts/fetch-doc-links.mjs)\n";
  for (const k of pySort(merged.keys())) text += `${k}\t${merged.get(k)}\n`;
  fs.writeFileSync(outPath, text);
  console.log(`wrote ${merged.size} links to ${outPath}; no index: ${missing.join(" ") || "-"}`);
}

await main();

// Generated bindings: every "/// Since ..." member that says older systems
// raise must carry its @Objc2Runtime.require_os guard (directly, or by
// forwarding to a guarded binding of the same file).
// Prints "<since> <guarded>" on stdout and up to 20 offenders on stderr.
// Run from the repo root by scripts/check-min-os.sh.
import fs from "node:fs";
import { glob2 } from "./fsutil.mjs";

let since = 0;
let guards = 0;
const bad = [];
const fnName = (h) => {
  const m = /^pub (?:async )?fn(?:\[[^\]]*\])? ([A-Za-z0-9_:]+)\(/.exec(h);
  return m ? m[1] : null;
};

for (const p of glob2("generated/*", (n) => n.endsWith(".generated.mbt"))) {
  const lines = fs.readFileSync(p, "utf8").replace(/\r\n?/g, "\n").split("\n");
  const bodies = new Map();
  for (let i = 0; i < lines.length; i++) {
    const n = lines[i].startsWith("pub ") ? fnName(lines[i]) : null;
    if (!n) continue;
    let j = i + 1;
    while (j < lines.length && lines[j] !== "}") j++;
    bodies.set(n, lines.slice(i + 1, j).join("\n"));
  }
  const calls = new Map();
  for (const [n, b] of bodies) {
    calls.set(n, new Set([...b.matchAll(/([A-Za-z_][A-Za-z0-9_]*(?:::[A-Za-z0-9_]+)?)\(/g)].map((m) => m[1])));
  }
  const guarded = new Set([...bodies].filter(([, b]) => b.includes("require_os(")).map(([n]) => n));
  // Forwarding forms (typed, labelled, method-of-a-function) reach a
  // guarded binding of this file, possibly through another form.
  for (;;) {
    const grown = [...calls]
      .filter(([n, c]) => !guarded.has(n) && [...c].some((x) => guarded.has(x)))
      .map(([n]) => n);
    for (const n of grown) guarded.add(n);
    if (!grown.length) break;
  }
  for (let i = 0; i < lines.length; i++) {
    const l = lines[i];
    if ((l.startsWith("/// Since:") || l.startsWith("/// Since ")) && l.includes("older systems raise")) {
      since += 1;
      let j = i + 1;
      while (j < lines.length && !lines[j].startsWith("pub ")) j++;
      const n = j < lines.length ? fnName(lines[j]) : null;
      if (n !== null && guarded.has(n)) guards += 1;
      else bad.push(`${p}:${i + 1}`);
    }
  }
}
for (const b of bad.slice(0, 20)) console.error("unguarded", b);
console.log(`${since} ${guards}`);

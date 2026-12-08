// Print every file a package lists under "native-stub" in its moon.pkg, one
// per line as <pkg>/<file> (run from the repo root; generator packages skipped).
//   node scripts/lib/native-stubs.mjs                 # all stubs
//   node scripts/lib/native-stubs.mjs --hand-written  # skip *.generated.* stubs
import fs from "node:fs";
import { glob2, pySort } from "./fsutil.mjs";

const handWritten = process.argv.includes("--hand-written");
const out = [];
for (const pkg of pySort(glob2("*", (n) => n === "moon.pkg"))) {
  const d = pkg.slice(0, pkg.lastIndexOf("/"));
  if (d === "Objc2Tools" || d === "Objc2Encode") continue;
  const m = /"native-stub"\s*:\s*\[([^\]]*)\]/.exec(fs.readFileSync(pkg, "utf8"));
  if (!m) continue;
  for (const [, name] of m[1].matchAll(/"([^"]+)"/g)) {
    if (handWritten && name.includes(".generated.")) continue;
    out.push(`${d}/${name}`);
  }
}
if (out.length) process.stdout.write(out.join("\n") + "\n");

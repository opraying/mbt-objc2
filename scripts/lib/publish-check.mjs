// publish-check precondition (scripts/objc2-build.sh publish-check): every
// named package has a moon.pkg and resolvable *.generated.* stubs.
//   node scripts/lib/publish-check.mjs <pkg>...
import { exists, glob2, isLink } from "./fsutil.mjs";
import fs from "node:fs";

const pkgs = process.argv.slice(2);
const core = new Set(["Objc2Encode", "Objc2Tools", "Objc2Runtime", "Darwin", "Dispatch", "Sqlite3"]);
const missing = [];
const broken = [];
for (const pkg of pkgs) {
  const mp = `${pkg}/moon.pkg`;
  let isFile = false;
  try {
    isFile = fs.statSync(mp).isFile();
  } catch {}
  if (!isFile) {
    missing.push(mp);
    continue;
  }
  const gens = glob2(pkg, (n) => n.includes(".generated."));
  if (!gens.length && !core.has(pkg)) missing.push(`${pkg}/*.generated.*`);
  for (const g of gens) {
    if (!exists(g) || (isLink(g) && !exists(g))) broken.push(g);
  }
}
if (missing.length || broken.length) {
  for (const m of missing) console.error(`error: missing: ${m}`);
  for (const b of broken) console.error(`error: broken generated symlink: ${b}`);
  process.exit(1);
}
console.log(`==> Verified ${pkgs.length} packages (moon.pkg + resolved generated stubs).`);

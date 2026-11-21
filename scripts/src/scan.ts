import { existsSync, lstatSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { kebabFromCrate, RUNTIME_CAPABILITIES } from "./paths.ts";
import { parseTranslationConfig } from "./toml.ts";
import type { FrameworkPackage, Inventory, PortStatus } from "./types.ts";

export async function scanInventory(repoRoot: string): Promise<Inventory> {
  const names = readdirSync(repoRoot).filter((name) => {
    if (name.startsWith(".")) return false;
    const dir = join(repoRoot, name);
    try {
      return statSync(dir).isDirectory() && existsSync(join(dir, "translation-config.toml"));
    } catch {
      return false;
    }
  });
  names.sort();

  const drafts: FrameworkPackage[] = [];
  for (const pkg of names) {
    drafts.push(await loadPackage(repoRoot, pkg));
  }
  const byCrate = new Map(drafts.map((p) => [p.crate, p.pkg]));
  const apple = new Set(drafts.map((p) => p.pkg));
  const packages = drafts.map((p) => {
    p.requiredApple = p.requiredCrates
      .map((c) => byCrate.get(c))
      .filter((dir): dir is string => !!dir && apple.has(dir) && !RUNTIME_CAPABILITIES.has(dir));
    return p;
  });

  const byPkg = new Map(packages.map((p) => [p.pkg, p]));
  const reverseDeps = new Map<string, string[]>();
  for (const pkg of names) reverseDeps.set(pkg, []);
  for (const p of packages) {
    for (const dep of p.requiredApple) {
      reverseDeps.get(dep)?.push(p.pkg);
    }
  }
  for (const deps of reverseDeps.values()) deps.sort();

  return {
    packages,
    byPkg,
    ported: packages.filter((p) => p.status === "ported").map((p) => p.pkg),
    smoke: packages.filter((p) => p.status === "smoke").map((p) => p.pkg),
    partial: packages.filter((p) => p.status === "partial").map((p) => p.pkg),
    unported: packages.filter((p) => p.status === "unported").map((p) => p.pkg),
    reverseDeps,
  };
}

async function loadPackage(repoRoot: string, pkg: string): Promise<FrameworkPackage> {
  const dir = join(repoRoot, pkg);
  const text = await Bun.file(join(dir, "translation-config.toml")).text();
  const fields = parseTranslationConfig(text);

  const hasMoonPkg = existsSync(join(dir, "moon.pkg"));
  const testFiles = listTests(dir);
  const stubTestFiles = testFiles.filter((name) => isNotPortedStub(join(dir, name)));
  const liveTests = testFiles.filter((name) => !stubTestFiles.includes(name));
  const generatedStubs = listGenerated(dir);
  const marker = strongestPortMarker(liveTests.map((name) => join(dir, name)));
  // Live tests without `port-status: accepted` are hello/smoke, not a loop accept.
  // `buildQueue` skips only `ported`; smoke stays in the queue.
  const status: PortStatus = !hasMoonPkg
    ? "unported"
    : liveTests.length > 0 && stubTestFiles.length === 0 && marker === "accepted"
      ? "ported"
      : liveTests.length > 0 && stubTestFiles.length === 0
        ? "smoke"
        : "partial";

  return {
    pkg,
    kebab: kebabFromCrate(fields.crate || `objc2-${pkg}`),
    dir,
    framework: fields.framework || pkg,
    crate: fields.crate || `objc2-${pkg}`,
    requiredCrates: fields.requiredCrates,
    requiredApple: [],
    flags: fields.flags,
    customLibRs: fields.customLibRs,
    link: fields.link,
    skipCount: fields.skipCount,
    handwrittenRs: countHandwrittenRs(join(dir, "src")),
    hasMoonPkg,
    testFiles,
    stubTestFiles,
    upstreamTests: listUpstreamTests(join(dir, "src", "tests")).map((p) =>
      p.startsWith(`${dir}/`) ? p.slice(dir.length + 1) : p,
    ),
    generatedStubs,
    status,
  };
}

function listTests(dir: string): string[] {
  if (!existsSync(dir)) return [];
  return readdirSync(dir)
    .filter((name) => name.endsWith("_test.mbt"))
    .sort();
}

export function isNotPortedStub(path: string): boolean {
  try {
    const text = readFileSync(path, "utf8");
    return /abort\(\s*"not ported"\s*\)/.test(text);
  } catch {
    return false;
  }
}

export type PortMarker = "accepted" | "smoke" | null;

/** `// port-status: accepted` (loop done) or `// port-status: smoke` (hello floor). */
export function readPortMarker(path: string): PortMarker {
  try {
    const text = readFileSync(path, "utf8");
    if (/port-status:\s*accepted\b/.test(text)) return "accepted";
    if (/port-status:\s*smoke\b/.test(text)) return "smoke";
    return null;
  } catch {
    return null;
  }
}

function strongestPortMarker(paths: string[]): PortMarker {
  let smoke = false;
  for (const path of paths) {
    const m = readPortMarker(path);
    if (m === "accepted") return "accepted";
    if (m === "smoke") smoke = true;
  }
  return smoke ? "smoke" : null;
}

function listUpstreamTests(srcTests: string): string[] {
  if (!existsSync(srcTests)) return [];
  const out: string[] = [];
  const walk = (d: string) => {
    let names: string[];
    try {
      names = readdirSync(d);
    } catch {
      return;
    }
    for (const name of names) {
      const path = join(d, name);
      let st;
      try {
        st = lstatSync(path);
      } catch {
        continue;
      }
      if (st.isDirectory()) walk(path);
      else if (name.endsWith(".rs") && name !== "mod.rs") out.push(path);
    }
  };
  walk(srcTests);
  return out.sort();
}

function listGenerated(dir: string): string[] {
  if (!existsSync(dir)) return [];
  return readdirSync(dir)
    .filter((name) => name.includes(".generated."))
    .sort();
}

function countHandwrittenRs(srcDir: string): number {
  if (!existsSync(srcDir)) return 0;
  let n = 0;
  const walk = (d: string) => {
    let names: string[];
    try {
      names = readdirSync(d);
    } catch {
      return;
    }
    for (const name of names) {
      if (name === "generated") continue;
      const path = join(d, name);
      let st;
      try {
        st = lstatSync(path);
      } catch {
        continue;
      }
      if (st.isSymbolicLink()) continue;
      if (st.isDirectory()) walk(path);
      else if (name.endsWith(".rs")) n++;
    }
  };
  walk(srcDir);
  return n;
}

export function inventorySummary(inv: Inventory): {
  total: number;
  ported: number;
  smoke: number;
  partial: number;
  unported: number;
} {
  return {
    total: inv.packages.length,
    ported: inv.ported.length,
    smoke: inv.smoke.length,
    partial: inv.partial.length,
    unported: inv.unported.length,
  };
}

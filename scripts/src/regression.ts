import { join } from "node:path";
import { acceptPackage, formatAccept, runMoon } from "./accept.ts";
import { moonCheckCommand, moonTestCommand } from "./paths.ts";
import type { AcceptCheck, Inventory, RegressionResult, SharedDelta } from "./types.ts";

const GENERATE_ARGS = ["run", "Objc2Tools", "--target", "native"] as const;

export async function runRegression(opts: {
  repoRoot: string;
  inv: Inventory;
  darwin: boolean;
  delta: SharedDelta | null;
  regenerate: boolean;
  extraPkgs?: string[];
}): Promise<RegressionResult> {
  const started = Date.now();
  const packages: string[] = regressionPackages(opts.inv, opts.extraPkgs);
  const floor: AcceptCheck[] = [];
  let regenerated = false;

  if (opts.regenerate) {
    regenerated = true;
    floor.push(
      await runMoon(opts.repoRoot, [...GENERATE_ARGS], "moon run Objc2Tools --target native"),
    );
  }

  floor.push(
    await runMoon(opts.repoRoot, ["test", "--target", "native", "-p", "opraying/objc2/Objc2Encode"], "moon test -p opraying/objc2/Objc2Encode --target native"),
  );
  floor.push(
    await runMoon(opts.repoRoot, ["test", "--target", "native", "-p", "opraying/objc2/Objc2Tools"], "moon test -p opraying/objc2/Objc2Tools --target native"),
  );
  if (opts.darwin) {
    floor.push(
      await runMoon(
        opts.repoRoot,
        ["test", "--target", "native", "-p", "opraying/objc2/Objc2Runtime"],
        "moon test -p opraying/objc2/Objc2Runtime --target native",
      ),
    );
  }

  const results: RegressionResult["packages"] = [];
  for (const name of packages) {
    const pkg = opts.inv.byPkg.get(name);
    if (!pkg) continue;
    const accept = await acceptPackage(opts.repoRoot, pkg, opts.darwin);
    results.push({ pkg: name, accept });
  }

  const ok = floor.every((c) => c.ok) && results.every((p) => p.accept.ok);
  return {
    skipped: false,
    reason: opts.delta
      ? `shared layer changed: ${opts.delta.paths.join(", ") || "none"}`
      : "explicit regress",
    shared: opts.delta,
    regenerated,
    floor,
    packages: results,
    ok,
    durationMs: Date.now() - started,
  };
}

export function skippedRegression(reason: string, delta: SharedDelta | null): RegressionResult {
  return {
    skipped: true,
    reason,
    shared: delta,
    regenerated: false,
    floor: [],
    packages: [],
    ok: true,
    durationMs: 0,
  };
}

/** Compile-green Apple packages (loop-accepted + hello smoke) in dependency order. */
export function regressionPackages(inv: Inventory, extraPkgs: string[] = []): string[] {
  const names = new Set([...inv.ported, ...inv.smoke]);
  for (const p of extraPkgs) {
    if (inv.byPkg.has(p)) names.add(p);
  }
  return topoNames(inv, [...names]);
}

export function regressionCommands(packages: string[], darwin: boolean): string {
  const lines = [
    "# floor — these stay green after a tools/runtime lift",
    "moon test -p opraying/objc2/Objc2Encode --target native",
    "moon test -p opraying/objc2/Objc2Tools --target native",
  ];
  if (darwin) lines.push("moon test -p opraying/objc2/Objc2Runtime --target native");
  lines.push("moon run Objc2Tools --target native   # if Objc2Tools changed");
  if (packages.length === 0) {
    lines.push("# no already-ported Apple packages yet");
    return lines.join("\n");
  }
  lines.push("# each already-ported package (the loop re-checks the full set):");
  const sample = packages.slice(0, 3);
  for (const pkg of sample) {
    lines.push(moonCheckCommand(pkg));
    if (darwin) lines.push(moonTestCommand(pkg));
  }
  if (packages.length > sample.length) {
    lines.push(`# … repeat for: ${packages.slice(sample.length).join(", ")}`);
  }
  return lines.join("\n");
}

export function formatRegression(result: RegressionResult): string {
  if (result.skipped) return `SKIP  regression (${result.reason})`;
  const lines = [`${result.ok ? "PASS" : "FAIL"}  regression  ${result.reason}`];
  if (result.regenerated) {
    const gen = result.floor.find((c) => c.name.startsWith("moon run Objc2Tools"));
    if (gen) lines.push(`${gen.ok ? "PASS" : "FAIL"}  ${gen.name}`);
  }
  for (const c of result.floor.filter((c) => !c.name.startsWith("moon run Objc2Tools"))) {
    lines.push(`${c.ok ? "PASS" : "FAIL"}  ${c.name}${c.ok ? "" : `\n${indent(c.detail)}`}`);
  }
  for (const p of result.packages) {
    const mark = p.accept.ok ? "PASS" : "FAIL";
    lines.push(`${mark}  ${p.pkg}`);
    if (!p.accept.ok) lines.push(indent(formatAccept(p.accept)));
  }
  return lines.join("\n");
}

function topoNames(inv: Inventory, names: string[]): string[] {
  const want = new Set(names);
  const remaining = [...names].sort();
  const out: string[] = [];
  while (remaining.length > 0) {
    const i = remaining.findIndex((name) => {
      const pkg = inv.byPkg.get(name);
      if (!pkg) return true;
      return pkg.requiredApple.every((dep) => !want.has(dep) || out.includes(dep));
    });
    const next = remaining.splice(i >= 0 ? i : 0, 1)[0]!;
    out.push(next);
  }
  return out;
}

function indent(text: string): string {
  return text
    .split("\n")
    .map((l) => `      ${l}`)
    .join("\n");
}

export function regressionLogPath(runDir: string, pkg: string, attempt: number): string {
  return join(runDir, "packages", pkg, `attempt-${attempt}.regression.json`);
}

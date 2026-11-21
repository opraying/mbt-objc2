import { mkdirSync } from "node:fs";
import { join } from "node:path";
import { defaultStubName, moonCheckCommand, moonPackageName, moonTestCommand, promptTemplatePath } from "./paths.ts";
import { regressionCommands, regressionPackages } from "./regression.ts";
import type { FrameworkPackage, Inventory, QueueItem } from "./types.ts";

export type PromptContext = {
  item: QueueItem;
  pkg: FrameworkPackage;
  inv: Inventory;
  repoRoot: string;
  darwin: boolean;
  attempt: number;
  previousFailure: string | null;
};

export async function renderPortPrompt(ctx: PromptContext): Promise<string> {
  const template = await Bun.file(promptTemplatePath).text();
  const vars = buildVars(ctx);
  return template.replace(/\{\{([a-z0-9_]+)\}\}/gi, (whole, key: string) => {
    return Object.prototype.hasOwnProperty.call(vars, key) ? vars[key]! : whole;
  });
}

function buildVars(ctx: PromptContext): Record<string, string> {
  const { pkg, item, inv, repoRoot, darwin, attempt, previousFailure } = ctx;
  const stub = defaultStubName(pkg);
  const moonPkg = moonPackageName(pkg.pkg);
  const imports = moonImports(pkg);
  const examplePorts = pickExamples(inv, pkg.pkg);
  const checks = acceptanceChecklist(pkg, darwin);
  const commands = acceptanceCommands(pkg, darwin);
  const alreadyPorted = regressionPackages(inv).filter((name) => name !== pkg.pkg);

  return {
    pkg: pkg.pkg,
    framework: pkg.framework,
    crate: pkg.crate,
    moon_pkg: moonPkg,
    stub_name: stub,
    required_crates: pkg.requiredCrates.length ? pkg.requiredCrates.map((c) => `\`${c}\``).join(", ") : "(none)",
    imports: imports.map((s) => `\`${s}\``).join(", ") || "(runtime only as needed)",
    flags: pkg.flags.length ? pkg.flags.join(" ") : "(none)",
    custom_lib_rs: String(pkg.customLibRs),
    link: String(pkg.link),
    skip_count: String(pkg.skipCount),
    handwritten_rs: String(pkg.handwrittenRs),
    reverse_dep_count: String(item.reverseDepCount),
    why_now: whyNow(item),
    ported_deps: pkg.requiredApple.length
      ? pkg.requiredApple.map((d) => `${d} (${inv.byPkg.get(d)?.status ?? "?"})`).join(", ")
      : "(none)",
    missing_deps: item.missingDeps.length ? item.missingDeps.join(", ") : "(none)",
    inventory_counts: `${inv.ported.length} ported / ${inv.smoke.length} smoke / ${inv.partial.length} partial / ${inv.unported.length} unported / ${inv.packages.length} total`,
    example_ports: examplePorts.join(", "),
    upstream_tests: formatUpstreamTests(pkg),
    acceptance_checklist: checks.map((c, i) => `${i + 1}. ${c}`).join("\n"),
    acceptance_commands: commands,
    regression_packages: alreadyPorted.length
      ? alreadyPorted.map((name) => `\`${name}/\``).join(", ")
      : "(none yet — first ports have no prior Apple cover to regress)",
    regression_commands: regressionCommands(alreadyPorted, darwin),
    retry_section: retrySection(attempt, previousFailure),
    repo_root: repoRoot,
  };
}

export function moonImports(pkg: FrameworkPackage): string[] {
  const out = new Set<string>(["opraying/objc2/Objc2Runtime"]);
  for (const dep of pkg.requiredApple) out.add(moonPackageName(dep));
  return [...out];
}

function formatUpstreamTests(pkg: FrameworkPackage): string {
  if (pkg.upstreamTests.length === 0) {
    return "(none — no src/tests; write a minimal public-API round-trip)";
  }
  const shown = pkg.upstreamTests.slice(0, 20).map((p) => `\`${p}\``);
  const extra = pkg.upstreamTests.length > 20 ? `, … +${pkg.upstreamTests.length - 20} more` : "";
  return shown.join(", ") + extra;
}

function whyNow(item: QueueItem): string {
  if (item.bucket === "partial") {
    return "hello/smoke cover only — not a loop accept. Port src/tests and generated /* skip */ comments, then mark // port-status: accepted";
  }
  if (item.bucket === "spine") return `spine #${(item.spineIndex ?? 0) + 1}`;
  if (item.bucket === "hub") return `${item.reverseDepCount} crates list this in required-crates`;
  if (item.bucket === "avoid") return "avoid-early crate; only now that earlier work is done";
  return "Apple deps are ported; next in topological order";
}

function pickExamples(inv: Inventory, pkg: string): string[] {
  const preferredKebab = ["foundation", "core-foundation", "metal", "quartz-core", "core-video", "io-surface"];
  const found = inv.packages
    .filter(
      (p) =>
        (p.status === "ported" || p.status === "smoke") &&
        preferredKebab.includes(p.kebab) &&
        p.pkg !== pkg,
    )
    .map((p) => p.pkg);
  const fallback = [...inv.ported, ...inv.smoke];
  return (found.length ? found : fallback).slice(0, 3).map((p) => `\`${p}/\``);
}

export function acceptanceChecklist(pkg: FrameworkPackage, darwin: boolean): string[] {
  const stub = `${defaultStubName(pkg)}.m`;
  const items = [
    `\`${pkg.pkg}/moon.pkg\` + native-stub \`${stub}\` → \`generated/${pkg.framework}/\``,
    `live \`${pkg.pkg}/*_test.mbt\` (HANDOFF.md; not \`abort("not ported")\`; \`// port-status: accepted\`; no package \`*_wbtest.mbt\`)`,
    `\`${moonCheckCommand(pkg.pkg)}\` exits 0 (this package + its imports, not the whole module)`,
  ];
  if (darwin) {
    items.push(`\`${moonTestCommand(pkg.pkg)}\` exits 0 (this package only)`);
  } else {
    items.push("not macOS: skip package `moon test` that links Apple frameworks (package check is enough)");
  }
  return items;
}

export function acceptanceCommands(pkg: FrameworkPackage, darwin: boolean): string {
  const lines = [
    "# this package only — do not run bare moon check / moon test",
    "# moon check takes the directory; moon test takes -p opraying/objc2/<Pkg>",
    moonCheckCommand(pkg.pkg),
  ];
  if (darwin) lines.push(moonTestCommand(pkg.pkg));
  return lines.join("\n");
}

function retrySection(attempt: number, previousFailure: string | null): string {
  if (!previousFailure) return "";
  const title = attempt === 1 ? "Prior run" : `Retry (attempt ${attempt})`;
  return `## ${title}

The independent verifier rejected the previous attempt. If the failure is **this package**, fix it here. If it is **regression** on already-ported packages, fix \`Objc2Tools/\` / \`Objc2Runtime/\` (then regenerate); do not paper over it in the old packages. Look at \`packages/<pkg>/attempt-*.accept.json\` and \`attempt-*.regression.json\`.

Previous failure:

\`\`\`
${previousFailure.trim()}
\`\`\`
`;
}

export function promptPathFor(runDir: string, pkg: string, attempt: number): string {
  return join(runDir, "packages", pkg, `attempt-${attempt}.prompt.md`);
}

export function ensurePromptDir(runDir: string, pkg: string): string {
  const dir = join(runDir, "packages", pkg);
  mkdirSync(dir, { recursive: true });
  return dir;
}

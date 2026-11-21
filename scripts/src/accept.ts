import { existsSync, lstatSync, readdirSync, readFileSync, realpathSync } from "node:fs";
import { join } from "node:path";
import { defaultStubName, moonCheckArgs, moonCheckCommand, moonTestArgs, moonTestCommand } from "./paths.ts";
import { isNotPortedStub, readPortMarker } from "./scan.ts";
import type { AcceptCheck, AcceptResult, FrameworkPackage } from "./types.ts";

export type AcceptOptions = {
  /** Loop accept requires `// port-status: accepted`. Regression floor does not. */
  requirePortAccepted?: boolean;
};

export async function acceptPackage(
  repoRoot: string,
  pkg: FrameworkPackage,
  darwin: boolean,
  opts: AcceptOptions = {},
): Promise<AcceptResult> {
  const checks: AcceptCheck[] = [];
  const dir = join(repoRoot, pkg.pkg);
  const moonPkg = join(dir, "moon.pkg");
  checks.push(fileCheck(`${pkg.pkg}/moon.pkg exists`, moonPkg));

  const names = existsSync(dir) ? readdirSync(dir) : [];
  const tests = names.filter((name) => name.endsWith("_test.mbt")).sort();
  const stubs = tests.filter((name) => isNotPortedStub(join(dir, name)));
  const wbtests = names.filter((name) => name.endsWith("_wbtest.mbt")).sort();
  checks.push({
    name: `${pkg.pkg}/*_test.mbt is live black-box cover`,
    ok: tests.length > 0 && stubs.length === 0,
    detail:
      tests.length === 0
        ? "no *_test.mbt"
        : stubs.length > 0
          ? `still abort("not ported"): ${stubs.join(", ")}`
          : tests.join(", "),
  });
  if (opts.requirePortAccepted) {
    const accepted = tests.some((name) => readPortMarker(join(dir, name)) === "accepted");
    checks.push({
      name: `${pkg.pkg}/*_test.mbt has port-status: accepted`,
      ok: accepted,
      detail: accepted
        ? tests.join(", ")
        : `hello/smoke cover is not a loop accept — port src/tests / skip comments, then mark // port-status: accepted`,
    });
  }
  checks.push({
    name: `${pkg.pkg} has no *_wbtest.mbt`,
    ok: wbtests.length === 0,
    detail: wbtests.length === 0 ? "ok" : `white-box belongs in Objc2Tools/Objc2Encode, found ${wbtests.join(", ")}`,
  });

  const stub = `${defaultStubName(pkg)}.m`;
  const stubPath = join(dir, stub);
  checks.push(symlinkIntoGenerated(stubPath, pkg.framework, stub));

  const generatedDir = join(repoRoot, "generated", pkg.framework);
  checks.push({
    name: `generated/${pkg.framework}/ exists`,
    ok: existsSync(generatedDir),
    detail: generatedDir,
  });

  checks.push(await runMoon(repoRoot, moonCheckArgs(pkg.pkg), moonCheckCommand(pkg.pkg)));
  if (darwin) {
    checks.push(await runMoon(repoRoot, moonTestArgs(pkg.pkg), moonTestCommand(pkg.pkg)));
  }

  return { ok: checks.every((c) => c.ok), checks };
}

function fileCheck(name: string, path: string): AcceptCheck {
  return { name, ok: existsSync(path), detail: path };
}

function symlinkIntoGenerated(stubPath: string, framework: string, stub: string): AcceptCheck {
  const name = `native-stub ${stub} → generated/${framework}/`;
  try {
    const st = lstatSync(stubPath);
    if (st.isSymbolicLink()) {
      try {
        const target = realpathSync(stubPath);
        const ok = target.includes(`/generated/${framework}/`);
        return { name, ok, detail: `${stubPath} -> ${target}` };
      } catch (e) {
        return { name, ok: false, detail: `dangling symlink ${stubPath}: ${String(e)}` };
      }
    }
    const text = readFileSync(stubPath, "utf8");
    return {
      name,
      ok: false,
      detail: `expected a symlink into generated/${framework}/, found a regular file (${text.length} bytes)`,
    };
  } catch {
    return { name, ok: false, detail: `missing ${stubPath}` };
  }
}

export async function runMoon(repoRoot: string, args: string[], name: string): Promise<AcceptCheck> {
  const proc = Bun.spawn({
    cmd: ["moon", ...args],
    cwd: repoRoot,
    stdin: "ignore",
    stdout: "pipe",
    stderr: "pipe",
    env: process.env,
  });
  const [stdout, stderr, exitCode] = await Promise.all([
    new Response(proc.stdout).text(),
    new Response(proc.stderr).text(),
    proc.exited,
  ]);
  const output = `${stdout}${stderr}`.trim();
  const tail = output.split("\n").slice(-40).join("\n");
  return {
    name,
    ok: exitCode === 0,
    detail: exitCode === 0 ? (tail || "exit 0") : `exit ${exitCode}\n${tail}`,
  };
}

export function formatAccept(result: AcceptResult): string {
  return result.checks
    .map((c) => `${c.ok ? "PASS" : "FAIL"}  ${c.name}${c.ok ? "" : `\n${indent(c.detail)}`}`)
    .join("\n");
}

function indent(text: string): string {
  return text
    .split("\n")
    .map((l) => `      ${l}`)
    .join("\n");
}

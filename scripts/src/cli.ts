import { join } from "node:path";
import { findRepoRoot, scriptsDir } from "./paths.ts";
import { cmdDryRun, cmdRegress, cmdRun, cmdSmoke, cmdStatus } from "./loop.ts";
import type { CliOptions } from "./types.ts";

export async function main(argv: string[]): Promise<void> {
  try {
    const opts = parseArgs(argv);
    if (opts.command === "help") {
      printHelp();
      process.exit(0);
    }
    const code =
      opts.command === "status"
        ? await cmdStatus(opts)
        : opts.command === "dry-run"
          ? await cmdDryRun(opts)
          : opts.command === "smoke"
            ? await cmdSmoke(opts)
            : opts.command === "regress"
              ? await cmdRegress(opts)
              : await cmdRun(opts);
    process.exit(code);
  } catch (e) {
    console.error(e instanceof Error ? e.message : e);
    process.exit(2);
  }
}

function parseArgs(argv: string[]): CliOptions {
  const repoRoot = findRepoRoot();
  const opts: CliOptions = {
    command: "help",
    json: false,
    limit: null,
    only: [],
    skip: [],
    spineOnly: false,
    includeAvoid: true,
    failFast: false,
    skipRegression: false,
    regenerate: false,
    maxAttempts: 2,
    timeoutMs: 45 * 60 * 1000,
    workerBin: "pi-worker",
    model: "magpie/group/daily",
    thinking: "high",
    logRoot: join(scriptsDir, "logs"),
    repoRoot,
  };

  const rest = [...argv];
  if (rest[0] && !rest[0].startsWith("-")) {
    const cmd = rest.shift()!;
    if (
      cmd === "status" ||
      cmd === "dry-run" ||
      cmd === "run" ||
      cmd === "smoke" ||
      cmd === "regress" ||
      cmd === "help"
    ) {
      opts.command = cmd;
    } else {
      throw new Error(`unknown command ${cmd} (status | dry-run | run | smoke | regress | help)`);
    }
  }

  while (rest.length > 0) {
    const arg = rest.shift()!;
    switch (arg) {
      case "-h":
      case "--help":
        opts.command = "help";
        break;
      case "--json":
        opts.json = true;
        break;
      case "--spine-only":
        opts.spineOnly = true;
        break;
      case "--include-avoid":
        opts.includeAvoid = true;
        break;
      case "--skip-avoid":
        opts.includeAvoid = false;
        break;
      case "--fail-fast":
        opts.failFast = true;
        break;
      case "--skip-regression":
        opts.skipRegression = true;
        break;
      case "--regenerate":
        opts.regenerate = true;
        break;
      case "--limit":
        opts.limit = intArg(arg, rest.shift());
        break;
      case "--max-attempts":
        opts.maxAttempts = intArg(arg, rest.shift());
        break;
      case "--timeout-min":
        opts.timeoutMs = intArg(arg, rest.shift()) * 60 * 1000;
        break;
      case "--worker":
        opts.workerBin = need(arg, rest.shift());
        break;
      case "--model":
        opts.model = need(arg, rest.shift());
        break;
      case "--thinking":
        opts.thinking = need(arg, rest.shift());
        break;
      case "--log-dir":
        opts.logRoot = join(repoRoot, need(arg, rest.shift()));
        break;
      case "--only":
        opts.only.push(...csv(need(arg, rest.shift())));
        break;
      case "--skip":
        opts.skip.push(...csv(need(arg, rest.shift())));
        break;
      default:
        throw new Error(`unknown flag ${arg}`);
    }
  }
  return opts;
}

function need(flag: string, value: string | undefined): string {
  if (!value) throw new Error(`${flag} requires a value`);
  return value;
}

function intArg(flag: string, value: string | undefined): number {
  const n = Number(need(flag, value));
  if (!Number.isFinite(n) || n <= 0) throw new Error(`${flag} must be a positive number`);
  return n;
}

function csv(value: string): string[] {
  return value
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
}

function printHelp(): void {
  console.log(`objc2 port loop — scan unported Apple frameworks, run pi-worker, accept, next.

Usage:
  bun scripts/port-loop.ts status [flags]
  bun scripts/port-loop.ts dry-run [flags]
  bun scripts/port-loop.ts smoke [flags]
  bun scripts/port-loop.ts run [flags]
  bun scripts/port-loop.ts regress [flags]

Commands:
  status     Print ported / smoke / partial / unported and the next queue
  dry-run    Write prompts + queue to scripts/logs/<run>/ without calling pi-worker
  smoke      Ping pi-worker with the daily model (no repo edits)
  run        For each ready package: prompt pi-worker, verify the build, then the next SDK
  regress    Re-check floor + already-ported packages (no agent). Use after a tools/runtime lift.

Flags:
  --only <pkg[,pkg]>   Restrict to these packages
  --skip <pkg[,pkg]>   Skip these packages
  --spine-only         tier spine only (core-graphics … video-toolbox)
  --include-avoid      Queue avoid-early crates last (default)
  --skip-avoid         Omit io-kit / application-services / carbon / ar-kit
  --limit <n>          Stop after n packages (accepted or failed)
  --max-attempts <n>   Worker retries per package after accept fails (default 2)
  --timeout-min <n>    Kill one pi-worker run after n minutes (default 45)
  --fail-fast          Stop the loop on the first rejected package
  --skip-regression    Do not re-check already-ported packages after a tools/runtime lift
  --regenerate         regress: run moon run Objc2Tools before checking
  --worker <bin>       Shell agent (default pi-worker)
  --model <id>         Forwarded to pi-worker --model (default magpie/group/daily)
  --thinking <level>   Forwarded to pi-worker --thinking (default high)
  --log-dir <path>     Log root relative to the repo (default scripts/logs)
  --json               status as JSON
  -h, --help

Acceptance (this package only — never whole-module moon check/test):
  moon.pkg, live black-box *_test.mbt (not abort("not ported"), no *_wbtest.mbt),
  // port-status: accepted (hello/smoke cover is not a loop accept),
  generated symlink, moon check --target native <Pkg>
  macOS also: moon test --target native -p opraying/objc2/<Pkg>

If the worker changed Objc2Tools / Objc2Runtime / Objc2Encode / generated:
  regenerate when tools changed, then re-run the floor and every compile-green
  package (ported + smoke). A regression fails this turn. The regress command
  does that sweep without an agent.

Logs (scripts/logs/):
  <time>_<command>_<pkg-or-scope>/   e.g. 1117-1903_run_CoreGraphics_n1
  index.jsonl                        one JSON line per start/end
  latest  latest-run  latest-smoke   latest-dry-run
  by-pkg/<Pkg> -> last run that touched that package
  <run>/meta.json  packages/<Pkg>/attempt-N.accept.json
                         attempt-N.regression.json  (when tools/runtime moved)
`);
}

import { join } from "node:path";
import { acceptPackage, formatAccept } from "./accept.ts";
import { buildQueue, matchesName, nextReady, queuePreview } from "./graph.ts";
import {
  createRunLog,
  finalizeRun,
  linkPkgRun,
  log,
  priorPkgFailure,
  runScope,
  writeJson,
  writeProgress,
  type RunLog,
} from "./log.ts";
import { ensurePromptDir, promptPathFor, renderPortPrompt } from "./prompt.ts";
import { formatRegression, regressionLogPath, runRegression, skippedRegression } from "./regression.ts";
import { inventorySummary, scanInventory } from "./scan.ts";
import { diffShared, fingerprintShared } from "./shared.ts";
import type { CliOptions, Inventory, PackageRunResult, QueueItem, RegressionResult } from "./types.ts";
import { runPiWorker } from "./worker.ts";

const darwin = process.platform === "darwin";

export async function cmdStatus(opts: CliOptions): Promise<number> {
  const inv = await scanInventory(opts.repoRoot);
  const queue = buildQueue(inv, opts);
  const summary = inventorySummary(inv);
  if (opts.json) {
    console.log(
      JSON.stringify(
        {
          summary,
          ported: inv.ported,
          smoke: inv.smoke,
          partial: inv.partial,
          unported: inv.unported,
          queue,
        },
        null,
        2,
      ),
    );
    return 0;
  }
  console.log(
    `frameworks ${summary.total}: ${summary.ported} ported, ${summary.smoke} smoke, ${summary.partial} partial, ${summary.unported} unported`,
  );
  console.log(queuePreview(queue, 30));
  const next = nextReady(queue);
  if (next) console.log(`next: ${next.pkg} [${next.bucket}]`);
  else console.log("next: none (queue empty or remaining packages are blocked)");
  if (inv.smoke.length > 0) {
    console.log(`smoke (hello floor, still in queue): ${inv.smoke.join(", ")}`);
  }
  const regress = [...inv.ported, ...inv.smoke];
  if (regress.length > 0) {
    console.log(`regression set (${inv.ported.length} ported + ${inv.smoke.length} smoke): ${regress.join(", ")}`);
  }
  return 0;
}

export async function cmdDryRun(opts: CliOptions): Promise<number> {
  const inv = await scanInventory(opts.repoRoot);
  const queue = buildQueue(inv, opts);
  const next = nextReady(queue);
  const run = createRunLog(opts.logRoot, {
    command: "dry-run",
    scope: runScope(opts, next?.pkg),
    flags: { only: opts.only, limit: opts.limit, spineOnly: opts.spineOnly },
  });
  writeInventory(run, inv, queue);
  log(run, `dry-run ${queuePreview(queue, 50)}`);
  const ready = queue.filter((q) => q.bucket !== "blocked");
  if (ready.length === 0) {
    log(run, "nothing ready to port (queue empty or remaining packages are blocked)");
    log(run, `log dir ${run.runDir}`);
    finalizeRun(run, { accepted: 0, failed: 0, completed: [] });
    return 0;
  }
  const take = opts.limit ?? ready.length;
  for (const item of ready.slice(0, take)) {
    const pkg = inv.byPkg.get(item.pkg)!;
    const promptFile = promptPathFor(run.runDir, item.pkg, 1);
    ensurePromptDir(run.runDir, item.pkg);
    const prompt = await renderPortPrompt({
      item,
      pkg,
      inv,
      repoRoot: opts.repoRoot,
      darwin,
      attempt: 1,
      previousFailure: null,
    });
    await Bun.write(promptFile, prompt);
    linkPkgRun(run, item.pkg);
    log(run, `would port ${item.pkg} [${item.bucket}] prompt=${rel(opts.repoRoot, promptFile)}`);
  }
  log(run, `log dir ${run.runDir}`);
  finalizeRun(run, { accepted: 0, failed: 0, completed: [] });
  return 0;
}

export async function cmdRegress(opts: CliOptions): Promise<number> {
  if (!commandExists("moon")) {
    console.error("missing on PATH: moon");
    return 2;
  }
  const inv = await scanInventory(opts.repoRoot);
  const run = createRunLog(opts.logRoot, {
    command: "regress",
    scope: runScope(opts),
    flags: { only: opts.only, regenerate: opts.regenerate },
  });
  writeInventory(run, inv, []);
  log(run, `repo ${opts.repoRoot}`);
  log(run, `ported ${inv.ported.length}: ${inv.ported.join(", ") || "(none)"}`);
  log(run, `smoke ${inv.smoke.length}: ${inv.smoke.join(", ") || "(none)"}`);
  if (opts.regenerate) log(run, "regenerate: moon run Objc2Tools --target native");

  const only = new Set(opts.only);
  const nameInOnly = (name: string) => {
    const p = inv.byPkg.get(name);
    return p ? matchesName(p, only) : only.has(name);
  };
  const invForSet =
    only.size > 0
      ? {
          ...inv,
          ported: inv.ported.filter(nameInOnly),
          smoke: inv.smoke.filter(nameInOnly),
        }
      : inv;
  const result = await runRegression({
    repoRoot: opts.repoRoot,
    inv: invForSet,
    darwin,
    delta: null,
    regenerate: opts.regenerate,
  });
  writeJson(join(run.runDir, "regression.json"), result);
  log(run, formatRegression(result));
  log(run, `log dir ${run.runDir}`);
  finalizeRun(run, {
    accepted: result.ok ? 1 : 0,
    failed: result.ok ? 0 : 1,
    completed: [],
  });
  return result.ok ? 0 : 1;
}

export async function cmdSmoke(opts: CliOptions): Promise<number> {
  if (!commandExists(opts.workerBin)) {
    console.error(`missing on PATH: ${opts.workerBin}`);
    return 2;
  }

  const run = createRunLog(opts.logRoot, {
    command: "smoke",
    scope: "ping",
    flags: { model: opts.model },
  });
  const pkg = "_smoke";
  ensurePromptDir(run.runDir, pkg);
  const promptFile = promptPathFor(run.runDir, pkg, 1);
  await Bun.write(
    promptFile,
    [
      "Connectivity smoke test for the objc2 port loop.",
      "Reply with exactly the word pong.",
      "Do not use tools. Do not edit files. Do not list directories.",
      "",
    ].join("\n"),
  );
  log(run, `repo ${opts.repoRoot}`);
  log(run, `worker ${opts.workerBin} --model ${opts.model}`);
  log(run, `prompt ${rel(opts.repoRoot, promptFile)}`);

  const smokeOpts = { ...opts, timeoutMs: Math.min(opts.timeoutMs, 3 * 60 * 1000) };
  const worker = await runPiWorker({
    repoRoot: opts.repoRoot,
    runDir: run.runDir,
    pkg,
    attempt: 1,
    promptFile,
    cli: smokeOpts,
    extraArgs: ["--no-tools", "--no-session"],
    skipSkill: true,
  });
  const stdout = await Bun.file(worker.stdoutFile).text();
  const sawPong = /\bpong\b/i.test(stdout);
  writeJson(join(run.runDir, "packages", pkg, "result.json"), {
    model: opts.model,
    exitCode: worker.exitCode,
    timedOut: worker.timedOut,
    durationMs: worker.durationMs,
    sawPong,
  });
  log(
    run,
    `smoke exit=${worker.exitCode ?? "null"} timedOut=${worker.timedOut} sawPong=${sawPong} ${fmtMs(worker.durationMs)}`,
  );
  log(run, `log dir ${run.runDir}`);
  finalizeRun(run, {
    accepted: sawPong && worker.exitCode === 0 && !worker.timedOut ? 1 : 0,
    failed: sawPong && worker.exitCode === 0 && !worker.timedOut ? 0 : 1,
    completed: [],
  });
  if (worker.timedOut) return 1;
  if (worker.exitCode !== 0) return 1;
  if (!sawPong) {
    log(run, "worker ran but did not print pong; check the stdout log");
    return 1;
  }
  return 0;
}

export async function cmdRun(opts: CliOptions): Promise<number> {
  const missing = [opts.workerBin, "moon"].filter((bin) => !commandExists(bin));
  if (missing.length > 0) {
    console.error(`missing on PATH: ${missing.join(", ")}`);
    return 2;
  }

  const first = buildQueue(await scanInventory(opts.repoRoot), opts);
  const run = createRunLog(opts.logRoot, {
    command: "run",
    scope: runScope(opts, nextReady(first)?.pkg),
    flags: {
      only: opts.only,
      limit: opts.limit,
      spineOnly: opts.spineOnly,
      model: opts.model,
      maxAttempts: opts.maxAttempts,
      skipRegression: opts.skipRegression,
    },
  });
  log(run, `repo ${opts.repoRoot}`);
  log(run, `worker ${opts.workerBin}`);
  log(
    run,
    `maxAttempts=${opts.maxAttempts} timeoutMs=${opts.timeoutMs} failFast=${opts.failFast} skipRegression=${opts.skipRegression} darwin=${darwin}`,
  );

  const completed: PackageRunResult[] = [];
  let accepted = 0;
  let failed = 0;

  for (;;) {
    if (opts.limit !== null && accepted + failed >= opts.limit) {
      log(run, `limit ${opts.limit} reached`);
      break;
    }

    const inv = await scanInventory(opts.repoRoot);
    const queue = buildQueue(inv, opts);
    writeInventory(run, inv, queue);
    writeProgress(run, inv, queue, completed, null);

    const remainingReady = queue.filter((q) => q.bucket !== "blocked");
    if (remainingReady.length === 0) {
      if (queue.length === 0) {
        log(run, "done: nothing left to port under current filters");
      } else {
        log(run, `stopped: ${queue.length} packages blocked on Apple deps\n${queuePreview(queue, 20)}`);
      }
      break;
    }

    const item = nextReady(queue)!;
    const pkg = inv.byPkg.get(item.pkg)!;
    log(
      run,
      `=== ${pkg.pkg} (${pkg.framework}) [${item.bucket}]  inventory ${inventorySummary(inv).ported} ported / ${inventorySummary(inv).smoke} smoke / ${inventorySummary(inv).total} ===`,
    );
    writeProgress(run, inv, queue, completed, { pkg: pkg.pkg, attempt: 1, status: "starting" });

    const result = await portOne(run, opts, inv, item);
    completed.push(result);
    writeJson(join(run.runDir, "packages", pkg.pkg, "result.json"), result);
    writeProgress(run, inv, queue, completed, null);

    if (result.status === "accepted") {
      accepted++;
      log(run, `accepted ${pkg.pkg} in ${fmtMs(result.durationMs)} (${result.attempts.length} attempt(s))`);
    } else {
      failed++;
      log(run, `failed ${pkg.pkg} after ${result.attempts.length} attempt(s)`);
      if (opts.failFast) {
        log(run, "fail-fast: stopping");
        break;
      }
      opts.skip.push(pkg.pkg, pkg.kebab);
    }
  }

  finalizeRun(run, { accepted, failed, completed });
  log(run, `finished accepted=${accepted} failed=${failed} log=${run.runDir}`);
  return failed > 0 ? 1 : 0;
}

async function portOne(
  run: RunLog,
  opts: CliOptions,
  inv: Inventory,
  item: QueueItem,
): Promise<PackageRunResult> {
  const pkg = inv.byPkg.get(item.pkg)!;
  const started = Date.now();
  const attempts: PackageRunResult["attempts"] = [];
  let previousFailure = priorPkgFailure(run.logRoot, pkg.pkg, run.runDir);
  if (previousFailure) log(run, `prior failure:\n${previousFailure}`);
  linkPkgRun(run, pkg.pkg);

  for (let attempt = 1; attempt <= opts.maxAttempts; attempt++) {
    ensurePromptDir(run.runDir, pkg.pkg);
    const promptFile = promptPathFor(run.runDir, pkg.pkg, attempt);
    const prompt = await renderPortPrompt({
      item,
      pkg,
      inv,
      repoRoot: opts.repoRoot,
      darwin,
      attempt,
      previousFailure,
    });
    await Bun.write(promptFile, prompt);
    log(run, `attempt ${attempt}/${opts.maxAttempts}  pi-worker  ${rel(opts.repoRoot, promptFile)}`);

    const before = fingerprintShared(opts.repoRoot);
    const worker = await runPiWorker({
      repoRoot: opts.repoRoot,
      runDir: run.runDir,
      pkg: pkg.pkg,
      attempt,
      promptFile,
      cli: opts,
    });
    log(
      run,
      `pi-worker exit=${worker.exitCode ?? "null"} timedOut=${worker.timedOut} ${fmtMs(worker.durationMs)}`,
    );

    const freshInv = await scanInventory(opts.repoRoot);
    const fresh = freshInv.byPkg.get(pkg.pkg) ?? pkg;
    const accept = await acceptPackage(opts.repoRoot, fresh, darwin, {
      requirePortAccepted: true,
    });
    writeJson(join(run.runDir, "packages", pkg.pkg, `attempt-${attempt}.accept.json`), accept);
    log(run, formatAccept(accept));

    const delta = diffShared(before, fingerprintShared(opts.repoRoot));
    const regression = await maybeRegress(run, opts, freshInv, pkg.pkg, accept.ok, delta);
    writeJson(regressionLogPath(run.runDir, pkg.pkg, attempt), regression);
    log(run, formatRegression(regression));

    attempts.push({
      attempt,
      workerExit: worker.exitCode,
      timedOut: worker.timedOut,
      accept,
      regression,
      durationMs: worker.durationMs,
    });

    if (accept.ok && regression.ok) {
      return { pkg: pkg.pkg, status: "accepted", attempts, durationMs: Date.now() - started };
    }
    previousFailure = [formatAccept(accept), formatRegression(regression)].join("\n");
  }

  return { pkg: pkg.pkg, status: "failed", attempts, durationMs: Date.now() - started };
}

async function maybeRegress(
  run: RunLog,
  opts: CliOptions,
  inv: Inventory,
  currentPkg: string,
  currentAccepted: boolean,
  delta: ReturnType<typeof diffShared>,
): Promise<RegressionResult> {
  if (opts.skipRegression) {
    return skippedRegression("skip-regression flag", delta);
  }
  if (!delta.changed) {
    return skippedRegression("shared layers unchanged", delta);
  }
  log(
    run,
    `shared layer changed (${delta.paths.join(", ")}): re-check floor + ${inv.ported.length + inv.smoke.length} compile-green package(s)`,
  );
  return runRegression({
    repoRoot: opts.repoRoot,
    inv,
    darwin,
    delta,
    regenerate: delta.tools,
    extraPkgs: currentAccepted ? [currentPkg] : [],
  });
}

function writeInventory(run: RunLog, inv: Inventory, queue: QueueItem[]): void {
  writeJson(join(run.runDir, "inventory.json"), {
    summary: inventorySummary(inv),
    ported: inv.ported,
    smoke: inv.smoke,
    partial: inv.partial,
    unported: inv.unported,
    reverseDeps: Object.fromEntries(inv.reverseDeps),
    packages: inv.packages,
    queue,
  });
}

function rel(root: string, abs: string): string {
  return abs.startsWith(`${root}/`) ? abs.slice(root.length + 1) : abs;
}

function fmtMs(ms: number): string {
  if (ms < 1000) return `${ms}ms`;
  const s = Math.round(ms / 1000);
  if (s < 60) return `${s}s`;
  return `${Math.floor(s / 60)}m${s % 60}s`;
}

function commandExists(bin: string): boolean {
  const r = Bun.spawnSync(["which", bin], { stdout: "ignore", stderr: "ignore" });
  return r.exitCode === 0;
}

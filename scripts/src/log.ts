import {
  appendFileSync,
  existsSync,
  lstatSync,
  mkdirSync,
  readFileSync,
  realpathSync,
  rmSync,
  symlinkSync,
  writeFileSync,
} from "node:fs";
import { dirname, join, relative } from "node:path";
import { inventorySummary } from "./scan.ts";
import type { CliOptions, Inventory, PackageRunResult, QueueItem } from "./types.ts";

export type RunLog = {
  runDir: string;
  runId: string;
  logFile: string;
  logRoot: string;
  command: string;
  scope: string;
};

export type RunStart = {
  command: string;
  scope: string;
  flags?: Record<string, unknown>;
};

export function createRunLog(logRoot: string, start: RunStart): RunLog {
  mkdirSync(logRoot, { recursive: true });
  const runId = uniqueRunId(logRoot, start.command, start.scope);
  const runDir = join(logRoot, runId);
  mkdirSync(join(runDir, "packages"), { recursive: true });
  mkdirSync(join(runDir, "sessions"), { recursive: true });
  const logFile = join(runDir, "run.log");
  writeFileSync(logFile, "", "utf8");
  writeJson(join(runDir, "meta.json"), {
    runId,
    command: start.command,
    scope: start.scope,
    flags: start.flags ?? {},
    startedAt: new Date().toISOString(),
  });
  linkLatest(logRoot, "latest", runId);
  linkLatest(logRoot, `latest-${start.command}`, runId);
  appendIndex(logRoot, {
    at: new Date().toISOString(),
    event: "start",
    id: runId,
    command: start.command,
    scope: start.scope,
    flags: start.flags ?? {},
  });
  appendLine(logFile, `run ${runId} command=${start.command} scope=${start.scope}`);
  return { runDir, runId, logFile, logRoot, command: start.command, scope: start.scope };
}

export function runScope(opts: Pick<CliOptions, "only" | "spineOnly" | "limit">, firstPkg?: string): string {
  const bits: string[] = [];
  if (opts.only.length) bits.push(opts.only.join("+"));
  else if (firstPkg) bits.push(firstPkg);
  else if (opts.spineOnly) bits.push("spine");
  else bits.push("all");
  if (opts.limit) bits.push(`n${opts.limit}`);
  return bits.join("_");
}

export function log(run: RunLog, message: string): void {
  const line = `[${new Date().toISOString()}] ${message}`;
  console.log(message);
  appendLine(run.logFile, line);
}

export function writeJson(path: string, value: unknown): void {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, `${JSON.stringify(value, jsonReplacer, 2)}\n`, "utf8");
}

export function writeProgress(
  run: RunLog,
  inv: Inventory,
  queue: QueueItem[],
  completed: PackageRunResult[],
  current: { pkg: string; attempt: number; status: string } | null,
): void {
  const summary = inventorySummary(inv);
  writeJson(join(run.runDir, "progress.json"), {
    runId: run.runId,
    command: run.command,
    scope: run.scope,
    updatedAt: new Date().toISOString(),
    inventory: summary,
    current,
    completed: completed.map((c) => ({ pkg: c.pkg, status: c.status, attempts: c.attempts.length })),
    queueHead: queue.slice(0, 20).map((q) => ({
      pkg: q.pkg,
      bucket: q.bucket,
      missingDeps: q.missingDeps,
    })),
  });
}

export function linkPkgRun(run: RunLog, pkg: string): void {
  mkdirSync(join(run.logRoot, "by-pkg"), { recursive: true });
  linkLatest(join(run.logRoot, "by-pkg"), pkg, join("..", run.runId));
}

/** Last run that touched this package, excluding the current run dir. */
export function priorPkgFailure(logRoot: string, pkg: string, currentRunDir: string): string | null {
  const link = join(logRoot, "by-pkg", pkg);
  if (!existsSync(link)) return null;
  let prevDir: string;
  try {
    prevDir = realpathSync(link);
  } catch {
    return null;
  }
  if (prevDir === currentRunDir) return null;
  const resultPath = join(prevDir, "packages", pkg, "result.json");
  if (!existsSync(resultPath)) return null;
  try {
    const result = JSON.parse(readFileSync(resultPath, "utf8")) as {
      status?: string;
      attempts?: Array<{
        accept?: { checks?: Array<{ ok: boolean; name: string; detail: string }> };
        regression?: {
          skipped?: boolean;
          ok?: boolean;
          reason?: string;
          packages?: Array<{ pkg: string; accept?: { ok: boolean } }>;
          floor?: Array<{ ok: boolean; name: string; detail: string }>;
        };
      }>;
    };
    if (result.status !== "failed") return null;
    const last = result.attempts?.at(-1);
    const accept = last?.accept?.checks;
    if (!accept) return null;
    const lines = accept.map(
      (c) => `${c.ok ? "PASS" : "FAIL"}  ${c.name}${c.ok ? "" : `\n      ${c.detail}`}`,
    );
    const reg = last?.regression;
    if (reg && !reg.skipped) {
      lines.push(`${reg.ok ? "PASS" : "FAIL"}  regression  ${reg.reason ?? ""}`);
      for (const c of reg.floor ?? []) {
        if (!c.ok) lines.push(`FAIL  ${c.name}\n      ${c.detail}`);
      }
      for (const p of reg.packages ?? []) {
        if (!p.accept?.ok) lines.push(`FAIL  ${p.pkg}`);
      }
    }
    return `previous run ${basenameId(prevDir)}\n${lines.join("\n")}`;
  } catch {
    return null;
  }
}

export function finalizeRun(
  run: RunLog,
  summary: { accepted: number; failed: number; completed: PackageRunResult[] },
): void {
  const metaPath = join(run.runDir, "meta.json");
  let meta: Record<string, unknown> = {};
  try {
    meta = JSON.parse(readFileSync(metaPath, "utf8")) as Record<string, unknown>;
  } catch {
    meta = { runId: run.runId, command: run.command, scope: run.scope };
  }
  const packages = summary.completed.map((c) => ({ pkg: c.pkg, status: c.status }));
  writeJson(metaPath, {
    ...meta,
    finishedAt: new Date().toISOString(),
    accepted: summary.accepted,
    failed: summary.failed,
    packages,
  });
  writeJson(join(run.runDir, "summary.json"), {
    runId: run.runId,
    command: run.command,
    scope: run.scope,
    ...summary,
    finishedAt: new Date().toISOString(),
  });
  appendIndex(run.logRoot, {
    at: new Date().toISOString(),
    event: "end",
    id: run.runId,
    command: run.command,
    scope: run.scope,
    accepted: summary.accepted,
    failed: summary.failed,
    packages,
  });
}

function uniqueRunId(logRoot: string, command: string, scope: string): string {
  const base = [timestampId(), slug(command), slug(scope)].filter(Boolean).join("_");
  let id = base;
  let n = 2;
  while (existsSync(join(logRoot, id))) {
    id = `${base}-${n}`;
    n++;
  }
  return id;
}

function timestampId(): string {
  const d = new Date();
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${pad(d.getMonth() + 1)}${pad(d.getDate())}-${pad(d.getHours())}${pad(d.getMinutes())}`;
}

function slug(s: string): string {
  const t = s
    .trim()
    .replace(/[^A-Za-z0-9._+-]+/g, "-")
    .replace(/^-+|-+$/g, "");
  return t.slice(0, 80) || "x";
}

function linkLatest(dir: string, name: string, target: string): void {
  const path = join(dir, name);
  try {
    if (existsSync(path) || isSymlink(path)) rmSync(path);
    const fromDir = dirname(path);
    const absTarget = target.startsWith("/") ? target : join(fromDir, target);
    symlinkSync(relative(fromDir, absTarget) || target, path);
  } catch {
    // keep going; runDir is the source of truth
  }
}

function isSymlink(path: string): boolean {
  try {
    return lstatSync(path).isSymbolicLink();
  } catch {
    return false;
  }
}

function appendIndex(logRoot: string, row: Record<string, unknown>): void {
  appendFileSync(join(logRoot, "index.jsonl"), `${JSON.stringify(row)}\n`, "utf8");
}

function basenameId(abs: string): string {
  const parts = abs.split("/");
  return parts[parts.length - 1] ?? abs;
}

function appendLine(file: string, line: string): void {
  appendFileSync(file, `${line}\n`, "utf8");
}

function jsonReplacer(_key: string, value: unknown): unknown {
  if (value instanceof Map) return Object.fromEntries(value);
  return value;
}

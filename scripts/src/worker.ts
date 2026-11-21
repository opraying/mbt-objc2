import { join } from "node:path";
import { existsSync } from "node:fs";
import { moonbitSkillPath } from "./paths.ts";
import type { CliOptions } from "./types.ts";

export type WorkerResult = {
  exitCode: number | null;
  timedOut: boolean;
  durationMs: number;
  stdoutFile: string;
  stderrFile: string;
};

export async function runPiWorker(opts: {
  repoRoot: string;
  runDir: string;
  pkg: string;
  attempt: number;
  promptFile: string;
  cli: CliOptions;
  extraArgs?: string[];
  skipSkill?: boolean;
}): Promise<WorkerResult> {
  const pkgDir = join(opts.runDir, "packages", opts.pkg);
  const stdoutFile = join(pkgDir, `attempt-${opts.attempt}.stdout.log`);
  const stderrFile = join(pkgDir, `attempt-${opts.attempt}.stderr.log`);
  const stdout = Bun.file(stdoutFile).writer();
  const stderr = Bun.file(stderrFile).writer();

  const promptRel = relToRepo(opts.repoRoot, opts.promptFile);
  const args = [
    "-p",
    "--approve",
    "--no-mcp",
    "--name",
    `port-${opts.pkg}`,
    "--session-dir",
    join(opts.runDir, "sessions"),
    "--session-id",
    `port-${opts.pkg}`,
    "--thinking",
    opts.cli.thinking,
    "--model",
    opts.cli.model,
  ];
  if (opts.extraArgs) args.push(...opts.extraArgs);
  const skill = moonbitSkillPath(opts.repoRoot);
  if (!opts.skipSkill && existsSync(skill)) {
    args.push("--skill", skill);
  }
  args.push("--", "@AGENTS.md", `@${promptRel}`);

  const started = Date.now();
  const proc = Bun.spawn({
    cmd: [opts.cli.workerBin, ...args],
    cwd: opts.repoRoot,
    stdin: "ignore",
    stdout: "pipe",
    stderr: "pipe",
    env: process.env,
  });

  const timeout = setTimeout(() => {
    proc.kill();
  }, opts.cli.timeoutMs);

  let timedOut = false;
  const watchdog = setTimeout(() => {
    timedOut = true;
  }, opts.cli.timeoutMs);

  try {
    await Promise.all([
      pipe(proc.stdout, stdout, process.stdout),
      pipe(proc.stderr, stderr, process.stderr),
    ]);
    const exitCode = await proc.exited;
    return {
      exitCode,
      timedOut,
      durationMs: Date.now() - started,
      stdoutFile,
      stderrFile,
    };
  } finally {
    clearTimeout(timeout);
    clearTimeout(watchdog);
    stdout.end();
    stderr.end();
  }
}

async function pipe(
  stream: ReadableStream<Uint8Array>,
  file: ReturnType<ReturnType<typeof Bun.file>["writer"]>,
  also: typeof process.stdout,
): Promise<void> {
  const reader = stream.getReader();
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    if (!value) continue;
    file.write(value);
    also.write(value);
  }
}

function relToRepo(repoRoot: string, abs: string): string {
  if (abs.startsWith(`${repoRoot}/`)) return abs.slice(repoRoot.length + 1);
  return abs;
}

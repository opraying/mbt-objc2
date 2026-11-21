import { AVOID_EARLY, spineIndex } from "./spine.ts";
import type { Bucket, CliOptions, FrameworkPackage, Inventory, QueueItem } from "./types.ts";

export function buildQueue(inv: Inventory, opts: Pick<CliOptions, "only" | "skip" | "spineOnly" | "includeAvoid">): QueueItem[] {
  const only = new Set(opts.only);
  const skip = new Set(opts.skip);
  const items: QueueItem[] = [];

  for (const p of inv.packages) {
    if (p.status === "ported") continue;
    if (only.size > 0 && !matchesName(p, only)) continue;
    if (matchesName(p, skip)) continue;
    // Smoke is unfinished hello cover; still queue it under --spine-only.
    if (opts.spineOnly && spineIndex(p.kebab) === null && p.status !== "smoke") continue;
    if (!opts.includeAvoid && AVOID_EARLY.has(p.kebab)) continue;

    const missingDeps = p.requiredApple.filter((dep) => {
      const d = inv.byPkg.get(dep);
      // Smoke still compiles and exports types; only abort-stub deps block.
      return !d || (d.status !== "ported" && d.status !== "smoke");
    });
    const bucket = classify(p, missingDeps.length > 0, inv);
    items.push({
      pkg: p.pkg,
      bucket,
      missingDeps,
      reverseDepCount: inv.reverseDeps.get(p.pkg)?.length ?? 0,
      spineIndex: spineIndex(p.kebab),
    });
  }

  items.sort(compareQueue);
  return items;
}

export function nextReady(queue: QueueItem[]): QueueItem | undefined {
  return queue.find((item) => item.bucket !== "blocked");
}

export function matchesName(p: FrameworkPackage, names: Set<string>): boolean {
  if (names.size === 0) return false;
  return names.has(p.pkg) || names.has(p.kebab) || names.has(p.framework) || names.has(p.crate);
}

function classify(p: FrameworkPackage, blocked: boolean, inv: Inventory): Bucket {
  if (blocked) return "blocked";
  // Hello/smoke cover is unfinished; finish it before the tier-1 / tier-2 spine.
  if (p.status === "smoke") return "partial";
  if (spineIndex(p.kebab) !== null) return "spine";
  if (AVOID_EARLY.has(p.kebab)) return "avoid";
  const reverse = inv.reverseDeps.get(p.pkg)?.length ?? 0;
  if (reverse > 0) return "hub";
  return "leaf";
}

const BUCKET_ORDER: Record<Bucket, number> = {
  partial: 0,
  spine: 1,
  hub: 2,
  leaf: 3,
  avoid: 4,
  blocked: 5,
};

function compareQueue(a: QueueItem, b: QueueItem): number {
  const bucket = BUCKET_ORDER[a.bucket] - BUCKET_ORDER[b.bucket];
  if (bucket !== 0) return bucket;
  if (a.bucket === "spine") {
    const ai = a.spineIndex ?? 999;
    const bi = b.spineIndex ?? 999;
    if (ai !== bi) return ai - bi;
  }
  if (a.reverseDepCount !== b.reverseDepCount) return b.reverseDepCount - a.reverseDepCount;
  return a.pkg.localeCompare(b.pkg);
}

export function queuePreview(queue: QueueItem[], limit = 20): string {
  const ready = queue.filter((q) => q.bucket !== "blocked");
  const blocked = queue.filter((q) => q.bucket === "blocked");
  const lines: string[] = [];
  lines.push(`ready ${ready.length}, blocked ${blocked.length}`);
  for (const item of ready.slice(0, limit)) {
    const spine = item.spineIndex !== null ? ` spine#${item.spineIndex + 1}` : "";
    lines.push(
      `  ${item.pkg}  [${item.bucket}]${spine}  reverse=${item.reverseDepCount}`,
    );
  }
  if (ready.length > limit) lines.push(`  … ${ready.length - limit} more`);
  if (blocked.length > 0) {
    lines.push("blocked (Apple deps not yet ported):");
    for (const item of blocked.slice(0, 10)) {
      lines.push(`  ${item.pkg}  needs ${item.missingDeps.join(", ")}`);
    }
    if (blocked.length > 10) lines.push(`  … ${blocked.length - 10} more`);
  }
  return lines.join("\n");
}

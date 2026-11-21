export type PortStatus = "ported" | "smoke" | "partial" | "unported";

export type Bucket =
  | "partial"
  | "spine"
  | "hub"
  | "leaf"
  | "avoid"
  | "blocked";

export type FrameworkPackage = {
  pkg: string;
  kebab: string;
  dir: string;
  framework: string;
  crate: string;
  requiredCrates: string[];
  requiredApple: string[];
  flags: string[];
  customLibRs: boolean;
  link: boolean;
  skipCount: number;
  handwrittenRs: number;
  hasMoonPkg: boolean;
  testFiles: string[];
  stubTestFiles: string[];
  upstreamTests: string[];
  generatedStubs: string[];
  status: PortStatus;
};

export type Inventory = {
  packages: FrameworkPackage[];
  byPkg: Map<string, FrameworkPackage>;
  ported: string[];
  smoke: string[];
  partial: string[];
  unported: string[];
  reverseDeps: Map<string, string[]>;
};

export type QueueItem = {
  pkg: string;
  bucket: Bucket;
  missingDeps: string[];
  reverseDepCount: number;
  spineIndex: number | null;
};

export type AcceptResult = {
  ok: boolean;
  checks: AcceptCheck[];
};

export type AcceptCheck = {
  name: string;
  ok: boolean;
  detail: string;
};

export type SharedFingerprint = {
  hash: string;
  parts: Record<string, string>;
};

export type SharedDelta = {
  changed: boolean;
  tools: boolean;
  runtime: boolean;
  encode: boolean;
  generated: boolean;
  paths: string[];
};

export type RegressionResult = {
  skipped: boolean;
  reason: string;
  shared: SharedDelta | null;
  regenerated: boolean;
  floor: AcceptCheck[];
  packages: Array<{ pkg: string; accept: AcceptResult }>;
  ok: boolean;
  durationMs: number;
};

export type AttemptResult = {
  attempt: number;
  workerExit: number | null;
  timedOut: boolean;
  accept: AcceptResult;
  regression: RegressionResult | null;
  durationMs: number;
};

export type PackageRunResult = {
  pkg: string;
  status: "accepted" | "failed" | "skipped";
  attempts: AttemptResult[];
  durationMs: number;
};

export type CliOptions = {
  command: "status" | "dry-run" | "run" | "smoke" | "regress" | "help";
  json: boolean;
  limit: number | null;
  only: string[];
  skip: string[];
  spineOnly: boolean;
  includeAvoid: boolean;
  failFast: boolean;
  skipRegression: boolean;
  regenerate: boolean;
  maxAttempts: number;
  timeoutMs: number;
  workerBin: string;
  model: string;
  thinking: string;
  logRoot: string;
  repoRoot: string;
};

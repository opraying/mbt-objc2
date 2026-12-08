// Pick (and boot) a Simulator for scripts/test-ios-sim.sh; prints its UDID.
//   node scripts/lib/sim-udid.mjs <os: iOS|tvOS|watchOS|xrOS> <preferred-name-substring>
// Order: a booted device of that runtime, else a shutdown one (preferred name
// first; booted here), else a new device on the newest available runtime.
import { execFileSync, spawnSync } from "node:child_process";

const [osName, prefer] = process.argv.slice(2);
// Runtime identifiers: com.apple.CoreSimulator.SimRuntime.iOS-27-2, ...tvOS-..., ...watchOS-..., ...xrOS-...
const key = `SimRuntime.${osName}-`;

const simctl = (args, stdio = ["ignore", "pipe", "inherit"]) =>
  execFileSync("xcrun", ["simctl", ...args], { encoding: "utf8", stdio, maxBuffer: 256 << 20 });
const listJson = (...args) => JSON.parse(simctl(["list", ...args, "-j"]));

function die(msg) {
  console.error(msg);
  process.exit(1);
}

function boot(udid) {
  simctl(["boot", udid], ["ignore", "inherit", "inherit"]);
  // Wait until the device finished booting (spawn fails before that).
  spawnSync("xcrun", ["simctl", "bootstatus", udid], { stdio: ["ignore", "ignore", "inherit"] });
  return udid;
}

const booted = [];
const preferred = [];
const other = [];
for (const [runtime, devs] of Object.entries(listJson("devices", "available").devices ?? {})) {
  if (!runtime.includes(key)) continue;
  for (const d of devs) {
    if (!d.isAvailable) continue;
    if ((d.state ?? "") === "Booted") booted.push(d.udid);
    else if ((d.name ?? "").includes(prefer)) preferred.push(d.udid);
    else other.push(d.udid);
  }
}

if (booted.length) {
  console.log(booted[0]);
} else if (preferred.length || other.length) {
  console.log(boot((preferred.length ? preferred : other)[0]));
} else {
  // No device yet: create one on the newest runtime of this platform.
  const runtimes = (listJson("runtimes").runtimes ?? []).filter(
    (r) => r.isAvailable && (r.identifier ?? "").includes(key),
  );
  if (!runtimes.length) {
    die(
      `error: no ${osName} Simulator runtime installed ` +
        `(xcodebuild -downloadPlatform ${osName.replaceAll("xrOS", "visionOS")})`,
    );
  }
  const ver = (r) => (r.version ?? "0").split(".").filter((x) => /^\d+$/.test(x)).map(Number);
  const cmp = (a, b) => {
    for (let i = 0; i < Math.min(a.length, b.length); i++) if (a[i] !== b[i]) return a[i] - b[i];
    return a.length - b.length;
  };
  // Newest version; the last of equal versions, as a stable sort would leave it.
  let rt = runtimes[0];
  for (const r of runtimes.slice(1)) if (cmp(ver(r), ver(rt)) >= 0) rt = r;
  const types = rt.supportedDeviceTypes ?? [];
  const pick = types.find((t) => (t.name ?? "").includes(prefer)) ?? types[0];
  if (!pick) die(`error: runtime ${rt.identifier} lists no device types`);
  const udid = simctl(["create", `objc2 ${pick.name}`, pick.identifier, rt.identifier]).trim();
  console.log(boot(udid));
}

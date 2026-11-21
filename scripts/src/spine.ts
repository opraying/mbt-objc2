/**
 * Dependency spine (CoreGraphics through VideoToolbox). Those packages go first.
 * Avoid-early crates are still in the full queue, just last.
 */
export const SPINE: string[] = [
  "core-graphics",
  "core-text",
  "image-io",
  "color-sync",
  "core-media",
  "security",
  "cf-network",
  "core-audio-types",
  "core-audio",
  "uniform-type-identifiers",
  "system-configuration",
  "core-services",
  "metal-kit",
  "metal-fx",
  "av-foundation",
  "avf-audio",
  "video-toolbox",
];

export const AVOID_EARLY = new Set([
  "io-kit",
  "application-services",
  "carbon",
  "ar-kit",
]);

export function spineIndex(pkg: string): number | null {
  const i = SPINE.indexOf(pkg);
  return i === -1 ? null : i;
}

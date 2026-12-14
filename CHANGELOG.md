# Changelog

## [0.9.9] - 2026-12-12

_Changes since `e139ae965feed5610e95bdc6263784cb23188492`_

### Bug Fixes

- fix(package): ship only packages and standard docs (#3) (`d23b63d`)

## [0.9.8] - 2026-12-12

_Changes since `cf66a48acc09d02817a80812e6b8b19e8ed705e2`_

### Performance & Refactors

- refactor(prebuild): port prebuild hook to MoonBit (.mbtx), drop the node dependency (`e9ecab6`)

## [0.9.7] - 2026-12-12

_Milestone m0: unpublished._

All notable changes to this project are documented here. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

- Perf (`CoreGraphics`): `CGDrawBatch::fill_band(x0, dx, tops, bots, paint)` fills the band between two sampled curves; under an axis-aligned transform it is rasterized in C per device column into small premultiplied tiles composited as images (clip, alpha and blend still apply), otherwise it falls back to one polygon per run. `cg_render_rgba8_image(width, height, draw)` draws into a fresh bitmap and returns a `CGImage` that takes over its pixels (no `CGBitmapContextCreateImage` copy).
- Perf (`CoreGraphics`): solid, undashed, round-capped and round-joined `stroke_path`s under an axis-aligned uniform scale are rasterized by the replay as the union of their segment capsules (exact strip coverage along segments, the cap edge near ends, supersampled where separate parts of the path overlap a pixel), measured closer to an 8x-supersampled reference than `CGContextStrokePath` and about 1.8x faster on chart lines; other strokes keep CoreGraphics.
- Perf (`CoreGraphics`): in a context from `cg_render_rgba8_image`, bands and strokes are blended straight into the bitmap (NEON source-over) while the replay can model the state (alpha, rect clips; a rounded clip, or alpha / clip set outside any save, falls back to `CGContextDrawImage`). `cg_batch_set_fast_paths(false)` sends every band and stroke through CoreGraphics' own paths, for A/B comparisons.
- Feat (`CoreGraphics`): `CGDrawBatch::replay_continue(ctx)` / `cg_context_replay_end(ctx)`: consecutive replays onto one context as a session that keeps the batch's open saves (and the clips, alpha and transforms in them) between replays, so a caller can draw on the context in between (text) while bands and strokes stay on the direct path.
- Feat (`CoreGraphics`): `cg_render_rgba8_image(..., base~)` starts the bitmap as a copy of `base` (an image of the same size, usually the previous frame), for frames that repaint only part of it.
- Feat (`CoreGraphics`): `CGDrawBatch` path ops `begin_path` / `move_to` / `line_to` / `quad_to` / `curve_to` / `close_path`, `fill_path(paint, even_odd~)` and `stroke_path(paint, line_width~, cap~, join~, miter_limit~, dash~, dash_offset~)`; `CGBatchPaint` is solid or a linear gradient (up to 256 stops, clipped to the path; gradient strokes go through `CGContextReplacePathWithStrokedPath`).

## 0.9.7

- AppKit: `NSView::set_static_text`, `convert_layer_point_from_view`, the cursor setter and the responder hooks passed their object arguments through `objc2_clone_gc_handle` into an `#external` `NullableObject`, which is never released, so each call leaked the wrapper and kept the Objective-C object alive (one `NSAttributedString`, ~208 B, per label text change). They now pass the borrowed `Object` (`object_or_none` for `None`).

## 0.9.3

- Version currently recorded in `moon.mod`. Earlier changes are in the git history.

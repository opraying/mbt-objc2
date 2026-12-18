///|
test "CGDrawBatch fills and strokes paths with solid and gradient paints" {
  let w = 32
  let h = 32
  guard @CoreGraphics.cg_bitmap_context_rgba8_srgb(w, h, premultiplied=true)
    is Some(ctx) else {
    fail("batch ctx")
  }
  let batch = @CoreGraphics.CGDrawBatch::new()
  batch.clear_rect(0.0, 0.0, 32.0, 32.0)
  // Triangle (0,0)-(16,0)-(0,16) in solid red.
  batch.begin_path()
  batch.move_to(0.0, 0.0)
  batch.line_to(16.0, 0.0)
  batch.line_to(0.0, 16.0)
  batch.close_path()
  batch.fill_path(Solid(1.0, 0.0, 0.0, 1.0))
  // Square (16..32, 16..32) with a vertical blue gradient, opaque at y=16.
  batch.begin_path()
  batch.move_to(16.0, 16.0)
  batch.line_to(32.0, 16.0)
  batch.curve_to(32.0, 24.0, 32.0, 28.0, 32.0, 32.0)
  batch.line_to(16.0, 32.0)
  batch.close_path()
  batch.fill_path(
    Linear(0.0, 16.0, 0.0, 32.0, [
      (0.0, 0.0, 0.0, 1.0, 1.0),
      (1.0, 0.0, 0.0, 1.0, 0.0),
    ]),
  )
  // Dashed green stroke along y = 24 from x = 0 to 12: on 2, off 2.
  batch.begin_path()
  batch.move_to(0.0, 24.5)
  batch.line_to(12.0, 24.5)
  batch.stroke_path(Solid(0.0, 1.0, 0.0, 1.0), line_width=1.0, dash=[2.0, 2.0])
  assert_eq(batch.replay(ctx.raw()), batch.len())
  guard ctx.raw().read_rgba8() is Some((_, _, px)) else { fail("read") }
  let px_at = fn(x : Int32, y_cg : Int32) -> (Int32, Int32, Int32, Int32) {
    let i = ((h - 1 - y_cg) * w + x) * 4
    (px[i].to_int(), px[i + 1].to_int(), px[i + 2].to_int(), px[i + 3].to_int())
  }
  assert_eq(px_at(2, 2), (255, 0, 0, 255))
  assert_eq(px_at(14, 14).3, 0)
  let (_, _, top_b, top_a) = px_at(24, 16)
  let (_, _, _, low_a) = px_at(24, 30)
  assert_true(top_b > 200 && top_a > 200)
  assert_true(low_a < 40)
  assert_eq(px_at(1, 24).1, 255)
  assert_eq(px_at(3, 24).3, 0)
  ctx.release()
}

///|
/// Render `build` into a fresh 64 x 40 bitmap (optionally scaled 2x and
/// y-flipped like a canvas) and return its RGBA bytes.
fn band_test_render(
  scale : Double,
  build : (@CoreGraphics.CGDrawBatch) -> Unit,
) -> Bytes {
  let w = (64.0 * scale).to_int()
  let h = (40.0 * scale).to_int()
  guard @CoreGraphics.cg_bitmap_context_rgba8_srgb(w, h, premultiplied=true)
    is Some(ctx) else {
    abort("band ctx")
  }
  let batch = @CoreGraphics.CGDrawBatch::new()
  batch.translate(0.0, h.to_double())
  batch.scale(scale, -scale)
  build(batch)
  ignore(batch.replay(ctx.raw()))
  guard ctx.raw().read_rgba8() is Some((_, _, px)) else { abort("read") }
  ctx.release()
  px
}

///|
test "fill_band matches the equivalent polygon fill, solid and gradient" {
  let n = 61
  let tops : Array[Double] = Array::makei(n, fn(i) {
    let k = i % 8
    20.0 + (if k < 4 { k * 3 } else { (8 - k) * 3 }).to_double() - 6.0
  })
  let bots : Array[Double] = Array::makei(n, fn(i) {
    tops[i] + 1.5 + (i % 5).to_double()
  })
  // A gap: samples 30 and 31 are NaN, so two runs.
  tops[30] = 0.0 / 0.0
  bots[31] = 0.0 / 0.0
  let x0 = 1.3
  let dx = 1.0
  let polygon = fn(b : @CoreGraphics.CGDrawBatch) {
    b.begin_path()
    let mut i = 0
    while i < n {
      while i < n && (tops[i].is_nan() || bots[i].is_nan()) {
        i = i + 1
      }
      let s = i
      while i < n && !(tops[i].is_nan() || bots[i].is_nan()) {
        i = i + 1
      }
      if i - s >= 2 {
        b.move_to(x0 + dx * s.to_double(), tops[s])
        for k in (s + 1)..<i {
          b.line_to(x0 + dx * k.to_double(), tops[k])
        }
        let mut k = i - 1
        while k >= s {
          b.line_to(x0 + dx * k.to_double(), bots[k])
          k = k - 1
        }
        b.close_path()
      }
    }
  }
  let grad : @CoreGraphics.CGBatchPaint = Linear(0.0, 5.0, 0.0, 35.0, [
    (0.0, 0.2, 0.4, 1.0, 0.9),
    (1.0, 0.2, 0.4, 1.0, 0.1),
  ])
  for paint in [@CoreGraphics.CGBatchPaint::Solid(1.0, 0.5, 0.0, 1.0), grad] {
    for scale in [1.0, 2.0] {
      let a = band_test_render(scale, fn(b) {
        b.fill_band(x0, dx, tops, bots, paint)
      })
      let p = band_test_render(scale, fn(b) {
        polygon(b)
        b.fill_path(paint)
      })
      // Same coverage overall, and per pixel within anti-aliasing slack.
      let mut sum_a = 0
      let mut sum_p = 0
      let mut worst = 0
      let mut i = 0
      while i < a.length() {
        sum_a += a[i + 3].to_int()
        sum_p += p[i + 3].to_int()
        for k in 0..<4 {
          let d = (a[i + k].to_int() - p[i + k].to_int()).abs()
          if d > worst {
            worst = d
          }
        }
        i += 4
      }
      assert_true(sum_p > 0)
      let rel = (sum_a - sum_p).abs().to_double() / sum_p.to_double()
      assert_true(rel < 0.01, msg="coverage differs by \{rel}")
      assert_true(worst < 40, msg="pixel differs by \{worst}")
    }
  }
}

///|
test "fill_band under a rotation falls back to the polygon fill" {
  let tops = [10.0, 12.0, 8.0, 11.0]
  let bots = [20.0, 22.0, 18.0, 21.0]
  let px = band_test_render(1.0, fn(b) {
    b.translate(32.0, 0.0)
    b.rotate(0.3)
    b.fill_band(0.0, 6.0, tops, bots, Solid(0.0, 0.0, 1.0, 1.0))
  })
  let mut covered = 0
  let mut i = 3
  while i < px.length() {
    if px[i].to_int() > 128 {
      covered += 1
    }
    i += 4
  }
  // About 18 x 10 user units of band.
  assert_true(covered > 120 && covered < 260, msg="covered \{covered}")
}

///|
test "cg_render_rgba8_image hands the drawn pixels to the image" {
  guard @CoreGraphics.cg_render_rgba8_image(8, 4, fn(ctx) {
      let b = @CoreGraphics.CGDrawBatch::new()
      b.fill_rect(0.0, 0.0, 4.0, 4.0, 0.0, 1.0, 0.0, 1.0)
      ignore(b.replay(ctx))
    })
    is Some(img) else {
    fail("image")
  }
  assert_eq(@CoreGraphics.cg_image_get_width(Some(img.raw())), 8UL)
  assert_eq(@CoreGraphics.cg_image_get_height(Some(img.raw())), 4UL)
  img.release()
}

///|
/// Mean and worst alpha error of a 1x render against a CoreGraphics render
/// at 8x box-filtered down (the reference coverage).
fn stroke_test_error(
  draw : (@CoreGraphics.CGDrawBatch) -> Unit,
  fast~ : Bool,
) -> (Double, Int32) {
  @CoreGraphics.cg_batch_set_fast_paths(false)
  let hi = band_test_render(8.0, draw)
  @CoreGraphics.cg_batch_set_fast_paths(fast)
  let lo = band_test_render(1.0, draw)
  @CoreGraphics.cg_batch_set_fast_paths(true)
  let mut sum = 0.0
  let mut worst = 0
  for y in 0..<40 {
    for x in 0..<64 {
      let mut s = 0
      for yy in 0..<8 {
        for xx in 0..<8 {
          s += hi[((y * 8 + yy) * 512 + x * 8 + xx) * 4 + 3].to_int()
        }
      }
      let d = (lo[(y * 64 + x) * 4 + 3].to_int() - s / 64).abs()
      sum += d.to_double()
      if d > worst {
        worst = d
      }
    }
  }
  (sum / 2560.0, worst)
}

///|
test "round-joined strokes are rasterized as exactly as CoreGraphics' own" {
  for lw in [0.6, 1.5, 3.0] {
    let draw = fn(b : @CoreGraphics.CGDrawBatch) {
      b.begin_path()
      b.move_to(2.0, 30.0)
      for i in 1..<20 {
        b.line_to(
          2.0 + i.to_double() * 3.0,
          if i % 2 == 0 {
            30.0
          } else {
            6.0 + (i % 5).to_double()
          },
        )
      }
      // A curve crossing the zigzag and a closed triangle.
      b.move_to(4.0, 36.0)
      b.curve_to(20.0, 20.0, 40.0, 44.0, 60.0, 34.0)
      b.move_to(50.0, 4.0)
      b.line_to(60.0, 4.0)
      b.quad_to(58.0, 10.0, 55.0, 12.0)
      b.close_path()
      b.stroke_path(
        Solid(0.1, 0.6, 1.0, 0.9),
        line_width=lw,
        cap=Round,
        join=Round,
      )
    }
    let (fm, fw) = stroke_test_error(draw, fast=true)
    let (cm, cw) = stroke_test_error(draw, fast=false)
    assert_true(
      fm < 1.0 && fw < 48,
      msg="lw \{lw}: mean \{fm} worst \{fw} (CoreGraphics: \{cm} / \{cw})",
    )
    assert_true(fm <= cm + 0.5)
  }
}

///|
test "dashed, butt-capped and gradient strokes stay on CoreGraphics" {
  let draws : Array[(@CoreGraphics.CGDrawBatch) -> Unit] = [
    fn(b) {
      b.begin_path()
      b.move_to(2.0, 20.0)
      b.line_to(60.0, 20.0)
      b.stroke_path(
        Solid(1.0, 0.0, 0.0, 1.0),
        line_width=2.0,
        cap=Round,
        join=Round,
        dash=[4.0, 4.0],
      )
    },
    fn(b) {
      b.begin_path()
      b.move_to(2.0, 20.0)
      b.line_to(60.0, 24.0)
      b.stroke_path(Solid(1.0, 0.0, 0.0, 1.0), line_width=2.0)
    },
  ]
  for draw in draws {
    let fast = band_test_render(1.0, draw)
    @CoreGraphics.cg_batch_set_fast_paths(false)
    let cg = band_test_render(1.0, draw)
    @CoreGraphics.cg_batch_set_fast_paths(true)
    assert_true(fast == cg)
  }
}

///|
/// The same scene rendered into a fresh `cg_render_rgba8_image` bitmap
/// (bands and strokes blended straight into its pixels) and into an
/// ordinary bitmap context (their tiles composited as images).
fn direct_test_pair(
  scale : Double,
  build : (@CoreGraphics.CGDrawBatch) -> Unit,
) -> (Bytes, Bytes) {
  let w = (64.0 * scale).to_int()
  let h = (40.0 * scale).to_int()
  let mut direct : Bytes = b""
  guard @CoreGraphics.cg_render_rgba8_image(w, h, fn(ctx) {
      let batch = @CoreGraphics.CGDrawBatch::new()
      batch.translate(0.0, h.to_double())
      batch.scale(scale, -scale)
      build(batch)
      ignore(batch.replay(ctx))
      guard ctx.read_rgba8() is Some((_, _, px)) else { abort("read") }
      direct = px
    })
    is Some(img) else {
    abort("image")
  }
  img.release()
  (direct, band_test_render(scale, build))
}

///|
test "direct compositing matches image compositing under alpha and clips" {
  let tops : Array[Double] = Array::makei(40, fn(i) {
    10.0 + (i % 7).to_double() * 2.0
  })
  let bots : Array[Double] = Array::makei(40, fn(i) {
    24.0 + (i % 5).to_double()
  })
  let scene = fn(b : @CoreGraphics.CGDrawBatch) {
    b.fill_rect(0.0, 0.0, 64.0, 40.0, 0.1, 0.1, 0.12, 1.0)
    b.save()
    b.clip_rect(3.3, 2.6, 50.45, 30.7)
    b.set_alpha(0.7)
    b.fill_band(1.0, 1.5, tops, bots, Solid(0.9, 0.5, 0.1, 0.8))
    b.begin_path()
    b.move_to(2.0, 30.0)
    b.line_to(20.0, 4.0)
    b.line_to(40.0, 36.0)
    b.line_to(62.0, 8.0)
    b.stroke_path(
      Solid(0.2, 0.7, 1.0, 1.0),
      line_width=1.5,
      cap=Round,
      join=Round,
    )
    b.restore()
    // A rounded clip is not modelled: CoreGraphics composites.
    b.save()
    b.clip_rounded_rect(30.0, 10.0, 30.0, 25.0, 6.0, 6.0)
    b.fill_band(0.0, 2.0, tops, bots, Solid(0.3, 1.0, 0.4, 0.6))
    b.restore()
    b.fill_band(
      0.0,
      4.0,
      tops.map(fn(t) { t + 8.0 }),
      bots,
      Solid(1.0, 1.0, 1.0, 0.3),
    )
    // Gradients down the band and across it.
    b.fill_band(
      0.0,
      2.0,
      tops,
      bots.map(fn(t) { t + 6.0 }),
      Linear(0.0, 8.0, 0.0, 34.0, [
        (0.0, 0.2, 0.6, 1.0, 0.6),
        (1.0, 0.2, 0.6, 1.0, 0.0),
      ]),
    )
    b.fill_band(
      4.0,
      3.0,
      tops,
      bots,
      Linear(0.0, 0.0, 64.0, 20.0, [
        (0.0, 1.0, 0.2, 0.2, 0.9),
        (1.0, 0.1, 0.9, 0.3, 0.4),
      ]),
    )
  }
  for scale in [1.0, 2.0] {
    let (direct, image) = direct_test_pair(scale, scene)
    let mut worst = 0
    for i in 0..<direct.length() {
      let d = (direct[i].to_int() - image[i].to_int()).abs()
      if d > worst {
        worst = d
      }
    }
    assert_true(worst <= 3, msg="scale \{scale}: worst \{worst}")
  }
}

///|
test "replay_continue keeps clips across replays and on the direct path" {
  let tops : Array[Double] = Array::makei(40, fn(i) {
    6.0 + (i % 7).to_double() * 2.0
  })
  let bots : Array[Double] = Array::makei(40, fn(_) { 36.0 })
  let first = fn(b : @CoreGraphics.CGDrawBatch) {
    b.fill_rect(0.0, 0.0, 64.0, 40.0, 0.1, 0.1, 0.12, 1.0)
    b.save()
    b.clip_rect(10.25, 4.0, 30.5, 30.0)
    b.set_alpha(0.8)
  }
  let second = fn(b : @CoreGraphics.CGDrawBatch) {
    b.fill_band(0.0, 1.6, tops, bots, Solid(0.9, 0.5, 0.1, 0.8))
    b.restore()
    b.fill_band(
      0.0,
      1.6,
      tops,
      bots.map(fn(_) { 10.0 }),
      Solid(0.2, 0.8, 1.0, 0.5),
    )
  }
  let setup = fn(b : @CoreGraphics.CGDrawBatch) {
    b.translate(0.0, 40.0)
    b.scale(1.0, -1.0)
  }
  // Two session replays into a fresh image bitmap (direct blending).
  let mut split : Bytes = b""
  guard @CoreGraphics.cg_render_rgba8_image(64, 40, fn(ctx) {
      let b1 = @CoreGraphics.CGDrawBatch::new()
      setup(b1)
      first(b1)
      ignore(b1.replay_continue(ctx))
      let b2 = @CoreGraphics.CGDrawBatch::new()
      second(b2)
      ignore(b2.replay_continue(ctx))
      @CoreGraphics.cg_context_replay_end(ctx)
      guard ctx.read_rgba8() is Some((_, _, px)) else { abort("read") }
      split = px
    })
    is Some(img) else {
    fail("image")
  }
  img.release()
  // One plain replay of the same commands into an ordinary bitmap.
  let whole = band_test_render(1.0, fn(b) {
    first(b)
    second(b)
  })
  let mut worst = 0
  for i in 0..<whole.length() {
    worst = worst.max((whole[i].to_int() - split[i].to_int()).abs())
  }
  assert_true(worst <= 3, msg="worst \{worst}")
}

///|
test "cg_render_rgba8_image starts from a base image of the same size" {
  guard @CoreGraphics.cg_render_rgba8_image(8, 4, fn(ctx) {
      let b = @CoreGraphics.CGDrawBatch::new()
      b.fill_rect(0.0, 0.0, 8.0, 4.0, 1.0, 0.0, 0.0, 0.5)
      ignore(b.replay(ctx))
    })
    is Some(base) else {
    fail("base")
  }
  guard @CoreGraphics.cg_render_rgba8_image(
      8,
      4,
      fn(ctx) {
        let b = @CoreGraphics.CGDrawBatch::new()
        b.clear_rect(6.0, 0.0, 2.0, 4.0)
        b.fill_rect(6.0, 0.0, 2.0, 4.0, 0.0, 0.0, 1.0, 1.0)
        ignore(b.replay(ctx))
      },
      base=Some(base),
    )
    is Some(next) else {
    fail("next")
  }
  let a = base.raw().to_rgba_bytes(premultiplied=true)
  let px = next.raw().to_rgba_bytes(premultiplied=true)
  guard (a, px) is (Some((_, _, a)), Some((_, _, px))) else { fail("read") }
  for y in 0..<4 {
    for x in 0..<8 {
      let i = (y * 8 + x) * 4
      if x < 6 {
        for k in 0..<4 {
          assert_eq(px[i + k], a[i + k])
        }
      } else {
        assert_eq(px[i + 2].to_int(), 255)
        assert_eq(px[i].to_int(), 0)
      }
    }
  }
  // Another size starts cleared.
  guard @CoreGraphics.cg_render_rgba8_image(4, 4, fn(_) { () }, base=Some(base))
    is Some(other) else {
    fail("other")
  }
  guard other.raw().to_rgba_bytes(premultiplied=true) is Some((_, _, o)) else {
    fail("read other")
  }
  for b in o {
    assert_eq(b.to_int(), 0)
  }
  base.release()
  next.release()
  other.release()
}

///|
test "Wave7A cg_render_bgra8_image matches cg_render_rgba8_image across direct and fallback ops" {
  let w = 64
  let h = 48
  let build_batch = fn() {
    let b = @CoreGraphics.CGDrawBatch::new()
    b.save()
    b.translate(0.0, h.to_double())
    b.scale(1.0, -1.0)
    // Opaque, translucent, fractional-edge, and sub-1px direct fill_rect + clear_rect
    b.fill_rect(2.0, 2.0, 20.0, 12.0, 0.9, 0.2, 0.1, 1.0)
    b.fill_rect(10.25, 4.5, 16.5, 8.25, 0.1, 0.8, 0.3, 0.6)
    b.fill_rect(40.2, 5.2, 0.6, 4.0, 0.2, 0.4, 0.9, 0.8)
    b.clear_rect(4.0, 4.0, 6.0, 4.0)
    // Unclipped (direct) fill_band with x-varying gradient + round stroke
    let tops : Array[Double] = [18.0, 16.0, 22.0, 19.0, 24.0, 20.0]
    let bots : Array[Double] = [34.0, 34.0, 34.0, 34.0, 34.0, 34.0]
    b.fill_band(
      4.0,
      4.0,
      tops,
      bots,
      Linear(4.0, 16.0, 24.0, 34.0, [
        (0.0, 0.9, 0.3, 0.1, 0.8),
        (1.0, 0.1, 0.5, 0.95, 0.6),
      ]),
    )
    b.begin_path()
    b.move_to(4.0, 18.0)
    b.line_to(12.0, 22.0)
    b.line_to(24.0, 20.0)
    b.stroke_path(
      Solid(0.95, 0.4, 0.15, 0.9),
      line_width=2.5,
      cap=Round,
      join=Round,
    )
    // Rounded clip disables direct writes -> tests CGImageCreate tile fallback on BGRA8
    b.save()
    b.clip_rounded_rect(30.0, 14.0, 30.0, 28.0, 4.0, 4.0)
    b.fill_band(
      30.0,
      4.0,
      tops,
      bots,
      Linear(30.0, 16.0, 56.0, 34.0, [
        (0.0, 0.2, 0.9, 0.4, 0.85),
        (1.0, 0.9, 0.2, 0.7, 0.7),
      ]),
    )
    b.begin_path()
    b.move_to(32.0, 20.0)
    b.line_to(56.0, 28.0)
    b.stroke_path(
      Solid(0.1, 0.75, 0.9, 1.0),
      line_width=2.0,
      cap=Round,
      join=Round,
    )
    b.restore()
    b.restore()
    b
  }
  guard @CoreGraphics.cg_render_rgba8_image(w, h, fn(ctx) {
      let b = build_batch()
      ignore(b.replay(ctx))
    })
    is Some(rgba_img) else {
    fail("rgba_img")
  }
  guard @CoreGraphics.cg_render_bgra8_image(w, h, fn(ctx) {
      let b = build_batch()
      ignore(b.replay(ctx))
    })
    is Some(bgra_img) else {
    fail("bgra_img")
  }
  guard (
      rgba_img.raw().to_rgba_bytes(premultiplied=true),
      bgra_img.raw().to_rgba_bytes(premultiplied=true),
    )
    is (Some((_, _, p_rgba)), Some((_, _, p_bgra))) else {
    fail("readback")
  }
  let mut worst = 0
  let mut non_zero = 0
  for i in 0..<p_rgba.length() {
    let d = (p_rgba[i].to_int() - p_bgra[i].to_int()).abs()
    if d > worst {
      worst = d
    }
    if p_bgra[i].to_int() > 0 {
      non_zero += 1
    }
  }
  assert_true(non_zero > 100)
  assert_true(worst <= 1, msg="bgra vs rgba worst=\{worst}")

  // Verify BGRA8 base partial repaint preserves untouched regions and repaints damage
  guard @CoreGraphics.cg_render_bgra8_image(
      w,
      h,
      fn(ctx) {
        let b = @CoreGraphics.CGDrawBatch::new()
        b.save()
        b.translate(0.0, h.to_double())
        b.scale(1.0, -1.0)
        b.clip_rect(0.0, 0.0, 16.0, 16.0)
        b.clear_rect(0.0, 0.0, 16.0, 16.0)
        b.fill_rect(0.0, 0.0, 16.0, 16.0, 0.0, 1.0, 0.25, 1.0)
        b.restore()
        ignore(b.replay(ctx))
      },
      base=Some(bgra_img),
    )
    is Some(bgra_next) else {
    fail("bgra_next")
  }
  guard bgra_next.raw().to_rgba_bytes(premultiplied=true)
    is Some((_, _, p_next)) else {
    fail("read next")
  }
  assert_eq(p_next[0].to_int(), 0)
  assert_eq(p_next[1].to_int(), 255)
  assert_eq(p_next[3].to_int(), 255)
  // Top-right corner untouched vs bgra_img
  let check_off = (10 * w + 50) * 4
  for k in 0..<4 {
    assert_eq(p_next[check_off + k], p_bgra[check_off + k])
  }
  rgba_img.release()
  bgra_img.release()
  bgra_next.release()
}

///|
test "Wave7A CGDrawBatch::fill_band_f32_bytes matches CGDrawBatch::fill_band" {
  let raw_bytes = Bytes::makei(16, fn(idx) {
    let f = Float::from_double(
      match idx / 4 {
        0 => 4.0
        1 => 12.0
        2 => 20.0
        _ => 24.0
      },
    )
    let u = f.reinterpret_as_uint()
    ((u >> (idx % 4 * 8)) & 0xFFU).to_byte()
  })
  let b1 = @CoreGraphics.CGDrawBatch::new()
  b1.fill_band(2.0, 4.0, [4.0, 12.0], [20.0, 24.0], Solid(0.5, 0.25, 0.75, 1.0))
  let b2 = @CoreGraphics.CGDrawBatch::new()
  b2.fill_band_f32_bytes(
    2.0,
    4.0,
    2,
    raw_bytes,
    0,
    8,
    Solid(0.5, 0.25, 0.75, 1.0),
  )
  assert_eq(b1.to_bytes(), b2.to_bytes())
}

///|
test "Wave7A2 cg_render_into_iosurface matches cg_render_rgba8_image (full + copy_from)" {
  let w = 64
  let h = 40
  let tops : Array[Double] = Array::makei(28, fn(i) {
    8.0 + (i % 6).to_double() * 2.0
  })
  let bots : Array[Double] = Array::makei(28, fn(_) { 32.0 })
  let build_batch = fn() {
    let b = @CoreGraphics.CGDrawBatch::new()
    b.save()
    b.translate(0.0, h.to_double())
    b.scale(1.0, -1.0)
    b.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), 0.08, 0.1, 0.14, 1.0)
    b.clip_rect(4.0, 4.0, 56.0, 32.0)
    b.fill_band(6.0, 1.8, tops, bots, Solid(0.95, 0.45, 0.15, 0.85))
    b.fill_band(
      6.0,
      1.8,
      tops.map(fn(t) { t + 4.0 }),
      bots,
      Linear(6.0, 8.0, 56.0, 32.0, [
        (0.0, 0.2, 0.8, 0.9, 0.7),
        (1.0, 0.8, 0.2, 0.7, 0.6),
      ]),
    )
    b.begin_path()
    b.move_to(8.0, 28.0)
    b.line_to(32.0, 10.0)
    b.line_to(56.0, 26.0)
    b.stroke_path(
      Solid(0.3, 0.9, 0.5, 1.0),
      line_width=2.0,
      cap=Round,
      join=Round,
    )
    b.restore()
    b
  }
  guard @CoreGraphics.cg_render_rgba8_image(w, h, fn(ctx) {
      let b = build_batch()
      ignore(b.replay(ctx))
    })
    is Some(rgba_img) else {
    fail("rgba_img")
  }
  guard @CoreGraphics.cg_create_bgra8_srgb_iosurface(w, h) is Some(surf1) else {
    fail("surf1")
  }
  assert_true(
    @CoreGraphics.cg_render_into_iosurface(surf1, fn(ctx) {
      let b = build_batch()
      ignore(b.replay(ctx))
    }),
  )
  guard @CoreGraphics.CGImage::from_iosurface(surf1.raw()) is Some(img1) else {
    fail("img1")
  }
  guard (
      rgba_img.raw().to_rgba_bytes(premultiplied=true),
      img1.raw().to_rgba_bytes(premultiplied=true),
    )
    is (Some((_, _, p_rgba)), Some((_, _, p_surf1))) else {
    fail("readback1")
  }
  let mut worst = 0
  let mut non_zero = 0
  for i in 0..<p_rgba.length() {
    let d = (p_rgba[i].to_int() - p_surf1[i].to_int()).abs()
    if d > worst {
      worst = d
    }
    if p_surf1[i].to_int() > 0 {
      non_zero += 1
    }
  }
  assert_true(non_zero > 100)
  assert_true(worst <= 1, msg="iosurface vs rgba worst=\{worst}")

  guard @CoreGraphics.cg_create_bgra8_srgb_iosurface(w, h) is Some(surf2) else {
    fail("surf2")
  }
  assert_true(
    @CoreGraphics.cg_render_into_iosurface(
      surf2,
      fn(ctx) {
        let b = @CoreGraphics.CGDrawBatch::new()
        b.save()
        b.translate(0.0, h.to_double())
        b.scale(1.0, -1.0)
        b.clip_rect(0.0, 0.0, 16.0, 16.0)
        b.clear_rect(0.0, 0.0, 16.0, 16.0)
        b.fill_rect(0.0, 0.0, 16.0, 16.0, 0.0, 1.0, 0.25, 1.0)
        b.restore()
        ignore(b.replay(ctx))
      },
      clear=false,
      copy_from=Some(surf1),
    ),
  )
  guard @CoreGraphics.CGImage::from_iosurface(surf2.raw()) is Some(img2) else {
    fail("img2")
  }
  guard img2.raw().to_rgba_bytes(premultiplied=true) is Some((_, _, p_surf2)) else {
    fail("readback2")
  }
  assert_eq(p_surf2[0].to_int(), 0)
  assert_eq(p_surf2[1].to_int(), 255)
  assert_eq(p_surf2[3].to_int(), 255)
  let check_off = (10 * w + 50) * 4
  for k in 0..<4 {
    assert_eq(p_surf2[check_off + k], p_surf1[check_off + k])
  }
  rgba_img.release()
  img1.release()
  img2.release()
  surf1.release()
  surf2.release()
}

///|
fn wave7a3_render_pair(
  w : Int32,
  h : Int32,
  draw : (@CoreGraphics.CGDrawBatch) -> Unit,
) -> (Bytes, Bytes) {
  let render = fn(fast : Bool) {
    @CoreGraphics.cg_batch_set_fast_paths(fast)
    let mut px : Bytes = b""
    guard @CoreGraphics.cg_render_rgba8_image(w, h, fn(ctx) {
        let b = @CoreGraphics.CGDrawBatch::new()
        b.translate(0.0, h.to_double())
        b.scale(1.0, -1.0)
        draw(b)
        ignore(b.replay(ctx))
        guard ctx.read_rgba8() is Some((_, _, bytes)) else { abort("read") }
        px = bytes
      })
      is Some(img) else {
      abort("img")
    }
    img.release()
    px
  }
  let fast = render(true)
  let cg = render(false)
  @CoreGraphics.cg_batch_set_fast_paths(true)
  (fast, cg)
}

///|
test "Wave7A3 ClearRect at SetAlpha(0.0) clears pixels identically to CG" {
  let (fast, cg) = wave7a3_render_pair(32, 20, fn(b) {
    b.fill_rect(0.0, 0.0, 32.0, 20.0, 1.0, 0.0, 0.0, 1.0)
    b.set_alpha(0.0)
    b.clear_rect(4.0, 4.0, 12.0, 10.0)
  })
  assert_eq(fast, cg)
  let off = (8 * 32 + 8) * 4
  for k in 0..<4 {
    assert_eq(fast[off + k].to_int(), 0)
  }
}

///|
test "Wave7A3 FillRect subpixel clips and huge coords match CG" {
  // Overlapping subpixel clip + rect matches exact analytical clipped rect under CG
  let (clipped_fast, _) = wave7a3_render_pair(32, 20, fn(b) {
    b.save()
    b.clip_rect(10.6, 0.0, 10.0, 10.0)
    b.fill_rect(10.3, 0.0, 5.0, 10.0, 0.2, 0.7, 0.9, 0.8)
    b.restore()
  })
  let (_, exact_cg) = wave7a3_render_pair(32, 20, fn(b) {
    b.fill_rect(10.6, 0.0, 4.7, 10.0, 0.2, 0.7, 0.9, 0.8)
  })
  let mut worst_exact = 0
  for j in 0..<clipped_fast.length() {
    worst_exact = worst_exact.max(
      (clipped_fast[j].to_int() - exact_cg[j].to_int()).abs(),
    )
  }
  assert_true(worst_exact <= 1, msg="analytical clip worst=\{worst_exact}")

  let cases : Array[(@CoreGraphics.CGDrawBatch) -> Unit] = [
    // Disjoint subpixel clip vs rect
    fn(b) {
      b.save()
      b.clip_rect(10.6, 0.0, 10.0, 10.0)
      b.fill_rect(10.0, 0.0, 0.4, 10.0, 1.0, 0.2, 0.2, 1.0)
      b.restore()
    },
    // Subpixel clip + full-pixel start matches CG directly
    fn(b) {
      b.save()
      b.clip_rect(10.6, 0.0, 10.0, 10.0)
      b.fill_rect(10.0, 0.0, 5.3, 10.0, 0.2, 0.7, 0.9, 0.8)
      b.restore()
    },
    // 1-pixel subpixel clip
    fn(b) {
      b.save()
      b.clip_rect(5.2, 5.2, 0.6, 0.6)
      b.fill_rect(0.0, 0.0, 32.0, 20.0, 0.9, 0.6, 0.1, 1.0)
      b.restore()
    },
    // Huge finite coordinates clamped before integer cast
    fn(b) { b.fill_rect(-1.0e20, 2.0, 2.0e20, 6.0, 0.2, 0.8, 0.4, 1.0) },
  ]
  for i in 0..<cases.length() {
    let (fast, cg) = wave7a3_render_pair(32, 20, cases[i])
    let mut worst = 0
    for j in 0..<fast.length() {
      worst = worst.max((fast[j].to_int() - cg[j].to_int()).abs())
    }
    assert_true(worst <= 1, msg="case \{i}: worst=\{worst}")
    if i == 0 {
      assert_eq(fast, cg)
      for j in 0..<fast.length() {
        assert_eq(fast[j].to_int(), 0)
      }
    }
    if i == 3 {
      let off = (4 * 32 + 10) * 4
      assert_true(fast[off + 1].to_int() > 150)
    }
  }
}

///|
test "Wave7A3 cg_render_into_iosurface self copy_from and mismatch rejection" {
  guard @CoreGraphics.cg_create_bgra8_srgb_iosurface(32, 20) is Some(surf1) else {
    fail("surf1")
  }
  assert_true(
    @CoreGraphics.cg_render_into_iosurface(surf1, fn(ctx) {
      let b = @CoreGraphics.CGDrawBatch::new()
      b.fill_rect(0.0, 0.0, 32.0, 20.0, 1.0, 0.0, 0.0, 1.0)
      ignore(b.replay(ctx))
    }),
  )
  // Self copy_from preserves pixels even when clear=true
  assert_true(
    @CoreGraphics.cg_render_into_iosurface(
      surf1,
      fn(_ctx) {  },
      clear=true,
      copy_from=Some(surf1),
    ),
  )
  guard @CoreGraphics.CGImage::from_iosurface(surf1.raw()) is Some(img1) else {
    fail("img1")
  }
  guard img1.raw().to_rgba_bytes(premultiplied=true) is Some((_, _, p1)) else {
    fail("read1")
  }
  assert_eq(p1[0].to_int(), 255)
  assert_eq(p1[1].to_int(), 0)
  assert_eq(p1[3].to_int(), 255)
  img1.release()

  // Mismatched copy_from fails cleanly without zeroing surf1
  guard @CoreGraphics.cg_create_bgra8_srgb_iosurface(16, 10) is Some(surf_small) else {
    fail("surf_small")
  }
  assert_false(
    @CoreGraphics.cg_render_into_iosurface(
      surf1,
      fn(_ctx) {  },
      clear=true,
      copy_from=Some(surf_small),
    ),
  )
  guard @CoreGraphics.CGImage::from_iosurface(surf1.raw()) is Some(img2) else {
    fail("img2")
  }
  guard img2.raw().to_rgba_bytes(premultiplied=true) is Some((_, _, p2)) else {
    fail("read2")
  }
  assert_eq(p2[0].to_int(), 255)
  assert_eq(p2[3].to_int(), 255)
  img2.release()
  surf_small.release()
  surf1.release()
}

///|
test "Wave8B1 direct stroke_rect and hv_line match CoreGraphics across 1x/2x/clips/translucent/edge cases" {
  let assert_close = fn(
    label : String,
    w : Int32,
    h : Int32,
    scale : Double,
    draw : (@CoreGraphics.CGDrawBatch) -> Unit,
  ) raise {
    let render = fn(fast : Bool) {
      @CoreGraphics.cg_batch_set_fast_paths(fast)
      let pw = (w.to_double() * scale).round().to_int()
      let ph = (h.to_double() * scale).round().to_int()
      let mut px : Bytes = b""
      guard @CoreGraphics.cg_render_rgba8_image(pw, ph, fn(ctx) {
          let b = @CoreGraphics.CGDrawBatch::new()
          b.translate(0.0, ph.to_double())
          b.scale(scale, -scale)
          draw(b)
          ignore(b.replay(ctx))
          guard ctx.read_rgba8() is Some((_, _, bytes)) else { abort("read") }
          px = bytes
        })
        is Some(img) else {
        abort("img")
      }
      img.release()
      px
    }
    let fast = render(true)
    let cg = render(false)
    @CoreGraphics.cg_batch_set_fast_paths(true)
    assert_eq(fast.length(), cg.length())
    let mut worst = 0
    for j in 0..<fast.length() {
      worst = worst.max((fast[j].to_int() - cg[j].to_int()).abs())
    }
    assert_true(worst <= 2, msg="\{label}: worst=\{worst}")
  }

  // Opaque 1px border at (0.5, 0.5) on 1x and 2x Retina + translucent zero double-blend corners
  assert_close("stroke_rect_1x_opaque", 80, 48, 1.0, fn(b) {
    b.fill_rect(0.0, 0.0, 80.0, 48.0, 0.96, 0.97, 0.99, 1.0)
    b.stroke_rect(0.5, 0.5, 79.0, 47.0, 1.0, 0.80, 0.83, 0.88, 1.0)
  })
  assert_close("stroke_rect_2x_retina", 80, 48, 2.0, fn(b) {
    b.fill_rect(0.0, 0.0, 80.0, 48.0, 0.08, 0.09, 0.12, 1.0)
    b.stroke_rect(0.5, 0.5, 79.0, 47.0, 1.0, 0.25, 0.28, 0.34, 1.0)
  })
  assert_close("stroke_rect_translucent", 64, 40, 2.0, fn(b) {
    b.fill_rect(0.0, 0.0, 64.0, 40.0, 0.1, 0.2, 0.3, 1.0)
    b.stroke_rect(6.0, 5.0, 40.0, 24.0, 4.0, 0.9, 0.3, 0.2, 0.55)
  })
  assert_close("stroke_rect_fractional_and_thick", 64, 48, 1.0, fn(b) {
    b.stroke_rect(10.25, 10.75, 22.5, 16.0, 1.5, 0.2, 0.7, 0.9, 0.85)
    b.stroke_rect(4.0, 6.0, 30.0, 22.0, 6.0, 0.8, 0.5, 0.1, 0.65)
  })
  assert_close("stroke_rect_thin_degenerate_and_rounded_zero", 48, 32, 2.0, fn(
    b,
  ) {
    b.stroke_rect(10.0, 10.0, 2.0, 8.0, 4.0, 0.9, 0.2, 0.5, 0.7)
    b.stroke_rounded_rect(
      20.0, 6.0, 18.0, 14.0, 0.0, 0.0, 2.0, 0.2, 0.8, 0.4, 0.9,
    )
  })
  assert_close("stroke_rect_subpixel_clip", 48, 32, 1.0, fn(b) {
    b.save()
    b.clip_rect(8.6, 6.4, 18.8, 14.2)
    b.stroke_rect(6.0, 4.0, 26.0, 20.0, 3.0, 0.9, 0.6, 0.1, 0.8)
    b.restore()
  })
  assert_close("stroke_path_dash_then_stroke_rect", 48, 32, 1.0, fn(b) {
    b.begin_path()
    b.move_to(4.0, 6.0)
    b.line_to(40.0, 6.0)
    b.stroke_path(
      Solid(0.2, 0.8, 0.9, 1.0),
      line_width=1.5,
      cap=Round,
      join=Round,
      dash=[3.0, 2.0],
    )
    b.stroke_rect(8.0, 12.0, 28.0, 14.0, 1.5, 0.9, 0.4, 0.2, 0.9)
    b.draw_line(6.0, 26.0, 42.0, 26.0, 2.0, 0.9, 0.9, 0.2, 1.0)
  })

  // Direct horizontal & vertical lines + diagonal fallback + memset_pattern4 wide fill
  assert_close("hv_line_1x_2x_translucent", 96, 48, 2.0, fn(b) {
    b.fill_rect(0.0, 0.0, 96.0, 48.0, 0.05, 0.06, 0.09, 1.0)
    b.draw_line(4.0, 12.5, 90.0, 12.5, 0.75, 0.35, 0.50, 0.72, 0.18)
    b.draw_line(18.5, 4.0, 18.5, 44.0, 1.5, 0.92, 0.36, 0.24, 0.85)
    b.draw_line(10.0, 38.0, 80.0, 42.0, 1.25, 0.22, 0.74, 0.97, 0.75)
  })

  // Wave 8B-1 Hardening regressions:
  // 1) Subpixel-clipped semi-transparent stroke_rect right-edge must not double-blend
  assert_close("stroke_rect_subpixel_right_clip_translucent", 48, 32, 1.0, fn(
    b,
  ) {
    b.fill_rect(0.0, 0.0, 48.0, 32.0, 0.1, 0.15, 0.2, 1.0)
    b.save()
    b.clip_rect(4.2, 4.0, 26.3, 20.0)
    b.stroke_rect(8.0, 6.0, 22.0, 16.0, 3.0, 0.95, 0.4, 0.2, 0.5)
    b.restore()
  })

  // 2) Nearly horizontal (dy=0.5e-6 over dx=500) must fall back to CG (no snapped horizontal line)
  assert_close("near_horizontal_line_falls_back_to_cg", 520, 24, 1.0, fn(b) {
    b.fill_rect(0.0, 0.0, 520.0, 24.0, 0.05, 0.06, 0.09, 1.0)
    b.draw_line(10.0, 10.0, 510.0, 10.0000005, 1.5, 0.9, 0.7, 0.2, 0.9)
  })

  // 3) Degenerate-hole stroke_rect with huge >1e6 coords falls back cleanly to CG
  assert_close("degenerate_hole_huge_coords_fallback", 40, 24, 1.0, fn(b) {
    b.stroke_rect(1.5e6, 2.0, 4.0, 10.0, 8.0, 0.9, 0.3, 0.2, 0.8)
  })
}

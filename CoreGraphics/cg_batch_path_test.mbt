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

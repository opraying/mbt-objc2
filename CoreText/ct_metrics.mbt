///|
/// Zero-boxing batched CoreText line and framesetter metrics helpers.

///|
/// Single-line typographic metrics returned by `ct_measure_line` /
/// `ct_measure_lines_batch`.
#derive(Eq, Debug)
pub(all) struct CTTextMetrics {
  width : Double
  ascent : Double
  descent : Double
  leading : Double
  trailing_whitespace : Double
}

///|
pub extend CTTextMetrics with Eq::{equal, not_equal}

///|
pub extend CTTextMetrics with @debug.Debug::{to_repr}

///|
pub impl Show for CTTextMetrics with fn output(self, logger) {
  logger.write_string(
    "CTTextMetrics { width: \{self.width}, ascent: \{self.ascent}, descent: \{self.descent}, leading: \{self.leading}, trailing_whitespace: \{self.trailing_whitespace} }",
  )
}

///|
pub extend CTTextMetrics with Show::{output, to_string}

///|
/// Total typographic line height (`ascent + descent + leading`).
pub fn CTTextMetrics::line_height(self : CTTextMetrics) -> Double {
  self.ascent + self.descent + self.leading
}

///|
/// Multi-line frame metrics returned by `ct_measure_frame` /
/// `ct_measure_frames_batch`.
#derive(Eq, Debug)
pub(all) struct CTFrameMetrics {
  width : Double
  height : Double
  ascent : Double
  descent : Double
  leading : Double
  line_count : Int32
  fit_utf16_len : Int32
}

///|
pub extend CTFrameMetrics with Eq::{equal, not_equal}

///|
pub extend CTFrameMetrics with @debug.Debug::{to_repr}

///|
pub impl Show for CTFrameMetrics with fn output(self, logger) {
  logger.write_string(
    "CTFrameMetrics { width: \{self.width}, height: \{self.height}, ascent: \{self.ascent}, descent: \{self.descent}, leading: \{self.leading}, line_count: \{self.line_count}, fit_utf16_len: \{self.fit_utf16_len} }",
  )
}

///|
pub extend CTFrameMetrics with Show::{output, to_string}

///|
#borrow(text, out5)
extern "C" fn objc2_ct_measure_line_single(
  font : CTFont,
  text : String,
  out5 : FixedArray[Double],
) -> Int32 = "objc2_ct_measure_line_single"

///|
#borrow(texts, out)
extern "C" fn objc2_ct_measure_lines_batch(
  font : CTFont,
  texts : FixedArray[String],
  count : Int32,
  out : FixedArray[Double],
) -> Int32 = "objc2_ct_measure_lines_batch"

///|
#borrow(texts, max_widths, out)
extern "C" fn objc2_ct_measure_frames_batch(
  font : CTFont,
  texts : FixedArray[String],
  max_widths : FixedArray[Double],
  count : Int32,
  max_height : Double,
  max_lines : Int32,
  out : FixedArray[Double],
) -> Int32 = "objc2_ct_measure_frames_batch"

///|
#borrow(texts, out)
extern "C" fn objc2_ct_measure_lines_parallel(
  font : CTFont,
  texts : FixedArray[String],
  count : Int32,
  max_threads : Int32,
  out : FixedArray[Double],
) -> Int32 = "objc2_ct_measure_lines_parallel"

///|
#borrow(texts, max_widths, out)
extern "C" fn objc2_ct_measure_frames_parallel(
  font : CTFont,
  texts : FixedArray[String],
  max_widths : FixedArray[Double],
  count : Int32,
  max_height : Double,
  max_lines : Int32,
  max_threads : Int32,
  out : FixedArray[Double],
) -> Int32 = "objc2_ct_measure_frames_parallel"

///|
/// Measure single-line CoreText typographic bounds (`width`, `ascent`,
/// `descent`, `leading`, `trailing_whitespace`) for `text` using `font`
/// without allocating MoonBit intermediate CF dictionaries or lines.
pub fn ct_measure_line(font : CTFont, text : String) -> CTTextMetrics {
  let out : FixedArray[Double] = FixedArray::make(5, 0.0)
  if objc2_ct_measure_line_single(font, text, out) == 1 {
    {
      width: out[0],
      ascent: out[1],
      descent: out[2],
      leading: out[3],
      trailing_whitespace: out[4],
    }
  } else {
    {
      width: 0.0,
      ascent: 0.0,
      descent: 0.0,
      leading: 0.0,
      trailing_whitespace: 0.0,
    }
  }
}

///|
/// Batch-measure single-line CoreText metrics for `texts` directly into caller
/// buffer `out` (`5` `Double`s per entry: `[width, ascent, descent, leading,
/// trailing_whitespace]`), avoiding per-run MoonBit/ObjC allocations.
///
/// Returns the number of measured strings (`min(texts.length(), out.length() / 5)`).
pub fn ct_measure_lines_batch_into(
  font : CTFont,
  texts : FixedArray[String],
  out : FixedArray[Double],
) -> Int32 {
  let max_by_out = out.length() / 5
  let n = if texts.length() < max_by_out { texts.length() } else { max_by_out }
  if n <= 0 {
    return 0
  }
  objc2_ct_measure_lines_batch(font, texts, n, out)
}

///|
/// Batch-measure single-line CoreText metrics for all strings in `texts`,
/// sharing one `CFDictionary` across the entire batch in C.
pub fn ct_measure_lines_batch(
  font : CTFont,
  texts : Array[String],
) -> Array[CTTextMetrics] {
  let n = texts.length()
  if n == 0 {
    return []
  }
  let arr = FixedArray::from_array(texts)
  let out : FixedArray[Double] = FixedArray::make(n * 5, 0.0)
  let measured = objc2_ct_measure_lines_batch(font, arr, n, out)
  let res : Array[CTTextMetrics] = Array(capacity=measured)
  for i in 0..<measured {
    let base = i * 5
    res.push({
      width: out[base],
      ascent: out[base + 1],
      descent: out[base + 2],
      leading: out[base + 3],
      trailing_whitespace: out[base + 4],
    })
  }
  res
}

///|
/// Measure wrapped multi-line `CTFramesetter` metrics for `text` constrained to
/// `max_width` (or unconstrained when `max_width <= 0.0`), optional
/// `max_height`, and optional `max_lines` (`<= 0` means unlimited).
pub fn ct_measure_frame(
  font : CTFont,
  text : String,
  max_width : Double,
  max_height~ : Double = 1.0e7,
  max_lines~ : Int32 = 0,
) -> CTFrameMetrics {
  let texts : FixedArray[String] = [text]
  let widths : FixedArray[Double] = [max_width]
  let out : FixedArray[Double] = FixedArray::make(7, 0.0)
  let n = objc2_ct_measure_frames_batch(
    font, texts, widths, 1, max_height, max_lines, out,
  )
  if n == 1 {
    {
      width: out[0],
      height: out[1],
      ascent: out[2],
      descent: out[3],
      leading: out[4],
      line_count: out[5].to_int(),
      fit_utf16_len: out[6].to_int(),
    }
  } else {
    {
      width: 0.0,
      height: 0.0,
      ascent: 0.0,
      descent: 0.0,
      leading: 0.0,
      line_count: 0,
      fit_utf16_len: 0,
    }
  }
}

///|
/// Batch-measure `CTFramesetter` metrics for `texts` with per-item
/// `max_widths` directly into caller buffer `out` (`7` `Double`s per entry:
/// `[width, height, ascent, descent, leading, line_count, fit_utf16_len]`).
pub fn ct_measure_frames_batch_into(
  font : CTFont,
  texts : FixedArray[String],
  max_widths : FixedArray[Double],
  max_height : Double,
  max_lines : Int32,
  out : FixedArray[Double],
) -> Int32 {
  let mut n = texts.length()
  if max_widths.length() < n {
    n = max_widths.length()
  }
  let max_by_out = out.length() / 7
  if max_by_out < n {
    n = max_by_out
  }
  if n <= 0 {
    return 0
  }
  objc2_ct_measure_frames_batch(
    font, texts, max_widths, n, max_height, max_lines, out,
  )
}

///|
/// Batch-measure wrapped `CTFramesetter` metrics for `texts` with per-item
/// `max_widths`, sharing one `CFDictionary` across the entire batch in C.
pub fn ct_measure_frames_batch(
  font : CTFont,
  texts : Array[String],
  max_widths : Array[Double],
  max_height~ : Double = 1.0e7,
  max_lines~ : Int32 = 0,
) -> Array[CTFrameMetrics] {
  let n = if texts.length() < max_widths.length() {
    texts.length()
  } else {
    max_widths.length()
  }
  if n == 0 {
    return []
  }
  let t_arr = FixedArray::from_array(texts)
  let w_arr = FixedArray::from_array(max_widths)
  let out : FixedArray[Double] = FixedArray::make(n * 7, 0.0)
  let measured = objc2_ct_measure_frames_batch(
    font, t_arr, w_arr, n, max_height, max_lines, out,
  )
  let res : Array[CTFrameMetrics] = Array(capacity=measured)
  for i in 0..<measured {
    let base = i * 7
    res.push({
      width: out[base],
      height: out[base + 1],
      ascent: out[base + 2],
      descent: out[base + 3],
      leading: out[base + 4],
      line_count: out[base + 5].to_int(),
      fit_utf16_len: out[base + 6].to_int(),
    })
  }
  res
}

///|
/// Measure single-line CoreText metrics for `texts` across CPU cores via GCD
/// `dispatch_apply_f` while releasing MoonBit's GIL (`OBJC2_GIL_RELEASE_SCOPE`)
/// for the pure-C CoreText work, writing 5 `Double`s per entry into `out`.
///
/// `max_threads <= 0` automatically selects core count (clamped to `1..8`).
pub fn ct_measure_lines_parallel_into(
  font : CTFont,
  texts : FixedArray[String],
  out : FixedArray[Double],
  max_threads~ : Int32 = 0,
) -> Int32 {
  let max_by_out = out.length() / 5
  let n = if texts.length() < max_by_out { texts.length() } else { max_by_out }
  if n <= 0 {
    return 0
  }
  objc2_ct_measure_lines_parallel(font, texts, n, max_threads, out)
}

///|
/// Measure single-line CoreText metrics for `texts` concurrently across CPU
/// cores using Scoped-GIL release and per-worker `CFDictionary` attributes.
pub fn ct_measure_lines_parallel(
  font : CTFont,
  texts : Array[String],
  max_threads~ : Int32 = 0,
) -> Array[CTTextMetrics] {
  let n = texts.length()
  if n == 0 {
    return []
  }
  let arr = FixedArray::from_array(texts)
  let out : FixedArray[Double] = FixedArray::make(n * 5, 0.0)
  let measured = objc2_ct_measure_lines_parallel(font, arr, n, max_threads, out)
  let res : Array[CTTextMetrics] = Array(capacity=measured)
  for i in 0..<measured {
    let base = i * 5
    res.push({
      width: out[base],
      ascent: out[base + 1],
      descent: out[base + 2],
      leading: out[base + 3],
      trailing_whitespace: out[base + 4],
    })
  }
  res
}

///|
/// Measure wrapped `CTFramesetter` metrics for `texts` across CPU cores via GCD
/// `dispatch_apply_f` while releasing MoonBit's GIL, writing 7 `Double`s per
/// entry into `out`.
pub fn ct_measure_frames_parallel_into(
  font : CTFont,
  texts : FixedArray[String],
  max_widths : FixedArray[Double],
  max_height : Double,
  max_lines : Int32,
  out : FixedArray[Double],
  max_threads~ : Int32 = 0,
) -> Int32 {
  let mut n = texts.length()
  if max_widths.length() < n {
    n = max_widths.length()
  }
  let max_by_out = out.length() / 7
  if max_by_out < n {
    n = max_by_out
  }
  if n <= 0 {
    return 0
  }
  objc2_ct_measure_frames_parallel(
    font, texts, max_widths, n, max_height, max_lines, max_threads, out,
  )
}

///|
/// Measure wrapped `CTFramesetter` metrics for `texts` concurrently across CPU
/// cores using Scoped-GIL release and per-worker `CFDictionary` attributes.
pub fn ct_measure_frames_parallel(
  font : CTFont,
  texts : Array[String],
  max_widths : Array[Double],
  max_height~ : Double = 1.0e7,
  max_lines~ : Int32 = 0,
  max_threads~ : Int32 = 0,
) -> Array[CTFrameMetrics] {
  let n = if texts.length() < max_widths.length() {
    texts.length()
  } else {
    max_widths.length()
  }
  if n == 0 {
    return []
  }
  let t_arr = FixedArray::from_array(texts)
  let w_arr = FixedArray::from_array(max_widths)
  let out : FixedArray[Double] = FixedArray::make(n * 7, 0.0)
  let measured = objc2_ct_measure_frames_parallel(
    font, t_arr, w_arr, n, max_height, max_lines, max_threads, out,
  )
  let res : Array[CTFrameMetrics] = Array(capacity=measured)
  for i in 0..<measured {
    let base = i * 7
    res.push({
      width: out[base],
      height: out[base + 1],
      ascent: out[base + 2],
      descent: out[base + 3],
      leading: out[base + 4],
      line_count: out[base + 5].to_int(),
      fit_utf16_len: out[base + 6].to_int(),
    })
  }
  res
}

///|
#borrow(fonts_u64, texts, max_widths, single_line)
extern "C" fn objc2_ct_measure_mixed_async(
  job_id : Int32,
  fonts_u64 : FixedArray[UInt64],
  texts : FixedArray[String],
  max_widths : FixedArray[Double],
  single_line : FixedArray[Int32],
  count : Int32,
  on_main_done : FuncRef[(Int32, FixedArray[Double]) -> Unit],
) -> Int32 = "objc2_ct_measure_mixed_async"

///|
let ct_mixed_async_jobs : Map[Int32, (FixedArray[Double]) -> Unit] = Map([])

///|
let ct_mixed_async_next_id : Ref[Int32] = { val: 1, }

///|
fn ct_mixed_async_complete(
  job_id : Int32,
  results : FixedArray[Double],
) -> Unit {
  match ct_mixed_async_jobs.get(job_id) {
    Some(cb) => {
      ignore(ct_mixed_async_jobs.remove(job_id))
      cb(results)
    }
    None => ()
  }
}

///|
/// Cancel a pending `ct_measure_mixed_async` job so its completion callback
/// will be discarded when the background GCD worker returns to the main queue.
pub fn ct_measure_mixed_cancel(job_id : Int32) -> Unit {
  if job_id > 0 {
    ignore(ct_mixed_async_jobs.remove(job_id))
  }
}

///|
/// Cancel all pending `ct_measure_mixed_async` callbacks (e.g. during driver/session teardown).
pub fn ct_measure_mixed_cancel_all() -> Unit {
  ct_mixed_async_jobs.clear()
}

///|
/// Measure a mixed batch of single-line (`single_line[i] != 0`) and wrapped
/// (`single_line[i] == 0`) CoreText items asynchronously on
/// `QOS_CLASS_USER_INITIATED` in pure C/ObjC (ZERO MoonBit heap access, ZERO
/// `objc2_gil` contention), delivering `2 * count` doubles (`width, height`)
/// back to `on_done` on the main GCD queue.
///
/// MUST be called on the main thread (asserted in debug builds). Returns a
/// positive `job_id` on success (pass to `ct_measure_mixed_cancel` on teardown),
/// or `0` on failure.
pub fn ct_measure_mixed_async(
  fonts_u64 : FixedArray[UInt64],
  texts : FixedArray[String],
  max_widths : FixedArray[Double],
  single_line : FixedArray[Int32],
  on_done : (FixedArray[Double]) -> Unit,
) -> Int32 {
  let mut n = fonts_u64.length()
  if texts.length() < n {
    n = texts.length()
  }
  if max_widths.length() < n {
    n = max_widths.length()
  }
  if single_line.length() < n {
    n = single_line.length()
  }
  if n <= 0 {
    return 0
  }
  let mut job_id = ct_mixed_async_next_id.val
  if job_id <= 0 {
    job_id = 1
  }
  ct_mixed_async_next_id.val = job_id + 1
  ct_mixed_async_jobs.set(job_id, on_done)
  let ok = objc2_ct_measure_mixed_async(
    job_id,
    fonts_u64,
    texts,
    max_widths,
    single_line,
    n,
    fn(id, res) { ct_mixed_async_complete(id, res) },
  )
  if ok == 0 {
    ignore(ct_mixed_async_jobs.remove(job_id))
    0
  } else {
    job_id
  }
}

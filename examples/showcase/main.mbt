// macOS AppKit window + Metal shader. `examples/hello` stays the headless
// smoke test; this program runs until the window closes.
//
// MoonBit never calls objc_msgSend. Controls and the table are a
// `define_class` NSObject (target / data source / window delegate). The
// right-hand view's layer is a CAMetalLayer. `NSApplication.run` owns the
// event loop; the display timer is armed from the main queue once that
// loop is running, then draws a fullscreen triangle.

///|
fn[T] expect(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => {
      println("missing \{what}")
      abort(what)
    }
  }
}

///|
fn ns(text : String) -> @Foundation.NSString {
  @Foundation.NSString::of(text)
}

///|
fn uptime() -> Double {
  match @Foundation.NSProcessInfo::process_info() {
    Some(info) => info.system_uptime()
    None => 0.0
  }
}

///|
fn parse_int(text : String) -> Int? {
  if text.length() == 0 {
    return None
  }
  let mut n = 0
  for c in text {
    let d = c.to_int() - '0'.to_int()
    if d < 0 || d > 9 {
      return None
    }
    n = n * 10 + d
  }
  Some(n)
}

///|
/// `OBJC2_SHOWCASE_FRAMES`, or 0 to run until the window closes.
fn frame_budget() -> Int {
  match @Foundation.NSProcessInfo::process_info() {
    None => 0
    Some(info) =>
      match info.environment() {
        None => 0
        Some(env) => {
          let raw : @Foundation.NSString? = env.get_str("OBJC2_SHOWCASE_FRAMES")
          match raw {
            None => 0
            Some(s) =>
              match parse_int(s.to_str()) {
                Some(n) => n
                None => 0
              }
          }
        }
      }
  }
}

///|
fn speed_text(speed : Double) -> String {
  let tenths = (speed * 10.0 + 0.5).to_int()
  let whole = tenths / 10
  let frac = tenths % 10
  "\{whole}.\{frac}"
}

///|
fn f32_bytes(xs : Array[Float]) -> Bytes {
  let buf = FixedArray::make(xs.length() * 4, b'\x00')
  for i, x in xs {
    let u = x.reinterpret_as_uint()
    for k in 0..<4 {
      buf[i * 4 + k] = ((u >> (8 * k)) & 0xFF).to_byte()
    }
  }
  Bytes::from_array(buf)
}

///|
fn shader_source() -> String {
  let src =
    #|#include <metal_stdlib>
  #|using namespace metal;
  #|
  #|struct Uniforms {
  #|    float time;
  #|    float speed;
  #|    float mode;
  #|    float aspect;
  #|};
  #|
  #|struct Varyings {
  #|    float4 position [[position]];
  #|    float2 uv;
  #|};
  #|
  #|vertex Varyings fullscreen_vs(uint vid [[vertex_id]]) {
  #|    float2 p = float2(-1.0, -1.0);
  #|    if (vid == 1u) p = float2(3.0, -1.0);
  #|    if (vid == 2u) p = float2(-1.0, 3.0);
  #|    Varyings o;
  #|    o.position = float4(p, 0.0, 1.0);
  #|    o.uv = p * 0.5 + 0.5;
  #|    return o;
  #|}
  #|
  #|static float2 centered(float2 uv, float aspect) {
  #|    return float2((uv.x - 0.5) * aspect, uv.y - 0.5);
  #|}
  #|
  #|fragment float4 fs_plasma(Varyings in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
  #|    float2 p = centered(in.uv, u.aspect);
  #|    float t = u.time * u.speed;
  #|    float v = sin(p.x * 10.0 + t) + sin(p.y * 8.0 - t * 1.3) + sin((p.x + p.y) * 6.0 + t * 0.7);
  #|    float n = v * 0.25 + 0.5;
  #|    float3 col = 0.55 + 0.45 * cos(6.28318 * (n + float3(0.00, 0.33, 0.67)) + t * 0.15);
  #|    return float4(col, 1.0);
  #|}
  #|
  #|fragment float4 fs_waves(Varyings in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
  #|    float2 p = centered(in.uv, u.aspect);
  #|    float t = u.time * u.speed;
  #|    float y = p.y + 0.06 * sin(p.x * 14.0 + t * 2.0);
  #|    float band = abs(fract(y * 6.0 - t * 0.35) - 0.5);
  #|    float glow = smoothstep(0.25, 0.02, band);
  #|    float3 col = mix(float3(0.02, 0.05, 0.10), float3(0.35, 0.85, 1.0), glow);
  #|    return float4(col, 1.0);
  #|}
  #|
  #|fragment float4 fs_rings(Varyings in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
  #|    float2 p = centered(in.uv, u.aspect);
  #|    float t = u.time * u.speed;
  #|    float r = length(p);
  #|    float a = atan2(p.y, p.x);
  #|    float v = 0.5 + 0.5 * sin(22.0 * r - t * 3.0 + 4.0 * a);
  #|    float3 col = float3(0.45 + 0.40 * v, 0.15 + 0.35 * sin(a + t), 0.75 - 0.25 * v);
  #|    return float4(col, 1.0);
  #|}
  #|
  #|fragment float4 fs_sweep(Varyings in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
  #|    float t = u.time * u.speed;
  #|    float sweep = fract(in.uv.x + t * 0.08);
  #|    float3 col = mix(float3(0.95, 0.35, 0.22), float3(0.12, 0.28, 0.95), sweep);
  #|    col += 0.06 * sin(in.uv.y * 48.0 + t * 2.0);
  #|    return float4(col, 1.0);
  #|}
  #|
  #|fragment float4 fs_grid(Varyings in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
  #|    float2 p = float2(in.uv.x * u.aspect, in.uv.y);
  #|    float t = u.time * u.speed;
  #|    float2 g = abs(fract(p * float2(8.0, 6.0) + float2(t * 0.08, 0.0)) - 0.5);
  #|    float d = min(g.x, g.y);
  #|    float line = smoothstep(0.08, 0.015, d);
  #|    float3 col = mix(float3(0.04, 0.05, 0.07), float3(0.96, 0.78, 0.32), line);
  #|    return float4(col, 1.0);
  #|}
  src
}

///|
struct Gpu {
  device_name : String
  queue : @Metal.MTLCommandQueue
  pipelines : Array[@Metal.MTLRenderPipelineState]
  layer : @QuartzCore.CAMetalLayer
}

///|
fn compile_library(
  device : @Metal.MTLDevice,
  source : String,
) -> @Metal.MTLLibrary raise @Objc2Runtime.CocoaError {
  expect(
    device.new_library_with_source_options_error(ns(source), None),
    "newLibraryWithSource",
  )
}

///|
fn make_pipeline(
  device : @Metal.MTLDevice,
  lib : @Metal.MTLLibrary,
  fragment : String,
) -> @Metal.MTLRenderPipelineState raise @Objc2Runtime.CocoaError {
  let vs = expect(lib.new_function_with_name(ns("fullscreen_vs")), "fullscreen_vs")
  let fs = expect(lib.new_function_with_name(ns(fragment)), fragment)
  let desc = expect(@Metal.MTLRenderPipelineDescriptor::new(), "pipeline descriptor")
  desc.set_vertex_function(Some(vs))
  desc.set_fragment_function(Some(fs))
  let attachments = expect(desc.color_attachments(), "color attachments")
  let attachment = expect(
    attachments.object_at_indexed_subscript(0UL),
    "color attachment 0",
  )
  attachment.set_pixel_format(@Metal.MTL_PIXEL_FORMAT_BGRA8_UNORM)
  expect(
    device.new_render_pipeline_state_with_descriptor_error(desc),
    fragment,
  )
}

///|
fn make_gpu() -> Gpu {
  let device = match @Metal.mtl_system_default_device() {
    Some(obj) => @Metal.MTLDevice::from_object(obj)
    None => abort("this Mac has no Metal device")
  }
  let device_name = match device.name() {
    Some(name) => name.to_str()
    None => "Metal"
  }
  let queue = expect(device.new_command_queue(), "MTLCommandQueue")
  let lib = try compile_library(device, shader_source()) catch {
    err => {
      println("Metal compile failed: \{err.message()}")
      abort("newLibraryWithSource")
    }
  }
  let names = ["fs_plasma", "fs_waves", "fs_rings", "fs_sweep", "fs_grid"]
  let pipelines = []
  for name in names {
    let pipe = try make_pipeline(device, lib, name) catch {
      err => {
        println("pipeline \{name}: \{err.message()}")
        abort("newRenderPipelineState")
      }
    }
    pipelines.push(pipe)
  }
  let layer = expect(@QuartzCore.CAMetalLayer::new(), "CAMetalLayer")
  layer.set_device(Some(device))
  layer.set_pixel_format(@Metal.MTL_PIXEL_FORMAT_BGRA8_UNORM)
  layer.set_framebuffer_only(true)
  layer.set_display_sync_enabled(true)
  layer.set_allows_next_drawable_timeout(true)
  layer.set_maximum_drawable_count(3UL)
  match @AppKit.NSColor::black_color() {
    Some(color) =>
      layer.as_calayer().set_background_color(Some(color.cg_color()))
    None => ()
  }
  { device_name, queue, pipelines, layer }
}

///|
struct Demo {
  names : Array[String]
  mode : Ref[Int]
  speed : Ref[Double]
  animate : Ref[Bool]
  time : Ref[Double]
  last : Ref[Double]
  frames : Ref[Int]
  fps_stamp : Ref[Double]
  fps : Ref[Double]
  ticks : Ref[Int]
  drew : Ref[Bool]
  budget : Int
  timer : Ref[@Foundation.NSTimer?]
  status : @AppKit.NSTextField
  table : @AppKit.NSTableView
  window : @AppKit.NSWindow
  metal_view : @AppKit.NSView
  gpu : Gpu
}

///|
fn refresh_status(demo : Demo) -> Unit {
  let mode = demo.mode.val
  let name = if mode >= 0 && mode < demo.names.length() {
    demo.names[mode]
  } else {
    "shader"
  }
  let anim = if demo.animate.val { "animating" } else { "paused" }
  let fps = demo.fps.val.to_int()
  demo.status.as_nscontrol().set_string_value(
    ns(
      "\{name}  ·  \{speed_text(demo.speed.val)}×  ·  \{anim}  ·  \{fps} fps",
    ),
  )
}

///|
fn stop_app() -> Unit {
  match @AppKit.ns_app() {
    None => ()
    Some(app) => {
      app.stop(None)
      // `stop:` returns from `run` only after another event is dequeued.
      match @AppKit.NSEvent::other_event_with_type_location_modifier_flags_timestamp_window_number_context_subtype_data1_data2(
        @AppKit.NSEventTypeApplicationDefined,
        @CoreGraphics.CGPoint::new(0.0, 0.0),
        @Objc2Runtime.Bitflags::new(0L),
        0.0,
        0L,
        None,
        0,
        0L,
        0L,
      ) {
        Some(event) => app.post_event_at_start(event, true)
        None => ()
      }
    }
  }
}

///|
fn draw(demo : Demo) -> Unit {
  demo.ticks.val = demo.ticks.val + 1
  if demo.budget > 0 && demo.ticks.val >= demo.budget {
    stop_app()
    return
  }
  if !demo.window.is_visible() {
    return
  }
  let now = uptime()
  let dt = now - demo.last.val
  demo.last.val = now
  if demo.animate.val && dt > 0.0 && dt < 0.5 {
    demo.time.val = demo.time.val + dt
  }
  demo.frames.val = demo.frames.val + 1
  if now - demo.fps_stamp.val >= 0.5 {
    let span = now - demo.fps_stamp.val
    if span > 0.0 {
      demo.fps.val = demo.frames.val.to_double() / span
    }
    demo.frames.val = 0
    demo.fps_stamp.val = now
    refresh_status(demo)
  }
  let bounds = demo.metal_view.bounds()
  let scale = {
    let s = demo.window.backing_scale_factor()
    if s > 0.0 { s } else { 1.0 }
  }
  let px_w = bounds.size.width * scale
  let px_h = bounds.size.height * scale
  if px_w < 1.0 || px_h < 1.0 {
    return
  }
  demo.gpu.layer.as_calayer().set_contents_scale(scale)
  demo.gpu.layer.set_drawable_size(@CoreGraphics.CGSize::new(px_w, px_h))
  let drawable = match demo.gpu.layer.next_drawable() {
    Some(d) => d
    None => return
  }
  let texture = match drawable.texture() {
    Some(t) => t
    None => return
  }
  let pass = match @Metal.MTLRenderPassDescriptor::render_pass_descriptor() {
    Some(p) => p
    None => return
  }
  let colors = match pass.color_attachments() {
    Some(c) => c
    None => return
  }
  let color = match colors.object_at_indexed_subscript(0UL) {
    Some(c) => c
    None => return
  }
  let attachment = color.as_mtlrenderpassattachmentdescriptor()
  attachment.set_texture(Some(texture))
  attachment.set_load_action(@Metal.MTLLoadActionClear)
  attachment.set_store_action(@Metal.MTLStoreActionStore)
  color.set_clear_color((0.04, 0.05, 0.08, 1.0))
  let cmd = match demo.gpu.queue.command_buffer() {
    Some(c) => c
    None => return
  }
  let enc = match cmd.render_command_encoder_with_descriptor(pass) {
    Some(e) => e
    None => return
  }
  let idx = demo.mode.val
  let pipe = if idx >= 0 && idx < demo.gpu.pipelines.length() {
    demo.gpu.pipelines[idx]
  } else {
    demo.gpu.pipelines[0]
  }
  enc.set_render_pipeline_state(pipe)
  let aspect = if bounds.size.height > 0.0 {
    bounds.size.width / bounds.size.height
  } else {
    1.0
  }
  let uniforms = f32_bytes([
    Float::from_double(demo.time.val * demo.speed.val),
    Float::from_double(demo.speed.val),
    Float::from_double(demo.mode.val.to_double()),
    Float::from_double(aspect),
  ])
  enc.set_fragment_bytes_length_at_index(uniforms, 16UL, 0UL)
  enc.draw_primitives_vertex_start_vertex_count(
    @Metal.MTLPrimitiveTypeTriangle,
    0UL,
    3UL,
  )
  enc.as_mtlcommandencoder().end_encoding()
  cmd.present_drawable(drawable.as_mtldrawable())
  cmd.commit()
  if !demo.drew.val {
    demo.drew.val = true
    println(
      "metal drawable \{px_w.to_int()}x\{px_h.to_int()} on \{demo.gpu.device_name}",
    )
  }
}

///|
fn configure_cell(field : @AppKit.NSTextField, text : String) -> Unit {
  field.set_editable(false)
  field.set_selectable(false)
  field.set_bordered(false)
  field.set_bezeled(false)
  field.set_draws_background(false)
  field.as_nscontrol().set_string_value(ns(text))
  field.as_nscontrol().set_alignment(@AppKit.NS_TEXT_ALIGNMENT_LEFT)
  match @AppKit.NSFont::system_font_of_size(13.0) {
    Some(font) => field.as_nscontrol().set_font(Some(font))
    None => ()
  }
  match @AppKit.NSColor::label_color() {
    Some(color) => field.set_text_color(Some(color))
    None => ()
  }
}

///|
fn cell_view(
  me : @Objc2Runtime.Object,
  table_obj : @Objc2Runtime.Object?,
  column_obj : @Objc2Runtime.Object?,
  row : Int64,
  names : Array[String],
) -> @Objc2Runtime.Object? {
  if row < 0L || row >= names.length().to_int64() {
    return None
  }
  let table = match table_obj {
    Some(obj) => @AppKit.NSTableView::from_object(obj)
    None => return None
  }
  let ident = match column_obj {
    Some(obj) =>
      match @AppKit.NSTableColumn::from_object(obj).identifier() {
        Some(s) => s
        None => ns("shader")
      }
    None => ns("shader")
  }
  let text = names[row.to_int()]
  let field = match table.make_view_with_identifier_owner(
    ident,
    Some(@Foundation.NSObject::from_object(me)),
  ) {
    Some(view) => @AppKit.NSTextField::from_object(view.as_object())
    None => {
      let created = expect(@AppKit.NSTextField::label(text), "cell")
      created.as_nsview().as_nsuserinterfaceitemidentification().set_identifier(
        Some(ident),
      )
      created
    }
  }
  configure_cell(field, text)
  Some(field.as_object())
}

///|
fn on_selection(demo : Demo) -> Unit {
  let row = demo.table.selected_row()
  if row >= 0L && row < demo.names.length().to_int64() {
    demo.mode.val = row.to_int()
    refresh_status(demo)
  }
}

///|
fn on_speed(demo : Demo, sender : @Objc2Runtime.Object?) -> Unit {
  match sender {
    Some(obj) => {
      let value = @AppKit.NSControl::from_object(obj).double_value()
      if value > 0.0 {
        demo.speed.val = value
        refresh_status(demo)
      }
    }
    None => ()
  }
}

///|
fn on_animate(demo : Demo, sender : @Objc2Runtime.Object?) -> Unit {
  match sender {
    Some(obj) => {
      demo.animate.val = @AppKit.NSButton::from_object(obj).state() == 1L
      refresh_status(demo)
    }
    None => ()
  }
}

///|
fn must_methods(r : Result[@Objc2Runtime.Methods, String]) -> @Objc2Runtime.Methods {
  match r {
    Ok(methods) => methods
    Err(why) => abort(why)
  }
}

///|
fn add_protocol(cls : @Objc2Runtime.Class, name : Bytes) -> Unit {
  match @Objc2Runtime.protocol_get(name) {
    Some(proto) => ignore(@Objc2Runtime.class_add_protocol(cls, proto))
    None => ()
  }
}

///|
fn controller_methods(demo : Demo) -> @Objc2Runtime.Methods {
  let names = demo.names
  let data = expect(
    @Objc2Runtime.protocol_get(b"NSTableViewDataSource"),
    "NSTableViewDataSource",
  )
  let table = expect(
    @Objc2Runtime.protocol_get(b"NSTableViewDelegate"),
    "NSTableViewDelegate",
  )
  let window = expect(
    @Objc2Runtime.protocol_get(b"NSWindowDelegate"),
    "NSWindowDelegate",
  )
  let app = expect(
    @Objc2Runtime.protocol_get(b"NSApplicationDelegate"),
    "NSApplicationDelegate",
  )
  let methods = @Objc2Runtime.Methods::new()
    .add_void_id("tick:", fn(_me, _sender) { draw(demo) })
    .add_void_id("resetTime:", fn(_me, _sender) {
      demo.time.val = 0.0
      refresh_status(demo)
    })
    .add_void_id("speedChanged:", fn(_me, sender) { on_speed(demo, sender) })
    .add_void_id("animateChanged:", fn(_me, sender) { on_animate(demo, sender) })
  must_methods(
    must_methods(
      must_methods(
        must_methods(
          must_methods(methods.add_protocol_i64_id(
            data,
            "numberOfRowsInTableView:",
            fn(_me, _table) { names.length().to_int64() },
          )).add_protocol_id_id_id_i64(
            table,
            "tableView:viewForTableColumn:row:",
            fn(me, table_view, column, row) {
              cell_view(me, table_view, column, row, names)
            },
          ),
        ).add_protocol_void_id(table, "tableViewSelectionDidChange:", fn(_me, _note) {
          on_selection(demo)
        }),
      ).add_protocol_void_id(window, "windowWillClose:", fn(_me, _note) {
        stop_app()
      }),
    ).add_protocol_void_id(app, "applicationDidFinishLaunching:", fn(_me, _note) {
      match @AppKit.ns_app() {
        Some(running) => running.activate_ignoring_other_apps(true)
        None => ()
      }
    }),
  )
}

///|
fn controller_class(methods : @Objc2Runtime.Methods) -> @Objc2Runtime.Class {
  let name = b"Obc2ShowcaseController"
  match @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(name)) {
    Some(existing) => existing
    None => {
      let sup = expect(
        @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSObject")),
        "NSObject",
      )
      let cls = expect(@Objc2Runtime.define_class(name, sup), "define_class")
      if !methods.install(cls) {
        abort("define_class methods")
      }
      add_protocol(cls, b"NSTableViewDataSource")
      add_protocol(cls, b"NSTableViewDelegate")
      add_protocol(cls, b"NSWindowDelegate")
      add_protocol(cls, b"NSApplicationDelegate")
      @Objc2Runtime.register_class_pair(cls)
      cls
    }
  }
}

///|
fn make_controller(demo : Demo) -> @Foundation.NSObject {
  let methods = controller_methods(demo)
  let cls = controller_class(methods)
  @Foundation.NSObject::from_object(
    expect(@Objc2Runtime.class_new(cls, methods.host()), "class_new"),
  )
}

///|
fn install_menu(app : @AppKit.NSApplication) -> @AppKit.NSMenu {
  let bar = expect(@AppKit.NSMenu::new(), "menu bar")
  let app_item = expect(@AppKit.NSMenuItem::new(), "app menu item")
  bar.add_item(app_item)
  let menu = expect(@AppKit.NSMenu::new(), "app menu")
  let quit = expect(
    expect(@AppKit.NSMenuItem::alloc(), "quit item").init_with_title_action_key_equivalent(
      ns("Quit objc2"),
      Some(@Objc2Runtime.sel_register(b"terminate:")),
      ns("q"),
    ),
    "quit item init",
  )
  menu.add_item(quit)
  app_item.set_submenu(Some(menu))
  app.set_main_menu(Some(bar))
  bar
}

///|
const PIN_TOP : UInt64 = 10UL

///|
const PIN_BOTTOM : UInt64 = 34UL

///|
const STRETCH : UInt64 = 18UL

///|
const STRETCH_HEIGHT : UInt64 = 16UL

///|
fn place(view : @AppKit.NSView, frame : @CoreGraphics.CGRect, mask : UInt64) -> Unit {
  view.set_translates_autoresizing_mask_into_constraints(true)
  view.set_frame(frame)
  view.set_autoresizing_mask(
    @Objc2Runtime.Bitflags::new(mask.reinterpret_as_int64()),
  )
}

///|
fn place_label(
  text : String,
  frame : @CoreGraphics.CGRect,
  mask : UInt64,
) -> @AppKit.NSTextField {
  let field = expect(@AppKit.NSTextField::label(text), text)
  place(field.as_nsview(), frame, mask)
  field
}

///|
struct Chrome {
  demo : Demo
  slider : @AppKit.NSSlider
  animate : @AppKit.NSButton
  reset : @AppKit.NSButton
}

///|
fn open_window(gpu : Gpu, budget : Int) -> Chrome {
  let names = ["Plasma", "Waves", "Rings", "Sweep", "Grid"]
  let root_w = 980.0
  let root_h = 640.0
  let side_w = 300.0
  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable() |
    @AppKit.NSWindowStyleMask::miniaturizable() |
    @AppKit.NSWindowStyleMask::resizable()
  let win = expect(
    @AppKit.NSWindow::buffered_rect(
      @CoreGraphics.CGRect::new(0.0, 0.0, root_w, root_h),
      style,
    ),
    "NSWindow",
  )
  win.set_title(ns("objc2 — AppKit + Metal"))
  win.set_content_min_size(@CoreGraphics.CGSize::new(760.0, 480.0))
  let content = expect(win.content_view(), "contentView")
  let height = content.bounds().size.height
  let width = content.bounds().size.width
  let pad = 16.0
  let inner_x = pad
  let inner_w = side_w - pad * 2.0
  let title_h = 26.0
  let title_y = height - pad - title_h
  let device_h = 18.0
  let device_y = title_y - 4.0 - device_h
  let section_h = 16.0
  let section_y = device_y - 12.0 - section_h
  let speed_h = 16.0
  let speed_y = 16.0 + 22.0 + 8.0 + 30.0 + 8.0 + 22.0 + 8.0 + 24.0 + 4.0
  let slider_y = 16.0 + 22.0 + 8.0 + 30.0 + 8.0 + 22.0 + 8.0
  let check_y = 16.0 + 22.0 + 8.0 + 30.0 + 8.0
  let reset_y = 16.0 + 22.0 + 8.0
  let status_y = 16.0
  let table_bottom = speed_y + speed_h + 12.0
  let table_top = section_y - 8.0
  let table_h = table_top - table_bottom
  let rect = fn(x, y, w, h) { @CoreGraphics.CGRect::new(x, y, w, h) }
  let sidebar = expect(
    @AppKit.NSView::with_frame(rect(0.0, 0.0, side_w, height)),
    "sidebar",
  )
  place(sidebar, rect(0.0, 0.0, side_w, height), STRETCH_HEIGHT)
  let title = place_label("objc2", rect(inner_x, title_y, inner_w, title_h), PIN_TOP)
  match @AppKit.NSFont::system_font_of_size_weight(18.0, 0.4) {
    Some(font) => title.as_nscontrol().set_font(Some(font))
    None => ()
  }
  let device_label = place_label(
    gpu.device_name,
    rect(inner_x, device_y, inner_w, device_h),
    PIN_TOP,
  )
  match @AppKit.NSFont::system_font_of_size(12.0) {
    Some(font) => device_label.as_nscontrol().set_font(Some(font))
    None => ()
  }
  match @AppKit.NSColor::secondary_label_color() {
    Some(color) => device_label.set_text_color(Some(color))
    None => ()
  }
  let section = place_label(
    "Shaders",
    rect(inner_x, section_y, inner_w, section_h),
    PIN_TOP,
  )
  match @AppKit.NSFont::system_font_of_size_weight(12.0, 0.3) {
    Some(font) => section.as_nscontrol().set_font(Some(font))
    None => ()
  }
  let scroll = expect(
    expect(@AppKit.NSScrollView::alloc(), "scroll").init_with_frame(
      rect(inner_x, table_bottom, inner_w, table_h),
    ),
    "scroll init",
  )
  scroll.set_has_vertical_scroller(true)
  scroll.set_has_horizontal_scroller(false)
  scroll.set_autohides_scrollers(true)
  scroll.set_border_type(0UL)
  scroll.set_draws_background(false)
  place(scroll.as_nsview(), rect(inner_x, table_bottom, inner_w, table_h), STRETCH)
  let table = expect(
    expect(@AppKit.NSTableView::alloc(), "table").init_with_frame(
      rect(0.0, 0.0, inner_w, table_h),
    ),
    "table init",
  )
  let column = expect(
    expect(@AppKit.NSTableColumn::alloc(), "column").init_with_identifier(
      ns("shader"),
    ),
    "column init",
  )
  column.set_title(ns("Shader"))
  column.set_width(inner_w)
  column.set_resizing_mask(@AppKit.NSTableColumnResizingOptions::autoresizing_mask())
  table.add_table_column(column)
  table.set_header_view(None)
  table.set_column_autoresizing_style(
    @AppKit.NSTableViewLastColumnOnlyAutoresizingStyle,
  )
  table.set_style(@AppKit.NSTableViewStyleSourceList)
  table.set_row_height(28.0)
  table.set_allows_empty_selection(false)
  table.set_allows_multiple_selection(false)
  table.set_allows_type_select(true)
  table.set_uses_alternating_row_background_colors(false)
  scroll.set_document_view(Some(table.as_nsview()))
  table.size_last_column_to_fit()
  let speed_label = place_label(
    "Speed",
    rect(inner_x, speed_y, inner_w, speed_h),
    PIN_BOTTOM,
  )
  match @AppKit.NSFont::system_font_of_size(12.0) {
    Some(font) => speed_label.as_nscontrol().set_font(Some(font))
    None => ()
  }
  let slider = expect(
    @AppKit.NSSlider::slider_with_value_min_value_max_value_target_action(
      1.0,
      0.2,
      3.0,
      None,
      Some(@Objc2Runtime.sel_register(b"speedChanged:")),
    ),
    "slider",
  )
  slider.as_nscontrol().set_continuous(true)
  place(slider.as_nsview(), rect(inner_x, slider_y, inner_w, 24.0), PIN_BOTTOM)
  let animate = expect(
    @AppKit.NSButton::checkbox_with_title_target_action(
      ns("Animate"),
      None,
      Some(@Objc2Runtime.sel_register(b"animateChanged:")),
    ),
    "animate",
  )
  animate.set_state(1L)
  place(animate.as_nsview(), rect(inner_x, check_y, inner_w, 22.0), PIN_BOTTOM)
  let reset = expect(
    @AppKit.NSButton::button_with_title_target_action(
      ns("Reset time"),
      None,
      Some(@Objc2Runtime.sel_register(b"resetTime:")),
    ),
    "reset",
  )
  reset.set_bezel_style(@AppKit.NSBezelStyleRounded)
  place(reset.as_nsview(), rect(inner_x, reset_y, inner_w, 30.0), PIN_BOTTOM)
  let status = place_label(
    "starting",
    rect(inner_x, status_y, inner_w, 22.0),
    PIN_BOTTOM,
  )
  match @AppKit.NSFont::system_font_of_size(12.0) {
    Some(font) => status.as_nscontrol().set_font(Some(font))
    None => ()
  }
  match @AppKit.NSColor::secondary_label_color() {
    Some(color) => status.set_text_color(Some(color))
    None => ()
  }
  sidebar.add_subview(title.as_nsview())
  sidebar.add_subview(device_label.as_nsview())
  sidebar.add_subview(section.as_nsview())
  sidebar.add_subview(scroll.as_nsview())
  sidebar.add_subview(speed_label.as_nsview())
  sidebar.add_subview(slider.as_nsview())
  sidebar.add_subview(animate.as_nsview())
  sidebar.add_subview(reset.as_nsview())
  sidebar.add_subview(status.as_nsview())
  let metal = expect(
    @AppKit.NSView::with_frame(rect(side_w, 0.0, width - side_w, height)),
    "metal view",
  )
  place(metal, rect(side_w, 0.0, width - side_w, height), STRETCH)
  metal.set_layer(Some(gpu.layer.as_calayer()))
  metal.set_wants_layer(true)
  metal.set_layer_contents_redraw_policy(@AppKit.NSViewLayerContentsRedrawNever)
  let rule = expect(
    @AppKit.NSView::with_frame(rect(side_w - 1.0, 0.0, 1.0, height)),
    "separator",
  )
  place(rule, rect(side_w - 1.0, 0.0, 1.0, height), STRETCH_HEIGHT)
  rule.set_wants_layer(true)
  match (rule.layer(), @AppKit.NSColor::separator_color()) {
    (Some(layer), Some(color)) =>
      layer.set_background_color(Some(color.cg_color()))
    _ => ()
  }
  content.add_subview(sidebar)
  content.add_subview(rule)
  content.add_subview(metal)
  let now = uptime()
  let demo = {
    names,
    mode: Ref(0),
    speed: Ref(1.0),
    animate: Ref(true),
    time: Ref(0.0),
    last: Ref(now),
    frames: Ref(0),
    fps_stamp: Ref(now),
    fps: Ref(0.0),
    ticks: Ref(0),
    drew: Ref(false),
    budget,
    timer: Ref(None),
    status,
    table,
    window: win,
    metal_view: metal,
    gpu,
  }
  win.center()
  { demo, slider, animate, reset }
}

///|
fn wire(chrome : Chrome, controller : @Foundation.NSObject) -> Unit {
  let obj = controller.as_object()
  chrome.demo.table.set_data_source(
    Some(@AppKit.NSTableViewDataSource::from_object(obj)),
  )
  chrome.demo.table.set_delegate(
    Some(@AppKit.NSTableViewDelegate::from_object(obj)),
  )
  chrome.demo.window.set_delegate(
    Some(@AppKit.NSWindowDelegate::from_object(obj)),
  )
  match @AppKit.ns_app() {
    Some(app) =>
      app.set_delegate(Some(@AppKit.NSApplicationDelegate::from_object(obj)))
    None => ()
  }
  let target = Some(controller)
  chrome.slider.as_nscontrol().set_target(target)
  chrome.animate.as_nscontrol().set_target(target)
  chrome.reset.as_nscontrol().set_target(target)
  chrome.demo.table.reload_data()
  chrome.demo.table.select_row_by_extending_selection(0L, false)
  chrome.demo.window.set_initial_first_responder(
    Some(chrome.demo.table.as_nsview()),
  )
  refresh_status(chrome.demo)
}

///|
fn wake_app() -> Unit {
  match @AppKit.ns_app() {
    None => ()
    Some(app) =>
      match @AppKit.NSEvent::other_event_with_type_location_modifier_flags_timestamp_window_number_context_subtype_data1_data2(
        @AppKit.NSEventTypeApplicationDefined,
        @CoreGraphics.CGPoint::new(0.0, 0.0),
        @Objc2Runtime.Bitflags::new(0L),
        0.0,
        0L,
        None,
        0,
        0L,
        0L,
      ) {
        Some(event) => app.post_event_at_start(event, true)
        None => ()
      }
  }
}

///|
fn schedule_tick(controller : @Objc2Runtime.Object) -> @Foundation.NSTimer {
  let timer = expect(
    @Foundation.NSTimer::scheduled_timer_with_time_interval_target_selector_user_info_repeats(
      1.0 / 60.0,
      @Foundation.NSObject::from_object(controller),
      @Objc2Runtime.sel_register(b"tick:"),
      None,
      true,
    ),
    "NSTimer",
  )
  match (
    @Foundation.NSRunLoop::main_run_loop(),
    @Foundation.NSRunLoop::common_modes(),
  ) {
    (Some(rl), Some(mode)) => rl.add_timer_for_mode(timer, mode)
    _ => abort("NSRunLoop common modes")
  }
  // The in-flight `nextEvent` wait started before this timer existed.
  wake_app()
  timer
}

///|
fn main {
  let budget = frame_budget()
  let app = expect(@AppKit.ns_app(), "NSApp")
  ignore(
    app.set_activation_policy(@AppKit.NSApplicationActivationPolicy::regular()),
  )
  let _menu = install_menu(app)
  let gpu = make_gpu()
  let chrome = open_window(gpu, budget)
  let controller = make_controller(chrome.demo)
  wire(chrome, controller)
  chrome.demo.window.make_key_and_order_front(None)
  ignore(
    chrome.demo.window.make_first_responder(
      Some(chrome.demo.table.as_nsresponder()),
    ),
  )
  let now = uptime()
  chrome.demo.last.val = now
  chrome.demo.fps_stamp.val = now
  println("objc2 showcase — \{chrome.demo.gpu.device_name}")
  if chrome.demo.budget > 0 {
    println("auto-exit after \{chrome.demo.budget} frames")
  } else {
    println("close the window to quit")
  }
  // `dispatch_async` onto the main queue runs only after `run` is spinning,
  // which is when an NSTimer is actually serviced.
  @Dispatch.DispatchQueue::async_main(fn() {
    chrome.demo.timer.val = Some(schedule_tick(controller.as_object()))
  })
  app.run()
  match chrome.demo.timer.val {
    Some(timer) => timer.invalidate()
    None => ()
  }
  println("objc2 showcase: closed")
}
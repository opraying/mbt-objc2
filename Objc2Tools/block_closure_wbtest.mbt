///|
/// Typed closure forms for Block parameters (\`emit_block.mbt\`).
fn blk_ty(spelling : String, encode : String) -> TypeIr {
  { spelling, encode, nullability: None }
}

///|
fn blk_arg(name : String, spelling : String, encode : String) -> ArgIr {
  { name, ty: blk_ty(spelling, encode) }
}

///|
fn blk_ir() -> HeaderIr {
  let unit = blk_ty("void", "v")
  {
    classes: [
      { name: "NSObject", super_name: None, framework: "", methods: [] },
      { name: "NSString", super_name: Some("NSObject"), framework: "", methods: [] },
      {
        name: "NSTimer",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            class_method: true,
            selector: "scheduledTimerWithTimeInterval:repeats:block:",
            return_ty: blk_ty("NSTimer *", "@"),
            args: [
              blk_arg("interval", "NSTimeInterval", "d"),
              blk_arg("repeats", "BOOL", "B"),
              blk_arg(
                "block",
                "void (^)(NSTimer * _Nonnull)",
                "@?\tv\t@\tNSTimer * _Nonnull",
              ),
            ],
          },
        ],
      },
      {
        name: "Workspace",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "openURL:completionHandler:",
            return_ty: unit,
            args: [
              blk_arg("url", "NSString *", "@"),
              blk_arg(
                "completionHandler",
                "void (^)(NSString * _Nullable, NSError * _Nullable)",
                "@?\tv\t@\tNSString * _Nullable\t@\tNSError * _Nullable",
              ),
            ],
          },
          {
            class_method: false,
            selector: "requestWithOptions:completionHandler:",
            return_ty: unit,
            args: [
              blk_arg("options", "long", "q"),
              blk_arg(
                "completionHandler",
                "void (^)(BOOL, NSError * _Nullable)",
                "@?\tv\tB\tBOOL\t@\tNSError * _Nullable",
              ),
            ],
          },
          {
            class_method: false,
            selector: "enumerateUsingBlock:",
            return_ty: unit,
            args: [
              blk_arg(
                "block",
                "void (^)(id, NSUInteger, BOOL *)",
                "@?\tv\t@\tid _Nonnull\tQ\tNSUInteger\t^B\tBOOL * _Nonnull",
              ),
            ],
          },
          {
            class_method: false,
            selector: "sortUsingComparator:",
            return_ty: unit,
            args: [
              blk_arg(
                "cmptr",
                "NSComparator",
                "@?\tq\t@\tid _Nonnull\t@\tid _Nonnull\tNSComparisonResult",
              ),
            ],
          },
          {
            class_method: false,
            selector: "onQueue:completionHandler:",
            return_ty: unit,
            args: [
              blk_arg("queue", "dispatch_queue_t", "@"),
              blk_arg("completionHandler", "void (^)(void)", "@?\tv"),
            ],
          },
          {
            class_method: true,
            selector: "animateWithDuration:animations:completion:",
            return_ty: unit,
            args: [
              blk_arg("duration", "NSTimeInterval", "d"),
              blk_arg("animations", "void (^)(void)", "@?\tv"),
              blk_arg("completion", "void (^)(BOOL)", "@?\tv\tB\tBOOL"),
            ],
          },
          {
            class_method: false,
            selector: "mapUsingBlock:",
            return_ty: unit,
            args: [
              blk_arg(
                "block",
                "NSTimer * _Nonnull (^)(id _Nonnull)",
                "@?\t@\t@\tid _Nonnull",
              ),
            ],
          },
          {
            class_method: false,
            selector: "findUsingBlock:",
            return_ty: unit,
            args: [
              blk_arg(
                "block",
                "NSTimer * _Nullable (^)(void)",
                "@?\t@",
              ),
            ],
          },
          {
            class_method: false,
            selector: "floatBlock:",
            return_ty: unit,
            args: [blk_arg("block", "void (^)(id *)", "@?\tv\t^@\tid *")],
          },
        ],
      },
    ],
    functions: [
      {
        name: "RunBlock",
        framework: "Test",
        return_ty: unit,
        args: [blk_arg("block", "void (^)(long)", "@?\tv\tq\tlong")],
      },
    ],
    constants: [],
    docs: Map([]),
  }
}

///|
test "Block params with a runtime builder publish typed closures" {
  let out = emit(blk_ir(), "blk.generated.m").unwrap()
  let mbt = out.mbt
  // Nonnull class argument: typed and unwrapped; raw form kept as `_raw`.
  inspect(
    mbt.contains(
      "pub fn NSTimer::scheduled_timer_with_time_interval_repeats_block(interval : Double, repeats : Bool, block : (NSTimer) -> Unit) -> NSTimer? {\n  NSTimer::scheduled_timer_with_time_interval_repeats_block_raw(interval, repeats, @Objc2Runtime.block_id(fn(objc2_b0) { block(NSTimer::from_object(objc2_b0.unwrap())) }).unwrap())\n}",
    ),
    content="true",
  )
  inspect(
    mbt.contains(
      "pub fn NSTimer::scheduled_timer_with_time_interval_repeats_block_raw(interval : Double, repeats : Bool, block : @Objc2Runtime.Block) -> NSTimer?",
    ),
    content="true",
  )
  // Completion handlers hop to the main queue; NSError * is CocoaError?.
  inspect(
    mbt.contains(
      "completion_handler : (Object?, @Objc2Runtime.CocoaError?) -> Unit) -> Unit {\n  Workspace::open_url_completion_handler_raw(self, url, @Objc2Runtime.block_main_id_id(fn(objc2_b0, objc2_b1) { completion_handler(objc2_b0, @Objc2Runtime.CocoaError::from_object(objc2_b1)) }).unwrap())",
    ),
    content="true",
  )
  inspect(
    mbt.contains(
      "completion_handler : (Bool, @Objc2Runtime.CocoaError?) -> Unit) -> Unit {\n  Workspace::request_with_options_completion_handler_raw(self, options, @Objc2Runtime.block_main_bool_id(",
    ),
    content="true",
  )
  // `BOOL *stop` becomes the closure result; NSUInteger index is UInt64.
  inspect(
    mbt.contains(
      "block : (Object, UInt64) -> Bool) -> Unit {\n  Workspace::enumerate_using_block_raw(self, @Objc2Runtime.block_id_idx_stop(",
    ),
    content="true",
  )
  inspect(
    mbt.contains("cmptr : (Object, Object) -> Int64) -> Unit {\n  Workspace::sort_using_comparator_raw(self, @Objc2Runtime.block_comparator("),
    content="true",
  )
  // A method with an explicit queue keeps the inline builder.
  inspect(
    mbt.contains("@Objc2Runtime.block_void(completion_handler).unwrap()"),
    content="true",
  )
  // No lane for `void (^)(id *)`: only the raw form, under the plain name.
  inspect(
    mbt.contains("pub fn Workspace::float_block(self : Workspace, block : @Objc2Runtime.Block)"),
    content="true",
  )
  inspect(mbt.contains("float_block_raw"), content="false")
  // Async companions forward to the raw form.
  inspect(
    mbt.contains("Workspace::open_url_completion_handler_raw(self, url, objc2_box.block_id_error())"),
    content="true",
  )
  // Async companions type their other Block parameters (inline builder).
  inspect(
    mbt.contains(
      "pub async fn Workspace::animate_with_duration_animations_async(duration : Double, animations : () -> Unit) -> Bool raise @Objc2Runtime.CocoaError {\n  let objc2_box = @Objc2Runtime.AsyncBox::new()\n  Workspace::animate_with_duration_animations_completion_raw(duration, @Objc2Runtime.block_void(animations).unwrap(), objc2_box.block_bool())",
    ),
    content="true",
  )
  inspect(
    mbt.contains("completion : (Bool) -> Unit) -> Unit {\n  Workspace::animate_with_duration_animations_completion_raw(duration, @Objc2Runtime.block_void(animations).unwrap(), @Objc2Runtime.block_main_bool(completion).unwrap())"),
    content="true",
  )
  // C functions: typed wrapper over the renamed direct binding.
  inspect(
    mbt.contains("pub fn run_block(block : (Int64) -> Unit) -> Unit {\n  run_block_raw(@Objc2Runtime.block_i64(block).unwrap())\n}"),
    content="true",
  )
  inspect(
    mbt.contains("pub extern \"C\" fn run_block_raw(block : @Objc2Runtime.Block) -> Unit = \"objc2_RunBlock\""),
    content="true",
  )
  // Inline Block spellings type the closure result.
  inspect(
    mbt.contains("block : (Object) -> NSTimer) -> Unit {\n  Workspace::map_using_block_raw(self, @Objc2Runtime.block_id_ret_id(fn(objc2_b0) { Some((block(objc2_b0.unwrap())).as_object()) }).unwrap())"),
    content="true",
  )
  inspect(
    mbt.contains("block : () -> NSTimer?) -> Unit {\n  Workspace::find_using_block_raw(self, @Objc2Runtime.block_ret_id(fn() { (block()).map(fn(r) { r.as_object() }) }).unwrap())"),
    content="true",
  )
}
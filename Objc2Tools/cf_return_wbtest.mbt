///|
test "CF Create/Copy returns are CFRetained; nullable Get returns are CFType?" {
  let out = sp_out()
  let has = fn(s : String) { out.mbt.contains(s) }
  inspect(
    has("pub fn sp_copy_power_info() -> @Objc2Runtime.CFRetained[CFType]? {"),
    content="true",
  )
  inspect(
    has("@Objc2Runtime.CFRetained::adopt(objc2_ffi_sp_copy_power_info())"),
    content="true",
  )
  inspect(
    has("pub fn sp_get_description(blob : CFType) -> CFType? {"),
    content="true",
  )
  inspect(has("fn sp_get_value(blob : CFType) -> CFType"), content="true")
  // Carbon `New…UPP` and a `New`-named CF result are not Create / Copy.
  inspect(
    has("fn new_sp_hook_upp(p : @Objc2Runtime.Ptr) -> @Objc2Runtime.CFRetained"),
    content="false",
  )
  inspect(
    has("fn sp_string_new_thing() -> @Objc2Runtime.CFRetained"),
    content="false",
  )
}

///|
test "named IsCFType Create/Copy returns and out-params auto-wrap in CFRetained[T]?" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CGColorGetTypeID",
        framework: "",
        return_ty: { encode: "Q", spelling: "CFTypeID", nullability: None, },
        args: [],
      },
      {
        name: "CVBufferGetTypeID",
        framework: "",
        return_ty: { encode: "Q", spelling: "CFTypeID", nullability: None, },
        args: [],
      },
      {
        name: "@typedef:CVPixelBufferRef",
        framework: "",
        return_ty: {
          encode: "^{__CVBuffer=}",
          spelling: "CVBufferRef",
          nullability: None,
        },
        args: [],
      },
      {
        name: "CGColorCreateGenericRGB",
        framework: "",
        return_ty: {
          encode: "^{CGColor=}",
          spelling: "CGColorRef _Nonnull",
          nullability: Some("nonnull"),
        },
        args: [
          {
            name: "red",
            ty: { encode: "d", spelling: "CGFloat", nullability: None, },
          },
        ],
      },
      {
        name: "CVPixelBufferCreate",
        framework: "",
        return_ty: { encode: "i", spelling: "CVReturn", nullability: None, },
        args: [
          {
            name: "width",
            ty: { encode: "Q", spelling: "size_t", nullability: None, },
          },
          {
            name: "pixelBufferOut",
            ty: {
              encode: "^^{__CVBuffer=}",
              spelling: "CVPixelBufferRef _Nullable * _Nonnull",
              nullability: Some("nonnull"),
            },
          },
        ],
      },
      {
        name: "PlainHandleCreate",
        framework: "",
        return_ty: {
          encode: "^{OpaquePlainHandle=}",
          spelling: "PlainHandleRef",
          nullability: None,
        },
        args: [],
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "cfnamed.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn cg_color_create_generic_rgb(red : Double) -> @Objc2Runtime.CFRetained[@Objc2Runtime.CGColor]? {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "-> @Objc2Runtime.CFRetained[@Objc2Runtime.CVPixelBuffer]?",
    ),
    content="true",
  )
  // Non-CF handle (no *GetTypeID) must NOT be wrapped in CFRetained.
  inspect(
    out.mbt.contains(
      "pub extern \"C\" fn plain_handle_create() -> @Objc2Runtime.PlainHandle = \"PlainHandleCreate\"",
    ),
    content="true",
  )
}

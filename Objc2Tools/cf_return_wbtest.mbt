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
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CVBufferGetTypeID",
        framework: "",
        return_ty: { encode: "Q", spelling: "CFTypeID", nullability: None, },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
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
        returns_retained: false,
        returns_not_retained: false,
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
        returns_retained: false,
        returns_not_retained: false,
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
        returns_retained: false,
        returns_not_retained: false,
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
        returns_retained: false,
        returns_not_retained: false,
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

///|
test "clang CF_RETURNS_RETAINED and CF_RETURNS_NOT_RETAINED extraction and emit" {
  let src =
    #|typedef unsigned long CFTypeID;
    #|typedef unsigned int uint32_t;
    #|typedef const struct __CFAllocator *CFAllocatorRef;
    #|typedef struct __IOSurface *IOSurfaceRef;
    #|typedef const struct __CFString *CFStringRef;
    #|CFTypeID IOSurfaceGetTypeID(void);
    #|IOSurfaceRef _Nullable IOSurfaceLookup(uint32_t csid) __attribute__((cf_returns_retained));
    #|CFStringRef _Nullable CFStringCreateBorrowed(CFAllocatorRef alloc) __attribute__((cf_returns_not_retained));
    #|CFStringRef _Nullable CFStringCreateStrict(CFAllocatorRef _Nonnull alloc, CFAllocatorRef contentsDeallocator);
    #|int CVCreateWithParamAttr(CFAllocatorRef allocator, __attribute__((cf_returns_retained)) IOSurfaceRef * _Nonnull out);
    #|
  let ir = parse_header("cf_ret_attr_test.h", src).unwrap()
  let lookup = ir.function("IOSurfaceLookup").unwrap()
  inspect(lookup.returns_retained, content="true")
  inspect(lookup.returns_not_retained, content="false")
  let borrowed = ir.function("CFStringCreateBorrowed").unwrap()
  inspect(borrowed.returns_retained, content="false")
  inspect(borrowed.returns_not_retained, content="true")
  let param_attr = ir.function("CVCreateWithParamAttr").unwrap()
  inspect(param_attr.returns_retained, content="false")
  inspect(param_attr.returns_not_retained, content="false")

  // Round-trip through .hir binary cache format.
  let rt = HeaderIr::from_hir_bytes(ir.to_hir_bytes()).unwrap()
  inspect(
    rt.function("IOSurfaceLookup").unwrap().returns_retained,
    content="true",
  )
  inspect(
    rt.function("CFStringCreateBorrowed").unwrap().returns_not_retained,
    content="true",
  )

  let out = emit(ir, "cf_ret_attr_test.generated.m").unwrap()
  // Non-Create/Copy function with CF_RETURNS_RETAINED adopts into CFRetained.
  inspect(
    out.mbt.contains(
      "pub fn io_surface_lookup(csid : UInt) -> @Objc2Runtime.CFRetained[@Objc2Runtime.IOSurface]? {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "@Objc2Runtime.CFRetained::adopt(objc2_ffi_io_surface_lookup(csid.reinterpret_as_int()))",
    ),
    content="true",
  )
  // Create-named function with CF_RETURNS_NOT_RETAINED stays +0 (not CFRetained).
  inspect(
    out.mbt.contains(
      "pub fn cf_string_create_borrowed(allocator? : @Objc2Runtime.CFAllocator) -> @Objc2Runtime.CFString? {",
    ),
    content="true",
  )
  // _Nonnull CFAllocatorRef stays positional; second optional CFAllocatorRef keeps its name.
  inspect(
    out.mbt.contains(
      "pub fn cf_string_create_strict(alloc : @Objc2Runtime.CFAllocator, contents_deallocator? : @Objc2Runtime.CFAllocator) -> @Objc2Runtime.CFRetained[@Objc2Runtime.CFString]? {",
    ),
    content="true",
  )
}

///|
test "SDK IOSurfaceLookup and CFAllocatorGetDefault retention attrs" {
  match sdk_root() {
    None => inspect(true, content="true")
    Some(_) => {
      let ios_ir = parse_header(
        "iosurface_probe.m", "#import <IOSurface/IOSurfaceRef.h>\n",
      ).unwrap()
      let lookup = ios_ir.function("IOSurfaceLookup").unwrap()
      let from_port = ios_ir.function("IOSurfaceLookupFromMachPort").unwrap()
      inspect(lookup.returns_retained, content="true")
      inspect(from_port.returns_retained, content="true")
      let cf_ir = parse_header(
        "cf_probe.m", "#import <CoreFoundation/CoreFoundation.h>\n",
      ).unwrap()
      let def_alloc = cf_ir.function("CFAllocatorGetDefault").unwrap()
      inspect(def_alloc.returns_retained, content="false")
      inspect(def_alloc.returns_not_retained, content="false")
    }
  }
}

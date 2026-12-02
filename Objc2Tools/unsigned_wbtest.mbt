///|
test "unsigned scalars publish as UInt64 / UInt with signed FFI" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Host",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "objectAtIndex:",
            return_ty: {
              spelling: "id",
              encode: "@",
              nullability: Some("nonnull"),
            },
            args: [
              {
                name: "index",
                ty: { spelling: "NSUInteger", encode: "Q", nullability: None, },
              },
            ],
          },
          {
            class_method: false,
            selector: "count",
            return_ty: {
              spelling: "NSUInteger",
              encode: "Q",
              nullability: None,
            },
            args: [],
          },
          {
            class_method: false,
            selector: "setMask:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "mask",
                ty: { spelling: "uint32_t", encode: "I", nullability: None, },
              },
            ],
          },
        ],
      },
    ],
    functions: [
      {
        name: "CFHashLike",
        return_ty: { spelling: "CFHashCode", encode: "Q", nullability: None, },
        args: [
          {
            name: "seed",
            ty: { spelling: "uint32_t", encode: "I", nullability: None, },
          },
        ],
        framework: "",
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [
      {
        name: "NSOptionAll",
        value: -1L,
        framework: "",
        encode: "Q",
        group: "",
        options: false,
        text: "",
      },
      {
        name: "kMaskBit",
        value: 4L,
        framework: "",
        encode: "I",
        group: "",
        options: false,
        text: "",
      },
      {
        name: "kSmallEnum",
        value: -2L,
        framework: "",
        encode: "i",
        group: "",
        options: false,
        text: "",
      },
      {
        name: "kMacro",
        value: 7L,
        framework: "",
        encode: "",
        group: "",
        options: false,
        text: "",
      },
    ],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.mbt.contains("index : UInt64"), content="true")
  inspect(out.mbt.contains("index.reinterpret_as_int64()"), content="true")
  inspect(
    out.mbt.contains("pub fn Host::count(self : Host) -> UInt64 {"),
    content="true",
  )
  inspect(out.mbt.contains(").reinterpret_as_uint64()"), content="true")
  inspect(out.mbt.contains("mask : UInt"), content="true")
  inspect(out.mbt.contains("mask.reinterpret_as_int()"), content="true")
  inspect(
    out.mbt.contains("pub fn cf_hash_like(seed : UInt) -> UInt64 {"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub const NSOptionAll : UInt64 = 18446744073709551615UL"),
    content="true",
  )
  inspect(out.mbt.contains("pub let kMaskBit : UInt = 4U"), content="true")
  inspect(out.mbt.contains("pub let kSmallEnum : Int = -2"), content="true")
  inspect(out.mbt.contains("pub let kMacro : Int64 = 7L"), content="true")
}

///|
test "const encode round-trips through JSON and HIR" {
  let json =
    #|{"classes":[],"functions":[],"constants":[{"name":"A","value":"1","framework":"F","encode":"Q"},{"name":"B","value":"2","framework":"F"}]}
  let ir = HeaderIr::from_json_text(json).unwrap()
  inspect(ir.constants[0].encode, content="Q")
  inspect(ir.constants[1].encode, content="")
  let back = HeaderIr::from_hir_bytes(ir.to_hir_bytes()).unwrap()
  assert_true(back == ir)
}

///|
test "unichar publishes as UInt16; uint8_t struct fields as Byte" {
  let src =
    #|typedef unsigned short unichar;
    #|typedef unsigned char UInt8;
    #|typedef struct Pair { UInt8 lo; UInt8 hi; unsigned int tag; } Pair;
    #|@interface Str
    #|- (unichar)characterAtIndex:(unsigned long)index;
    #|- (void)appendCharacter:(unichar)c;
    #|- (Pair)pair;
    #|@end
    #|typedef enum : unsigned short { kU16A = 65535 } U16Enum;
  let ir = parse_header("u16.h", src).unwrap()
  let out = ir.emit("u16.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn Str::character_at_index(self : Str, index : UInt64) -> UInt16 {",
    ),
    content="true",
  )
  inspect(out.mbt.contains("c : UInt16"), content="true")
  inspect(out.mbt.contains("c.to_int()"), content="true")
  inspect(out.mbt.contains(".to_uint16()"), content="true")
  inspect(out.mbt.contains("-> (Byte, Byte, UInt) {"), content="true")
  inspect(out.mbt.contains("pub let kU16A : UInt16 = 65535"), content="true")
}

///|
test "MTLSize / MTLOrigin / MTLRegion are named UInt64 structs" {
  let src =
    #|typedef unsigned long NSUInteger;
    #|typedef struct { NSUInteger x, y, z; } MTLOrigin;
    #|typedef struct { NSUInteger width, height, depth; } MTLSize;
    #|typedef struct { MTLOrigin origin; MTLSize size; } MTLRegion;
    #|@interface Tex
    #|- (MTLSize)threadsPerGroup;
    #|- (void)replaceRegion:(MTLRegion)region mipmapLevel:(NSUInteger)level;
    #|@end
  let ir = parse_header("mtl.h", src).unwrap()
  let out = ir.emit("mtl.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn Tex::threads_per_group(self : Tex) -> @Metal.MTLSize {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("width: (objc2_v0).reinterpret_as_uint64()"),
    content="true",
  )
  inspect(
    out.mbt.contains("region : @Metal.MTLRegion, level : UInt64"),
    content="true",
  )
  inspect(
    out.mbt.contains("region.size.depth.reinterpret_as_int64()"),
    content="true",
  )
}

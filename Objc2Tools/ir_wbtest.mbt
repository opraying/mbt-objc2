///|
const TINY_H : String = "/* Fixture header for translator IR tests. Not an Apple SDK header.\n * NSObject is a local stub so libclang can parse without Xcode. */\n\n@interface NSObject\n@end\n\n@interface Tiny : NSObject\n- (int)foo;\n+ (instancetype)new;\n@end\n"

///|
const TINY_IR_JSON : String =
  #|{
  #|  "classes": [
  #|    {
  #|      "name": "NSObject",
  #|      "super": null,
  #|      "methods": []
  #|    },
  #|    {
  #|      "name": "Tiny",
  #|      "super": "NSObject",
  #|      "methods": [
  #|        {
  #|          "kind": "instance",
  #|          "selector": "foo",
  #|          "return": {
  #|            "spelling": "int",
  #|            "encode": "i",
  #|            "nullability": null
  #|          },
  #|          "args": []
  #|        },
  #|        {
  #|          "kind": "class",
  #|          "selector": "new",
  #|          "return": {
  #|            "spelling": "instancetype",
  #|            "encode": "@",
  #|            "nullability": null
  #|          },
  #|          "args": []
  #|        }
  #|      ]
  #|    }
  #|  ]
  #|}
  #|

///|
fn tiny_expected() -> HeaderIr {
  {
    classes: [
      { name: "NSObject", super_name: None, framework: "", methods: [], },
      {
        name: "Tiny",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "foo",
            return_ty: { spelling: "int", encode: "i", nullability: None, },
            args: [],
          },
          {
            class_method: true,
            selector: "new",
            return_ty: {
              spelling: "instancetype",
              encode: "@",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
}

///|
test "Tiny.h libclang IR matches golden" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let golden = HeaderIr::from_json_text(TINY_IR_JSON).unwrap()
  assert_true(ir == tiny_expected())
  assert_true(ir == golden)
}

///|

///|
test "Tiny.h fixture file" {
  let ir = parse_header_file("Objc2Tools/testdata/Tiny.h").unwrap()
  assert_true(ir == tiny_expected())
}

///|
test "Tiny.h dump has class Tiny, foo, and new" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  inspect(ir.classes.length(), content="2")
  let tiny = ir.class("Tiny").unwrap()
  inspect(tiny.super_name.unwrap(), content="NSObject")
  inspect(tiny.methods.length(), content="2")
  inspect(tiny.methods[0].selector, content="foo")
  inspect(tiny.methods[0].return_ty.encode, content="i")
  inspect(tiny.methods[1].selector, content="new")
  inspect(tiny.methods[1].class_method, content="true")
  inspect(tiny.methods[1].return_ty.encode, content="@")
}

///|
test "Enum.h IR has NS_OPTIONS and anonymous enum constants" {
  let ir = parse_header_file("Objc2Tools/testdata/Enum.h").unwrap()
  inspect(ir.constant("kCFCompareLessThan").unwrap().value, content="-1")
  inspect(ir.constant("kCFCompareEqualTo").unwrap().value, content="0")
  inspect(ir.constant("kCFCompareGreaterThan").unwrap().value, content="1")
  inspect(
    ir.constant("NSWindowStyleMaskBorderless").unwrap().value,
    content="0",
  )
  inspect(ir.constant("NSWindowStyleMaskTitled").unwrap().value, content="1")
  inspect(ir.constant("NSWindowStyleMaskClosable").unwrap().value, content="2")
  let demo = ir.constant("DemoOptA").unwrap()
  inspect(demo.group, content="DemoOpt")
  inspect(demo.options, content="true")
  inspect(ir.constant("kCFCompareLessThan").unwrap().options, content="false")
}

///|
test "Define.h IR has integer object-like macros" {
  let ir = parse_header_file("Objc2Tools/testdata/Define.h").unwrap()
  inspect(ir.constant("kCFStringEncodingMacRoman").unwrap().value, content="0")
  inspect(
    ir.constant("kCFStringEncodingUTF8").unwrap().value,
    content="134217984",
  )
  inspect(
    ir.constant("NSWindowStyleMaskFullScreen").unwrap().value,
    content="16384",
  )
  inspect(ir.constant("kParenthesized").unwrap().value, content="4")
  assert_true(
    match ir.constant("kAliasMacro") {
      None => true
      Some(_) => false
    },
  )
  assert_true(
    match ir.constant("PLUS") {
      None => true
      Some(_) => false
    },
  )
  assert_true(
    match ir.constant("kCFCoreFoundationVersionNumber10_0") {
      None => true
      Some(_) => false
    },
  )
}

///|
test "write_utf8_file roundtrip in scratchpad" {
  let path = "scratchpad/write_utf8_file_roundtrip.txt"
  let body = "hello write\n"
  write_utf8_file(path, body).unwrap()
  let got = read_utf8_file(path).unwrap()
  assert_true(got == body)
}

///|
test "send_of maps common ABIs onto runtime trampolines" {
  let foo : MethodIr = {
    class_method: false,
    selector: "foo",
    return_ty: { spelling: "int", encode: "i", nullability: None, },
    args: [],
  }
  inspect(send_of(foo).unwrap().name, content="msg_send_i32")
  inspect(send_of(foo).unwrap().family, content="false")
  let new_ : MethodIr = {
    class_method: true,
    selector: "new",
    return_ty: { spelling: "id", encode: "@", nullability: None, },
    args: [],
  }
  inspect(send_of(new_).unwrap().name, content="msg_send_id")
  inspect(send_of(new_).unwrap().family, content="true")
  let eq : MethodIr = {
    class_method: false,
    selector: "isEqual:",
    return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
    args: [
      {
        name: "object",
        ty: { spelling: "id", encode: "@", nullability: None, },
      },
    ],
  }
  inspect(send_of(eq).unwrap().name, content="msg_send_bool_id")
  inspect(
    send_of(
        {
          class_method: true,
          selector: "isSubclassOfClass:",
          return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
          args: [
            {
              name: "aClass",
              ty: { spelling: "Class", encode: "#", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_bool_cls_class",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "instancesRespondToSelector:",
          return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
          args: [
            {
              name: "aSelector",
              ty: { spelling: "SEL", encode: ":", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_bool_sel_class",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "hash",
          return_ty: { spelling: "NSUInteger", encode: "Q", nullability: None, },
          args: [],
        },
      )
      .unwrap()
      .name,
    content="msg_send_i64_class",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "errorWithDomain:code:userInfo:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "domain",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "code",
              ty: { spelling: "NSInteger", encode: "q", nullability: None, },
            },
            {
              name: "dict",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_i64_id_class",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "setLowerBound:",
          return_ty: { spelling: "void", encode: "v", nullability: None, },
          args: [
            {
              name: "value",
              ty: { spelling: "double", encode: "d", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_void_f64",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "floatValue",
          return_ty: { spelling: "float", encode: "f", nullability: None, },
          args: [],
        },
      )
      .unwrap()
      .name,
    content="msg_send_f32",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "setFloatValue:",
          return_ty: { spelling: "void", encode: "v", nullability: None, },
          args: [
            {
              name: "value",
              ty: { spelling: "float", encode: "f", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_void_f32",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "setDefaultPlaceholder:forMarker:withBinding:",
          return_ty: { spelling: "void", encode: "v", nullability: None, },
          args: [
            {
              name: "placeholder",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "marker",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "binding",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_void_id_id_id_class",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "numberWithDouble:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "value",
              ty: { spelling: "double", encode: "d", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_f64_class",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "didChangeAuthorizationStatus:",
          return_ty: { spelling: "void", encode: "v", nullability: None, },
          args: [
            {
              name: "reader",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "status",
              ty: { spelling: "NSInteger", encode: "q", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_void_id_i64",
  )
}

///|
test "send_of leaves structs, out-params, and long tails as C" {
  let frame : MethodIr = {
    class_method: false,
    selector: "frame",
    return_ty: {
      spelling: "NSRange",
      encode: "{NSRange=QQ}",
      nullability: None,
    },
    args: [],
  }
  inspect(
    match send_of(frame) {
      None => true
      Some(_) => false
    },
    content="true",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "initWithA:b:c:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "a",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "b",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "c",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_id_id",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "performSelector:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "aSelector",
              ty: { spelling: "SEL", encode: ":", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_sel",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "initWithA:b:c:d:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "a",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "b",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "c",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "d",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_id_id_id",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "initWithA:b:c:d:e:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "a",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "b",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "c",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "d",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "e",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_id_id_id_id",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "selector",
          return_ty: { spelling: "SEL", encode: ":", nullability: None, },
          args: [],
        },
      )
      .unwrap()
      .name,
    content="msg_send_sel",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "initWithA:b:c:d:e:f:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "a",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "b",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "c",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "d",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "e",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "f",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_id_id_id_id_id",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "stringWithCString:encoding:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "cString",
              ty: { spelling: "char *", encode: "*", nullability: None, },
            },
            {
              name: "enc",
              ty: { spelling: "NSStringEncoding", encode: "Q", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_cstr_i64_class",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "commitEditingWithDelegate:didCommitSelector:contextInfo:",
          return_ty: { spelling: "void", encode: "v", nullability: None, },
          args: [
            {
              name: "delegate",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "didCommitSelector",
              ty: { spelling: "SEL", encode: ":", nullability: None, },
            },
            {
              name: "contextInfo",
              ty: { spelling: "void *", encode: "^v", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_void_id_sel_ptr",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "toObjectOfClass:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "cls",
              ty: { spelling: "Class", encode: "#", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_cls",
  )
  let seven : MethodIr = {
    class_method: true,
    selector: "errorWithDomain:code:userInfo:from:extra:more:again:",
    return_ty: { spelling: "id", encode: "@", nullability: None, },
    args: [
      {
        name: "domain",
        ty: { spelling: "id", encode: "@", nullability: None, },
      },
      {
        name: "code",
        ty: { spelling: "NSInteger", encode: "q", nullability: None, },
      },
      {
        name: "dict",
        ty: { spelling: "id", encode: "@", nullability: None, },
      },
      {
        name: "from",
        ty: { spelling: "id", encode: "@", nullability: None, },
      },
      {
        name: "extra",
        ty: { spelling: "id", encode: "@", nullability: None, },
      },
      {
        name: "more",
        ty: { spelling: "id", encode: "@", nullability: None, },
      },
      {
        name: "again",
        ty: { spelling: "id", encode: "@", nullability: None, },
      },
    ],
  }
  inspect(
    match send_of(seven) {
      None => true
      Some(_) => false
    },
    content="true",
  )
  let nullable : MethodIr = {
    class_method: false,
    selector: "setObject:",
    return_ty: { spelling: "void", encode: "v", nullability: None, },
    args: [
      {
        name: "obj",
        ty: { spelling: "id", encode: "@", nullability: Some("nullable"), },
      },
    ],
  }
  inspect(send_of(nullable).unwrap().name, content="msg_send_void_id")
  inspect(
    send_of(
        {
          class_method: false,
          selector: "imageWithSize:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "size",
              ty: {
                spelling: "CGSize",
                encode: "{CGSize=dd}",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_d2",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "substringWithRange:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "range",
              ty: {
                spelling: "NSRange",
                encode: "{_NSRange=QQ}",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_q2",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "setLanguage:range:",
          return_ty: { spelling: "void", encode: "v", nullability: None, },
          args: [
            {
              name: "language",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "range",
              ty: {
                spelling: "NSRange",
                encode: "{_NSRange=QQ}",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_void_id_q2",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "initWithFrame:configuration:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "frame",
              ty: {
                spelling: "CGRect",
                encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
                nullability: None,
              },
            },
            {
              name: "configuration",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_d4_id",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "vectorWithCGRect:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "r",
              ty: {
                spelling: "CGRect",
                encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_d4_class",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "valueWithSize:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "size",
              ty: {
                spelling: "CGSize",
                encode: "{CGSize=dd}",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_d2_class",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "containsPoint:",
          return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
          args: [
            {
              name: "point",
              ty: {
                spelling: "CGPoint",
                encode: "{CGPoint=dd}",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_bool_d2",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "needsToDrawRect:",
          return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
          args: [
            {
              name: "rect",
              ty: {
                spelling: "CGRect",
                encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_bool_d4",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "fillRect:",
          return_ty: { spelling: "void", encode: "v", nullability: None, },
          args: [
            {
              name: "rect",
              ty: {
                spelling: "CGRect",
                encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_void_d4_class",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "writeToURL:error:",
          return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
          args: [
            {
              name: "url",
              ty: { spelling: "NSURL *", encode: "@", nullability: None, },
            },
            {
              name: "error",
              ty: {
                spelling: "NSError **",
                encode: "^@",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_bool_id_error",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "contentsOfDirectoryAtPath:error:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "path",
              ty: { spelling: "NSString *", encode: "@", nullability: None, },
            },
            {
              name: "error",
              ty: {
                spelling: "NSError **",
                encode: "^@",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_error",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "arrayWithContentsOfURL:error:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "url",
              ty: { spelling: "NSURL *", encode: "@", nullability: None, },
            },
            {
              name: "error",
              ty: {
                spelling: "NSError **",
                encode: "^@",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_error_class",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "writeToURL:atomically:encoding:error:",
          return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
          args: [
            {
              name: "url",
              ty: { spelling: "NSURL *", encode: "@", nullability: None, },
            },
            {
              name: "useAuxiliaryFile",
              ty: { spelling: "BOOL", encode: "B", nullability: None, },
            },
            {
              name: "enc",
              ty: {
                spelling: "NSStringEncoding",
                encode: "Q",
                nullability: None,
              },
            },
            {
              name: "error",
              ty: {
                spelling: "NSError **",
                encode: "^@",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_bool_id_bool_i64_error",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "archivedDataWithRootObject:requiringSecureCoding:error:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "object",
              ty: { spelling: "id", encode: "@", nullability: None, },
            },
            {
              name: "requiresSecureCoding",
              ty: { spelling: "BOOL", encode: "B", nullability: None, },
            },
            {
              name: "error",
              ty: {
                spelling: "NSError **",
                encode: "^@",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_bool_error_class",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "unarchivedObjectOfClass:fromData:error:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "cls",
              ty: { spelling: "Class", encode: "#", nullability: None, },
            },
            {
              name: "data",
              ty: { spelling: "NSData *", encode: "@", nullability: None, },
            },
            {
              name: "error",
              ty: {
                spelling: "NSError **",
                encode: "^@",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_cls_id_error_class",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "performBlock:",
          return_ty: { spelling: "void", encode: "v", nullability: None, },
          args: [
            {
              name: "block",
              ty: {
                spelling: "void (^)(void)",
                encode: "@?",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_void_id",
  )
  inspect(
    send_of(
        {
          class_method: true,
          selector: "blockOperationWithBlock:",
          return_ty: { spelling: "id", encode: "@", nullability: None, },
          args: [
            {
              name: "block",
              ty: {
                spelling: "void (^)(void)",
                encode: "@?",
                nullability: None,
              },
            },
          ],
        },
      )
      .unwrap()
      .name,
    content="msg_send_id_id_class",
  )
  inspect(
    send_of(
        {
          class_method: false,
          selector: "completionBlock",
          return_ty: {
            spelling: "void (^)(void)",
            encode: "@?",
            nullability: None,
          },
          args: [],
        },
      )
      .unwrap()
      .name,
    content="msg_send_block",
  )
}
///|
test "named opaque behind ^v (ABRecordRef) skips the Ptr trampoline" {
  let meth : MethodIr = {
    class_method: false,
    selector: "shippingAddress",
    return_ty: { spelling: "ABRecordRef", encode: "^v", nullability: None },
    args: [],
  }
  inspect(send_of(meth) is None, content="true")
  let plain : MethodIr = {
    class_method: false,
    selector: "bytes",
    return_ty: { spelling: "void *", encode: "^v", nullability: None },
    args: [],
  }
  inspect(send_of(plain) is Some(_), content="true")
}

///|
test "unsigned char * / uint8_t * returns classify as ptr while const char * stays cstr" {
  let bitmap_data : MethodIr = {
    class_method: false,
    selector: "bitmapData",
    return_ty: {
      spelling: "unsigned char * _Nullable",
      encode: "*",
      nullability: Some("nullable"),
    },
    args: [],
  }
  inspect(send_of(bitmap_data).unwrap().name, content="msg_send_ptr")
  assert_eq(mbt_return_type(bitmap_data.return_ty), Ok("@Objc2Runtime.Ptr"))

  let raw_u8 : MethodIr = {
    class_method: false,
    selector: "mutableBytes",
    return_ty: {
      spelling: "const uint8_t *",
      encode: "r*",
      nullability: None,
    },
    args: [],
  }
  inspect(send_of(raw_u8).unwrap().name, content="msg_send_ptr")
  assert_eq(mbt_return_type(raw_u8.return_ty), Ok("@Objc2Runtime.Ptr"))

  let utf8 : MethodIr = {
    class_method: false,
    selector: "UTF8String",
    return_ty: {
      spelling: "const char * _Nullable",
      encode: "r*",
      nullability: Some("nullable"),
    },
    args: [],
  }
  inspect(send_of(utf8).unwrap().name, content="msg_send_cstr")
  assert_eq(mbt_return_type(utf8.return_ty), Ok("Bytes"))
}

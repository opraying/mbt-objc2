///|
/// `const id *` input array (`r^@`): `+arrayWithObjects:count:`,
/// `-setBuffers:offsets:withRange:`. MoonBit passes `Array[T]`; the stub
/// receives the `FixedArray[Object]` payload plus its length and unwraps
/// each element into a C stack array before the send.
fn is_id_array_in(ty : TypeIr) -> Bool {
  encode_key(ty.encode) == "^@" &&
  (ty.encode.has_prefix("r") || is_const_spelling(ty.spelling))
}

///|
/// An integer `count` / `cnt` right after an id array is the array length
/// (`initWithObjects:count:`, `useHeaps:count:`): filled in, not a parameter.
fn is_count_after_array(args : Array[ArgIr], i : Int32) -> Bool {
  if i == 0 || !is_id_array_in(args[i - 1].ty) {
    return false
  }
  let a = args[i]
  (a.name == "count" || a.name == "cnt") &&
  (match encode_key(a.ty.encode) {
    "q" | "Q" | "l" | "L" | "i" | "I" => true
    _ => false
  })
}

///|
/// C side of one `r^@` argument: parameters and the unwrap loop.
/// Uses a 64-element stack buffer on the fast path and heap-allocates with
/// `cleanup(objc2_id_array_free_ptr)` above 64 elements to avoid VLA stack
/// overflow on large arrays.
fn id_array_c_param(name : String) -> (Array[String], String, String) {
  let n = "\{name}_n"
  let ids = "\{name}_ids"
  let stack = "\{name}_stack"
  let heap = "\{name}_heap"
  let pack =
    $|  void *\{stack}[64];
    $|  void **\{heap} __attribute__((cleanup(objc2_id_array_free_ptr), unused)) = (\{n} > 64) ? (void **)objc2_id_array_alloc(\{n}) : (void **)0;
    $|  void **\{ids} = (\{n} > 64) ? \{heap} : \{stack};
    $|  if (\{n} > 64 && !\{heap}) { \{ids} = \{stack}; \{n} = 0; }
    $|  for (int64_t \{name}_k = 0; \{name}_k < \{n}; \{name}_k++) {
    $|    \{ids}[\{name}_k] = objc2_unwrap(\{name}[\{name}_k]);
    $|  }
    $|
  (["void **\{name}", "int64_t \{n}"], pack, ids)
}

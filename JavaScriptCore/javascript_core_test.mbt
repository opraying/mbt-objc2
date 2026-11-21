///|
/// Black-box JavaScriptCore. No objc2 `src/tests`; JSString UTF-8 length
/// plus `JSContext` evaluate round-trip, object properties, arrays, and exceptions.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "JSString UTF-8 length" {
  let s = @JavaScriptCore.js_string_create_with_utf8_c_string("hello")
  assert_eq(@JavaScriptCore.js_string_get_length(s), 5UL)
  assert_true(@JavaScriptCore.js_string_is_equal_to_utf8_c_string(s, "hello"))
  assert_false(@JavaScriptCore.js_string_is_equal_to_utf8_c_string(s, "world"))
  @JavaScriptCore.js_string_release(s)
}

///|
test "JSContext evaluate 1+2" {
  let ctx = need(@JavaScriptCore.JSContext::new(), "JSContext")
  let script = need(@Foundation.NSString::from_str(b"1+2"), "script")
  let value = need(ctx.evaluate_script(script), "evaluate")
  assert_true(value.is_number())
  assert_eq(value.to_int32(), 3)
}

///|
test "JSContext arrow function evaluation and JSVirtualMachine" {
  let vm = need(@JavaScriptCore.JSVirtualMachine::new(), "JSVirtualMachine")
  let alloc_ctx = need(@JavaScriptCore.JSContext::alloc(), "JSContext::alloc")
  let ctx = need(
    alloc_ctx.init_with_virtual_machine(vm),
    "init_with_virtual_machine",
  )
  let ctx_vm = need(ctx.virtual_machine(), "virtual_machine")
  assert_true(ctx_vm == vm)

  let sum = need(
    ctx.eval("const add = (a, b) => a + b; add(19, 23)"),
    "eval arrow add",
  )
  assert_true(sum.is_number())
  assert_eq(sum.to_int32(), 42)
  assert_eq(sum.to_double(), 42.0)

  let mul_fn = need(
    ctx.eval("globalThis.mul = (a, b) => a * b; globalThis.mul"),
    "eval mul fn",
  )
  assert_true(mul_fn.is_object())
  let global_mul = need(ctx.get_global("mul"), "global mul")
  let arg0 = need(
    @JavaScriptCore.JSValue::value_with_int32_in_context(6, ctx),
    "arg0",
  )
  let arg1 = need(
    @JavaScriptCore.JSValue::value_with_int32_in_context(7, ctx),
    "arg1",
  )
  let called = need(
    global_mul.call_with_arguments(@Foundation.NSArray::of([arg0, arg1])),
    "call_with_arguments",
  )
  assert_eq(called.to_int32(), 42)
}

///|
test "JSValue object properties, array indexing, and primitive checks" {
  let ctx = need(@JavaScriptCore.JSContext::new(), "JSContext")
  let obj = need(
    ctx.eval("({ name: 'objc2', active: true, ratio: 3.5, items: [10, 20, 30] })"),
    "eval object literal",
  )
  assert_true(obj.is_object())
  assert_false(obj.is_number())
  assert_true(obj.has_prop("name"))
  assert_false(obj.has_prop("missing"))

  let name = need(obj.get_prop("name"), "name prop")
  assert_true(name.is_string())
  assert_eq(name.to_str(), Some("objc2"))

  let active = need(obj.get_prop("active"), "active prop")
  assert_true(active.is_boolean())
  assert_true(active.to_bool())

  let ratio = need(obj.get_prop("ratio"), "ratio prop")
  assert_true(ratio.is_number())
  assert_eq(ratio.to_double(), 3.5)

  let items = need(obj.get_prop("items"), "items prop")
  assert_true(items.is_object())
  assert_true(items.is_array())
  let first = need(items.object_at_indexed_subscript(0UL), "items[0]")
  let second = need(items.at(1), "items[1]")
  let third = need(items.object_at_indexed_subscript(2UL), "items[2]")
  assert_eq(first.to_int32(), 10)
  assert_eq(second.to_int32(), 20)
  assert_eq(third.to_int32(), 30)

  let updated = need(
    @JavaScriptCore.JSValue::value_with_double_in_context(99.25, ctx),
    "updated value",
  )
  obj.set_prop("score", updated)
  let score = need(obj.get_prop("score"), "score prop")
  assert_true(score.is_number())
  assert_eq(score.to_double(), 99.25)
  assert_true(obj.delete_prop("score"))
  let deleted = need(obj.get_prop("score"), "deleted score")
  assert_true(deleted.is_undefined())
}

///|
test "JSContext syntax and runtime exception capture" {
  let ctx = need(@JavaScriptCore.JSContext::new(), "JSContext")
  assert_true(ctx.exception() is None)

  let bad_syntax = need(ctx.eval("function broken("), "eval syntax error")
  assert_true(bad_syntax.is_undefined())
  let syntax_exc = need(ctx.exception(), "syntax exception")
  let syntax_msg = need(syntax_exc.to_str(), "syntax exception string")
  assert_true(syntax_msg.contains("SyntaxError"))

  let ctx2 = need(@JavaScriptCore.JSContext::new(), "JSContext 2")
  let bad_runtime = need(
    ctx2.eval("throw new RangeError('out of bounds')"),
    "eval runtime throw",
  )
  assert_true(bad_runtime.is_undefined())
  let runtime_exc = need(ctx2.exception(), "runtime exception")
  let runtime_msg = need(runtime_exc.to_str(), "runtime exception string")
  assert_true(runtime_msg.contains("RangeError"))
  assert_true(runtime_msg.contains("out of bounds"))
}
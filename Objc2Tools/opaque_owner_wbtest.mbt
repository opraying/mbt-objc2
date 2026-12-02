///|
test "clang IR records struct-pointer typedefs as @opaque entries" {
  let ir = parse_header_file("Objc2Tools/sdk-stubs/IOSurface.h").unwrap()
  let names = ir.functions
    .filter(fn(f) { f.name.has_prefix("@opaque:") })
    .map(fn(f) { f.name })
  inspect(names.contains("@opaque:IOSurfaceRef"), content="true")
  // sdk-stubs are not inside a .framework: no declaring framework.
  inspect(opaque_typedef_frameworks([ir]).length(), content="0")
}

///|
test "named opaques move to the declaring package unless a user cannot import it" {
  let td : TypeIr = {
    spelling: "SecKeyRef",
    encode: "^{__SecKey=}",
    nullability: None,
  }
  let ctx : TypeIr = {
    spelling: "CGContextRef",
    encode: "^{CGContext=}",
    nullability: None,
  }
  let sec : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "@opaque:SecKeyRef",
        framework: "Security",
        return_ty: td,
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "SecKeyCopyData",
        framework: "Security",
        return_ty: ctx,
        args: [{ name: "k", ty: td, }],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "@opaque:CGContextRef",
        framework: "CoreGraphics",
        return_ty: ctx,
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let fw = opaque_typedef_frameworks([sec])
  inspect(fw.get("SecKey").unwrap_or("-"), content="Security")
  inspect(fw.get("CGContext").unwrap_or("-"), content="CoreGraphics")
  note_opaque_refs("Security", [sec])
  note_opaque_users_from_text(
    "Security", "fn f(c : @Objc2Runtime.CGContext, k : @Objc2Runtime.SecKey) -> Unit",
  )
  let names : Map[String, Bool] = Map([])
  note_named_opaques(sec, names)
  // Security may import itself but not CoreGraphics: CGContext stays in
  // the runtime (re-exported by CoreGraphics), SecKey moves.
  let (def, decl, blocked, _) = compute_opaque_table(names, fn(_) { true }, fn(
    u,
    o,
  ) {
    u == o
  })
  inspect(def.get("SecKey").unwrap_or("-"), content="Security")
  inspect(def.get("CGContext") is None, content="true")
  inspect(decl.get("CGContext").unwrap_or("-"), content="CoreGraphics")
  inspect(blocked.get("CGContext").unwrap_or("-"), content="Security")
  set_opaque_table(def, decl)
  inspect(opaque_ref("SecKey", "Security"), content="SecKey")
  inspect(opaque_ref("SecKey", "AppKit"), content="@Security.SecKey")
  inspect(
    qualified_opaque("@Security.SecKey") == Some(("Security", "SecKey")),
    content="true",
  )
  inspect(qualified_opaque("@Security.SecTrust") is None, content="true")
  let text = emit_opaques_for(names, "Security", [])
  inspect(text.contains("pub type SecKey\n"), content="true")
  inspect(text.contains("-> @Objc2Runtime.Ptr"), content="true")
  inspect(text.contains("pub type CGContext"), content="false")
  let cg = emit_opaques_for(names, "CoreGraphics", ["CGContext"])
  inspect(
    cg.contains("pub using @Objc2Runtime {\n  type CGContext,\n}"),
    content="true",
  )
  let (d2, c2, _) = parse_opaque_table(render_opaque_table(def, decl))
  inspect(d2.get("SecKey").unwrap_or("-"), content="Security")
  inspect(c2.get("CGContext").unwrap_or("-"), content="CoreGraphics")
  set_opaque_table(Map([]), Map([]))
}

///|
test "a framework the opaque is named after wins a re-declaration" {
  let m : Map[String, String] = Map([])
  note_decl_fw(m, "IOSurface", "CoreGraphics")
  note_decl_fw(m, "IOSurface", "IOSurface")
  note_decl_fw(m, "IOSurface", "Metal")
  inspect(m.get("IOSurface").unwrap_or("-"), content="IOSurface")
}

///|
test "opaque users ignore references in comments" {
  note_opaque_users_from_text(
    "Objc2Runtime", "/// adopt it as `@CoreGraphics.CommentOnlyThing`\nfn f() -> Unit { () } // @Foo.AlsoComment\n",
  )
  inspect(opaque_refs.users.contains("CommentOnlyThing"), content="false")
  inspect(opaque_refs.users.contains("AlsoComment"), content="false")
}

///|
test "a C ref named like a class of its package keeps its Ref" {
  let ctx : TypeIr = {
    spelling: "JSContextRef",
    encode: "^{OpaqueJSContext=}",
    nullability: None,
  }
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "@opaque:JSContextRef",
        framework: "JavaScriptCore",
        return_ty: ctx,
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "JSContextGetGroup",
        framework: "JavaScriptCore",
        return_ty: ctx,
        args: [{ name: "c", ty: ctx, }],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  note_opaque_refs("JavaScriptCore", [ir])
  let names : Map[String, Bool] = Map([])
  note_named_opaques(ir, names)
  let (def, decl, _, rename) = compute_opaque_table(
    names,
    fn(_) { true },
    fn(u, o) { u == o },
    taken=fn(n, p) { n == "JSContext" && p == "JavaScriptCore" },
  )
  inspect(def.get("JSContext").unwrap_or("-"), content="JavaScriptCore")
  inspect(rename.get("JSContext").unwrap_or("-"), content="JSContextRef")
  set_opaque_table(def, decl)
  set_opaque_renames(rename)
  inspect(
    named_opaque_mbt(ctx).unwrap_or("-"),
    content="@JavaScriptCore.JSContextRef",
  )
  inspect(
    qualified_opaque("@JavaScriptCore.JSContextRef") is Some(_),
    content="true",
  )
  let text = emit_opaques_for(names, "JavaScriptCore", [])
  inspect(text.contains("pub type JSContextRef\n"), content="true")
  inspect(text.contains("pub fn adopt_jscontextref("), content="true")
  let (_, _, r2) = parse_opaque_table(render_opaque_table(def, decl, rename~))
  inspect(r2.get("JSContext").unwrap_or("-"), content="JSContextRef")
  set_opaque_table(Map([]), Map([]))
  set_opaque_renames(Map([]))
}

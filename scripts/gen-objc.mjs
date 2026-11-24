#!/usr/bin/env node
// Code generator for `/// @objc_delegate` and `/// @objc_class` annotations in MoonBit.
// Reads `<Pkg>/pkg.generated.mbti` metadata from mbt-objc2 and generates typed
// `@Objc2Runtime.ClassDecl` wiring + per-instance MoonBit dispatch tables with
// deterministic `on_dealloc` cleanup.
//
// Usage:
//   node scripts/gen-objc.mjs [--root <repo>] [--check] [--quiet] [<path> ...]

import { existsSync, mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs"
import { basename, dirname, join, relative, resolve, sep } from "node:path"

const SKIP_DIRS = new Set([
  "_build",
  "_cache",
  "_release",
  ".git",
  ".mooncakes",
  "node_modules",
  "generated",
  "target",
])

function usage(exitCode = 0) {
  const text = `Usage: gen-objc.mjs [options] [<file-or-dir> ...]

Scans MoonBit (.mbt) files for /// @objc_delegate and /// @objc_class
annotations above struct declarations and emits paired *.objc_gen.mbt files.

Options:
  --root <dir>   Repository root containing */pkg.generated.mbti (auto-detected)
  --check        Verify generated files match disk without writing (exit 1 if stale)
  --quiet        Suppress per-file output unless changes/errors occur
  -h, --help     Show this help message
`
  if (exitCode === 0) process.stdout.write(text)
  else process.stderr.write(text)
  process.exit(exitCode)
}

const args = process.argv.slice(2)
let rootOpt = null
let checkOnly = false
let quiet = false
const targets = []

for (let i = 0; i < args.length; i++) {
  const a = args[i]
  if (a === "-h" || a === "--help") {
    usage(0)
  } else if (a === "--check") {
    checkOnly = true
  } else if (a === "--quiet") {
    quiet = true
  } else if (a === "--root") {
    if (i + 1 >= args.length) {
      process.stderr.write("gen-objc.mjs: --root requires a directory argument\n")
      process.exit(2)
    }
    rootOpt = resolve(process.cwd(), args[++i])
  } else if (a.startsWith("-")) {
    process.stderr.write(`gen-objc.mjs: unknown option '${a}'\n`)
    process.exit(2)
  } else {
    targets.push(resolve(process.cwd(), a))
  }
}

function findRepoRoot(startDir) {
  let cur = resolve(startDir)
  while (true) {
    if (existsSync(join(cur, "moon.mod.json")) && existsSync(join(cur, "Objc2Runtime"))) {
      return cur
    }
    const parent = dirname(cur)
    if (parent === cur) break
    cur = parent
  }
  return resolve(process.cwd())
}

const repoRoot = rootOpt ?? findRepoRoot(targets[0] ?? process.cwd())

function splitTopLevel(str, delim = ",") {
  const out = []
  let depth = 0
  let cur = ""
  for (let i = 0; i < str.length; i++) {
    const ch = str[i]
    if (ch === "(" || ch === "[" || ch === "{") depth++
    else if (ch === ")" || ch === "]" || ch === "}") depth--
    if (depth === 0 && ch === delim) {
      out.push(cur.trim())
      cur = ""
      continue
    }
    cur += ch
  }
  if (cur.trim().length > 0) out.push(cur.trim())
  return out
}

function findMatchingParen(str, openIdx) {
  let depth = 0
  for (let i = openIdx; i < str.length; i++) {
    if (str[i] === "(") depth++
    else if (str[i] === ")") {
      depth--
      if (depth === 0) return i
    }
  }
  return -1
}

function findTopLevelArrow(str, start = 0) {
  let depth = 0
  for (let i = start; i < str.length - 1; i++) {
    const ch = str[i]
    if (ch === "(" || ch === "[" || ch === "{") depth++
    else if (ch === ")" || ch === "]" || ch === "}") depth--
    else if (depth === 0 && ch === "-" && str[i + 1] === ">") return i
  }
  return -1
}

function loadMbtiMetadata(rootDir) {
  // Maps:
  //   hooksByOwner: "Pkg::Owner" -> Map(hookName -> { pkg, owner, hookName, params, ret, onFn })
  //   ownersByShort: "Owner" -> Set("Pkg::Owner")
  //   subclassable: Set("Pkg::Owner")
  //   ancestors: "Pkg::Owner" -> Set("AncestorPkg::AncestorType")
  const hooksByOwner = new Map()
  const ownersByShort = new Map()
  const subclassable = new Set()
  const ancestors = new Map()

  const addOwnerShort = (owner, pkg) => {
    const key = `${pkg}::${owner}`
    if (!ownersByShort.has(owner)) ownersByShort.set(owner, new Set())
    ownersByShort.get(owner).add(key)
    return key
  }

  let entries = []
  try {
    entries = readdirSync(rootDir, { withFileTypes: true })
  } catch {
    return { hooksByOwner, ownersByShort, subclassable, ancestors }
  }

  for (const ent of entries) {
    if (!ent.isDirectory() || SKIP_DIRS.has(ent.name)) continue
    const pkg = ent.name
    const mbtiPath = join(rootDir, pkg, "pkg.generated.mbti")
    if (!existsSync(mbtiPath)) continue
    const src = readFileSync(mbtiPath, "utf8")
    const lines = src.split(/\r?\n/)
    for (const line of lines) {
      if (!line.startsWith("pub fn ")) continue
      const mSub = line.match(/^pub fn ([A-Za-z_][A-Za-z0-9_]*)::subclass\(String\) -> @Objc2Runtime\.ClassDecl$/)
      if (mSub) {
        const key = addOwnerShort(mSub[1], pkg)
        subclassable.add(key)
        continue
      }
      const mAs = line.match(/^pub fn ([A-Za-z_][A-Za-z0-9_]*)::as_([A-Za-z0-9_]+)\(Self\) -> (.+)$/)
      if (mAs) {
        const key = addOwnerShort(mAs[1], pkg)
        const targetRaw = mAs[3].trim()
        if (targetRaw !== "@Objc2Runtime.Object") {
          let targetKey
          if (targetRaw.startsWith("@")) {
            const dot = targetRaw.indexOf(".")
            if (dot > 1) {
              targetKey = `${targetRaw.slice(1, dot)}::${targetRaw.slice(dot + 1)}`
            }
          } else if (/^[A-Za-z_][A-Za-z0-9_]*$/.test(targetRaw)) {
            targetKey = `${pkg}::${targetRaw}`
          }
          if (targetKey) {
            if (!ancestors.has(key)) ancestors.set(key, new Set())
            ancestors.get(key).add(targetKey)
          }
        }
        continue
      }
      const mHook = line.match(/^pub fn ([A-Za-z_][A-Za-z0-9_]*)::on_([A-Za-z0-9_]+)\(@Objc2Runtime\.ClassDecl, (.+)\) -> @Objc2Runtime\.ClassDecl$/)
      if (!mHook) continue
      const owner = mHook[1]
      const hookName = mHook[2]
      const fnTypeRaw = mHook[3].trim()
      if (!fnTypeRaw.startsWith("(")) continue
      const closeParen = findMatchingParen(fnTypeRaw, 0)
      if (closeParen < 0) continue
      const arrowIdx = findTopLevelArrow(fnTypeRaw, closeParen + 1)
      if (arrowIdx < 0) continue
      const paramStr = fnTypeRaw.slice(1, closeParen)
      const retStr = fnTypeRaw.slice(arrowIdx + 2).trim()
      const params = splitTopLevel(paramStr)
      if (params.length === 0) continue
      const key = addOwnerShort(owner, pkg)
      if (!hooksByOwner.has(key)) hooksByOwner.set(key, new Map())
      hooksByOwner.get(key).set(hookName, {
        pkg,
        owner,
        hookName,
        params,
        ret: retStr,
        onFn: `${owner}::on_${hookName}`,
      })
    }
  }
  return { hooksByOwner, ownersByShort, subclassable, ancestors }
}

function qualifyType(ty, defPkg, ownerType, localPkg, inBlackboxTest) {
  let out = ty.replace(/\bSelf\b/g, ownerType)
  // Rewrite qualified @Pkg.Ident for current non-test package vs external packages.
  out = out.replace(/@([A-Za-z_][A-Za-z0-9_]*)\.([A-Za-z_][A-Za-z0-9_]*)/g, (_m, pkg, ident) => {
    if (!inBlackboxTest && pkg === localPkg) return ident
    return `@${pkg}.${ident}`
  })
  // Qualify unqualified PascalCase types originating from defPkg when emitting outside defPkg (or in blackbox tests).
  const needDefQual = inBlackboxTest || defPkg !== localPkg
  if (needDefQual) {
    const builtins = new Set([
      "Bool",
      "Int",
      "Int16",
      "Int32",
      "Int64",
      "UInt",
      "UInt16",
      "UInt32",
      "UInt64",
      "Byte",
      "Double",
      "Float",
      "String",
      "Bytes",
      "Unit",
      "Char",
      "Array",
      "ArrayView",
      "FixedArray",
      "Option",
      "Result",
      "Self",
      "Map",
      "Ref",
      "Object",
    ])
    out = out.replace(/(?<![@.A-Za-z0-9_])\b([A-Z][A-Za-z0-9_]*)\b/g, (m, ident, offset, full) => {
      if (builtins.has(ident)) return m
      // Check if followed by `::` from an already-qualified token or `[` on Map/Ref etc.
      if (offset > 0 && full[offset - 1] === ".") return m
      return `@${defPkg}.${ident}`
    })
  }
  return out
}

function readLocalPackageName(dir) {
  const rel = relative(repoRoot, dir)
  const parts = rel.split(sep).filter(Boolean)
  if (parts.length === 1 && existsSync(join(dir, "pkg.generated.mbti"))) {
    return parts[0]
  }
  return ""
}

function readImportedPackages(dir) {
  const pkgFile = join(dir, "moon.pkg")
  const pkgs = []
  if (!existsSync(pkgFile)) return pkgs
  const txt = readFileSync(pkgFile, "utf8")
  for (const m of txt.matchAll(/"[^"\/]+\/([A-Za-z0-9_]+)"/g)) {
    pkgs.push(m[1])
  }
  return pkgs
}

function resolveOwnerRef(refText, preferredPkgs, meta) {
  const clean = refText.trim()
  const qual = clean.match(/^@([A-Za-z_][A-Za-z0-9_]*)\.([A-Za-z_][A-Za-z0-9_]*)$/)
  if (qual) {
    return `${qual[1]}::${qual[2]}`
  }
  const candidates = meta.ownersByShort.get(clean)
  if (!candidates || candidates.size === 0) return null
  for (const pkg of preferredPkgs) {
    const k = `${pkg}::${clean}`
    if (candidates.has(k)) return k
  }
  return Array.from(candidates)[0]
}

function collectOwnerChain(startKeys, meta) {
  const visited = new Set()
  const queue = [...startKeys]
  while (queue.length > 0) {
    const k = queue.shift()
    if (!k || visited.has(k)) continue
    visited.add(k)
    const next = meta.ancestors.get(k)
    if (next) {
      for (const n of next) {
        if (!visited.has(n)) queue.push(n)
      }
    }
  }
  return Array.from(visited)
}

function stripMethodPrefix(s) {
  return s.replace(/^on_/, "")
}

function findMethodsInDir(dir, isBlackboxTestFile, isWbtestFile) {
  // Returns Map<structName, Map<methodName, { fnName, argCount, isPub, file }>>
  const methods = new Map()
  const files = readdirSync(dir)
    .filter((f) => f.endsWith(".mbt") && !f.endsWith(".generated.mbt") && !f.includes(".objc_gen"))
    .sort()
  for (const f of files) {
    const fIsTest = f.endsWith("_test.mbt")
    const fIsWb = f.endsWith("_wbtest.mbt")
    // Keep compilation scopes aligned: blackbox tests only see blackbox test & public methods,
    // whitebox/lib see non-blackbox-test files in the package.
    if (isBlackboxTestFile) {
      if (!fIsTest) continue
    } else if (isWbtestFile) {
      if (fIsTest) continue
    } else {
      if (fIsTest || fIsWb) continue
    }
    const src = readFileSync(join(dir, f), "utf8")
    const fnRe = /(?:^|\n)(?:pub(?:\([^)]*\))?\s+|priv\s+)?fn\s+([A-Za-z_][A-Za-z0-9_]*)::([A-Za-z_][A-Za-z0-9_]*)\s*\(/g
    for (const m of src.matchAll(fnRe)) {
      const structName = m[1]
      const fnName = m[2]
      const openIdx = (m.index ?? 0) + m[0].length - 1
      const closeIdx = findMatchingParen(src, openIdx)
      if (closeIdx < 0) continue
      const paramStr = src.slice(openIdx + 1, closeIdx).trim()
      const params = paramStr.length === 0 ? [] : splitTopLevel(paramStr)
      if (!methods.has(structName)) methods.set(structName, new Map())
      methods.get(structName).set(fnName, { fnName, argCount: params.length, file: f })
    }
  }
  return methods
}

function parseAnnotatedStructs(filePath) {
  const src = readFileSync(filePath, "utf8")
  const lines = src.split(/\r?\n/)
  const decls = []
  let pendingDelegates = []
  let pendingClass = null

  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    const trimmed = line.trim()
    const mDel = trimmed.match(/^\/\/\/?\s*@objc_delegate\s+(.+)$/)
    if (mDel) {
      const items = splitTopLevel(mDel[1]).filter(Boolean)
      pendingDelegates.push(...items)
      continue
    }
    const mCls = trimmed.match(/^\/\/\/?\s*@objc_class\s+(.+)$/)
    if (mCls) {
      const raw = mCls[1].trim()
      // Syntax forms:
      //   @objc_class CustomObjcName : @AppKit.NSView[, Proto1, Proto2]
      //   @objc_class @AppKit.NSView[, Proto1, Proto2]
      const colonIdx = raw.indexOf(":")
      let customObjcName = null
      let rest = raw
      if (colonIdx > 0) {
        customObjcName = raw.slice(0, colonIdx).trim()
        rest = raw.slice(colonIdx + 1).trim()
      }
      const parts = splitTopLevel(rest).filter(Boolean)
      if (parts.length > 0) {
        pendingClass = {
          customObjcName,
          superRef: parts[0],
          extraProtocols: parts.slice(1),
        }
      }
      continue
    }
    const mStruct = trimmed.match(/^(?:pub(?:\([^)]*\))?\s+|priv\s+)?struct\s+([A-Za-z_][A-Za-z0-9_]*)\b/)
    if (mStruct && (pendingDelegates.length > 0 || pendingClass !== null)) {
      decls.push({
        structName: mStruct[1],
        delegates: pendingDelegates,
        objcClass: pendingClass,
        line: i + 1,
      })
      pendingDelegates = []
      pendingClass = null
      continue
    }
    if (trimmed.startsWith("///") || trimmed === "" || trimmed.startsWith("#")) {
      continue
    }
    // Any other non-struct item clears pending annotations.
    pendingDelegates = []
    pendingClass = null
  }
  return decls
}

function outputPathForSource(filePath) {
  const dir = dirname(filePath)
  const base = basename(filePath)
  if (base.endsWith("_test.mbt")) {
    return join(dir, `${base.slice(0, -"_test.mbt".length)}.objc_gen_test.mbt`)
  }
  if (base.endsWith("_wbtest.mbt")) {
    return join(dir, `${base.slice(0, -"_wbtest.mbt".length)}.objc_gen_wbtest.mbt`)
  }
  return join(dir, `${base.slice(0, -".mbt".length)}.objc_gen.mbt`)
}

function snakeCase(name) {
  return name
    .replace(/([a-z0-9])([A-Z])/g, "$1_$2")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1_$2")
    .toLowerCase()
}

function emitGeneratedFile(filePath, decls, meta) {
  const dir = dirname(filePath)
  const base = basename(filePath)
  const inBlackboxTest = base.endsWith("_test.mbt")
  const inWbTest = base.endsWith("_wbtest.mbt")
  const localPkg = readLocalPackageName(dir)
  const preferredPkgs = []
  if (localPkg) preferredPkgs.push(localPkg)
  for (const p of readImportedPackages(dir)) {
    if (!preferredPkgs.includes(p)) preferredPkgs.push(p)
  }
  const structMethods = findMethodsInDir(dir, inBlackboxTest, inWbTest)

  const chunks = []
  chunks.push(`// Generated by scripts/gen-objc.mjs from ${base} — DO NOT EDIT.`)

  for (const decl of decls) {
    const sName = decl.structName
    const sSnake = snakeCase(sName)
    const methodsMap = structMethods.get(sName) ?? new Map()
    const isSub = decl.objcClass !== null
    const objcClsName = decl.objcClass?.customObjcName ?? `MbtGen_${sName}`

    let superKey = null
    let superPkg = null
    let superType = null
    if (isSub) {
      superKey = resolveOwnerRef(decl.objcClass.superRef, preferredPkgs, meta)
      if (!superKey || !meta.subclassable.has(superKey)) {
        throw new Error(
          `${filePath}:${decl.line}: @objc_class superclass '${decl.objcClass.superRef}' does not expose ::subclass(String) in package .mbti`,
        )
      }
      ;[superPkg, superType] = superKey.split("::")
    }

    const protoRefs = [
      ...decl.delegates,
      ...(decl.objcClass ? decl.objcClass.extraProtocols : []),
    ]
    const resolvedProtos = []
    for (const pRef of protoRefs) {
      const k = resolveOwnerRef(pRef, preferredPkgs, meta)
      if (!k) {
        throw new Error(
          `${filePath}:${decl.line}: @objc protocol '${pRef}' not found in */pkg.generated.mbti`,
        )
      }
      resolvedProtos.push(k)
    }

    const ownerRoots = [...resolvedProtos]
    if (superKey) ownerRoots.push(superKey)
    const ownerChain = collectOwnerChain(ownerRoots, meta)

    // Collect hook bindings for each method implemented on sName matching a known `on_<hook>`.
    const wiredHooks = []
    for (const [fnName, fnMeta] of methodsMap.entries()) {
      const candidateHook = stripMethodPrefix(fnName)
      let matched = null
      for (const ownerKey of ownerChain) {
        const ownerHooks = meta.hooksByOwner.get(ownerKey)
        if (!ownerHooks) continue
        if (ownerHooks.has(candidateHook)) {
          matched = ownerHooks.get(candidateHook)
          break
        }
        if (fnName !== candidateHook && ownerHooks.has(fnName)) {
          matched = ownerHooks.get(fnName)
          break
        }
      }
      if (!matched) continue
      const hookArgsCount = matched.params.length - 1
      let passMe = false
      if (fnMeta.argCount === 1 + hookArgsCount) {
        passMe = false
      } else if (fnMeta.argCount === 2 + hookArgsCount) {
        passMe = true
      } else {
        throw new Error(
          `${join(dir, fnMeta.file)}: ${sName}::${fnName} expects ${fnMeta.argCount} param(s), but ${matched.owner}::on_${matched.hookName} requires ${1 + hookArgsCount} (self + hook args) or ${2 + hookArgsCount} (self, me, hook args)`,
        )
      }
      wiredHooks.push({ ...matched, userFn: fnName, passMe })
    }

    const cacheName = `objc2_gen_${sSnake}_decl_cache`
    const classCacheName = `objc2_gen_${sSnake}_class_cache`
    const tableName = `objc2_gen_${sSnake}_instances`
    const keyHelper = `objc2_gen_${sSnake}_key`
    const defaultReturnType = isSub
      ? qualifyType(superType, superPkg, superType, localPkg, inBlackboxTest)
      : "@Objc2Runtime.Object"

    chunks.push("")
    chunks.push(`///|\nlet ${cacheName} : Ref[@Objc2Runtime.ClassDecl?] = { val: None }`)
    chunks.push("")
    chunks.push(`///|\nlet ${classCacheName} : Ref[@Objc2Runtime.Class?] = { val: None }`)
    chunks.push("")
    chunks.push(`///|\nlet ${tableName} : Map[Int64, ${sName}] = Map([])`)
    chunks.push("")
    chunks.push(`///|`)
    chunks.push(`fn ${keyHelper}(obj : @Objc2Runtime.Object) -> Int64 {`)
    chunks.push(`  @Objc2Runtime.msg_send_ptr(obj, @Objc2Runtime.sel_register(b"self")).addr()`)
    chunks.push(`}`)
    chunks.push("")
    chunks.push(`///|`)
    chunks.push(`/// Register (once) and return the ObjC \`ClassDecl\` backing \`${sName}\`.`)
    chunks.push(`#warnings("-unused_value")`)
    chunks.push(`fn ${sName}::objc_decl() -> @Objc2Runtime.ClassDecl {`)
    chunks.push(`  match ${cacheName}.val {`)
    chunks.push(`    Some(d) => d`)
    chunks.push(`    None => {`)
    if (isSub) {
      const subPrefix = (!inBlackboxTest && superPkg === localPkg) ? "" : `@${superPkg}.`
      chunks.push(`      let mut decl = ${subPrefix}${superType}::subclass(${JSON.stringify(objcClsName)})`)
    } else {
      chunks.push(`      let mut decl = @Objc2Runtime.ClassDecl::new(${JSON.stringify(objcClsName)})`)
    }
    for (const pKey of resolvedProtos) {
      const [, pName] = pKey.split("::")
      chunks.push(`      decl = decl.conform(${JSON.stringify(pName)})`)
    }
    for (const h of wiredHooks) {
      const onPrefix = (!inBlackboxTest && h.pkg === localPkg) ? "" : `@${h.pkg}.`
      const argNames = h.params.slice(1).map((_t, idx) => `a${idx}`)
      const closureArgs = ["me", ...argNames].join(", ")
      const selfQual = qualifyType("Self", h.pkg, h.owner, localPkg, inBlackboxTest)
      const fallbackRet = (() => {
        const retQual = qualifyType(h.ret, h.pkg, h.owner, localPkg, inBlackboxTest)
        if (retQual === "Unit") return "()"
        if (retQual === "Bool") return "false"
        if (retQual === "Int") return "0"
        if (retQual === "Int32") return "0"
        if (retQual === "Int64") return "0L"
        if (retQual === "UInt64") return "0UL"
        if (retQual === "Double") return "0.0"
        if (retQual.endsWith("?")) return "None"
        return `abort("missing ${sName} instance in ${h.userFn}")`
      })()
      const callArgs = h.passMe ? ["me", ...argNames] : argNames
      chunks.push(`      decl = ${onPrefix}${h.onFn}(decl, fn(${closureArgs}) {`)
      chunks.push(`        let _ : ${selfQual} = me`)
      chunks.push(`        match ${tableName}.get(${keyHelper}(me.as_object())) {`)
      chunks.push(`          Some(inst) => inst.${h.userFn}(${callArgs.join(", ")})`)
      chunks.push(`          None => ${fallbackRet}`)
      chunks.push(`        }`)
      chunks.push(`      })`)
    }
    chunks.push(`      ${classCacheName}.val = decl.register()`)
    chunks.push(`      ${cacheName}.val = Some(decl)`)
    chunks.push(`      decl`)
    chunks.push(`    }`)
    chunks.push(`  }`)
    chunks.push(`}`)
    chunks.push("")
    chunks.push(`///|`)
    chunks.push(`/// Attach or replace the MoonBit \`${sName}\` state for an ObjC object`)
    chunks.push(`/// (installing an \`on_dealloc\` cleanup hook on first attachment).`)
    chunks.push(`#warnings("-unused_value")`)
    chunks.push(`fn ${sName}::set_state(obj : @Objc2Runtime.Object, state : ${sName}) -> Unit {`)
    chunks.push(`  let key = ${keyHelper}(obj)`)
    chunks.push(`  let first = !${tableName}.contains(key)`)
    chunks.push(`  ${tableName}.set(key, state)`)
    chunks.push(`  if first {`)
    chunks.push(`    ignore(@Objc2Runtime.on_dealloc(obj, fn() { ignore(${tableName}.remove(key)) }))`)
    chunks.push(`  }`)
    chunks.push(`}`)
    chunks.push("")
    chunks.push(`///|`)
    chunks.push(`/// Run \`f(state)\` when \`obj\` has attached \`${sName}\` state (\`None\` otherwise).`)
    chunks.push(`#warnings("-unused_value")`)
    chunks.push(`fn[R] ${sName}::with_state(obj : @Objc2Runtime.Object, f : (${sName}) -> R raise?) -> R? raise? {`)
    chunks.push(`  match ${tableName}.get(${keyHelper}(obj)) {`)
    chunks.push(`    Some(state) => Some(f(state))`)
    chunks.push(`    None => None`)
    chunks.push(`  }`)
    chunks.push(`}`)
    chunks.push("")
    chunks.push(`///|`)
    chunks.push(`/// Instantiate an Objective-C object backed by \`self\` (cleaned up on \`dealloc\`).`)
    chunks.push(`#warnings("-unused_value")`)
    chunks.push(`fn ${sName}::into_objc(self : ${sName}) -> @Objc2Runtime.Object {`)
    chunks.push(`  let decl = ${sName}::objc_decl()`)
    chunks.push(`  let obj = match decl.instance() {`)
    chunks.push(`    Some(o) => o`)
    chunks.push(`    None => abort("failed to instantiate ${objcClsName}")`)
    chunks.push(`  }`)
    chunks.push(`  ${sName}::set_state(obj, self)`)
    chunks.push(`  obj`)
    chunks.push(`}`)
    if (isSub) {
      const superRefQualified = defaultReturnType
      chunks.push("")
      chunks.push(`///|`)
      chunks.push(`/// Registered Objective-C runtime \`Class\` backing \`${sName}\` (\`None\` if unavailable).`)
      chunks.push(`#warnings("-unused_value")`)
      chunks.push(`fn ${sName}::objc_class() -> @Objc2Runtime.Class? {`)
      chunks.push(`  ignore(${sName}::objc_decl())`)
      chunks.push(`  ${classCacheName}.val`)
      chunks.push(`}`)
      chunks.push("")
      chunks.push(`///|`)
      chunks.push(`/// Instantiate \`self\` as a typed \`${superRefQualified}\` handle.`)
      chunks.push(`#warnings("-unused_value")`)
      chunks.push(`fn ${sName}::instantiate(self : ${sName}) -> ${superRefQualified} {`)
      const fromPrefix = (!inBlackboxTest && superPkg === localPkg) ? "" : `@${superPkg}.`
      chunks.push(`  ${fromPrefix}${superType}::from_object(self.into_objc())`)
      chunks.push(`}`)
      chunks.push("")
      chunks.push(`///|`)
      chunks.push(`/// Recover the MoonBit \`${sName}\` state attached to an ObjC instance, if alive.`)
      chunks.push(`#warnings("-unused_value")`)
      chunks.push(`fn ${sName}::from_objc(obj : @Objc2Runtime.Object) -> ${sName}? {`)
      chunks.push(`  ${tableName}.get(${keyHelper}(obj))`)
      chunks.push(`}`)
    } else {
      chunks.push("")
      chunks.push(`///|`)
      chunks.push(`/// Recover the MoonBit \`${sName}\` state attached to an ObjC delegate object, if alive.`)
      chunks.push(`#warnings("-unused_value")`)
      chunks.push(`fn ${sName}::from_objc(obj : @Objc2Runtime.Object) -> ${sName}? {`)
      chunks.push(`  ${tableName}.get(${keyHelper}(obj))`)
      chunks.push(`}`)
    }
  }

  chunks.push("")
  return chunks.join("\n")
}

function collectMbtFiles(rootOrTargets) {
  const out = []
  const walk = (p) => {
    const st = statSync(p)
    if (st.isFile()) {
      if (p.endsWith(".mbt") && !p.endsWith(".generated.mbt") && !p.includes(".objc_gen")) {
        out.push(p)
      }
      return
    }
    if (!st.isDirectory()) return
    if (SKIP_DIRS.has(basename(p))) return
    for (const ent of readdirSync(p, { withFileTypes: true })) {
      if (ent.isDirectory() && SKIP_DIRS.has(ent.name)) continue
      walk(join(p, ent.name))
    }
  }
  for (const t of rootOrTargets) {
    if (!existsSync(t)) {
      process.stderr.write(`gen-objc.mjs: path not found: ${t}\n`)
      process.exit(2)
    }
    walk(t)
  }
  return out.sort()
}

const scanInputs = targets.length > 0 ? targets : [repoRoot]
const mbtFiles = collectMbtFiles(scanInputs)
const meta = loadMbtiMetadata(repoRoot)

let dirty = 0
let generated = 0

for (const filePath of mbtFiles) {
  const decls = parseAnnotatedStructs(filePath)
  if (decls.length === 0) continue
  const outPath = outputPathForSource(filePath)
  const content = emitGeneratedFile(filePath, decls, meta)
  const prev = existsSync(outPath) ? readFileSync(outPath, "utf8") : null
  if (prev !== content) {
    dirty++
    if (checkOnly) {
      process.stderr.write(`gen-objc.mjs: stale or missing ${relative(repoRoot, outPath)}\n`)
    } else {
      mkdirSync(dirname(outPath), { recursive: true })
      writeFileSync(outPath, content, "utf8")
      if (!quiet) {
        process.stdout.write(`wrote ${relative(repoRoot, outPath)} (${decls.length} type(s))\n`)
      }
    }
  }
  generated++
}

if (checkOnly && dirty > 0) {
  process.exit(1)
}
if (!quiet) {
  process.stdout.write(`gen-objc.mjs: processed ${generated} annotated file(s), ${dirty} updated\n`)
}

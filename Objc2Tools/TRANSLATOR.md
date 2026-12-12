# Translator contract

This is the map for the **port loop**. Every Apple package agent reads it
before covering a crate. The translator is one pipeline; packages do not
invent a second emitter. If a crate needs something listed under **Not
yet**, extend *this* translator (with a tools test) or write handwritten
cover next to `moon.pkg`. If it is listed under **Cannot**, skip it in
toml or keep the generate `/* skip */` — do not paper over it in the
package.

`moon run Objc2Tools` already emits every crate. Porting a package means:
make it compile, replace `abort("not ported")` with a real `*_test.mbt`,
and if the crate’s shape is new, push that shape back into the
translator so the next crate inherits it.

Source of truth for the tables below is the code, not this file:

| concern | file |
| --- | --- |
| what clang extracts | `clang_ir.c` |
| IR types | `ir.mbt` |
| trampoline vs long-tail C | `trampoline.mbt` (`send_of` / `send_name`) |
| C stubs, CF functions, skip comments | `emit.mbt` |
| class types, super chain, method names | `emit_class.mbt` |
| `{CGSize=dd}`-style structs | `emit_struct.mbt` |
| skiplist / rename / nullability / platforms | `config.mbt` + each `*/translation-config.toml` |
| multi-platform union generation + `moon.pkg` imports | `union.mbt`, `units.mbt`, `main.mbt`, `clang_ir.c`; link flags: `scripts/prebuild.mbtx` |
| shared C ABIs | `Objc2Runtime/runtime.m`, `Objc2Runtime/send.m` |

## Pipeline

```
SDK header (clang)
  → HeaderIr (classes + C functions)
  → translation-config.toml (skiplist, rename, nullability, framework filter)
  → for each method:
        struct getter/setter? → runtime field/pack trampolines (no per-sel C)
        send_of Some   → .mbt calls @Objc2Runtime.msg_send_*   (no per-method C)
        send_of None   → emit_c_fn + emit_mbt_fn               (long-tail C)
        either Err     → /* skip Class selector: reason */     (generate continues)
  → generated/<Framework>/*.{c,mbt}
```

MoonBit **never** calls `objc_msgSend`. That is a language ABI limit
(no function-pointer transmute), not a style choice. Common messages
share a typed C trampoline in `Objc2Runtime`. Per-selector C exists only
when `send_of` returns `None`.

A generate `warn:` / `/* skip */` is a **signal for the loop**, not a
crash. Record why, then either extend emit or leave it skipped.

## Skip triage (read this before writing tests)

`/* skip */` means emit refused **this** method. It does **not** mean
“the port may ignore this API.” Classify, then act:

| bucket | examples | do |
| --- | --- | --- |
| **Cannot** | `va_list`, bitfields (`NSDecimal`), `ns_consumed`, unions, `__unsafe_unretained id` buffers (see *Remaining skips*) | keep skipped; objc2 toml often already does. No package-local C. |
| **Not yet** | leftover mixed *keys* not in `send_name` | **extend this translator** (`emit_struct`, `encode_slot` / `struct_kind_slot`, `send_name`, IR) + a tools wbtest, regenerate, then write the package test. Do not rewrite the test to avoid the skip. Homogeneous d2/d4/q2 mixed args already trampoline. Mixed integer structs (`{?=qiIq}` CMTime), SIMD (`simd_float3` / `simd_half3` / `simd_packed_float2` / `simd_float4x4` / `simd_quatf`), and homogeneous float structs (`{CAFrameRateRange=fff}`, `{?=ff}`, `MTLPackedFloat3`) already flatten. Block **args and returns** (`@?`) already emit as `Block` / `Block?`. Callers build Blocks with `block_void` / `block_id` / `block_id_idx_stop`. C-function `@` args (`dispatch_queue_t`, `nw_*`, `id`) unwrap as `Object`. Named CF opaques (`TRef` / `^{T=}`, not the `CF*` family) emit as `@Owner.T` in the declaring framework package (`opaque-owners.tsv`; leftovers `@Objc2Runtime.T`). C `T **` out-params (error strip, Handle typedefs, void/BOOL/OSStatus + one data out, CFIndex slot without 0-success, optional extra `T **`) already emit. Enum / `NS_OPTIONS` / integer `#define` `Int64` consts already emit. Float `f` getters/setters trampoline (`f32`). |
| **Already emitted** | `numberWithDouble:` / `floatValue` / other `extern "C"` in `.mbt` (no skip comment) | test it. If the ABI is common, add a trampoline key so the next generate drops the per-method C. |

MoonBit the **language** will not grow an `objc_msgSend` transmute. That
is a Cannot for calling the trampoline from `.mbt`, not a reason to skip
`CFEqual` or `substringWithRange:`.

## Can (today)

### IR (`clang_ir.c`)

- `@interface` and `@protocol` → `ClassIr` (protocols are classes with
  no superclass).
- `@category` methods merge onto the owning class when the category is in
  the class's own framework. A category from another framework on a class it
  does not own (`NSUserActivity (AppClip)`, `NSExtensionContext
  (UNNotificationContentExtension)`, `NSObject (NSKeyValueBindingCreation)`
  in AppKit) is an IR entry named `Owner(CatFramework)`. Emit turns it into
  free functions in the category's package:
  `ns_user_activity_app_clip_activation_payload(objc2_self : @Foundation.NSUserActivity)`
  (`<snake owner>_<method>`, C symbols `objc2_Owner_<Fw>_…`). Class methods
  drop the receiver argument. A category whose owner the package cannot
  name (it is not imported and not in this package) is a `/* skip */`.
- Protocol **class** methods and properties (`+supportsSecureCoding`,
  `+defaultAnimationForKey:`) are copied onto every conforming class and
  its subclasses (`NSString::supports_secure_coding()`). `@conforms:` and
  protocol inheritance are followed. `NSObject` protocol and `^?` returns
  are excluded.
- `extern const unsigned char X[]` / `const char X[]` (encode `[C]`) and
  `const char *const X` (`r*`) constants emit
  `pub fn x() -> Bytes` (`@Objc2Runtime.symbol_cstr` /
  `symbol_cstr_ptr`: bytes up to the NUL; empty when the symbol is absent).
  `fs_kit_version_string()` is `FSKitVersionString`.
- Instance and class methods, with `@encode` + spelling + clang
  nullability.
- `@property` becomes getter + setter (readonly → getter only).
- External C functions (`CFRetain`, `MTLCreateSystemDefaultDevice`, …),
  skipping inlines, `__`-prefixed names, and symbols marked
  `CXAvailability_NotAvailable` (`API_UNAVAILABLE(...)`) on the active
  `-target <triple>`.
- External framework global constants (`CXCursor_VarDecl`, `extern`),
  excluding target-unavailable symbols:
  ObjC object constants (`NSString * const`, `NSURLResourceKey`,
  `NSErrorDomain`, `NSNotificationName`), `CFTypeRef` / named CF opaque
  constants (`kCFBooleanTrue`, `kUTTypePNG`, …), and `double` / `CGFloat`
  constants (`NSFontWeightRegular`, …) emit lazy `dlsym`-backed accessors
  via `@sym:<Name>`. Integer / `float` / `Boolean` `extern const`
  variables (`kCFStreamErrorDomainHTTP`) do too: `@Objc2Runtime.symbol_int`
  reads them at their declared width (`Int32` / `Int64` / `Bool`),
  `symbol_f32` widens floats; a missing symbol reads 0.
- Enum constants (`enum { kFoo = 1 }`, `NS_OPTIONS` / `NS_ENUM`) and
  object-like integer `#define`s (`0`, `0x08000100`, `(1 << 14)`,
  `(4)`). Alias / function-like / float macros stay out. Filtered by
  `.framework` like C functions. `NSWindowStyleMaskTitled` is
  `pub const`; `kCFCompareLessThan` is `pub let` (MoonBit const names
  must start uppercase). Names starting `_` are dropped.
- Superclass name and originating `.framework` (umbrellas drop foreign
  classes via toml `framework =`).

### Emit — trampolines (`send_of`)

Key is `c|RET|ARGS` (class receiver) or `i|RET|ARGS` (instance).
`ARGS` is `_`-joined slots, empty if none. Max **6** arguments.
Slots: `id` `@` (nullable or not; trampoline C args are GC `Object`.
Explicit `nullable` public params are `Object?` / `T?` via
`object_or_none`; clang unspecified/`nonnull` stay `Object` / `T`.
Nullability comes from attributed types (`IncludeAttributedTypes`): `nonnull`
(including `NS_ASSUME_NONNULL` regions and unannotated `init*`/`new`/`alloc`)
returns `T` via `@Objc2Runtime.nonnull_result`/`nonnull_object`, while
explicit `nullable` and unspecified results stay `T?`. Non-`id` args drop
nullability). `NSString *` returns are bridged to `String`/`String?` by
`rewrite_nsstring_returns` (with 0-arg `NSString *` instance getters routed
directly onto `@Objc2Runtime.msg_send_str` / `msg_send_str_nonnull`, bypassing
intermediate `Object` / `NSString` wrappers) unless excluded via `[strings]` in
`translation-config.toml`. `T::cast` and `ObjCObject::tap` are emitted on every
class and protocol wrapper, `<name>_available() -> Bool` accompanies
`require_os`/`require_symbol`
guards (with enclosing class/protocol availability floor propagated to members
and `weak_fns` guarded via `require_symbol`), and doc links emit
`Docs: <url>` last.
`cls` `#`, `sel` `:`, `i32` `iIsS`, `i64` `qQlL`, `f64` `d`, `f32` `f`
(MoonBit `Double`, trampoline C converts), `bool` `BcC`
(only bool-like spellings: `BOOL`, `Boolean`, `GLboolean`, `bool`; other
`c`/`C` — `char`, `int8_t`, `UInt8` — are re-encoded `s`/`S` and take
the `i32` slot, ABI-safe since Apple targets extend 8-bit args/returns), `bytes` `*` / `r*`, `ptr` `^v` / `r^v` and typed
scalar pointers (`^f`, `r^f`, `^S`, `^Q`, `^d`, …; returns `@Objc2Runtime.Ptr`,
args `Bytes`; excludes `^?` IMP (long-tail `Ptr`), `^@` `id *`, `^^` out-params, `^{…}`),
`void` `v`, Block args `@?` (public type `@Objc2Runtime.Block`; the send key shares
the `id` slot and emit passes `block_as_object`). Block **returns**
`@?` are a `block` slot (`msg_send_block`); C `_Block_copy`s into the
Block finalizer — not objc retain. Public type `@Objc2Runtime.Block?`.
homogeneous structs `d2`/`d3`/`d4`/`d6`/`q2`/`q3` (one IR argument;
MoonBit still sees flattened scalars). Trampolines pack into
`objc2_d2` / `objc2_q2` / … before `objc_msgSend`.

Covered keys live in `send_name`. `id` returns pass an A2 retain family
(`Alloc`/`New`/`Copy`/`MutableCopy`/`Init`/`Other`). Named ObjC classes
in the same emit (or `external.*`) wrap as `Some(T::from_object(o))`.

Examples that already take this path: `-[Tiny foo]`, `+[Tiny new]`,
`-[NSObject isEqual:]`, `-[NSString length]`,
`+[NSString stringWithUTF8String:]`, `+[NSData dataWithBytes:length:]`,
`+[NSObject isSubclassOfClass:]`, `+[NSError errorWithDomain:code:userInfo:]`,
`+[NSNumber numberWithDouble:]`, `-[NSNumber floatValue]` / `+[NSNumber numberWithFloat:]`, `-[CALayer frame]` (CGRect split),
`-[Host setObject:]` (nullable `id`), `-[NSObject performSelector:]`,
`-[NSInvocation selector]`, `+[NSString stringWithCString:encoding:]`,
`-[NSEditor commitEditingWithDelegate:didCommitSelector:contextInfo:]`,
`-[NSString substringWithRange:]`, `-[MPMediaItemArtwork imageWithSize:]`,
`+[CIVector vectorWithCGRect:]`, `-[WKWebView initWithFrame:configuration:]`,
`-[NSBezierPath containsPoint:]`, `+[NSBezierPath fillRect:]`,
`-[NSArray writeToURL:error:]`, `-[NSFileManager contentsOfDirectoryAtPath:error:]`,
`+[NSKeyedArchiver archivedDataWithRootObject:requiringSecureCoding:error:]`,
`-[NSOperationQueue addOperationWithBlock:]`,
`-[NSOperation completionBlock]`, 3–6 id `initWith…`.
Callers build Blocks with `block_void` / `block_bool` / `block_i64` / `block_id` /
`block_id_id` / `block_id_id_id` / `block_bool_id` / `block_predicate` /
`block_id_bool` / `block_comparator` / `block_id_idx_stop` / `block_id_id_stop`.
Emit does not parse `@?<…>` into per-signature FuncRef types.

### Emit — long-tail C (`send_of` is `None`, but types are known)

- Scalar / `id` / `Class` / `Sel` / `*` / `^v` methods whose ABI is not
  in `send_name` (7th arg, leftover mixed shapes, …).
- Homogeneous **double** structs (`{CGSize=dd}`, `{CGRect=…}`) and
  64-bit int structs (`{_NSRange=QQ}`): instance getters/setters of
  d2/d3/d4/d6/q2/q3 go through runtime field trampolines. Mixed
  methods whose `send_of` key is in `send_name` (`i|id|d2`, `i|id|q2`,
  `i|id|d4_id`, `c|id|d4`, …) pack in a shared trampoline too. Struct
  **returns** with extra args (`frameRectForContentRect:styleMask:`)
  still emit per-field long-tail C. Mixed **integer** structs
  (`{?=qiIq}` CMTime, `{?={?=qiIq}{?=qiIq}}` CMTimeRange) and general
  scalar structs (`{Point=ss}`, `{?=QB}`, `{AVCaptionDimension=dq}`, nested
  layouts verified free of inner tail-padding drift) also flatten
  to per-field long-tail C; args pack into the C typedef (24-byte mixed
  is not four GPRs). Homogeneous **float** structs (`{CAFrameRateRange=fff}`,
  `{?=ff}`, nested `{AVAudio3DVectorOrientation=…}`) pack into a C
  typedef of `float` members; MoonBit FFI is `Double` with
  `(float)`/`(double)` convert (ARM64 HFA of floats is not consecutive
  doubles). Do not add `f2`/`f3` trampolines. SIMD / matrix types have
  empty or incomplete `@encode`; detect `simd_float3` /
  `vector_float3` / `simd_float4x4` / `simd_quatf` (and char/uchar/short/ushort/int/uint/long/ulong/double/half
  2–16, plus `MDLVoxelIndex` and all 2..4×2..4 matrices including `matrix_float4x3`) from spelling and pack the Apple type in C
  (`<simd/simd.h>`). MoonBit sees flattened `Double` (float / `_Float16`
  lanes, `(float)` / `(_Float16)` / `(double)` convert), `Int32` (8/16/32-bit int lanes, `.s0`..`.sf` for 8/16-lane vectors), or `Int64` (long/ulong lanes).
  `simd_half*` / `simd_packed_float*` pack the Apple type;
  `MTLPackedFloat3` and `GLKVector2..4` / `GLKQuaternion` / `GLKMatrix2..4`
  pack consecutive floats (union encode is ignored).
  Leftover mixed keys still skip or stay long-tail. C-function flatten
  (`CFStringFind`) still emit C. C-function `@` args unwrap. Names from
  `struct.Name.fields` in toml; `{?=qiIq}` defaults to
  `value`/`timescale`/`flags`/`epoch`;
  `{CAFrameRateRange=fff}` defaults to `minimum`/`maximum`/`preferred`.
- Opaque CF-style pointers: non-`CF*` empty `@encode` plus a `TRef`
  spelling (remainder at least 3 chars) or an `opaque` / `__` struct
  tag. `CVPixelBufferRef` wins over `^{__CVBuffer=}`. Incomplete
  structs (`^{CGRect=}`, `FSRef`) stay `Ptr` / flatten. Generate writes
  every one (none is handwritten) to the **package of the framework that declares them** (see
  “Named opaque owners” below), `<Pkg>/opaques.generated.mbt` (`#external` + `adopt_*`
  + `null_T()` + `as_ptr`/`from_ptr`/`Eq`; types proven to be genuine CF
  types via `<Type>GetTypeID` also get `IsCFType`, `CFRetained[T]`
  constructors `adopt_*_retained` / `retain_*`, `Mutable` → base
  upcasts like `CGMutablePath::as_cgpath`, and typedef / struct-tag subtype
  upcasts like `CVPixelBuffer::as_cvbuffer`, and checked downcasts
  `T::try_from_cftype(cf) -> T?` comparing `CFGetTypeID` with
  `<T>GetTypeID` (the immutable base's for `Mutable` types) resolved by
  `dlsym` (`@Objc2Runtime.cf_is_type`)). The `CF*` family stays `CFType`.
  IMP `^?` is a raw `Ptr` (*Raw pointers on ObjC methods*).
- `NSError **` (`^@`, name `error` or spelling `NSError`) at any argument
  position, and single-slot `id *` (`^@`) out/inout parameters
  (`NSURL::getResourceValue:forKey:error:`, `NSScanner::scanUpToString:intoString:`):
  last-arg `error:` routes to `…_error` trampolines when available; mid-arg
  `NSError **`, CF/CG/raw pointer returns with `NSError **`
  (`copyCGImageAtTime:actualTime:error:`, `createSampleBufferForRequest:error:`,
  `^v` + `error:`), and `Out[T]` (`@Objc2Runtime.Out[T]`) emit exception-safe
  `.generated.m` stubs (`OBJC2_TRY` / `OBJC2_END_CATCH_*`). C object arrays
  (`r^@`, `[...]`, `objects`/`keys`) stay skipped.
- **Unsigned scalars.** `Q` / `L` (`NSUInteger`, `size_t`, `CFTypeID`) publish
  as `UInt64` and `I` (`uint32_t`, `OSType`, `MIDIObjectRef`) as `UInt` on method /
  C-function args and returns (`unsigned_pub_ty`). The FFI stays signed (shared
  `msg_send_*` trampolines need one C prototype per symbol); wrappers
  `reinterpret_as_*`. Enum constants carry their underlying integer type
  (`ConstIr.encode` from `clang_getEnumDeclIntegerType`): `NS_OPTIONS(NSUInteger,
  …)` → `UInt64`, `uint32_t` → `UInt`, `int` / `short` → `Int`; NSInteger enums
  and `#define`s stay `Int64`. `NSRange` fields are `UInt64`, `CMTime.flags` is
  `UInt`. `S` (`unichar`, `uint16_t`) is `UInt16`; non-Bool `c` / `C` are `Int`.
  Split-struct lanes publish through `field_pub_ty` (`uint64_t` / `NSUInteger`
  → `UInt64`, `uint32_t` → `UInt`, `uint16_t` → `UInt16`, `uint8_t` → `Byte`),
  for named structs, unnamed tuples and scalar `T *` outs alike. Unsigned Block
  completions (`NSUInteger` / `uint32_t`) publish unsigned in async companions;
  `@Objc2Runtime.block_u64` / `block_id_idx_stop` take `UInt64`.
- **Field accessors.** A struct getter is one call returning the named struct
  or tuple; per-field `*_f0` / `*_x` accessors are only emitted when the
  struct has more than 16 fields (MoonBit's tuple limit).
- **Value structs.** Known Apple structs map to named MoonBit structs
  defined in `<Pkg>/values.mbt` of the framework whose header declares them
  (`value_struct_owners` in `emit_struct.mbt`), and generated code names
  them there:

  | Package | Structs | Header |
  | --- | --- | --- |
  | CoreFoundation | `CGPoint`, `CGSize`, `CGRect`, `CGVector`, `CGAffineTransform`, `CFRange` | `CFCGTypes.h`, `CFBase.h` |
  | Foundation | `NSRange`, `NSEdgeInsets` | `NSRange.h`, `NSGeometry.h` |
  | QuartzCore | `CATransform3D` | `CATransform3D.h` |
  | Metal | `MTLOrigin`, `MTLSize`, `MTLRegion` | `MTLTypes.h` |
  | CoreMedia | `CMTime`, `CMTimeRange` | `CMTime.h`, `CMTimeRange.h` |
  | CoreLocation | `CLLocationCoordinate2D` | `CLLocation.h` |
  | UIKit | `UIEdgeInsets`, `UIOffset`, `NSDirectionalEdgeInsets` | `UIGeometry.h` |
  | AppKit | `NSDirectionalEdgeInsets` (its own declaration) | `NSCollectionViewCompositionalLayout.h` |

  CoreGraphics and Foundation re-export the CG geometry types with `pub using`
  (`@CoreGraphics.CGRect` is `@CoreFoundation.CGRect`). Inside the owner the
  name is unqualified (`localize_pkg_refs`). No owner depends on a package
  that uses its structs, so the imports stay acyclic. Anonymous typedefs such
  as `CFRange` / `CMTime` take their typedef name. Args, setters, returns and struct-pointer
  in/outs use the struct (`view.frame() -> CGRect`, `set_frame(rect)`,
  `s.range_of_string(q) -> NSRange`); the FFI still passes per-field scalars.
  Named structs get no per-field accessors. Other structs (SIMD vectors,
  `MKCoordinateRegion`, …) stay tuples and keep collision-safe per-field
  accessors (`_f0`, …). Both forms are backed by `msg_send_*_tuple` or TLS
  scalar lanes (`objc2_set_lane_*`).
- **`NSError **` convention.** The return value decides success: `BOOL` NO,
  `nil` object / Block, or a zero CF/pointer return. On success the error
  out-param is ignored, even when the callee wrote one
  (`SFAuthorization obtainWithRight:flags:error:` returns YES and stores an
  `NSOSStatusErrorDomain` code 0 error, so it is `Ok`). On failure the method raises
  `@Objc2Runtime.CocoaError::Failed(NSError)` (`__objc2.missingError` when the
  callee wrote no error); an Objective-C exception raises `Thrown(Exception)`.
  `CocoaError` has `domain()` / `code()` / `message()` and shows as
  `domain(code): message`. Use `try … catch { … } noraise { … }`. The runtime helper is
  `objc2_stash_nserror_failed(err, failed)`. Every `send.m` `*_error*`
  trampoline and every long-tail stub passes `failed` from the return.
- **C status returns raise.** See "Error model" below: status-returning C
  functions raise `@Objc2Runtime.StatusError` and keep a `name_status`
  raw form; `CFErrorRef *` outs raise `CocoaError`.
- Every emitted class/protocol implements `@Objc2Runtime.ObjCObject`,
  `Eq` (`isEqual:`), `Hash` (`hash`), and collision-safe `Show`
  (`description`), plus `static_class()` enabling `@Objc2Runtime.cast`.
  Main-thread classes (`NSResponder`, `NSView`, `NSWindow`, `UIResponder`,
  `UIView`, `WKWebView`, and classes marked `main-thread-only = true` in
  `translation-config.toml`) also implement `@Objc2Runtime.MainThreadOnly`
  (`mtm`) and emit `new_on_main(mtm)` / `alloc_on_main(mtm)`.
- Completion-handler methods (`completionHandler:`, `completion:`,
  `completionBlock:`, `replyHandler:`, `reply:`) whose trailing Block
  argument has a supported 0/1/2/3-parameter signature (`void`, `BOOL`,
  `int32_t`, `NSInteger`, `id`, `(id, BOOL)`, `(id, id)`, `NSError *`,
  `(BOOL, NSError *)`, `(NSInteger, NSError *)`, `(id, NSError *)`,
  `(id, id, NSError *)`) automatically emit a companion `pub async fn`
  (`foo_with_completion_handler` → `foo_async`) backed by
  `@Objc2Runtime.AsyncBox` (`wait_*` on worker-completion classes and
  `wait_runloop_*` on main-thread classes). If the forwarded send throws an
  Objective-C exception, the Block never runs. The wrapper calls
  `box.raise_if_thrown()` before it waits, so the `async fn` (declared
  `raise @Objc2Runtime.CocoaError`) raises
  `@Objc2Runtime.CocoaError::Thrown(exc)` instead of hanging. `AsyncBox::new` clears
  any stale exception from earlier.
  Cancellation (`EMIT_SCHEMA` 124–125): `moonbitlang/core/async` cancels the
  awaiting coroutine (`with_timeout_ms`, `any_async`, a failing task
  group); the `wait_*` calls run under `@async.handle_cancellation`, so the
  wait ends, the box's wake-up pipe is disarmed and a late completion is
  ignored. Methods that *return* the operation they start (return class with
  `-cancel` in this unit's IR, or derived from `NSURLSessionTask` /
  `NSProgress` / `NSOperation`) also get a companion
  (`cancellable_return`): it registers the object with
  `AsyncBox::cancel_with` (`-cancel` on cancellation; the box drops it
  when the completion fires, so box → task → Block → box is no cycle) and
  resumes session tasks, which start suspended:
  `session.data_task_with_url_async(url) -> (NSData?, NSURLResponse?)`.
  40 such companions (3253 `pub async fn` in total). Test:
  `Network/async_cancel_test.mbt` (local NWListener HTTP server; a timeout
  closes the hanging request's connection).
- Free C functions: pass-through scalar / `CFType` / `Bytes` ABIs bind
  the Apple symbol from MoonBit (`cf_retain` → `CFRetain`). Wrappers
  remain for struct flatten (with ARM64 struct packing for `> 4` doubles
  like `CGAffineTransform` and `> 2` `int64_t`s like `MTLSize`), leftover
  `NSError **` keys, `T **` out-params, C-string returns (`char *` /
  `const char *` wrap via `objc2_cstr_to_bytes`, and `_copy`/`Copy`
  C strings free via `objc2_cstr_to_bytes_free`; raw byte pointers like
  `const UInt8 *` bind as `@Objc2Runtime.Ptr`), `id` returns
  (`NS_RETURNS_RETAINED` / `OS_OBJECT_RETURNS_RETAINED` Create/Copy/New
  and `_create`/`_copy`/`_new` wrap as +1), and `@` / `@?`
  arguments (`dispatch_queue_t`, `nw_*_t`, `sec_*_t`, `id`, Block):
  C `objc2_unwrap`s the GC `Object`/`Block`. Direct bind would pass the
  MoonBit pointer as `id`. Public arg type is `Object` (C ABI cannot
  take `Object?`; callers use `object_or_none`). libdispatch objects are
  typed publicly (see "Dispatch handles" below).
  C out-params (`^^`, not `const`, spelling contains `*`): `const void
  **` is an input array. `AliasHandle` (`^^` encode, no `*` in spelling)
  is a Handle typedef, not an out. `CFErrorRef *` / `JSValueRef
  *exception` / named `error`/`errorString` is stripped (NULL slot).
  Optional extras (`description`, `actualLanguage`, `nameServerAddress`)
  are also NULL. A single data `T **` with void / BOOL / OSStatus /
  OSErr (`s`) return becomes the MoonBit result (slot on the C stack;
  named opaques like `CMSampleBufferRef *` stay `CMSampleBuffer`, not
  `CFType`). A single data `T **` with `CFIndex` / other `q`/`Q`/`l`/`L`
  return also becomes the slot, without treating 0 as success
  (`CFFTPCreateParsedResourceListing`, `CFURLEnumeratorGetNextURL`). A
  single extra `T **` when the function already returns a pointer
  (`CTFontCopyLocalizedName` `actualLanguage`) is passed NULL.
  Non-trailing is allowed. Several data outs (2..16) on a status / void
  / ignored wide-int return become a tuple (`cf_stream_create_bound_pair`
  → `(CFType, CFType)`): the stub returns slot 0 and parks the rest in
  TLS i64 lanes read back through typed `objc2_lane_ptr` externs; all
  NULL on failure. Object / C-string pointees and a primary-result
  return (`JSObjectMakeDeferredPromise`) still skip.
- Class types: zero-box tuple structs `pub struct Cls(Object)` with
  `from_object` / `as_object` / `adopt` / `as_<super>`, `@Objc2Runtime.ObjCObject`
  (including `tap` unless colliding with a selector/handwritten `tap`), and
  object-safe hierarchy traits (`EMIT_SCHEMA` `142`): each class emits
  `pub(open) trait Is<Class> { as_<cls>(Self) -> <Class> }` (when `Is<Class>`
  does not collide), `impl Is<Class> for <Class>`, `extend <Class> with
  Is<Class>::{as_<cls>}` (when `as_<cls>` does not collide), plus `impl
  [@Pkg.]Is<Anc> for <Class>` for every true superclass in `ancestors` whose
  `Is<Anc>` exists (so `&IsNSView` / `&IsUIView` work as trait objects without
  `Error [4038]`).
- Method names: `isEqualToString:` → `is_equal_to_string`. Toml
  `renamed` wins. Class/instance collision keeps `_cls`.

### Doc comments (`doc.mbt`)

- `clang_ir.c` reads `clang_Cursor_getRawCommentText` (optional dlsym; absent
  → no docs) and parses with `-fretain-comments-from-system-headers`, so SDK
  headers keep their `/** */`, `/*! */`, `///`, `///<` comments (plain `//` /
  `/* */` are not doc comments and stay out). An optional `"doc"` JSON field is
  written for `@interface` / `@protocol` (not categories), ObjC methods,
  `@property` getters / setters (the property's comment), C functions, enum
  constants and `@sym:` extern constants.
- `HeaderIr.docs : Map[String, String]` holds the **cleaned** text keyed
  `class:<Name>`, `method:<Class> -<sel>` / `+<sel>`, `fn:<Name>`,
  `const:<Name>`. Item structs carry no doc field. HIR stores it after the
  constants (`IR_CACHE_SCHEMA` `hir9`); the union keeps the first slice's
  doc per key.
- `clean_doc`: comment markers / `*` gutters / common indent off; HeaderDoc
  `@abstract` / `@brief` keyword dropped, `@discussion` → paragraph,
  `@param n t` → ``- `n`: t`` under `Parameters:`, `@result` / `@return(s)` →
  `Returns: …`, `@deprecated` → `Deprecated: …`, declaration / availability
  tags (`@function`, `@availability`, …) dropped, other tags lose the
  keyword. Blank runs collapse; at most 40 lines (then `…`).
- Emit (`with_doc`) writes `/// ` lines right before the first public item
  of the chunk (`pub fn`, `pub extern "C" fn`, `pub const`, `pub struct`),
  above its attributes, after its `///|`. Private `extern "C" fn` stubs never
  get docs. Inherited methods (protocol / root-class copies) are not
  documented on the inheriting class.

### Config

- Default is **emit-all**. toml is a **skiplist**.
- `unsafe = true` is **not** a skip (no Rust `unsafe` here).
- `allowlist` still works for fixtures.
- `required-crates` orders generate. `external.X.module` qualifies types
  that live in another package (`@Foundation.NSString`).
- `framework =` drops classes/functions from another `.framework`.

## Cannot (do not try in a package)

These are MoonBit / ABI walls. Keep them skipped or in C. Do not emit
MoonBit that pretends they work.

| wall | why |
| --- | --- |
| `objc_msgSend` from `.mbt` | FFI cannot transmute the trampoline |
| `Object?` as a C return | Option of a GC type has no C ABI; use `NullableObject` + `adopt_object` |
| MoonBit `struct` as FFI | no stable layout; split fields or keep the struct in C |
| bitfields (`NSDecimal`) | no ABI |
| `va_list` | skip |
| `NSZone *` (`^{_NSZone=}`) | skip (already in Foundation toml) |
| calling / creating an IMP or C function pointer (`^?`) | `^?` arguments and returns are a raw `@Objc2Runtime.Ptr` (*Raw pointers on ObjC methods*); MoonBit can neither call nor make one. IMPs for `define_class` / `ClassDecl` are hand-written fixed-shape trampolines in runtime, other shapes go through `-forwardInvocation:` (*Implementing protocols and subclasses*) (root classes: `define_root_class` + stock `RootImp`) |
| `FuncRef` capturing into a Block | generated methods take/return `Block`; callers wrap with `block_void` / `block_id` / `block_id_idx_stop`. Per-signature `@?<…>` FuncRef types stay unparsed |
| unions as payload | follow objc2 (emit as struct or skip); do not invent a union ABI |
| `CF_CONSUMED` / `ns_consumed` | keep toml-skipped until we have consume/transfer |
| Cargo `std` / `no_std` / `unstable-*` / GNUstep features | not a MoonBit concept |

If generate writes `/* skip Class sel: unsupported … encode */`, that
method is **out** until someone extends emit. Do not reimplement it as
ad-hoc C in the Apple package.

### Struct pointer arguments (`emit_struct_ptr.mbt`)

`const CGAffineTransform *`, `CGRect *`, `NSRangePointer` (encode
`r^{CGAffineTransform=dddddd}` / `^{CGRect=…}` / `^{_NSRange=QQ}`) whose
pointee flattens through `type_split` (same rules as by-value structs) are
typed on **C functions and ObjC methods** (long-tail stubs; also struct-return
methods). The stub keeps the struct in a C local of the packed
`objc2_struct_<T>` typedef (byte-identical layout) and passes its address:

| kind | when | MoonBit | C stub |
| --- | --- | --- | --- |
| input | `const T *` (or Carbon `inX`), nonnull / unspecified | one value param (named struct or tuple) | pack, pass `&m` |
| optional input | `const T * _Nullable` | `m : (Double, …)?` (`T?` for one field) | `int32_t m_some` + fields; `NULL` when `None` |
| out | non-const `T *` | not a parameter; fields come back in the result | zeroed local, fields stored to TLS lanes (`objc2_set_lane_*`) |
| in/out | non-const Carbon `ioX` | fields in, fields back | pack, lanes after the call |

Result shape with outs: `void` + one out → the out value; `void` + several →
a tuple (`cg_rect_divide(...) -> (CGRect, CGRect)`);
otherwise `(ret, out0, …)` (`cg_rect_make_with_dictionary_representation(dict)
-> (Bool, CGRect)`, `attributes_at_index_effective_range(i) -> (Object?,
NSRange)`). `NSError **` methods raise `CocoaError`. ObjC stubs
publish the initial lanes before `OBJC2_TRY` so an exception leaves defined
values. Out lanes are 16 `f64` + 16 `i64` per call. A struct return plus
struct outs returns `(ret, out0, …)`: the return's fields keep lanes
`1..n-1` and the outs take the lanes after them (`LaneAlloc::starting`); only
the tuple form is emitted, no per-field accessors
(`glyph_range_for_character_range_actual_character_range(range) -> (NSRange,
NSRange)`). Out structs combined with C `T **` outs, or a completion-handler
async companion, still skip (the async companion is not emitted). A nonnull/unspecified `const T *` cannot
pass NULL; only `_Nullable` gets the `Option`.

Only `T *` spellings and Foundation `…Pointer` typedefs (`NSRangePointer`)
qualify. Pointer typedefs without `*` (`ComponentInstance`, `SndChannelPtr`,
`ProcessSerialNumberPtr`) are handles to records with dummy bodies and stay
`Ptr` / `CFType`.

Pointers that look like **C arrays** keep the old `CFType` / `Ptr` shape
(conservative `looks_like_struct_array`): `[` or `…Array` in the spelling
(`CGPoint buffer[]`, `NSRectArray`), plural names (`points`, `rects`,
`origins`, `bounds`), `buffer` / `array` / `list` / `values` in the name,
`_`-prefixed names (Accelerate `__C`), unnamed params, or a following
integer `count` / `…Count` / `num…` / `n`.

**Input arrays** (`StructArrayArg`, `emit_struct_ptr.mbt`): a `const T *`
whose pointee flattens to only `Double` / integer fields (no SIMD records),
or a numeric scalar (`d f i I s S q Q l L`; not `char`), followed by a
count-like integer is `Array[(f0, f1, …)]` (`Array[f0]` for one field /
scalars). A **lone** array's count disappears and is filled from
`.length()` (`cg_path_add_lines(path, m, [(x, y), …])`,
`cg_context_set_line_dash(c, phase, [4.0, 2.0])`,
`MTLRenderCommandEncoder::set_viewports_count(vps)`); a `_Nullable` lone
array passes NULL when empty. Several consecutive arrays sharing one count
(`CTFontDrawGlyphs(font, glyphs[], positions[], count, ctx)`,
`CGGradientCreateWithColorComponents(space, components, locations, count)`)
form a **group**: the count stays public (component lists are not 1:1) and
each array is checked to hold at least `count` elements (`abort`
otherwise); nullable group members are `Array[T]?`. Members other than the
one adjacent to the count must look like arrays by name
(`looks_like_struct_array`), so `const CGAffineTransform *m` stays a
single struct. `const CGFloat *` without a count (`CGColorCreate(space,
components)`) is `Array[Double]` (`?` when nullable). FFI: two borrowed
flat lanes `NAME_d : FixedArray[Double]` / `NAME_i : FixedArray[Int64]`
(element-major) plus `NAME_n` (`-1` = NULL); the stub `calloc`s `T[n]`
(freed by `__attribute__((cleanup))`) and fills it. Non-const buffers
(outputs) stay `Bytes` / `Ptr` and break a group.

### Nullable CF arguments

Argument nullability is kept in the IR for every pointer encode (`^…`), not
only `@`. A `_Nullable` CF (`…Ref`, `CFType` FFI) or named-opaque
(`@Objc2Runtime.CGColor`, `CVPixelBuffer`, …) argument is `T?` on the
public function / method; a private extern keeps the `CFType` / opaque FFI
type and `None` becomes `@Objc2Runtime.null_cftype()` /
`@Objc2Runtime.null_<t>()`. Directly bound C functions get a pure-MoonBit
wrapper (`objc2_ffi_<name>` extern + `pub fn <name>`). `CFAllocatorRef`
(when not `_Nonnull`) is emitted as an optional labelled parameter
`allocator? : @CoreFoundation.CFAllocator` (`None` → `null_cfallocator()`);
nonnull / unspecified CF args stay non-optional. Per-field struct-return accessors
(`cg_path_get_bounding_box_f0`) keep the raw FFI types; the tuple form takes the
`Option`. C-function `@` args are typed like method args: the class /
first emitted protocol (`NSString`, `@Metal.MTLDevice`), `T?` when
`_Nullable` (`None` → NULL); `id` and Network objects that only resolve
to the root class (`NSObject<OS_nw_endpoint> *`) stay `Object` (`Object?`
when nullable; `nw_*` get typed handles from `add_object_handles`).
**Dispatch handles** (`dispatch_handle_class`, `EMIT_SCHEMA` 126):
`dispatch_queue_t` (and `_main_t` / `_global_t` / `_serial_t` /
`_concurrent_t` / `dispatch_workloop_t`), `dispatch_data_t` and
`dispatch_group_t`, spelled bare or as `NSObject<OS_dispatch_x> *`, are
`@Dispatch.DispatchQueue` / `DispatchData` / `DispatchGroup` in every
framework package (`add_dispatch_externals`; not in `Dispatch` itself or
`Objc2Runtime`): method and C-function arguments, returns and Block
arguments (`NSOperationQueue::underlying_queue() -> @Dispatch.DispatchQueue?`,
`nw_connection_receive` → `(@Dispatch.DispatchData?, …)`). The handles are
hand-written in `Dispatch` (`from_object` / `as_object` / `adopt`), so the
import follows from the references. 544 typed positions (521 queue, 23
data) in 40 packages; no public `Object` queue / data parameter remains. Non-null `const char *` C-function args
are `String` (converted by `@Objc2Runtime.cstring`: UTF-8 + NUL); nullable
ones, and C strings in a function that also takes an encoding
(`CFStringCreateWithCString`, `-initWithCString:encoding:`), stay `Bytes`.
ObjC method `const char *` args follow the same rule (trampolines and
long-tail stubs).

### Inherited initializers

Subclasses get their superclasses' class methods (factories, `+new`) and
instance `-init…` returning `instancetype` from every superclass in the IR,
typed as the subclass (`TVTopShelfSectionedItem::init_with_identifier`),
unless they declare the selector or mark it unavailable. ObjC downcasts are
`@Objc2Runtime.cast[From, To](x) -> To?` (`isKindOfClass:`).

### Scalar out-pointers

Non-const scalar pointers become results (same TLS lanes as struct outs)
when they are `outX`, a trailing `bool *` / `BOOL *` / `Boolean *`
(`Boolean *` is re-encoded `^C`: clang encodes it as a C string `*`), or a
trailing run of two or more plain scalar pointers
(`EAGLGetVersion() -> (UInt, UInt)`). Names with size / len / count /
buf / data / bytes, `in` / `io` prefixes, and single non-bool pointers are
not results (see below).

### In/out scalar pointers (`Ref[T]`)

The remaining non-`const` pointers to one scalar (`UInt32 *ioDataSize`,
`Float64 *scale`, `Boolean *equivalent`, `CVAttachmentMode *`) are
`Ref[T]` publicly (`emit_inout.mbt`): the wrapper fills a C-width slot from
`r.val` (`@Objc2Runtime.ref_<k>_buf`), calls, and
`defer @Objc2Runtime.ref_<k>_back(…)` writes the result back. `_Nullable`
ones on C functions are `Ref[T]?` (`None` passes `NULL`); ObjC methods
always pass storage. Integer widths map to `Int` / `UInt` / `UInt16` /
`Int64` / `UInt64`, `float` / `double` to `Double`, `bool` / `Boolean`
to `Bool`.

Anything that may be an array stays `Bytes` (C would write past a one-slot
`Ref`): names ending in a count (`ioNumPackets`, `actualNameLen`) are
counts; otherwise buffer words (`buf`, `data`, `bytes`, `values`,
`glyph`, `str`, `ptr`, …), plurals, `UniChar *`, `T[n]` spellings, a
by-value count next to the pointer, or any by-value `max…` argument in the
call keep `Bytes`. `Boolean *` flags skip the array rules.

### Header constants, function pointers, names

- Object-like `#define K "text"` (no escapes) is `pub let K : String`;
  a header `static const` float / double (no symbol to bind) is
  `pub const K : Double` with the literal. `ConstIr.text` carries both.
- `^?` C function-pointer parameters are `@Objc2Runtime.Ptr`, not
  `CFType`: no MoonBit value is a valid C function, so callers pass
  `Ptr::null()` or a trampoline from a hand-written cover. ObjC method
  `^?` arguments and returns are `Ptr` too (*Raw pointers on ObjC methods*).
- Plural acronyms keep their `s` (`URLs` → `urls`, `IDs` → `ids`);
  `Is` / `As` after an acronym still start a word (`URLIsDirectory` →
  `url_is_directory`).
- `(BOOL, NSError *)` async companions return the `Bool`; only a non-nil
  error raises. Async companions are `raise @Objc2Runtime.CocoaError`:
  `moonbitlang/core/async` cancellation is a separate signal, not an
  `Error` (`catch` never sees it, `defer` runs), so it propagates through a
  typed companion unchanged. `AsyncBox::wait_*` are `noraise` / `raise
  CocoaError`; the wake-up pipe degrades to polling instead of raising I/O
  errors. `CocoaError::from_error` recovers the Cocoa error from an untyped
  `Error` (closures, task groups). Tests: `semantics_wbtest.mbt`,
  `Objc2Runtime/async_bool_error_test.mbt` (cancellation).
- `NSMutableArray<T *>` / `NSMutableDictionary<K *, V *>` / `NSMutableSet<T *>`
  use `NSMutableArrayOf` / `NSMutableDictionaryOf` / `NSMutableSetOf` the same
  way; `NSOrderedSet<T *>` uses `NSOrderedSetOf[T]`.
- `id` / `id<NSCopying>` collection elements (`NSDictionary<NSString *, id>`)
  use the root class on returns (`NSDictionaryOf[NSString, NSObject]?`;
  `get_as` recovers the value type). Arguments with `id` elements stay
  untyped.
- Typed closure results: a Block's result spelling (inline
  `NSComparisonResult (^)(id, id)`, or the one `clang_ir.c` records for
  typedef'd Blocks such as `NSComparator`) types the closure result as the
  enum newtype / option set / class.
- C functions annotated `CF_RETURNS_RETAINED` / `NS_RETURNS_RETAINED`
  (`IR_CACHE_SCHEMA` `hir29`, `EMIT_SCHEMA` `144`), or whose name contains
  `Create` / `Copy` (or `_create` / `_copy`) without `CF_RETURNS_NOT_RETAINED`
  and whose result is spelled `…Ref` / `CF…`, publish `CFRetained[T]?`
  (adopted at +1; `T` the named opaque, `CFType` for `CFTypeRef`); nullable
  Get results are `T?`. Raw `void *`, scalar, non-opaque struct, fixed-array,
  and pointer-to-pointer returns/params become `@Objc2Runtime.Ptr` (while CF
  `*Ref` / `CFTypeRef` / `CFPropertyListRef` and CF container `const void *`
  value/key parameters and element getters keep `CFType`/`IsCFType`, and
  `CFAllocatorRef` is `@CoreFoundation.CFAllocator`).
- `SEL _Nullable` arguments are `Sel?` (IR keeps `:` argument nullability).
- Every published `init…` (on a class that publishes `alloc()`) gets
  `Cls::new_with_…(args) -> Cls?` = `alloc` + `init…` (`emit_new_with.mbt`).
- Plain `void *` C arguments: buffer-like names are `Bytes`, raw pointers
  are `@Objc2Runtime.Ptr`, and ObjC KVO `void *context` parameters are
  `@Objc2Runtime.Ptr`.
- Lightweight generics (`emit_generic.mbt`): `NSArray<T *> *` →
  `NSArrayOf[T]`, `NSDictionary<K *, V *> *` → `NSDictionaryOf[K, V]`,
  `NSSet<T *> *` → `NSSetOf[T]` (nullable → `Option`) for method /
  property / foreign-category returns, method and setter arguments, and C
  function arguments and returns.
  - Elements: `T *`, `__kindof T *` or `id<P>` (one protocol, not
    `NSObject` / `NSCopying` / `NSCoding` …) naming an emitted or dependency
    class / protocol. Typedef'd arguments arrive canonical from `clang_ir.c`
    (`NSArray<NSURLResourceKey> *` → `NSArray<NSString *> *`).
  - Anything else stays untyped: `id` elements (`NSDictionary<NSString *,
    id>`), `id<NSCopying>` keys, nested generics, mutable collections,
    generic parameters (`ObjectType`). A return whose element class is not
    known falls back to the root class (`NSArrayOf[NSObject]`); an argument
    stays untyped.
  - Returns: the untyped body is wrapped (`NSArrayOf::from_nsarray`).
    Arguments: `rewrite_generic_args` retypes the sending form's parameter
    before Block / async wrappers are derived (they forward the typed
    value), and the body starts with `let keys : NSArray? = keys.map(fn(a) {
    a.as_nsarray() })`. `pub extern "C" fn` direct bindings are untouched.
  - Build arguments with `NSArrayOf::from_array`, `NSDictionaryOf::from_pairs`,
    `NSSetOf::from_array`; `as_nsarray()` / `as_nsdictionary()` / `as_nsset()`
    give the untyped view.
  - Test: `generic_wbtest.mbt` (`testdata/StructPtr.h`).
- `clang_ir.c` output changes need an `IR_CACHE_SCHEMA` bump (the cache
  key does not hash the extractor source).

### Typed Block closures (`emit_block.mbt`)

A method or C function whose Block parameter (`@?` with a signature in the
IR) maps to a runtime builder takes a MoonBit closure under its plain name;
the old `@Objc2Runtime.Block` signature is kept as `<name>_raw` (prebuilt
Blocks, `AsyncBox` / `AsyncStream` Blocks, `block_main_*` by choice):

```moonbit
NSTimer::scheduled_timer_with_time_interval_repeats_block(1.0, true, fn(timer) { … })
center.request_authorization_with_options_completion_handler(opts, fn(granted, err) { … })
arr.enumerate_objects_using_block(fn(obj, idx) { … ; false })   // true = stop
```

- Closure parameters come from the Block argument spellings: a known class
  (or `id<Proto>`) is that type, `_Nonnull` drops the `?`
  (`NSTimer * _Nonnull` → `NSTimer`), bare `id` is `Object?` / `Object`,
  `NSError *` is `@Objc2Runtime.CocoaError?` (`CocoaError::from_object`),
  `BOOL` → `Bool`, `NSInteger` → `Int64`, `NSUInteger` → `UInt64`,
  `int32_t` / `uint32_t` → `Int` / `UInt`, `double` / `float` → `Double`,
  `uint8_t` → `Byte`, `unichar` / `uint16_t` → `UInt16`, `int8_t` /
  `int16_t` → `Int`, by-value structs → the named value struct
  (`NSRange`, `CGRect`, `CMTime`, … from `values.mbt`) or a tuple, named
  CF-style opaques → their type (`@CoreMedia.CMSampleBuffer`, typed like
  method arguments; the opaque is generated even when only a Block names
  it), the `CF*` family → `@Objc2Runtime.CFType`, `void *` and struct
  pointers → `@Objc2Runtime.Ptr`. Pointer arguments are borrowed (+0) for
  the call; other scalar / `char *` pointers, `void **` and `CFTypeRef *`
  are `Ptr` too, and a true `const char *` is its UTF-8 `Bytes` (copied).
  One `BOOL *stop` (any position, on a `void` or `BOOL` Block) becomes the
  closure's `Bool` result (`true` stops); on a `BOOL`-returning Block
  (`indexOfObjectPassingTest:`) the closure returns the result and gets a
  trailing `Ref[Bool]` to set for stopping. An `NSError **` argument makes
  the closure `raise @Objc2Runtime.CocoaError`: the builder catches it, parks
  the `NSError` in out-id slot 3 (`block_error_out`; a `Thrown` exception
  becomes an `NSError` with the exception name as domain) and the invoke
  stores it autoreleased through the pointer and returns nil / `NO` / 0
  (`QLPreviewReply` drawing Blocks, `TKSmartCard::in_session_with_error_execute_block`).
  Returns: `void`, `id` (`Object?`), `BOOL`, `NSInteger`, `NSUInteger`
  (`UInt64`), `int` / `uint32_t`, `double`, `float`, `void *`, and
  (generated builders) by-value structs (`CGRect (^)(…)`: the builder writes
  each flattened field to TLS lane `k` with `set_lane_f64` / `set_lane_i64`
  and the invoke rebuilds the struct from `objc2_lane_*`), `CF…Ref` /
  named opaques / pointers (handed back at +0 like C; keep the object alive).
- Result spellings: `clang_ir.c` appends the Block's return type spelling
  as an odd trailing segment to non-void Block encodes
  (`@?\tret\t(enc\tspelling)*\tret spelling`), so typedef'd Blocks
  (`NSComparator` → `NSComparisonResult`, `ViewProvider` → `NSView`)
  get typed enum / class results like inline `(^)` spellings.
  `parse_block_sig` pairs only the argument segments,
  `block_sig_ret_spelling` reads the tail, and `widen_block_encode` keeps a
  tail both union slices agree on (encodes without one still parse).
  Blocks with up to 8 arguments keep their signature (was 4), and a
  no-prototype `(^)()` (`MPSGraphControlFlowDependencyBlock`) counts as no
  arguments.
- Shapes: every `block_*` builder in `Objc2Runtime/object.mbt` (`void`,
  `id`…`id_id_id`, `bool_id`, `i64_id`, `id_idx_stop`, `id_id_stop`,
  `comparator`, `predicate`, the `*_ret_*` value Blocks, …) is used as is.
  Any other shape whose lanes are all supported gets a **generated
  per-package builder** (`emit_block_gen.mbt`): a private
  `objc2_blk_<ret>_of_<args>` in the package's `.generated.mbt` (an
  `extern "C"` taking a `FuncRef` + the closure, like `block_id_id`, plus a
  wrapper returning `Block?`) over `objc2_<pkg>_blk_<ret>_of_<args>` in its
  `.generated.m`, deduplicated per package by shape key; the package prefix
  keeps two packages from defining one symbol. The C mirrors `runtime.m`:
  a static descriptor (runtime `objc2_block_copy_helper` /
  `objc2_block_dispose_helper`, clang-style signature with argument slots
  rounded up to 4 bytes and `BOOL` as `B` / `c` per `__OBJC_BOOL_IS_BOOL`),
  an invoke taking the real C argument types that holds the MoonBit lock,
  runs in an `@autoreleasepool`, wraps `id` arguments
  (`objc2_wrap_returned(…, OTHER)`), widens narrow scalars to `Int` /
  `Double` lanes, splits by-value structs into their flattened field lanes
  (rebuilt with `split_build` in MoonBit), and hands `id` results back
  retained-then-autoreleased (`objc2_block_take_result` +
  `objc2_autorelease_ptr`), like the runtime `*_ret_id` Blocks. The C is
  emitted for every shape of the IR (a C-only union slice must still define
  what slice A's MoonBit calls); the MoonBit builder only for shapes a
  wrapper calls. Coverage on the full SDK union (`: @Objc2Runtime.Block`
  parameters of non-`_raw` public functions): 634 → 145 → 66. Still
  raw-only:
  - nested Block arguments (49: CarPlay `CPListItem` / `CPMapPanelItem`
    handlers 16, `NSItemProvider` load / preview handlers 9, `NSDocument` /
    `NSFilePresenter` / `NSFileCoordinator` accessors 7, `HKObserverQuery` 4,
    `MPMediaItemAnimatedArtwork` 4, `UIDeferredMenuElement` 3,
    `UICloudSharingController` 2, `UIContextualAction`, `NSProgress`,
    `NSBackgroundActivityScheduler`, `XCTestCase`);
  - a `BOOL *` that is not a stop flag (9: `OSStatus` render Blocks of
    `AVAudioSourceNode` / `PHASEPullStreamNode`, `BOOL *isSilence`);
  - C arrays by value (3: `uuid_t` in `ar_*`, `nw_ethernet_address_t`);
  - a `SEL` argument (1: `UIControl::enumerate_event_handlers`);
  - SIMD vector records (1: `SKFieldForceEvaluator`);
  - `cg_bitmap_context_create_adaptive` (3): one of its Block arguments is
    published as a CF opaque, so the positional Block match gives up;
  - other `id *` arguments (none in the SDK today) and Blocks with more
    than 8 arguments.
  Test: `block_gen_wbtest.mbt`; the C ABI is exercised by
  `Foundation/block_gen_test.mbt` (NSIndexSet / NSString enumerations with
  `NSRange` lanes and `BOOL *stop`, `NSPredicate` / `NSExpression` value
  returns, `indexOfObjectPassingTest:` with the `Ref[Bool]` stop).
- Threads: completion handlers (the async-companion selector / argument
  names, on a method without a `queue` argument) use `block_main_*` when the
  shape has one (`void`, `bool`, `i64`, `id`, `id_id`, `id_id_id`,
  `bool_id`, `id_bool`, `i64_id`): the closure runs on the main queue, like
  the async companions resume on the main coroutine, so it may touch UI and
  `@async` state. Every other Block uses the inline `block_*` builder and
  runs synchronously on whatever thread invokes it, holding the MoonBit lock
  (enumerations, comparators, timers, `addOperationWithBlock:` on a
  background queue). A completion handler whose shape has no
  `block_main_*` (a generated shape, or a runtime one without a main variant
  such as `block_f64`) gets a generated **main-queue builder**
  (`objc2_blk_main_<key>`, `method_block_completion`): its invoke calls the
  inline half (`_call`) directly on the main thread; elsewhere it copies the
  arguments into a C packet without the MoonBit lock (ids retained,
  `CF…Ref`s CFRetained, `const char *` duplicated, scalars and structs by
  value) and `objc2_block_main_hop` (runtime.m) copies the Block and runs
  `_run` on the main queue, which takes the lock, calls the closure and
  releases the packet. Shapes that cannot outlive the call stay inline:
  borrowed `Ptr` / named-opaque arguments (`CMSampleBufferRef`,
  `CGImageRef`, `SecTrustRef`: about 20 completion handlers), `BOOL *stop`
  and value-returning Blocks. As with `block_main_*`, a closure that runs
  after the handler returned must not rely on arguments that are only valid
  during the call (a temporary file URL). Use `<name>_raw` with another
  builder to choose. Test: `block_main_wbtest.mbt`; the hop is exercised by
  `Foundation/block_gen_test.mbt` (`NSItemProvider` in-place load: a raw
  inline Block sees the background callback, the typed closure runs on the
  main thread).
- Async companions forward to `<name>_raw` and take typed closures for their
  other Block parameters (`UIView::animate_with_duration_animations_async(0.3,
  fn() { … })`).

### Apple documentation links

`node scripts/fetch-doc-links.mjs` writes the gitignored
`Objc2Tools/doc-links.tsv` from developer.apple.com's public navigator
index: symbol names and page paths only, no documentation text. With the
file present, generation appends `/// Docs: <url>` as the last doc line to every
class, method, function and constant it can match. That covers about 97% of
the generated API, apart from plumbing (`as_*`, `adopt`, …). Matching uses
the Objective-C names from the index (`method:NSWindow
-makeKeyAndOrderFront:`). Getters, `isX` getters and `setX:` setters fall
back to the property's page. Inherited methods fall back to the superclasses
the unit knows, then `NSObject` (the `ObjectiveC` index). Only SDK units get
links (fixture goldens stay stable), and the table digest is part of the emit
stamp. Without the file, output is unchanged.

### Pointer-to-scalar-pointer returns

`float * const *` / `int16_t * const *` returns (`^^f`, `^^s`, `^^i`, …;
`-[AVAudioPCMBuffer floatChannelData]`) are `@Objc2Runtime.Ptr`; read a
channel with `@Objc2Runtime.ptr_read_ptr(p, i)` and its samples with
`ptr_read_bytes` / `ptr_write_bytes`. `^^v` and `^^{…}` stay out-params.

### Struct outs combined with other outs

- A C function with struct / scalar pointer outs **and** one pointer out
  plus a status return (`AUGraphNodeInfo`, `SecAccessCopyOwnerAndACL`,
  `CMSDecoderCopySignerStatus`) returns `(slot, out…)`: the stub publishes
  the lanes right after the call (before the status check) and returns the
  slot. Struct / scalar outs are classified on the in-args, the list the
  stub's params and lanes use.
- Two or more pointer outs (`emit_multi_out.mbt`) next to struct / scalar
  outs (`FSFileOperationCopyStatus`) return `(slot0, slot1, …, struct…)`:
  the pointer slots keep lanes 1..k-1 and the struct lanes start at
  `multi_out_lane_end` (k); the stub publishes them right after the call.
- A raw pointer / CF / opaque result (not an object, not `Create` / `Copy`)
  next to several pointer outs (`JSObjectMakeDeferredPromise`) is the
  tuple's first element; every slot rides lanes 1..k.
- An ObjC method returning a struct with `id *` outs
  (`-checkGrammarOfString:…details:`) publishes only the tuple form: `_pack`
  stashes the outs after the call; the wrapper takes `Out[T]` parameters and
  fills them after reading the lanes.

### Named opaque owners

A third pseudo function, `@opaque:SecKeyRef`, is emitted for every typedef
whose type encodes as a struct pointer (or as `void *` when it is spelled
`…Ref`: `CMBufferRef`, `VTSessionRef`, `SecTransformRef`), carrying the framework of the header
that declares it (umbrella name: `CarbonCore` types are `CoreServices`). When
two frameworks typedef the same name, the one the name starts with wins
(`IOSurfaceRef` is re-declared in CoreGraphics' `CGDisplayStream.h`).

`Objc2Tools/opaque-owners.tsv` (checked in) maps each named opaque to its
defining package and declaring package. Every emit reads it, so serial,
partial and `-j` runs agree, and the emit stamp includes it. A full generate
recomputes it and rewrites the file when it changed; then **run generate once
more** to apply it (the tool prints a note). The rule:

- defined in the declaring package (`SecKey` → Security, `CVPixelBuffer` →
  CoreVideo, `CGContext` → CoreGraphics, `CMFormatDescription` → CoreMedia,
  `AXUIElement` → ApplicationServices) when every package whose generated or
  handwritten MoonBit names it (plus every owner of a subtype that upcasts to
  it) may import that package: dependency closure or a strictly earlier topo
  wave, the rule class references follow, so imports stay acyclic;
- otherwise it stays in `Objc2Runtime`; the 4th TSV column lists the
  packages that blocked a move;
- a C ref whose name a type of its package already has keeps its `Ref`
  (`JSContextRef` next to the `JSContext` class, `IOBluetoothDeviceRef`,
  `ODNodeRef`), as Swift does; the 5th TSV column holds that MoonBit name;
- a typedef that a macro spells out (`CP_OBJECT_DECL(cp_drawable)`) belongs
  to the framework where the macro is used (libclang expansion location);
- a name that stays in the runtime but has a declaring package is
  re-exported by it (`pub using @Objc2Runtime { type … }`), so `@Owner.T`
  always works. No opaque is handwritten in the runtime any more
  (`CGColor`, `CGImage`, `CMSampleBuffer`, `SecIdentity` are generated
  into CoreGraphics / CoreMedia / Security like the rest); runtime helpers
  that once named one take `CFType` (`AsyncBox::wait_cf_i64_i32_error`);
- names with no such typedef in a framework package (libc / mach /
  `dns_sd` / `xpc` handles, CSSM `…_PTR` struct pointers, CoreMIDI and ATS
  integer refs, AddressBook) stay in the runtime: 62 of 418.

References are `@Owner.T` (bare inside the owner, via `localize_pkg_refs`),
and so are the `@Owner.null_t()` / `@Owner.adopt_t()` helpers. A package's
`opaques.generated.mbt` is a real (gitignored) file written by the finalize
pass, and its `@Pkg` references count for its `moon.pkg` imports.

### CF subtype and protocol upcasts

`clang_ir.c` emits two kinds of pseudo functions next to `@sym:`:
`@typedef:CVPixelBufferRef` (return spelling = the underlying `…Ref` typedef,
only typedef→typedef aliases of CF-style opaques) and
`@conforms:Class:Proto` (one per adopted protocol of an interface / category).
Emit never turns them into functions. In each `<Pkg>/opaques.generated.mbt`,
every named opaque gets `as_<base>` for each ancestor along typedef chains
and shared `__` / `opaque` struct tags (`CVPixelBuffer::as_cvimagebuffer`,
`CVPixelBuffer::as_cvbuffer`, `CVImageBuffer::as_cvbuffer`,
`CMVideoFormatDescription::as_cmformatdescription`), plus the old `Mutable`
rule; a subtype of a genuine CF type is `IsCFType` too. Seeding from the
existing file keeps relations across emit-stamp hits. ObjC classes get
`as_<protocol>` for protocols they (or a superclass in the same IR) adopt
when the protocol is emitted in the same package or comes from a
`required-crates` package (`CALayer::as_camediatiming`). Other cross-package
protocols are skipped so emit never needs a new `moon.pkg` import (those can
cycle, e.g. UIKit and AppKit);
`NSObject` and names already taken (`as_<super>`, methods) are skipped.
Downcasts (`CVBuffer` → `CVPixelBuffer`) are not generated.

### Typed enums (`emit_enum_structs`)

A plain enum group (`ConstIr.group` non-empty, `options = false`, upper-case
identifier, integer underlying type other than `char`) is a newtype over the
type its constants were published with (`const_mbt_decl`: `NSInteger` →
`Int64`, `NSUInteger` → `UInt64`, `uint32_t` / plain C `enum` → `UInt`,
`int` → `Int`, `uint16_t` → `UInt16`):

```moonbit
#derive(Eq, Hash, Compare, Debug)
pub(all) struct NSApplicationActivationPolicy(Int64)
pub fn NSApplicationActivationPolicy::accessory() -> NSApplicationActivationPolicy
pub const NSApplicationActivationPolicyAccessory : Int64 = 1L   // raw, for `match x.0 { … }`
```

- Cases are `Group::snake()` with the options naming rule (Swift-style: the
  words shared with the group are dropped; `NSOrderedAscending` →
  `NSComparisonResult::ordered_ascending()`). MoonBit `const` cannot hold a
  struct, so the C-named constant stays a raw `pub const` / `pub let` (usable
  as a `match` pattern on `.0`, or wrapped: `Group(K)`).
- Arguments, returns and properties whose typedef spelling is the group take
  the newtype (trampolines, long-tail stubs, C functions). Anonymous enums,
  `#define`s and `char`-sized enums stay plain (`NSStringEncoding` is an
  `NSUInteger` typedef over an anonymous enum, so it stays `UInt64`).
  Block *returns* take the newtype (the Block encode records the result
  spelling: the `sort_using_comparator` closure returns
  `NSComparisonResult`). By-value struct fields are typed (*Typed struct
  fields*).
- The payload type is only known to the declaring package (a use site's
  encode can differ in signedness: `enum CGRectEdge` args are `i`, its
  constants `unsigned int`). Each newtype implements
  `@Objc2Runtime.CEnum` (`to_raw` / `from_raw` over `Int64`); wrappers
  convert with `@Objc2Runtime.enum_to_i64` / `enum_to_i32` and
  `(enum_from_i64(x) : T)` / `enum_from_i32`.
- Cross-package: the `known` map scans `pub(all) struct` (and
  `own_emitted_classes` lists enum groups), so a dependency's group arrives in
  `config.external_class` and is spelled `@Foundation.NSQualityOfService`;
  a group outside the dependency closure stays an integer.
- `sync_pkg_moon_pkg` adds `moonbitlang/core/debug` to a package whose
  generated text extends `@debug.Debug`.
- Test: `typed_enum_wbtest.mbt` (`testdata/TypedEnum.h`).

Beyond by-value arguments (`emit_typed_scalar.mbt`, test
`typed_scalar_wbtest.mbt` on the same fixture):

- **Cross-package option sets.** `own_emitted_classes` registers each
  `NS_OPTIONS` group in the `known` map as `options:<Group>`
  (`generated_owned_classes` reads the `pub enum <Group> {}` phantom back
  for partial / `-j` runs). `set_option_groups` maps a dependency's group
  to its qualified tag, so an AppKit method taking `NSStringCompareOptions`
  is `@Objc2Runtime.Bitflags[@Foundation.NSStringCompareOptions]`. The
  prefix keeps option groups apart from class / enum-newtype names in that
  shared map (`set_enum_groups` skips it). Outside the dependency closure
  (or an earlier wave) the group stays an integer.
- **Block closure parameters.** A Block argument whose spelling is an enum
  or options group (`@?\tv\tq\tNSAppPolicy`) is that type in the typed
  closure: `handler : (NSAppPolicy) -> Unit`, converted from the builder
  lane (`enum_from_i64`, `Bitflags::from_bits`; native `UInt64` lanes of
  `block_u64` / `block_id_idx_stop` reinterpret first, `u32` lanes
  zero-extend).
- **In/out scalar pointers.** `CVAttachmentMode *` is
  `Ref[CVAttachmentMode]` (`Ref[Bitflags[G]]` for options; `?` for a
  nullable C-function pointer): the wrapper copies through a raw
  `Ref[<lane>]` around `ref_<k>_buf` / `ref_<k>_back` and a second
  `defer` writes the typed value back.

`NSOperatingSystemVersion` is a named Foundation struct
(`major_version` / `minor_version` / `patch_version`, `Foundation/values.mbt`):
`NSProcessInfo::operating_system_version()` returns it and
`is_operating_system_at_least_version` takes it.

### Plain-C libraries (`snake_t` names, pointer arrays)

libSystem and C frameworks (`Network`, `EndpointSecurity`, `Hypervisor`,
`Compression`, `XPC`, `os`, `vmnet`, `Accelerate`) spell types in
`snake_case_t`. They get the same typed surface as `NS_ENUM` / `CF` APIs:

- **Enums.** A lower-case enum typedef becomes a PascalCase newtype
  (`nw_connection_state_t` → `NwConnectionState`, `es_return_t` →
  `EsReturn`, `compression_algorithm_t` → `CompressionAlgorithm`); flag
  enums become `Bitflags[...]`. Case methods drop the shared snake prefix
  (`NwConnectionState::ready()`, `EsReturn::success()`,
  `CompressionAlgorithm::lzfse()`); the raw constants stay `pub let` /
  `pub const`. (`snake_group_pascal`, applied in `TranslationConfig::apply`.)
- **Opaque handles.** `es_client_t *` over an incomplete
  `struct es_client_s` is the named opaque `EsClient` (same as a pointer
  typedef such as `cp_drawable_t`), not `CFType`: no `IsCFType` bound, no
  CF ownership implied. (`snake_struct_typedef_ptr`.)
- **Pointer arrays are inputs.** A non-const `T **` is normally an out-param
  lifted into the result. Arrays of pointers the caller fills are not:
  `in…` / `io…` names whose inner pointers are `_Nonnull`
  (`BNNSNDArrayDescriptor *_Nonnull *_Nonnull in_delta`,
  `AudioBufferList * _Nonnull * _Nonnull ioOutputBufferLists`), and any
  argument pinned with `fn.<C name>.arguments.<index>.direction = "in"` in
  `translation-config.toml` (`BNNSClipByGlobalNorm` `dest`,
  `vDSP_biquadm` `__Y`). They stay `Ptr` parameters.
  (`TranslationConfig::mark_input_ptr_arrays`.)
- **C object handles** (`typedef.nw_connection_t.renamed = "NWConnection"`;
  Network, ARKit's C API, Security's `sec_*_t`, XPC sessions): a distinct
  `pub struct T(Object)` per typedef; every C function over it becomes a
  method (`c.send(…)`), a constructor (`nw_x_create_y` → `T::y`) or a
  type-level function (`ar_world_tracking_provider_is_supported` →
  `WorldTrackingProvider::is_supported`); a receiver whose name has no
  handle prefix keeps it minus the library prefix
  (`opts.tcp_options_set_no_delay`). The `Object` free functions (and
  their `_raw` Block twins) then lose `pub`: the public API speaks only
  in handles.
- **Frameworks missing from a whole SDK slice** (IOSurface / Metal /
  MediaAccessibility on watchOS, SensorKit on visionOS): every C function of
  that unit goes through `objc2_weak_symbol` (`absent_fns`), so packages
  importing it (AVFoundation) still link there. Unlike `weak_fns` the
  MoonBit side is not guarded: calling one where the framework is missing
  aborts in `objc2_symbol_missing` with the symbol name.
- **Release slots take the handle.** `gss_release_oid_set(OM_uint32 *,
  gss_OID_set *)`, `UCDisposeCollator(CollatorRef *)`,
  `ATSFontIteratorRelease(ATSFontIterator *)`: a release / dispose / destroy /
  delete / free function's `Handle *` is the slot it clears, not a result.
  MoonBit passes the handle (`gss_release_oid_set(minor, set)`); the C
  wrapper passes `&handle` (`release_slot_pointee`, `active_handle_slots`).
  Error outs (`CFErrorRef *`) and `T **` handles (`IOCFPlugInInterface **`)
  are left alone.

### Struct shapes (recent)

- Fixed C arrays inside structs (`{?=[16q]}` MPSNDArrayOffsets, `{?=[3C]}`
  MIDI2DeviceInfo) flatten one lane per element (≤ 16 lanes).
- Structs of SIMD fields have an empty `@encode` body (`{GKBox=}`, `{?=}`,
  `{GKTriangle=[3]}`). `clang_ir.c` appends `\t<type>|<field>` per field
  (`enrich_record_encode`); `record_split` declares `objc2_rec_<Name>` with
  canonical `<simd/simd.h>` member types and passes it by value, so the
  compiler picks the ABI (HVA registers or memory).
- `scripts/check-stubs.sh` compiles every package's stubs for macOS and the
  iOS Simulator (`moon check` does not compile C); `ci.sh` runs it.
- Pointer fields (`{?=QQ^v}` NSHashEnumerator, `{?=I^{__CFDictionary}}`
  CGContentToneMappingInfo, function-pointer tables `{?=^?^?^?^?^?}`) are
  one address lane each: `Int64` in the FFI, `@Objc2Runtime.Ptr` publicly
  (`ptr_from_addr` / `ptr_addr`). `struct_layout_encode` reduces
  `^{…}` / `^?` to `^v` before parsing. Struct *pointer* arguments whose
  pointee has a pointer field (`FSEventStreamContext *`) stay opaque.
- Mixed scalar structs flatten up to 32 leaves (`CVTimeStamp` has 17): by-value
  arguments take one FFI parameter per field; returns wider than the 16 TLS
  lanes publish per-field accessors.

### Raw pointers on ObjC methods (`emit_raw_ptr.mbt`)

- `^?` C function pointers are `@Objc2Runtime.Ptr` as ObjC method arguments
  and returns, like C-function `^?` arguments:
  `NSMutableArray::sort_using_function_context(compare : Ptr, context : Bytes)`,
  `NSObject::method_for_selector(sel) -> Ptr`, the `NSPointerFunctions`
  function properties. Callers pass `Ptr::null()` or a C trampoline from a
  hand-written cover; a returned `IMP` is only callable from C. Inherited
  copies of `^?`-returning class methods are still not repeated on every
  subclass (`config.mbt`).
- Pointer-to-pointer arguments (`T **`, `const T **`, `char **`; not `id *`)
  cross as `Bytes` and reach Apple through `objc2_bytes_or_null` (empty →
  `NULL`). A single slot is `Ref[@Objc2Runtime.Ptr]` publicly
  (`ref_ptr_buf` / `ref_ptr_back`): `NSInputStream::get_buffer_length`,
  `NSView::get_rects_being_drawn_count`,
  `NSBitmapImageRep::get_tiff_compression_types_count`,
  `SFAuthorization …authorized_rights : Ref[Ptr]`. A `char **` named as a
  table (`planes`, `data`, other plurals) stays `Bytes` holding the
  pointer table: `NSBitmapImageRep::new_with_bitmap_data_planes_…(Bytes::new(0), …)`
  passes `NULL` so AppKit allocates.
- `Ptr::from_addr` / `Ptr::addr` (`ptr_from_addr` / `ptr_addr`) convert
  between a pointer and its address.
- Test: `raw_ptr_wbtest.mbt` (`testdata/RawPtr.h`).

### Typed struct fields (`emit_struct_fields.mbt`)

- `clang_ir.c` (`enrich_record_encode`) appends `\t<field spelling>|<field
  name>` to a by-value struct encode whose fields include a C enum type
  (canonical `CXType_Enum`: `NS_ENUM`, `NS_OPTIONS`, `CF_ENUM`, plain
  `enum`), the same tail SIMD records carry:
  `{?=I^{__CFDictionary}}\tCGToneMapping|method\tCFDictionaryRef|options`.
- `struct_split` parses only the head (`struct_layout_encode`), so ABI
  keys, layouts and named structs are unchanged. `type_split` falls back
  from `record_split` (SIMD only) to `typed_struct_split`, which retypes
  each one-leaf integer field whose spelling names a known group with the
  argument resolution (`typed_scalar_of`): the field's `pub_ty` becomes the
  enum newtype or `Bitflags[G]` (cross-package groups qualified).
  `field_from_ffi` / `field_to_ffi` convert (unsigned lanes zero-extend);
  FFI parameters and lanes keep their integer types. Tuples, struct
  pointer in/outs, struct arrays and generated Block builders all go through
  those two functions.
- Examples: `cm_tag_make_with_s_int64_value(…) -> (CMTagCategory,
  CMTagDataType, UInt64)`, `CMDeviceMotion::magnetic_field() -> (Double,
  Double, Double, CMMagneticFieldCalibrationAccuracy)`,
  `AVAudioTime::audio_time_stamp` (`Bitflags[@CoreAudioTypes.AudioTimeStampFlags]`),
  `cg_context_get_content_tone_mapping_info(c) -> (CGToneMapping, Ptr)`.
- Named structs keep their hand-written type. `CMTime.flags` is
  `@Objc2Runtime.Bitflags[CMTimeFlags]` (`CoreMedia/values.mbt`; the
  `named_struct` literal converts). No other hand-written value struct has
  an enum field.
- Not typed: enum fields of a nested struct field (`AVCaptionPoint`'s
  `AVCaptionDimension.units`: only top-level fields carry spellings),
  `char`-sized enums, anonymous enums.
- Test: `raw_ptr_wbtest.mbt`. `clang_ir.c` output changed: `IR_CACHE_SCHEMA`
  `hir22`.

### Idiom post-passes (`idiom.mbt`)

Run by `translate_unit` on the finished package text, before
`localize_pkg_refs` (types still `@Pkg.Name`). Both read single-line
`pub [async ]fn` headers, which every emitter writes.

- `rewrite_nsstring_params`: each non-optional `NSString` parameter (not
  `self`) becomes a type parameter bounded by `@Foundation.ToNSString`
  (`String`, `NSString`, `NSMutableString`; the trait is hand-written in
  `Foundation/nsstring.mbt`), and the body starts with
  `let p = p.to_nsstring()`, so the rest of the emitted body is unchanged:
  `win.set_title("Hi")`. `NSString?` stays (a bare `None` would leave
  the type parameter unresolved). ~24k functions; `moon check` time did not
  change measurably (full tree, cold: 17.3 s before, 16.3 s after).
- `add_cf_receiver_methods`: for `pub fn <type_snake>_<rest>(p : T[?], …)`
  where `T` is a named CF opaque this package owns (`opaque-owners.tsv`),
  also emit `pub fn T::<rest>(self : T, …)` forwarding to it (`Some(self)`
  for a nullable first parameter): `ctx.fill_rect(r)`,
  `img.width()` (a leading `get_` is dropped unless taken). Longest owned
  prefix wins (`cg_color_space_*` → `CGColorSpace`). Never shadows a
  generated / hand-written method or an opaque builtin (`as_*`, `from_*`,
  `equal`, …); `retain` / `release` stay free functions. CoreFoundation's
  own types are named opaques too (`s.length()`, `arr.count()`), since
  `EMIT_SCHEMA` `93`. `_status` raw forms whose raising function exists are
  skipped.
- Test: `idiom_wbtest.mbt`. `EMIT_SCHEMA` `87`.

- `rewrite_cftype_params` (after the two above): a non-optional parameter of
  type `CFType` becomes `[S : @Objc2Runtime.IsCFType]` (any typed CF value:
  `cf_get_type_id(s)`, `cf_equal(a, b)`), and one of type `CFArray`,
  `CFDictionary`, `CFString`, `CFData`, `CFSet`, `CFBag`, `CFBitVector`,
  `CFCharacterSet`, `CFAttributedString` becomes `[S : @CoreFoundation.AsCFX]`
  (hand-written in `CoreFoundation/upcast.mbt`, implemented by `CFX` and
  `CFMutableX`), so a mutable value passes where C takes the immutable ref.
  The body re-binds (`let p = p.as_cftype()`). `pub extern "C" fn`s with such
  parameters become a private `objc2_cfp_<name>` extern plus a `pub fn`
  wrapper that keeps the docs. Optional parameters stay concrete
  (`Some(x.as_cftype())`): a bare `None` would leave `S` unresolved.

- `rewrite_error_methods` (`idiom_error.mbt`, first): sync Cocoa
  `NSError **` methods. A nullable object result follows Swift's
  `null_result` rule: `-> T raise CocoaError` instead of `T? raise` (the body
  ends `@Objc2Runtime.nil_result(value)`; a nil without an `NSError` raises
  `__objc2.missingError`). The macOS / iOS SDKs mark no nullable-object method
  `swift_error(nonnull_error)`, so there is no exception list. `new_with_…`
  and `_raw` / closure wrappers whose result is such a call follow. Then
  `Type::m_error` / `Type::m_and_return_error` is renamed `Type::m` when no
  generated or hand-written `Type::m` exists (29 keep the suffix:
  `AVAudioEngine::connect_to_format` vs `connect_to_format_error`), and every
  `Type::m` token in the package follows. CF `CFErrorRef *` functions
  (`error_model.mbt`) keep `T?`.
- `rewrite_completion_names` (second): a sync `Type::m_completion_handler` /
  `_with_completion_handler` / `_completion` / `_reply` … whose last argument
  is a closure becomes `Type::m` (its `_raw` Block form `Type::m_raw`), the
  same stem as the `m_async` companion (`strip_completion_suffix`). Kept when
  `Type::m` (or `m_raw`) is taken.
- `rewrite_trailing_optionals` (`idiom_optional.mbt`, third): the trailing run
  of nullable (`p : T?` → `p? : T`) and option-set (`p : Bitflags[X]` →
  `p? : Bitflags[X] = Bitflags::empty()`) parameters of `Type::` methods
  becomes optional labelled arguments: `win.make_key_and_order_front()`,
  `dev.new_buffer_with_length_options(64UL)`, `f(url, cfg=c)` /
  `f(url, cfg?=maybe)`. Free (C) functions stay positional (Swift gives C no
  defaults either), as does a lone argument that is an option set
  (`attrs.is_valid(attr)`), a setter's (`set_*`), or one the name ends with
  (`init_with_url(url)`, `request_authorization_with_options_async(opts)`).
  `((A) -> B)?` is a nullable closure; `(A) -> B?` is not. Calls inside the
  package (`Cls::init_…(objc2_allocated, …)` from `new_with_…`, `_raw`
  forwarding) are rewritten to `p?=arg` / `p=arg`. `rewrite_nsstring_params`
  and `rewrite_cftype_params` skip `p? :` parameters.
- `add_labelled_forms` (`idiom_labels.mbt`, fourth): Swift-style argument
  labels. The class emitter records `Type::method` → selector
  (`active_method_selectors`, reset per unit; `rename_method_tokens` keeps it
  in step with the renames above). For a method with ≥ 2 non-receiver
  arguments whose selector pieces match them one to one (a trailing `error:`
  piece and the closure piece of `_async` dropped), the base is the first k
  pieces and the rest label their arguments: `p : T` → `label~ : T`,
  `p? : T` → `label? : T` (body re-binds `let p = label`; keywords get
  `_`: `defer_`). `new_with_…` follows its `init…` (`new_with_content_rect`),
  `_raw` / `_async` follow their main method. Round k = 1, 2, 3; a base
  must be free in the generated and hand-written code; methods sharing a
  base: the one whose labels extend all others' with optional extras owns it
  (the others keep their names), else the single one with the fewest
  labels (the others retry with k + 1); a tie keeps every long name. The
  long name stays one release as a `#deprecated` wrapper
  (`DEPRECATED_LONG_NAMES`); calls in the package are rewritten to labels.
  Tests: `idiom_labels_wbtest.mbt`. `EMIT_SCHEMA` `107`–`113`. Whole
  tree (326k `Type::` methods): 24924 relabelled; names > 40 chars 38818 →
  27400 (15361 of the rest have ≤ 1 argument). The wrappers cost +6.4 %
  generated size (176.4 → 187.5 MB) and +6 % cold `moon check` user time
  (90.1 → 95.8 s); without them the pass is size / time neutral.
- `add_object_handles` (`idiom_handles.mbt`, before
  `rewrite_trailing_optionals`): Objective-C object typedefs the package
  config renames (`typedef.nw_connection_t.renamed = "NWConnection"`, read
  into `typedef_renamed`) become distinct handles,
  `pub struct NWConnection(Object)` with `as_object` / `from_object`, when
  a C function of the unit spells one (`nw_connection_t` or its ObjC
  expansion `NSObject<OS_nw_connection> *`, encode `@`; the emitter keeps
  the unit's `FnIr`s in `active_fn_irs`). Each `pub fn` / `pub extern "C"
  fn nw_<x>_…` whose non-null first argument is `nw_<x>_t` gets a receiver
  method (`get_` / `copy_` dropped unless taken: `e.port()`,
  `c.endpoint()`); `nw_<x>_create[_y]` returning `nw_<x>_t` is
  `NWX::new` / `NWX::y`. Handle arguments / returns and Block arguments are
  typed (`completion : (NWError?) -> Unit` wraps the `Object` closure); the
  methods forward to the `Object` free functions, which stay. Handwritten
  types / methods are never shadowed (the async `NWAsyncListener` /
  `NWAsyncConnection` layer was renamed for this). Network: 32 types, 316
  methods. Tests: `idiom_handles_wbtest.mbt`. `EMIT_SCHEMA` `114`–`115`.
- Tests: `idiom_error_wbtest.mbt`. `EMIT_SCHEMA` `99`–`106`. Whole tree
  (349k `pub fn`): raising `…_error` names 1432 → 70, `T? raise` sync methods
  878 → 0 (8 CF receiver methods keep `T?`), completion-suffixed names 3650 →
  1217, functions with optional arguments 0 → 10184.

### Implementing protocols and subclasses (`emit_impl.mbt`, `EMIT_SCHEMA` 116–123)

For every protocol (a `ClassIr` without superclass that is not a root
class) and every `class.X.subclassable = true` class, `impl_hook_chunks`
emits one `Owner::on_<name>(decl : @Objc2Runtime.ClassDecl, f : (Owner, …) -> R)
-> ClassDecl` per instance method (not class methods, not `init` / `new` /
`copy` families), plus `Owner::subclass(name)` and `Owner::subclass_anonymous()`
for subclassable classes (`ClassDecl::deriving` / `ClassDecl::deriving_anonymous`),
and `Owner::implement(configure)` for protocols (`EMIT_SCHEMA` 145: creates an
anonymous `NSObject` conforming to `Owner` whose canonical Objective-C class is
keyed by `(superclass, protocols, sorted selector+encoding)` so repeated calls
with identical hook sets reuse one `Class` with exact `-respondsToSelector:`).
Protocol hooks also `conform` the class.

- Shapes the runtime has a trampoline for (`@`, `q`, `Q`, `d`, `CGRect`,
  `CGSize` arguments; `void` / `BOOL` / `id` / `NSInteger` / `double`
  results, see `impl_add_fn`) use `Methods::add_*`.
- Everything else (BOOL / small-integer / float / SEL / `NSRange` /
  `CFRange` / named CF-opaque / `Ptr` / `CGPoint` / `CGRect` / `CGSize`
  arguments & returns, Block arguments, more arguments) uses
  `Methods::add_invocation(sel, types, f)`: the selector is added with
  `_objc_msgForward` and its SDK `@encode`, one `-forwardInvocation:` IMP
  hands the `NSInvocation` to MoonBit, and the hook reads typed arguments /
  sets the result (`Invocation::arg_*`, `set_return_*`). `ClassDecl` attaches
  the `_mbt` host before `init`, supports class-level defaults
  (`register_default`) and lazy per-instance factories (`with_factory`) for
  system `+alloc/-init`, and `ClassDecl::call_super_*` exposes `[super ...]`
  trampolines for scalar, id, `d2`, `d4`, and `q2` signatures (`EMIT_SCHEMA` 133).
- `NSInteger` enum / option arguments and results use the enum newtype
  (`typed_scalar_of`), also inside Block arguments.
- Object arguments: non-null ones are guarded (`nil` skips `f` and returns
  zero), nullable ones are `T?`.
- Names: `on_` + the method's name, shortened by `impl_short_name` (leading
  sender piece dropped when it names the first argument's class; trailing
  `completion_handler` / `decision_handler` / `reply_handler` dropped for a
  Block last argument). The long name stays when the short one collides in
  the owner or with an existing method. Then (`impl_piece_prefixes`,
  `EMIT_SCHEMA` 127) the fewest leading selector pieces after the sender
  that no other hook of the owner shares, Swift-style:
  `tableView:willDisplayCell:forRowAtIndexPath:` → `on_will_display_cell`,
  `URLSession:task:didSendBodyData:…` → `on_task_did_send_body_data`,
  `tableView:viewForTableColumn:row:` → `on_view_for_table_column`;
  overloads whose every prefix is shared keep their full names. 7369 hooks:
  mean name 28.7 → 25.8 chars, > 40 chars 1498 → 937, > 60 chars 256 → 89.
- Coverage: 7405 hooks, 2071 of them invocation-based, 7 `subclass`
  constructors. Tests: `Objc2Runtime/class_decl_test.mbt`,
  `AppKit|Foundation|WebKit|UIKit/class_decl_test.mbt`.

### CoreFoundation types (`EMIT_SCHEMA` 93–98)

`CFStringRef` / `CFArrayRef` / … are named opaques owned by CoreFoundation
(`@CoreFoundation.CFString`; 60 names incl. CFNetwork's `CFHost`, …) like
every other CF-style typedef: `clang_ir.c` records their `@opaque:` typedefs
(`IR_CACHE_SCHEMA` `hir24`), `is_opaque_type_name` no longer excludes the
`CF` prefix. Exceptions that stay `CFType`: `CFTypeRef` and
`CFPropertyListRef` (any value). `CFAllocatorRef` is `@CoreFoundation.CFAllocator`
(`EMIT_SCHEMA` `144`, `IR_CACHE_SCHEMA` `hir29`) and optional labelled
`allocator? : @CoreFoundation.CFAllocator` on C functions when not `_Nonnull`. Every
`CF…` opaque is a genuine CF type (`IsCFType`, `CFRetained` for Create /
Copy) even without a public `GetTypeID` (`CFNetDiagnostic`). Nullable +0
returns are `CFString?` (as `CFType?` before). Typedefs spelled without
`Ref` (`CFErrorDomain`, `CFRunLoopMode`, `CFNotificationName`) stay `CFType`.
Runtime helpers that took `CFType` (`cftype_is_null`, `cf_equal`,
`cf_hash`, `cf_description`, `cf_is_type`, `bridge_from_cf`,
`cf_retain_count`) are generic over `IsCFType`; `CFRetained::cast_unchecked`
re-types an owned reference. Foundation's `cfbridge.mbt` adds
`NSString::to_cf` / `NSString::from_cf` (and 24 more toll-free pairs) and
`ToNSString for CFString`.

### Error model (`error_model.mbt`)

`apply_error_model` rewrites the finished chunks of one C function (after
Block / generic forms, before the idiom passes), keyed on the declared C
return type:

| C shape | raising form | raw form |
| --- | --- | --- |
| `OSStatus`/`OSErr`, `CVReturn`, `IOReturn`, `kern_return_t`, `CGError`, `CGLError`; no data out | `name(…) -> Unit raise StatusError` | `name_status(…) -> Int32` (or the typed `CGError` enum) |
| same, status first in a scalar-out tuple | `name(…) -> (A, B) raise StatusError` | `name_status(…) -> (Int32, A, B)` |
| same, folded into `T **` out(s) (stub parks status in TLS) | `name(…) -> T? raise StatusError` | `name_status(…) -> (Int, T?)` |
| `CFErrorRef *` out, no status return | `name(…) -> T raise CocoaError` (`Failed(NSError)`) | none: catch to ignore |
| BOOL / pointer / wide-int returns, `vImage_Error`, `DNSServiceErrorType` | unchanged | — |

- `StatusError(kind, code)` (`Objc2Runtime/status.mbt`): `code()`,
  `kind()`, `message()`; `Show` is `"OSStatus -25300: The specified item
  could not be found in the keychain."`. Messages: `OSStatus` via
  `SecCopyErrorMessageString` (Security loaded lazily, `dlsym`),
  `IOReturn` / `kern_return_t` via `mach_error_string`, `CVReturn` /
  `CGError` / `CGLError` from name tables; printable four-char codes are
  shown (`'fmt?'`).
- `CFErrorRef *`: the stub passes `(void **)objc2_cferror_slot()` (clears
  the thread's slot) instead of `NULL`; the wrapper calls
  `@Objc2Runtime.check_cferror()`, which takes the error (+1, wrapped as
  `NSError`) and raises. `take_cferror()` exposes it without raising.
- Forwarding forms (Block closure wrappers) that call a renamed function
  gain the same `raise` (and the new return type). `add_cf_receiver_methods`
  skips `_status` forms whose raising function exists.
- Count (macOS + sims union): 3031 raising status functions (1951 with a
  separate `_status` raw form), 144 `CFErrorRef` raisers.
- Test: `error_model_wbtest.mbt`. `EMIT_SCHEMA` `92`.

### Availability and the deployment floor (`availability.mbt`, `EMIT_SCHEMA` 129–131, IR `hir26`)

One floor per platform lives in `scripts/min-os.env` (macOS 14, iOS 17,
tvOS 17, watchOS 10, visionOS 1.0, Mac Catalyst 17; `OBJC2_MIN_*` env vars
override). It drives the libclang parse triple (`Target::clang_target`), the
`apple-cc` wrapper and `check-stubs.sh` triples, `MACOSX_DEPLOYMENT_TARGET`
for host builds (`objc2-build.sh`), and the emit stamps (`minos=…`).

- `clang_ir.c` records `clang_getCursorPlatformAvailability` per
  function / method / property / constant (`"avail":"macos=150000,0,0;…"`,
  intro, deprecated, unavailable packed as `major*10000+minor*100+patch`).
  A category's attribute is merged into its members; an interface or
  protocol's is **not** (members need an instance; class sends to a missing
  class go to nil). `docs_from_object` stores it as `avail:<doc key>`,
  `merge_docs` merges it across slices.
- tvOS / watchOS / visionOS / Catalyst are inferred from `ios(…)` when the
  header names only iOS (nix libclang 21 does not infer them): tvOS = iOS,
  watchOS = iOS − 7, visionOS 1.x for iOS ≤ 17, 2.x for 18.x, same number
  from 26.
- A member introduced above the floor on any platform gets a
  `/// Since macOS 15.0, iOS 18.0 (minimum …)` doc line, `raise
  @Objc2Runtime.CocoaError`, and a first statement
  `@Objc2Runtime.require_os("Type::name", mac, ios, tv, watch, vision,
  catalyst)`: `objc2_os_below` picks the running platform at compile
  time and compares with a cached `NSProcessInfo` version (~3 ns). On an
  older OS it raises `CocoaError::Failed` (`NSFeatureUnsupportedError`,
  `is_unavailable()`, "X requires macOS 15.0, running 14.6.1").
  Direct `pub extern` stub bindings become a guarded `pub fn` over a
  private extern (`guard_extern`). Guarded C functions are forced into
  `weak_fns` (dlsym through `objc2_weak_symbol`, never a hard reference).
  The `null_result` / `_error` rename passes skip functions that raise only
  because of the guard (`guard_only_raise`). Guarded status functions
  raise both (`guard_status_forms`: plain `raise`).
- A class introduced above the floor gets a doc line only (its
  `static_class()` is `None` on older systems).
- Deprecated on every platform at or below the floor: a `/// Deprecated: …`
  doc line only (no `#deprecated`: generated internal callers would trip
  `--deny-warn`).
- Lowering a floor needs `generate -j 8` (the stamps include it); raising it
  is safe. `scripts/check-min-os.sh` (in `ci.sh --apple`) checks
  hand-written stubs with `-Werror=unguarded-availability(-new)` at each
  floor triple, that every `Since …` member reaches a `require_os`, and
  that `examples/hello` carries `minos` = the macOS floor.

## Remaining skips

After generate (macOS + simulator union) twelve `/* skip */` comments are
left, all in Foundation and CoreMIDI:

| count | API | reason | bucket |
| --- | --- | --- | --- |
| 4 | `NSNumber decimalValue`, `NSDecimalNumber initWithDecimal:` / `decimalValue` / `decimalNumberWithDecimal:` | `NSDecimal` is a bitfield struct (`{?=b8b4b1b1b18[8S]}`); no C layout to flatten | Cannot |
| 1 | `MIDIUMPCIProfile profileID` | returns a union (`MIDICIProfileID`) by value | Cannot |
| 2 | `NSFastEnumeration` / `NSDictionary countByEnumeratingWithState:objects:count:` | `NSFastEnumerationState *` plus an `__unsafe_unretained id` stack buffer the callee may replace; use `@Objc2Runtime.fast_enumerate` / `FastEnumerator` | Cannot (by design) |
| 3 | `NSArray` / `NSOrderedSet getObjects:range:`, `NSDictionary getObjects:andKeys:count:` | caller-allocated `__unsafe_unretained id` out-buffers; the values arrive unretained and MoonBit cannot own them. Use `subarrayWithRange:` / `objectsAtIndexes:`, `allKeys` / `allValues` | Cannot (by design) |
| 2 | `NSArray getObjects:`, `NSDictionary getObjects:andKeys:` | same, and the buffer size is implicit (deprecated / unsafe in Apple's headers) | Cannot (by design) |

Everything that used to skip for `^?`, `T **` / `char **` arguments,
pointer struct fields, wide mixed structs (`CVTimeStamp`), several pointer
outs next to scalar outs, or a pointer result next to several outs now
emits (see the sections above).

## Not yet (extend the translator when a crate needs it)

Runtime already has some of these. The **translator does not emit them**.
That is the usual gap a port hits.

| missing | runtime today | translator today | when a crate needs it |
| --- | --- | --- | --- |
| ABI key not in `send_name` (7+ args, leftover mixed shapes) | add `objc2_msg_send_*` in `send.m` | `send_of` → `None` → bulky C or skip | add the key + a Tiny-style wbtest. Frequent 1–6 arg scalar ABIs, nullable `id` args, d2/d3/d4/d6/q2/q3 getters/setters, common mixed d2/d4/q2 args, Block args (`@?` shares `id`), float `f` (`f32` slot), and common last-arg `NSError **` keys are already covered. |
| Block **signatures** | `block_void` / `block_id` / `block_id_id` / `block_bool_id` / `block_id_idx_stop`, exact-width `block_i32` / `block_u32` / `block_f64` / `block_id_f64`, and value-returning `block_ret_id` / `block_id_ret_id` / `block_f64_ret_id` / `block_i64_ret_id` / `block_ret_bool` / `block_ret_i64` / `block_id_ret_i64` / `block_ret_f64` / `block_id_ret_f64` / `block_f64_ret_f64` (each with a matching `block_call_*`). Every runtime Block, including the AsyncBox and stream Blocks, sets `BLOCK_HAS_SIGNATURE` and carries a clang-style type string (`v20@?0B8@12`, which `block_signature` reads). NSXPCConnection and NSInvocation forward these Blocks. | encode `@?` is `Block` / `Block?` | Per-signature `@?<…>` FuncRef types are still not parsed. Shapes without a runtime constructor get a generated per-package builder (`emit_block_gen.mbt`, see Typed Block closures). |
| mid-arg C object *out*-arrays `id []` (`^@`) | single-slot `id *` (`Out[T]`), any-position `NSError **`, and `const id *` input arrays (`r^@` → `Array[T]`, a following `count`/`cnt` is filled from the length) work; variadic selectors are not emitted | `getObjects:range:` / `countByEnumeratingWithState:objects:count:` skip | enumerate via `@Objc2Runtime.fast_enumerate` / `FastEnumerator` (NSFastEnumeration from C, objc2 mutation check), Block, or `objectAtIndex:` in handwritten cover |
| `@try/@catch` around leftover long-tail C | SDK units emit `.generated.m` wrapped in `OBJC2_TRY` / `OBJC2_END_CATCH_*` | pure-C fixtures (`.c`) guard with `#ifdef __OBJC__` | done |
| leftover `#define` (aliases, floats, function-like) | integer object-like macros emit `pub const` / `pub let` | `kAliasMacro` / `256.0` / `PLUS(x)` stay out | typed bitflags later |
| typedefs as distinct MoonBit types | — | spelling is only used to name classes | optional |
| typed `DispatchQueue` | `@` args already unwrap as `Object` | spelling is not a distinct type | optional rename / package later |
| leftover anonymous opaques | `TRef` / `^{T=}` are `@Owner.T` (declaring framework package; else `@Objc2Runtime.T`), `CFString` / `CFAllocator` and friends included (`@CoreFoundation.CFString`, `@CoreFoundation.CFAllocator`) | `CFTypeRef` / `CFPropertyListRef` stay `CFType`; `{?=}` / `_NSZone` stay `Ptr` | only add a handwritten spine name if runtime must compile it without generate |
| `NSArray<T>` / lightweight generics | `NSArrayOf[T]`, `NSMutableArrayOf[T]`, `NSDictionaryOf[K, V]`, `NSMutableDictionaryOf[K, V]`, `NSSetOf[T]`, `NSMutableSetOf[T]` in `Foundation` | generated arguments / returns use `NSArrayOf` / `NSDictionaryOf` / `NSSetOf` when every element is nameable; `id` elements, nested generics and mutable collections stay erased | wrap with `NSArrayOf::from_nsarray` / `NSDictionaryOf::from_nsdictionary` / `NSSetOf::from_nsset` |
| protocols as MoonBit traits | protocol methods merge as a class | no `trait` | handwritten if a crate needs “is a Delegate” |
| categories as separate types | own-framework categories are merged; foreign-framework categories are free functions (see IR) | — | done |
| leftover float ABIs (7+ args, mixed `f` keys) | `i|f32|` / `i|void|f32` / `c|f32|` / `c|id|f32` / `i|id|f32` trampoline | leftover mixed `f` still long-tail C | add the key |
| float structs (`{CGPoint=ff}`, `{CAFrameRateRange=fff}`) | double structs + integer `q`/`Q` flatten | pack `float` typedef; MoonBit `Double` convert | done (no `f2` trampoline) |
| `simd_half*` / packed SIMD | float/int SIMD flatten | pack Apple type (`_Float16` convert); `MTLPackedFloat3` is three floats | done |
| scalar pointer args (`uint32_t *oldState`, `UInt32 *ioDataSize`, `double *`: encode `^I` / `^d` …) | C functions and ObjC methods take `Bytes` (caller-owned buffer); C functions route through a stub that maps empty `Bytes` to NULL (`objc2_bytes_or_null`) | ObjC method args have no NULL form yet | single-value in/out pointers are `Ref[T]` (see *In/out scalar pointers*); array-like ones stay `Bytes` |
| iOS / watchOS / tvOS / Mac Catalyst slices | generation union is macos + ios-sim + tvos-sim + visionos-sim + watchos-sim; device-only frameworks (AVSystemRouting, MediaSetup) add an `ios` device slice for their unit; stubs build for every slice (`check-stubs.sh`) | Catalyst-only API is not a slice; watchOS has no IOSurface, so the handwritten IOSurface / CoreVideo C does not compile there | — |
| GNUstep | — | — | later |

Handwritten convenience (`NSString::from_utf8`, pixel-format consts,
`cf_string_from_utf8`) is **not** a translator gap. It stays next to
`moon.pkg` and **calls generated / trampoline methods**. Do not grow
private `extern "C"` names (`nsstring_length`, `mtldevice_name`) — those
vanish when a method moves from long-tail C to a trampoline.

## How to see what happened in *this* crate

```text
generated/<Framework>/*.c
  /* skip Class selector: unsupported return encode {NSRange=QQ} */
  MOONBIT_FFI_EXPORT   ← leftover per-method / CF struct / out-param C

generated/<Framework>/*.mbt
  @Objc2Runtime.msg_send_*     ← trampoline path
  extern "C" fn … = "CFRetain" ← pass-through Apple C
  extern "C" fn … = "objc2_…"  ← long-tail C path
```

`moon run Objc2Tools` prints `warn: … skipped N` per unit. A crate with
hundreds of skips is not “broken generate”; it is a list of **Not yet** /
**Cannot** items. Port tests should exercise APIs that *did* emit.

## Decision tree (when covering a crate)

1. **Does `moon test -p opraying/objc2/<Framework>` compile?**
   - Unbound `extern "C"` in handwritten `.mbt` → that symbol moved to a
     trampoline. Call the public `Class::method` instead (see
     `Foundation/ns.mbt`, `Metal/mtl.mbt`).
   - Missing type (`Ptr`, `Class`) → `pub using @Objc2Runtime { … }`.
     `Ptr` is `@Objc2Runtime.Ptr`, not a per-package `type Ptr`.
2. **Is the interesting API in a `/* skip */`?**
   - Encode is a new **common** scalar ABI → add a trampoline
     (`send.m` + `send.mbt` + `send_name` + `trampoline_wbtest.mbt`).
   - Encode is a struct of doubles → add `struct.Name.fields` in toml
     if names are wrong; otherwise it already splits.
   - Encode is `NSRange` / `CFRange` / other integer struct → already
     flattened when homogeneous `q`/`Q` (args, getters, C-function
     returns). Other layouts still extend `emit_struct`; do not
     hand-write one package’s C.
   - Encode is `va_list` / mid-arg `id *` → see **Not yet** /
     **Cannot**. Skip or extend translator; do not special-case the
     crate. Block **args and returns** already take `Block`.
     Last-arg `NSError **` already raises `CocoaError`.
3. **Is the API emitted but ugly / untyped?**
   - Parameter names are snake_case too (`charRange` → `char_range`,
    `requested_time_value`); MoonBit call sites are positional, so this is not
    an API change (`.mbti` records only types).
  - Snake_case selector is the generated name. Add a short alias in
     the package (`from_utf8`), not a toml rename unless it clashes.
   - `NS_OPTIONS` (`flag_enum` / the `NS_OPTIONS` macro) constants are
     `Group::snake()` returning `Bitflags[Group]` (MoonBit `const` cannot
     hold a struct); `Group` is an empty `pub enum` used only as the tag.
     The case name drops the words it shares with the group, as Swift
     imports it (`kIOSurfaceLockReadOnly` → `IOSurfaceLockOptions::read_only()`,
     `CBCharacteristicPropertyRead` → `CBCharacteristicProperties::read()`).
     Method arguments of that typedef are `Bitflags[Group]` (from another
     package too: `Bitflags[@Foundation.Group]`, see **Typed enums**). Lower-case C
     groups (`cp_supported_layouts_options`) stay integers.
   - Plain enums (`NS_ENUM` / `CF_ENUM` / `typedef enum {…} T`) are
     newtypes (`pub(all) struct NSApplicationActivationPolicy(Int64)`); see
     **Typed enums** below.
4. **Does objc2 have handwritten `src/*.rs`?**
   - Port on demand as `.mbt` next to `moon.pkg`. Do not translate Rust.
5. **After any translator change:**
   - `moon test -p opraying/objc2/Objc2Tools --target native` (goldens + wbtests).
   - `moon test -p opraying/objc2/Objc2Encode --target native`.
   - macOS: `moon test -p opraying/objc2/Foundation` and `moon run examples/hello`
     if you touched emit or runtime.
   - Only then `moon run Objc2Tools` so `generated/` matches.

Do **not** edit `generated/` by hand. Do **not** copy emit into the
package directory (symlink only). Do **not** add a package-local
`objc_msgSend` stub that duplicates `Objc2Runtime`.

## Tests the loop is allowed to add

| where | when |
| --- | --- |
| `Objc2Tools/*_wbtest.mbt` + `testdata/` or `sdk-stubs/` | new IR shape, new `send_of` key, new skip reason, new struct split |
| `<Framework>/*_test.mbt` | black-box public API of **this** crate (replaces `abort("not ported")`) |
| `Objc2Runtime/runtime_test.mbt` | new trampoline ABI that needs a live `objc_msgSend` |

Do not add `*_wbtest.mbt` next to an Apple `moon.pkg`.

## Multi-platform: one generated tree, per-target builds

MoonBit has no OS-conditional compilation (`targets` in `moon.pkg` only
selects backend / debug-release), so objc2 generates **one platform-neutral
tree** and moves every per-platform decision to build time.

### Generation: union of SDK slices

`moon run Objc2Tools --target native` parses each SDK-backed unit against
every slice in `default_union_targets()` (`macos`, `ios-sim`, `tvos-sim`,
`visionos-sim`, `watchos-sim`) and merges the IR (`union.mbt`,
`merge_slices`). A framework only in the iOS *device* SDK (AVSystemRouting,
MediaSetup) gets an extra `ios` slice for its unit (`with_device_fallback`).
A framework without an umbrella `<Fw/Fw.h>` (IOKit, CoreTelephony, OpenGLES)
imports every header under `Headers/` instead, minus toml
`module.<name>.skipped` stems / subdirectories (`unit_slice_source`):

- classes, methods, C functions, and constants are unioned by name / selector;
- object types that differ (`NSView *` / `UIView *`) widen to the nearest common
  ancestor in both slices (`NSObject *`), else `id`;
- a superclass that differs keeps the first slice's (`INUIAddVoiceShortcutButton
  : NSButton`), so inherited macOS API stays typed; on iOS those sends raise
  an Objective-C exception like any other API the platform lacks;
- **platform variants**: methods / C functions whose encodings differ only in
  `double` ↔ `float` (`SCNVector3`, `SCNMatrix4` = `CATransform3D` on macOS,
  pointers to them: `SCNVector3 *` is a typed struct-pointer arg, and Blocks
  that pass them by value: `SCNFieldForceEvaluator`'s generated builder
  follows the struct layout)
  keep one MoonBit signature (`Double`), are forced onto long-tail C stubs
  (`TranslationConfig.long_tail`), and the `.m` is emitted twice under
  `#if TARGET_OS_OSX … #else … #endif` (`emit_union`). With more than two
  slices the non-macOS slices are merged first, so the split is always macOS
  vs the rest. The `#else` branch is a C-only emit and carries every long-tail
  stub the `.mbt` references (struct shapes without a trampoline, e.g.
  `GLKMatrix4`, included). If the two emissions'
  `.mbt` differ, or a variant C function is bound straight to the Apple
  symbol, the variants are dropped instead;
- pointers whose struct tag differs under one C type name
  (`AudioComponentInstance`) are one machine word: kept as slice A's;
- anything else whose **encoding** differs (`MTLResourceID`) and integer
  constants whose values differ are **dropped** with a
  `warn: … union …: drop …` line. This is a triage list like
  `/* skip */` (see below).

| Flag | Slices |
| --- | --- |
| *(none)* | `macos,ios-sim,tvos-sim,visionos-sim,watchos-sim` (union) |
| `--slices macos,ios-sim,maccatalyst` | that union, first slice wins naming ties |
| `--target ios-sim` | single slice (debugging; the old per-platform output) |

`OBJC2_TARGET` does **not** affect generation any more; it is a build setting.
`moon.pkg` files have imports only (no link flags) and do not change between
targets.

Why this is safe at run time and link time:

1. Generated `.m` stubs include no SDK headers (they declare `objc_msgSend`,
   the C prototypes they wrap, and use `objc_getClass` / `sel_registerName`),
   so the same `.m` compiles for every Apple SDK.
2. Classes are looked up at run time: `static_class()` is `None` and sends to a
   missing class / selector raise an Objective-C exception that `OBJC2_TRY`
   catches.
3. **Weak C functions.** A C function missing from at least one slice that
   matters (every slice the unit parsed on, plus `macos` / `ios-sim` even when
   the unit did not parse there) is in `TranslationConfig.weak_fns`
   (`partial_functions`): `SCDynamicStoreCopyConsoleUser`
   (`API_UNAVAILABLE(ios)`), `QLThumbnailCreate`, CarbonCore `UCCompareText` /
   FixMath, `MTRegisterProfessionalVideoWorkflowFormatReaders`, CarPlay's
   `NSStringFromCPManeuverType` on macOS, `NSRectFill` on iOS. Such a function
   is never bound to the Apple symbol from MoonBit; its `.m` stub declares
   the name as a macro over a function pointer resolved once with `dlsym`
   (`objc2_weak_symbol` in `runtime.m`) whose fallback is a typed stub
   returning zero / NULL / void, so the wrapper degrades to its "nothing"
   result (`0`, `None`, empty out-slot) where the platform lacks it. No
   undefined symbol reaches the linker: one tree links on every platform.
   `@Objc2Runtime.symbol_available(b"Name")` tells "absent" from "returned
   nothing". Functions on every slice stay direct-bound (zero overhead). A
   framework absent from a *secondary* SDK (Metal on watchOS) does not make
   its functions weak: that package is unsupported there.

### Build: `OBJC2_TARGET` + prebuild `link_configs` + `MOON_CC`

| Piece | Role |
| --- | --- |
| `moon.mod` `"--moonbit-unstable-prebuild": "scripts/prebuild.mbtx"` | runs before every `moon check/build/test/run` |
| `scripts/prebuild.mbtx` | reads `OBJC2_TARGET` (default `macos`), emits `link_configs`: per package `-framework <Fw>` when `<Fw>.framework` is linkable in that SDK (`iOSSupport` for Catalyst, developer dir for `XCTest`), `-framework Foundation -lobjc -Wl,-dead_strip` on `Objc2Runtime`. moon propagates these to every executable / test that imports the package. |
| `scripts/apple-cc/cc` (`MOON_CC`) | cross compiler for non-macOS targets: `xcrun --sdk … clang -target … -isysroot …` + `scripts/ios-shims`; same `OBJC2_TARGET` |
| `--target-dir _build/<target>` | keeps each platform's objects apart |
| `scripts/objc2-build.sh` | sets all three: `check / test / build / run / env --target <t>` |

```bash
moon run Objc2Tools --target native                       # once, all platforms
moon test -p opraying/objc2/Foundation --target native              # macOS
./scripts/objc2-build.sh test --target ios-sim Foundation UIKit WebKit
./scripts/objc2-build.sh check --target ios-sim             # every package
eval "$(./scripts/objc2-build.sh env --target ios-sim)"     # raw moon from here
moon build examples/hello --target native --target-dir _build/ios-sim
```

| `OBJC2_TARGET` | `xcrun --sdk` | Clang `-target` | `translation-config.toml` key |
| --- | --- | --- | --- |
| `macos` (default) | `macosx` | `<arch>-apple-macos11.0` | `macos` |
| `ios` | `iphoneos` | `arm64-apple-ios17.0` | `ios` |
| `ios-sim` | `iphonesimulator` | `<arch>-apple-ios17.0-simulator` | `ios` |
| `visionos` / `visionos-sim` | `xros` / `xrsimulator` | `…-apple-xros2.0[-simulator]` | `visionos` |
| `tvos` / `tvos-sim` | `appletvos` / `appletvsimulator` | `…-apple-tvos17.0[-simulator]` | `tvos` |
| `watchos` / `watchos-sim` | `watchos` / `watchsimulator` | `arm64-apple-watchos10.0` / `…-apple-watchos10.0-simulator` (64-bit LP64 only) | `watchos` |
| `maccatalyst` | `macosx` (`System/iOSSupport`) | `<arch>-apple-ios17.0-macabi` | `maccatalyst` |

`scripts/test-ios-sim.sh` builds test executables into `_build/ios-sim` and
runs them with `xcrun simctl spawn` in a booted simulator.

### Not yet

- Catalyst-only API (no `maccatalyst` slice in the default union).
- Remaining dropped ABI conflicts (see `warn: … drop` in the generate log):
  differently shaped structs (`MTLResourceID`), `CGLContextObj` vs `id`.
- Packages whose tests assume one platform must branch on availability
  (`@UIKit.is_uikit_available()`), not on how the tree was generated.

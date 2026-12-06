# `mbt-objc2` 深度代码审查问题清单

> 审查范围：`IOSurface`、`CoreGraphics`、`CoreVideo`、`QuartzCore`、`Metal`、`ScreenCaptureKit`、`Objc2Runtime`、`Dispatch`、`ApplicationServices`、`AppKit`、`AudioToolbox`、`CoreAudio`、`Darwin`、`Sqlite3`、`examples/showcase`。
> 用途：供外部 Agent 逐项实施修复与补齐测试。

---

## 一、系统性 P0 问题（跨模块共性缺陷）

### [P0-1] 在 `moonbit_make_external_object` Finalizer 中释放 GIL，破坏单线程 RC 不变式（共 5 处）
MoonBit 的 Perceus 引用计数与堆分配是单线程的，由 `objc2_gil` 互斥锁保护。`moonbit_make_external_object` 的 finalizer 在 `moonbit_decref` 析构链中途同步执行；此时释放 GIL 会允许后台线程在单线程 RC 状态尚未收尾时重入 MoonBit 堆，造成堆损坏或崩溃。

涉及位置：
1. `Objc2Runtime/runtime.m:644-650` — `objc2_weak_finalize` 调用 `OBJC2_GIL_LEAF_SCOPE`
2. `CoreGraphics/cg_callbacks.c:137,148` — `objc2_cg_event_tap_finalize` → `objc2_cg_event_tap_cleanup` 调用 `OBJC2_GIL_RELEASE_SCOPE`
3. `AppKit/appkit_hotkey.c:208,220` — `objc2_hotkey_finalize` → `objc2_hotkey_release_entry` 调用 `OBJC2_GIL_RELEASE_SCOPE`
4. `AudioToolbox/pcm_output_stub.c:148,161` — `objc2_pcm_finalize` → `objc2_pcm_cleanup` 调用 `OBJC2_GIL_RELEASE_SCOPE`
5. `CoreAudio/core_audio_helpers.c:104,114` — `objc2_ca_listener_finalize` → `objc2_ca_listener_cleanup` 调用 `OBJC2_GIL_RELEASE_SCOPE`

**修复建议**：
- `objc2_weak_finalize`：`objc_destroyWeak(&w->obj)` 仅操作 libobjc 内部 weak table，绝不回调用户代码，直接删除 `OBJC2_GIL_LEAF_SCOPE`。
- 其余 4 处阻塞/系统注销型清理（`CGEventTap`、`RegisterEventHotKey`、`AudioUnit`、`CoreAudio Listener`）：将析构函数与显式 `cancel()`/`close()` 区分开——显式取消可在外层释放 GIL；GC finalizer 中绝不释放 GIL，应将实际的阻塞注销/释放操作投递到后台队列（或复用类似 `mtq.c` 的独立 `malloc` + 原子 refcount 句柄模型，由异步清理任务完成注销与 `free`）。

---

## 二、P0：内存安全、跨线程 UAF 与空指针崩溃

### [P0-2] 像素上传 Fast Path 堆越界读（Heap Buffer Over-Read，共 3 处）
- **位置**：
  - `IOSurface/iosurface_pixels.c:95,111-113`（`objc2_iosurface_upload_pixels`）
  - `CoreGraphics/cg_batch.c:151,156-158`（`objc2_cg_bitmap_context_upload_rgba8`）
  - `CoreVideo/cv_helpers.m:386,403-404`（`objc2_cv_pixel_buffer_upload_rgba8`）
- **根因**：边界校验按末尾行无 padding 计算 `needed = src_bpr * (height - 1) + width * 4`，但 fast path 在 `dst_x == 0 && width == target_w && src_bpr == dst_bpr` 时直接 `memcpy(..., (size_t)height * dst_bpr)`。当 `dst_bpr > width * 4`（硬件行对齐）且 `bytes` 长度恰好为 `offset + needed` 时，会越过 `bytes` 末尾多读 `dst_bpr - width * 4` 字节。
- **修复建议**：将 fast path 的拷贝字节数改为 `(size_t)needed`（即 `(size_t)(height - 1) * dst_bpr + row_bytes`），或把 fast path 条件收紧为 `(size_t)src_bpr == row_bytes`。

### [P0-3] `CGEventTap` 存在 `CFMachPort` 永久泄漏与跨线程 UAF
- **位置**：`CoreGraphics/cg_callbacks.c:127-227`
- **根因**：
  1. **引用计数泄漏**：`CGEventTapCreate`（第 195 行）已按 Create Rule 返回 `+1` 引用；第 210 行多调了一次 `CFRetain(port)` 变成 `+2`；`objc2_cg_event_tap_port`（第 221 行）再次 `CFRetain` 交给 MoonBit `CFRetained::adopt`，而 `objc2_cg_event_tap_cleanup`（第 140 行）仅 `CFRelease` 一次，原始 `+1` 永久泄漏。
  2. **跨线程 UAF**：`objc2_cg_event_tap_t` 是 `moonbit_make_external_object` 分配的 GC 对象，裸指针直接作为 `userInfo` 传给 `CGEventTapCreate`。一旦 GC 回收 `t` 时 RunLoop 线程上仍有在途回调 `objc2_cg_event_tap_cb`（第 152 行），解引用 `t->active` 将触发 UAF。
- **修复建议**：删除第 210 行多余的 `CFRetain(port)`；参照 `Objc2Runtime/mtq.c` 将内部状态拆分为独立 `malloc` + `_Atomic int32_t refs` 结构体，GC 句柄仅持有一个指针。

### [P0-4] `CoreAudio` Property Listener 存在跨线程 UAF 与 GC 对象复活风险
- **位置**：`CoreAudio/core_audio_helpers.c:57-94,126-156`
- **根因**：`objc2_ca_listener_t *l` 为 `moonbit_make_external_object` 分配的 GC 对象，裸指针直接作为 `inClientData` 传给 `AudioObjectAddPropertyListener`（第 145 行）。若 GC 回收触发 `objc2_ca_listener_finalize` 时 CoreAudio 后台回调线程正在进入 `objc2_ca_prop_listener`，第 63 行读取 `l->active` 可能 UAF，且第 77 行 `moonbit_incref(l)` 存在复活已进入析构的 GC 对象的风险。
- **修复建议**：参照 `Objc2Runtime/mtq.c` 拆分为 `handle`（GC 对象）+ `inner`（`malloc` + 原子 `refs`），`on_main` 投递给主队列时仅 retain `inner`。

### [P0-5] `DispatchData` 的 `concat` / `subrange` 缺少 `NULL` 守卫（SIGSEGV）
- **位置**：`Dispatch/dispatch_stub.m:435-456`
- **根因**：`objc2_dispatch_data_concat` 未校验 `x == NULL || y == NULL`；`objc2_dispatch_data_subrange` 未校验 `x == NULL` 即调用 `dispatch_data_get_size(x)`。
- **修复建议**：补齐 `NULL` 检查，提前返回 `NULL` 或 `dispatch_data_empty`。

---

## 三、P1：并发契约、资源泄漏、死锁与渲染正确性

### [P1-1] `ScreenCaptureKit` 违背主线程回调契约
- **位置**：`ScreenCaptureKit/capture.mbt:39-40,63-206`
- **根因**：文档承诺在 main queue 交付结果，但仅在第 205 行外层 `catch` 使用了 `fail`（走 `DispatchQueue::async_main`）。在 `SCShareableContent` 回调（第 72、80、108、201 行）和 `SCScreenshotManager::capture_image_with_filter` 回调（第 191、194、195 行）中均直接调用 `completion`，实际执行在系统 XPC 后台线程。
- **修复建议**：封装统一 `deliver(img, err)` 经由 `DispatchQueue::async_main` 派发；注意 `CFRetained::retain(raw_img)` 必须在系统回调返回前完成，再将 retained 对象传给主队列闭包。

### [P1-2] `CGContext::copy_to_iosurface` 像素格式 Swizzle 判定漏判（红蓝反色）
- **位置**：`CoreGraphics/cg_batch.c:773-777`
- **根因**：
  1. `kCGBitmapByteOrderDefault`（值为 `0`，内存布局同样为 `RGBA`）未被识别为 `ctx_is_big_rgba`，拷贝到 `'BGRA'` IOSurface 时漏做 R/B 交换。
  2. 反向路径未处理：`ctx` 为 `kCGBitmapByteOrder32Little`（`BGRA`）而目标 `IOSurface` 为 `'RGBA'`（`0x52474241u`）时未做 R/B 交换。
- **修复建议**：同时识别 `kCGBitmapByteOrderDefault` 与 `kCGBitmapByteOrder32Big` 为 RGBA 序、`kCGBitmapByteOrder32Little` 为 BGRA 序，按 `ctx_is_rgba != surf_is_rgba` 决定 `swizzle_rb`（同时区分 `AlphaFirst` vs `AlphaLast` 避免误判 ARGB）。

### [P1-3] `objc2_class_new` 在 `[allocated init]` 抛异常时泄漏 `host` 并永久锁死 `objc2_gil_sources`
- **位置**：`Objc2Runtime/runtime.m:4459-4477`
- **根因**：第 4460–4464 行先对 `host` 执行 `moonbit_incref` + 写入 `_mbt` ivar + `objc2_gil_source_acquire()`，随后在 `@try` 中调用 `[allocated init]`。若 `-init` 抛异常，`@catch` 直接 `return NULL`，既未清理 `allocated` 的 `_mbt` ivar，也未释放 `allocated`，导致 `host` 泄漏且 `objc2_gil_sources` 永久多 `+1`（进程永久退化为持锁慢路径）。
- **修复建议**：在 `@catch` 中检查 `allocated` 的 `_mbt` ivar，若非 `NULL` 则清零并配对调用 `objc2_release_mbt_ptr(host)` 与 `objc2_gil_source_release()`。

### [P1-4] `objc2_object_finalize` 持 GIL 同步 `[o->obj release]` 的 AB-BA 死锁隐患（架构级）
- **位置**：`Objc2Runtime/runtime.m:369-375`
- **根因**：GC finalizer 在持有 `objc2_gil` 时同步执行 `[o->obj release]`。若目标 ObjC 对象的 `-dealloc` 同步等待某个后台线程退出，而该后台线程正阻塞在 `objc2_gil_enter()` 上，会触发 AB-BA 死锁。
- **修复建议**：不要在 finalizer 中释放 GIL；可考虑将待 release 的 ObjC 对象推入轻量级延迟队列，在离开 `moonbit_decref` 后的安全点（释放 GIL 后）批量 `[obj release]`。

### [P1-5] `Sqlite3` 在释放 GIL 期间无保护读写 `box->last_error` / `box->db` / `box->stmt`
- **位置**：`Sqlite3/sqlite3_stub.c:111-122,158-161,202-212,333-350`
- **根因**：
  1. `objc2_sqlite3_open`（第 116 行）与 `objc2_sqlite3_prepare`（第 206 行）在 `OBJC2_GIL_RELEASE_SCOPE` 内部调用 `objc2_sqlite_db_set_error(box, ...)`，在未持有 GIL 也无对象锁的情况下 `free`/`malloc` 修改 `box->last_error`。
  2. `exec`/`prepare`/`step`/`reset` 在释放 GIL 期间直接访问 `box->db` / `box->stmt`，若另一线程在 GIL 释放窗口内调用 `close`/`finalize` 会引发 UAF。
- **修复建议**：在离开 `OBJC2_GIL_RELEASE_SCOPE`（重新持有 GIL）后再写入 `box->last_error`；或者在 `objc2_sqlite_db_t` / `objc2_sqlite_stmt_t` 上增加轻量级状态/锁保护并发 `close`/`finalize`。

### [P1-6] `AudioToolbox` 渲染回调未校验 `AudioBuffer.mDataByteSize`
- **位置**：`AudioToolbox/pcm_output_stub.c:117-130`
- **根因**：`objc2_pcm_render_cb` 直接按 `(size_t)inNumberFrames * s->channels * sizeof(float)` 写入 `buf->mData`，未校验 `buf->mDataByteSize` 是否足够，遇到非交错多 buffer 或较小 buffer 时可能堆越界写。
- **修复建议**：写入前检查 `buf->mDataByteSize >= needed`（或按实际 `mDataByteSize` 限幅）。

### [P1-7] `DispatchIO` / `dispatch_read` / `dispatch_write` 与 `Darwin` 阻塞调用缺少校验/GIL 释放
- **位置**：
  - `Dispatch/dispatch_stub.m:524-669`：`objc2_dispatch_read` / `objc2_dispatch_write` 缺少 `fd < 0` 校验；`objc2_dispatch_io_create_with_path` 等文件系统/I/O 入口未释放 GIL。
  - `Darwin/darwin.c:356-378`：`objc2_darwin_renameatx_impl`（`renameatx_np` 文件系统调用）等阻塞接口未释放 GIL；`objc2_darwin_cpu_load_ticks` / `objc2_darwin_task_memory_bytes` 建议补 `Moonbit_array_length` 校验。

---

## 四、P2：边界条件、防御性加固与上层封装完善

### [P2-1] `CFDataSetLength` 后未校验空指针（2 处）
- **位置**：
  - `CoreGraphics/cg_batch.c:717-720`（`objc2_cg_image_from_iosurface`）
  - `CoreVideo/cv_helpers.m:524-527`（`objc2_cv_pixel_buffer_to_cgimage`）
- **修复建议**：`CFDataSetLength` 后检查 `dst != NULL && CFDataGetLength(data) >= (CFIndex)total`。

### [P2-2] `AXManualAccessibility` 失败态误缓存 & `max_rects * 4` 整数溢出
- **位置**：`ApplicationServices/ax_helpers.c:32-38,384`、`ApplicationServices/ax.mbt:110`
- **修复建议**：仅在 `AXUIElementSetAttributeValue` 返回 `kAXErrorSuccess` 时更新 `g_objc2_ax_manual_pid`；对 `max_rects` 施加安全上限（避免 `max_rects * 4` 32 位有符号溢出）。

### [P2-3] `objc2_cg_replay_batch` 中 `BLIT_RGBA8` 32 位乘法回绕
- **位置**：`CoreGraphics/cg_batch.c:601`
- **修复建议**：将 `bpr < img_w * 4u` 改为 `(uint64_t)bpr < (uint64_t)img_w * 4u`。

### [P2-4] `PtyMaster` 缺少 GC Finalizer 导致 fd 泄漏风险
- **位置**：`Objc2Runtime/pty.mbt:82-85`
- **修复建议**：若忘记调用 `close()` 或在 `raise` 路径提前退出，`/dev/ptmx` fd 会永久泄漏；建议改为由 `moonbit_make_external_object` 托管 fd 并在 finalizer 中自动 `close`。

### [P2-5] `Objc2Runtime/mtq.c` 队列扩容无上限
- **位置**：`Objc2Runtime/mtq.c:74-89`
- **修复建议**：主线程阻塞时生产者持续 push 会导致队列无上限增长，建议增加合理的 `max_cap` 上限或背压策略，并在 `q->cap * 2` 前做溢出校验。

### [P2-6] 图形/渲染管线上层封装补齐
- **`QuartzCore/layer_helpers.mbt`**：
  - `CATransaction::without_actions` / `with_duration` 改用 `defer CATransaction::commit()` 并支持 `raise?`。
  - 新增 `CALayer::set_contents_iosurface`，支持将 `IOSurface` 直接绑定到 `CALayer.contents`（跳过 `CGImage` 包装）。
- **`Metal/mtl.mbt`**：
  - 新增 `MTLDevice::new_texture_from_iosurface(surface, pixel_format~, usage~, plane~)` 高阶封装，自动校验 `plane` 与尺寸。
- **`examples/showcase/main.mbt`**：
  - 缓存 `(px_w, px_h, scale)`，仅在窗口尺寸或 DPI 变化时调用 `set_drawable_size`。
  - 将 `NSTimer` 渲染驱动升级为 `CADisplayLink`（VSync 锁相）。

---

## 五、第四轮新增审查发现（Runtime 后半段、Generator/ABI 与 Foundation 覆盖层）

### [P0-6] `OBJC2_SEND_STRUCT` 在 ARM64 上向 `nil` 发送大结构体返回消息时未清零（未初始化栈垃圾）
- **位置**：`Objc2Tools/emit.mbt:93-97`
- **根因**：x86_64 分支（第 94 行）显式检查了 `if (!_objc2_r_) { __builtin_memset(&_objc2_out_, 0, sizeof(_objc2_out_)); }`，但 ARM64 分支（第 96 行）直接展开为 `((SendFnTy)objc_msgSend)((recv), __VA_ARGS__)`。
  在 Apple ARM64 ABI 中，`objc_msgSend(nil, ...)` 的 `LReturnZero` 仅清零寄存器 `x0/x1` 与 `v0-v3`（覆盖 HFA 与 ≤16B 整型结构体），**不会清零通过 `x8` 间接返回（`sret`）的大结构体缓冲区**（如 `CATransform3D`、`CGAffineTransform`、`CMTime`、`CVTimeStamp`）。Clang 编译 ObjC 时会由编译器插入 `nil` 判空并清零，而此处绕过 Clang 直接强转调用 `objc_msgSend`，当接收者为 `nil` 时会返回未初始化栈内存。
- **修复建议**：ARM64 分支同样包裹 `nil` 判空与 `__builtin_memset(&_objc2_out_, 0, sizeof(_objc2_out_))`。

### [P0-7] `MainLoopWaker::wake` 跨线程无锁访问 GC 句柄，与 `finalize` 存在 UAF 竞态
- **位置**：`Objc2Runtime/runtime.m:8869-8882, 8935-8958, 8972-8989`
- **根因**：`objc2_main_loop_waker_wake(void *wrap_ptr)` 声明可从任意后台线程无锁、无 GIL 调用，但其入参 `wrap_ptr` 是 `moonbit_make_external_object` 分配的 GC 句柄，函数体内直接无同步读取 `w->state`、`w->source`、`w->rl`。若主线程同时触发 `close()` + GC 回收 `objc2_waker_wrap_finalize`，`CFRelease(w->source)` 和 `objc2_waker_state_release(w->state)` 可能在后台线程执行 `sig_source(w->source)`（第 8951 行）前释放底层对象，引发跨线程 UAF。
- **修复建议**：参照 `Objc2Runtime/mtq.c`，将 `source` 与 `rl` 移入独立 `malloc` + 原子 `refcnt` 的 `objc2_waker_state_t`，由外部线程通过显式 `retain`/`release` 持有 `state` 指针而非裸 GC 句柄，且仅在 `refcnt` 归零时 `CFRelease(source)`。

### [P1-8] `Foundation/kvo.mbt` 存在强引用环、未取消时 KVO 析构崩溃与多镜像类名冲突
- **位置**：`Foundation/kvo.mbt:43, 87-109`
- **根因**：
  1. **强引用环**：`observe_key_path` 返回的 `Subscription` 闭包强捕获了 `self`（第 107 行）。若调用方将 `Subscription` 存放在被观察对象或其关联状态中，立即形成强引用环。
  2. **丢弃 `Subscription` 导致泄漏与崩溃**：若未显式调用 `cancel()`，`kvo_handlers` 全局 `Map` 会永久泄漏闭包；一旦 `self` 被释放而未移除观察者，macOS/iOS KVO 运行时会直接抛出 `NSInternalInconsistencyException` 崩溃。
  3. **多镜像类名冲突**：第 43 行硬编码 `"Obc2FoundationSharedKvoObserver"`，未像 `Obc2DeallocObserver_%llx` 那样拼接 `@Objc2Runtime.image_id()`，在同进程加载多个 MoonBit 动态库/`.node` addon 时会冲突。
- **修复建议**：使用 `WeakRef` 弱持有 `self` 并挂接 `on_dealloc` 自动清理 `kvo_handlers` 与注销观察者；共享观察者类名拼接 `image_id()`。

### [P1-9] `Timer`（周期型）与 `MainLoopWaker` 的 GC Finalizer 未调用 `Invalidate`
- **位置**：`Objc2Runtime/runtime.m:8649-8661, 8869-8882`
- **根因**：`objc2_timer_wrap_finalize` 和 `objc2_waker_wrap_finalize` 仅调用 `CFRelease`，未调用 `CFRunLoopTimerInvalidate` / `CFRunLoopSourceInvalidate`。因为 `CFRunLoopGetMain()` 自身强持有已添加的 timer 和 source，丢弃句柄后周期定时器与 `CFRunLoopSource` 会永久留在主 RunLoop 中继续触发（并永久泄漏 `box` 与 `objc2_gil_sources`）。
- **修复建议**：对于周期型 timer（`!st->once`）和 `MainLoopWaker`，在明确无法再被用户取消（句柄被 GC）时，需通过安全的异步路径（不在 finalizer 内释放 GIL）触发 `Invalidate`；或明确文档要求并提供 `defer`/RAII 作用域。

### [P1-10] 生成器 Block 桩对 `BOOL` / `BOOL *stop` 硬编码 `signed char`，与 ARM64 `objc2_BOOL` 不一致
- **位置**：`Objc2Tools/emit_block_gen.mbt:158-167, 200-209`
- **根因**：`emit.mbt:62-72` 已专门定义跨架构的 `objc2_BOOL`（ARM64 为 `_Bool`，x86_64 为 `signed char`），但 `emit_block_gen.mbt` 在生成 Block 回调参数时对 `"bool"` 硬编码了 `signed char`、对 `"stop"` 硬编码了 `signed char *`。在 ARM64 上与 ObjC `BOOL`（`_Bool`）存在类型与指针严格别名不一致风险。
- **修复建议**：将 `"bool"` 和 `"stop"` 的 `c_ty` 统一改为 `objc2_BOOL` 和 `objc2_BOOL *`。

### [P2-7] `objc2_cf_retained_raw` 在无活跃 `@autoreleasepool` 的线程中调用 `CFAutorelease`
- **位置**：`Objc2Runtime/runtime.m:5633-5658`
- **根因**：当 `CFRetained[T]` 唯一持有且触发 Perceus 最后一次使用（`.raw()`）时，为延长生命周期调用了 `CFAutorelease(kept)`。在后台 pthread 或未包 `@autoreleasepool` 的高频循环中调用，会导致 CF 对象在池排空前持续堆积甚至泄漏至线程退出。
- **修复建议**：在文档与 lint 规则中持续推荐优先使用 `with_raw` 作用域接口而非 `.raw()`，并在需要长期运行的工作线程入口确保存在 `@autoreleasepool`。

### [P2-8] `Objc2Tools/emit_gil.mbt` 字符串切分插入 GIL 释放较脆弱且白名单覆盖偏窄
- **位置**：`Objc2Tools/emit_gil.mbt:7-47`
- **根因**：`release_gil_in_stubs` 通过 `p.find(") {\n")` 定位函数体开头插入 `objc2_gil_release()`，若未来模板格式微调（如多行签名或换行符变化）可能静默漏插；且 `fn_releases_gil` 启发式规则仅覆盖少量常见阻塞 C 函数，部分同步系统/IPC C API 仍可能持 GIL 阻塞。
- **修复建议**：在 C 代码生成阶段按 AST/IR 标记直接 emit `OBJC2_GIL_RELEASE_SCOPE`，而非生成后再做字符串替换。

---

## 六、第五轮新增审查发现（极端边界、高压力并发与剩余手写 C/M 层）

### [P0-8] `CoreLocation` 四个 `initWithCoordinate` 封装在参数判空提前返回时泄漏 `self`
- **位置**：`CoreLocation/cl_location_helpers.m:63-67, 90-94, 121-125, 155-161`
- **根因**：四个函数均先调用 `id r = objc2_unwrap_init(obj);`（内部执行 `[obj retain]`，预期由 `-initWithCoordinate:...` 消费），随后才检查 `if (r == nil || ts == nil)`（及第 159 行的 `|| si == nil`）。当 `r != nil` 但 `ts == nil` 或 `si == nil` 时，函数直接 `return NULL`，多出来的 `+1` retain 永远不会被释放，造成 `CLLocation` 对象永久泄漏。
- **修复建议**：先 unwrap `ts`（与 `si`）并校验非空，所有必需参数校验通过后再调用 `objc2_unwrap_init(obj)`。

### [P0-9] 多处 C 字符串 FFI 入口未校验 `Moonbit_array_length` 与 NUL 结尾（空 `Bytes` 越界读）
- **位置**：
  - `Security/common_crypto.c:116-130`（`objc2_sec_keychain_query` 直接读 `svc_ptr[0]` / `acct_ptr[0]` 并传给 `CFStringCreateWithCString`）
  - `Foundation/darwin_sys.c:44-50, 79-85, 186-194`（`sysctl_string` / `sysctl_int64` / `atomic_swap_files` 直接读 `[0]` 并传给 `sysctlbyname` / `renameatx_np`）
  - `IOKit/iokit_helpers.c:20-25`（`objc2_iokit_service_matching` 直接将 `name_cstr` 强转 `(const char *)` 传给 `IOServiceMatching`）
- **根因**：如果 MoonBit 侧传入空 `Bytes`（`len == 0`）或未以 `'\0'` 结尾的 `Bytes`，直接解引用 `ptr[0]` 或传给 C 字符串 API 会发生堆越界读（Heap Buffer Over-Read）。
- **修复建议**：统一复用 `Darwin/darwin.c` 中的 `objc2_darwin_cstr_buf` 模式（先检查 `Moonbit_array_length(b) > 0`，若末字节非 `'\0'` 则拷贝到带 NUL 结尾的栈/堆缓冲区）。

### [P1-11] `Network/nw_stub.c` 对全局静态 `nw_content_context_t` 传错所有权家族（过度释放风险）
- **位置**：`Network/nw_stub.c:564-569`（`objc2_nw_cover_context`）
- **根因**：`NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT` / `FINAL_MESSAGE_CONTEXT` / `DEFAULT_STREAM_CONTEXT` 是 `+0` 借用的系统全局对象，但第 568 行调用了 `objc2_wrap_returned((void *)c, 0)`（`OBJC2_FAMILY_ALLOC`，不 retain，GC 时直接 release）。虽然系统单例通常为 immortal，语义上属于所有权错误，应在开启僵尸对象检测或未来系统实现变动前修正。
- **修复建议**：将第 568 行的 `0` 改为 `5`（`OBJC2_FAMILY_OTHER`）。

### [P1-12] `CoreServices/fsevents_stub.m` 存在并发 `start`/`invalidate` 状态竞态与多镜像类名冲突
- **位置**：`CoreServices/fsevents_stub.m:27-33, 166-223`
- **根因**：
  1. **状态竞态**：`objc2_fsevents_watcher_start`（第 178 行）在 `OBJC2_GIL_RELEASE_SCOPE` 期间释放了 GIL；若另一线程并发调用 `objc2_fsevents_watcher_invalidate` 清空了 `box->stream = NULL` 并停止流，`start` 返回后第 183 行仍会无条件执行 `box->started = 1`，导致状态字段与底层流脱节。
  2. **多镜像类名冲突**：静态定义 `@interface Objc2FSEventWatcherBox` 未像 `Obc2DeallocObserver_%llx` 那样做 `image_id()` 隔离，同进程加载多个 MoonBit 动态库/`.node` addon 时会触发 ObjC 类名碰撞。
- **修复建议**：`start` 恢复 GIL 后重新校验 `box->stream == s` 再置位 `box->started = 1`；若需支持多镜像加载，改用运行时动态注册带 `image_id()` 后缀的类或独立 C 结构体。

### [P1-13] `Security/common_crypto.c` 存在高 CPU 加密/PBKDF2 持 GIL 阻塞与 AES-GCM 长度整数溢出
- **位置**：`Security/common_crypto.c:95-114, 282-305, 429`
- **根因**：
  1. **整数溢出**：`objc2_sec_aes_gcm_encrypt` 第 429 行 `(int32_t)Moonbit_array_length(out) < pt_len + 16` 在 `pt_len > INT32_MAX - 16` 时发生 32 位有符号溢出，可能绕过缓冲区大小校验。
  2. **高负载持 GIL 阻塞**：`objc2_sec_pbkdf2_hmac_sha256`（数十万次迭代耗时可达百毫秒级）以及大 buffer 的 `objc2_sec_aes_gcm_encrypt` / `decrypt` 全程持有 `objc2_gil`，高负载时会阻塞所有后台 Block/IMP 回调。
  3. **非恒定时间 GF 乘法**：`objc2_gcm_gf_mul`（第 289、299 行）包含依赖密钥/明文比特的分支判断（`if ((xi >> bit) & 1)`、`if (lsb)`），存在时序侧信道风险。
- **修复建议**：第 429 行改为 `(int64_t)` 比较；PBKDF2 与大输入 AES-GCM 拷贝/固定入参后在 `OBJC2_GIL_RELEASE_SCOPE` 内计算；`objc2_gcm_gf_mul` 改为无分支位掩码运算（`uint8_t mask = (uint8_t)(-((xi >> bit) & 1));`）。

### [P1-14] `Foundation/darwin_sys.c` 中 `gethostuuid`（最长阻塞 1 秒）与 `renameatx_np` 未释放 GIL
- **位置**：`Foundation/darwin_sys.c:116-117, 194`
- **根因**：`objc2_foundation_host_uuid` 传入 `{1, 0}`（1 秒超时）调用 `gethostuuid`，`objc2_foundation_atomic_swap_files` 调用 `renameatx_np` 磁盘原子交换，两者均未包裹 `OBJC2_GIL_RELEASE_SCOPE`。
- **修复建议**：在阻塞系统调用外层包裹 `OBJC2_GIL_RELEASE_SCOPE`（确保所有 `moonbit_bytes_t` 读取或拷贝在释放 GIL 前完成，或确保入参已被借用且不触碰 MoonBit 堆）。

### [P2-9] `Objc2Runtime/runtime.m` 的 `objc2_cfrunloop_driver_poll` 存在多余的 GIL 获取/释放往返
- **位置**：`Objc2Runtime/runtime.m:7430-7465`
- **根因**：第 7431 行先 `OBJC2_GIL_RELEASE_SCOPE` 释放 GIL，第 7432 行紧接着调用 `objc2_drain_deferred_decrefs()`（内部又 `OBJC2_GIL_HOLD_SCOPE` 重新加锁再解锁），第 7464 行再次调用 `objc2_drain_deferred_decrefs()`（再次加锁再解锁），随后作用域结束又 restore GIL。高频 poll 场景下每次多出 2 轮无谓的互斥锁往返。
- **修复建议**：将 `objc2_drain_deferred_decrefs()` 移到 `OBJC2_GIL_RELEASE_SCOPE` 的局部块前后（持有 GIL 时直接排空），减少高频锁竞争。

---

## 七、第六轮补充：Security 密码学加固、审核合规与 Phase 2 图形/音视频生产级增强

### [SEC-1] `Security/common_crypto.c` AES-GCM 硬件加速、恒定时间与敏感内存清理
- **位置**：`Security/common_crypto.c:269-539`、`Security/aes_gcm.mbt:34-78`
- **问题与优化点**：
  1. **GHASH 性能与侧信道**：`objc2_gcm_gf_mul`（第 282–305 行）目前为逐比特软件循环且含密钥/数据相关分支（`if ((xi >> bit) & 1)`、`if (lsb)`）。在 `#if defined(__ARM_FEATURE_CRYPTO)`（Apple Silicon / iOS）下改用 `<arm_neon.h>` 的 `vmull_p64`（硬件 `pmull`）可提升 50–100× 性能且天然恒定时间；软件回退路径改为无分支位掩码运算。
  2. **敏感栈内存残留**：退出前使用 Darwin 原生 `memset_s` 清理栈上的 `h`、`j0`、`icb`、`tag_mask`、`ks_batch`。
  3. **防溢出与 GIL 释放**：`pt_len + 16` 改用 64 位整数校验；PBKDF2 与大 buffer AES-GCM 在校验后包裹 `OBJC2_GIL_RELEASE_SCOPE`。

### [SEC-2] `Security/common_crypto.c` Ed25519 验签小阶点校验与大包 GIL 释放
- **位置**：`Security/common_crypto.c:847-901`、`Security/ed25519.mbt`
- **问题与优化点**：
  1. **小阶公钥（Small-Order Point）拒绝**：用于 `.jsbundle` / Capability Sandbox 策略验签时，建议显式拒绝 8 个已知小阶公钥，并补充 Wycheproof 边界测试向量。
  2. **大包验签释放 GIL**：`.hbc` / `.jsbundle` 体积可达数 MB，建议在 `objc2_sec_ed25519_verify` 的 SHA-512 + 标量乘核心段包裹 `OBJC2_GIL_RELEASE_SCOPE`。
  3. **跨平台收敛建议**：长远可将纯数学 Ed25519 验签沉淀至 `mbt-platforms` Ring-0 纯 MoonBit 模块，避免 `objc2`/`win32`/`linux`/`jni` 各自维护一套 C 实现。

### [COMP-1] `AppKit/appkit_hotkey.c` 硬编码 `dlopen` 路径替换
- **位置**：`AppKit/appkit_hotkey.c:45-54`
- **说明**：`Objc2Runtime/runtime.m` 中 `dlsym(RTLD_DEFAULT, ...)` 查找公开 CoreFoundation 符号完全安全；但 `appkit_hotkey.c` 中硬编码 `dlopen("/System/Library/Frameworks/Carbon.framework/...")` 在 Mac App Store 机审中偶发人工复核标记。建议在 macOS slice 改为常规弱链接 `-framework Carbon`（且确保未导入时可被 `ld64 -dead_strip` 裁除）。

### [PHASE2-1] 图形渲染生产级增强（面向跨平台 GUI 框架后端）
1. **`CAMetalLayer` Live Resize 无撕裂同步**：支持在 `NSWindowDelegate` `windowWillStartLiveResize:` 期间切换 `presentsWithTransaction = true` + `cmd.waitUntilScheduled()` + `drawable.present()`，缩放结束 `windowDidEndLiveResize:` 切回异步模式，消除拖拽缩放时的黑边与拉伸抖动。
2. **ProMotion 120Hz VSync 锁相与背压**：将 `CAMetalLayer` 渲染驱动从 `NSTimer` 全面升级为 `NSView.displayLink` / `CADisplayLink`（暴露 `preferredFrameRateRange`），并提供 `nextDrawable()` 超时/非阻塞监控。

### [PHASE2-2] 音视频零 GIL 实时域与全量 Sanitizer 门禁
1. **视频零拷贝零 GIL 管线**：在 C 层提供原子三缓冲（latest-frame slot）承接 `SCStreamOutput` / `AVCaptureVideoDataOutput` 的 `IOSurface` / `CVPixelBuffer`，后台采集线程绝不获取 `objc2_gil`，主渲染线程 VSync 时原子换取并绑定 `MTLTexture` 或 `CALayer.contents`。
2. **音频对称输入链路**：参照 `AudioToolbox/pcm_output_stub.c` 的无锁 SPSC Ring Buffer 模式补齐 AudioUnit 采集输入。
3. **Sanitizer 全量扩面（`scripts/sanitize.sh`）**：将默认 ASan/TSan 列表从 11 个包扩充至覆盖全部含手写 C/ObjC 的包（补充 `AppKit`、`CoreAudio`、`AudioToolbox`、`CoreServices`、`ScreenCaptureKit`、`Network`、`Security`、`ApplicationServices`），并增加“并发 GC Finalizer + 后台回调 + 高频 Resize”压测。

---

## 八、第七轮新增审查发现（音频实时控制、图像处理与文本排版边界）

### [P0-10] `AudioToolbox/pcm_output_stub.c`：`start`/`suspend` 与并发 `close` 对 `s->au` 存在 UAF 竞态
- **位置**：`AudioToolbox/pcm_output_stub.c:391-447`
- **根因**：`objc2_pcm_start`（第 408–409 行）与 `objc2_pcm_suspend`（第 437–438 行）在 `OBJC2_GIL_RELEASE_SCOPE` 内将 `s->au` 传给 `AudioOutputUnitStart` / `AudioOutputUnitStop`。若另一线程在 GIL 释放窗口内调用 `objc2_pcm_close` 触发 `AudioComponentInstanceDispose(au)`，正在执行 `Start`/`Stop` 的线程会访问已销毁的 `AudioComponentInstance`。
- **修复建议**：在 `objc2_pcm_inner_t` 中增加专用于控制路径的 `pthread_mutex_t ctrl_mu`（仅由 `start`/`suspend`/`close` 获取，绝不在实时渲染回调 `objc2_pcm_render_cb` 中加锁），确保 `Dispose` 不会与 `Start`/`Stop` 并发。

### [P0-11] `CoreGraphics/cg_callbacks.c`：`objc2_cg_unpremultiply_rgba8` 8 位无符号回绕导致花屏噪点
- **位置**：`CoreGraphics/cg_callbacks.c:466-480`
- **根因**：反预乘计算 `(p[0] * 255 + a / 2) / a` 后直接强转 `(uint8_t)` 而未钳位到 `255`。预乘图像经广色域转换或舍入可能出现 `channel > alpha`（如 `c=200, a=100`），运算结果超过 `255` 时会发生 `uint8_t` 整数回绕，在半透明边缘产生随机杂色噪点。
- **修复建议**：将每个通道计算结果先钳位至 `[0, 255]` 再写回 `uint8_t`。

### [P1-15] `AudioToolbox/pcm_output_stub.c`：`MaximumFramesPerSlice` 下限仅 64，蓝牙/HDMI 硬件切换缓冲时静音失败
- **位置**：`AudioToolbox/pcm_output_stub.c:342-348`（对照上游 `holt/platforms/apple-macos/driver/audio_driver.mbt:4` 期望 `MaximumFramesPerSlice >= 4096`）
- **根因**：当前设置 `max_frames = max(frames_per_buffer, 64)`，而上游 `audio_driver.mbt` 默认传 `256`。当 macOS 切换至蓝牙耳机（AirPods）、HDMI 输出或休眠唤醒导致硬件请求 512/1024/4096 帧渲染切片时，AudioUnit 会返回 `kAudioUnitErr_TooManyFramesToProcess`（`-10874`）导致输出静音。
- **修复建议**：将 `kAudioUnitProperty_MaximumFramesPerSlice` 下限提高至 `4096u`（`if (max_frames < 4096u) max_frames = 4096u;`）。

### [P1-16] `CoreGraphics/cg_callbacks.c`：`objc2_cg_copy_rgba8_fast` 漏判 `CFDataGetBytePtr` 空指针 & 大图解码持 GIL
- **位置**：`CoreGraphics/cg_callbacks.c:422, 521-535`
- **根因**：第 422 行未检查 `base != NULL` 即进入行拷贝循环；`objc2_cg_image_to_rgba_bytes`（第 521–534 行）对 4K/5K 截图执行 `CGContextDrawImage` + CPU 反预乘全程持有 `objc2_gil`，阻塞并发回调。
- **修复建议**：补齐 `base == NULL` 防御；在 `out` 分配完成后，将纯 C 的 `CGContextDrawImage` 与 `objc2_cg_unpremultiply_rgba8` 包裹在 `OBJC2_GIL_RELEASE_SCOPE` 内执行。

### [P2-10] `CoreText/ct_metrics.c`：`measure_frames` 未防御 `NaN`/`Inf` 传入 `CGPathCreateWithRect`
- **位置**：`CoreText/ct_metrics.c:207-223, 469-485`
- **根因**：当 `max_widths[i]` 或 `max_height` 为 `NaN`/`Inf` 时，`ceil(NaN)` 仍为 `NaN` 且 `NaN < 1.0` 为 `false`，会将非有限值传入 `CGRectMake` / `CGPathCreateWithRect`，可能触发 CoreGraphics 断言崩溃。
- **修复建议**：使用 `!isfinite(path_w) || path_w < 1.0`（同理 `path_h`）兜底回退到 `1.0`。

---

## 九、第八轮新增审查发现（渲染调度、跨层 Holt 集成与 Runtime 底层封装）

### [P0-12] 上游 `holt`：`apple_cg_draw_text_at` 的 `save`/`restore` 被 `CGContext::replay_batch` 自动平衡机制抵消（文字定位与翻转失效）
- **位置**：
  - `/Users/kee/.cursor/worktrees/holt/herdr-moonbit-migration/platforms/apple-common/cg_draw_batch.mbt:120-129`
  - `CoreGraphics/cg_batch.c:257-266, 678-682`
- **根因**：`objc2_cg_replay_batch` 在函数末尾 `done:` 强制执行 `while (save_depth > 0) { CGContextRestoreGState(ctx); save_depth--; }` 以防止异常路径泄漏 gstate。但 `apple_cg_draw_text_at` 将 `flip.save() + translate(x, y) + scale(1.0, -1.0)` 打包在一次 `flip.replay(ctx)` 中执行，导致 `replay` 返回前立刻把刚保存的 gstate 弹回，后续 `ct_line_draw(line.raw(), ctx)` 运行在未平移、未翻转的原始坐标系中；紧接着 `unflip.restore()` 因 `save_depth == 0` 成为空操作。
- **修复建议**：`apple_cg_draw_text_at` 改用 `CGContext::with_g_state`（或直接调用 `cg_context_save_g_state` / `translate_ctm` / `scale_ctm` / `restore_g_state`），切勿通过独立的 `CGDrawBatch::replay` 跨调用维持 gstate。

### [P0-13] `Objc2Runtime/extras.mbt`：`with_gil_released(f)` 在无 GIL 状态下执行 MoonBit 闭包，破坏单线程 RC 安全
- **位置**：
  - `Objc2Runtime/extras.mbt:648-652`
  - 上游调用点：`/Users/kee/.cursor/worktrees/holt/herdr-moonbit-migration/platforms/apple-macos/driver/toolkit_driver.mbt:12-23`（`stop_display_link_nogil`）
  - 生成器白名单：`Objc2Tools/emit_gil.mbt:7-20`
- **根因**：`with_gil_released(f)` 释放 `objc2_gil` 后直接执行任意 MoonBit 闭包 `f()`。`f()` 内部的 `try/catch`、Perceus RC、堆分配会与此时获取 `objc2_gil` 的后台线程并发操作单线程 MoonBit 堆。上游 `holt` 被迫使用 `with_gil_released` 包裹 `cv_display_link_stop`，根因是 `Objc2Tools/emit_gil.mbt` 未将 `CVDisplayLinkStop`（以及类似会同步等待回调线程退出的 C API）列入 `fn_releases_gil`。
- **修复建议**：
  1. 在 `Objc2Tools/emit_gil.mbt` 的 `fn_releases_gil` 中补充 `CVDisplayLinkStop`、`AudioOutputUnitStop`、`AudioComponentInstanceDispose` 等会阻塞等待后台回调的 C 函数，由 C 桩在纯 C 边界内自动释放/恢复 GIL。
  2. 将 `with_gil_released` 标记为不安全/废弃，避免业务代码在无 GIL 状态下执行 MoonBit 逻辑。

### [P1-17] 渲染调度架构缺陷：`holt` 通过 `CVDisplayLink` 在实时线程上争抢 `objc2_gil`（优先级反转 + 废弃 API）
- **位置**：
  - `/Users/kee/.cursor/worktrees/holt/herdr-moonbit-migration/platforms/apple-macos/driver/impl.mbt:663-688`
  - `CoreVideo`（缺少零 GIL `CVDisplayLink` → `MainLoopWaker` 桥接）
- **根因**：`impl.mbt` 用 `@CoreVideo.cv_display_link_set_output_handler` 传入 MoonBit Block 闭包来调用 `waker.wake()`。每帧 60Hz/120Hz VSync 都会在 CoreVideo 高优先级/实时线程上尝试获取 `objc2_gil`（开启 `OBJC2_ABORT_ON_RT_GIL=1` 时会直接 `abort`，主线程繁忙时引发优先级反转与掉帧，也是必须 hack `stop_display_link_nogil` 防死锁的根源）；同时 `CVDisplayLink` 已在 macOS 15 废弃。
- **修复建议**：
  1. 短期：在 `mbt-objc2/CoreVideo` 增加零 GIL C 辅助函数 `cv_display_link_bind_waker(link, waker)`，直接在 C 回调中调用锁无关的 `objc2_main_loop_waker_wake`，彻底避免 CoreVideo 线程触碰 `objc2_gil`。
  2. 中长期：macOS 14+ 全面迁移至主 RunLoop 驱动的 `NSView::display_link_with_target`（`CADisplayLink`），原生无跨线程锁争抢且支持 ProMotion 120Hz `preferredFrameRateRange`。

### [P1-18] `Objc2Runtime/runtime.m`：`NSInvocation` 结构体读取缺数组越界检查，`ret_object` 忽略 `+1` 所有权家族
- **位置**：`Objc2Runtime/runtime.m:8320-8340, 8388-8399, 8413-8437`
- **根因**：
  1. `objc2_inv_arg_doubles`（第 8320 行）和 `objc2_inv_arg_u64s`（第 8413 行）直接向 `out` 写入 `min(size, n * 8)` 字节，未校验 `Moonbit_array_length(out) >= n`。
  2. `objc2_inv_ret_object`（第 8388 行）无条件返回 `[[o retain] autorelease]`（`+0`），未像 `objc2_imp_extract_retained_id` 那样检查 selector 是否属于 `alloc`/`new`/`copy`/`mutableCopy`/`init` 家族。
- **修复建议**：补齐 `Moonbit_array_length(out) < n` 防御检查；在 `objc2_inv_ret_object` 中根据 `[inv selector]` 的所有权家族决定返回 `+1` retain 还是 `+0` autorelease。

---

## 十、第九轮新增审查发现（LP64 ABI 越界、Runtime 深水区与生成器栈溢出）

### [P0-14] `Objc2Tools/emit_inout.mbt`：LP64 下 `^l` / `^L`（`long *` / `unsigned long *`）错映射为 32 位缓冲，存在 4 字节堆越界写
- **位置**：`Objc2Tools/emit_inout.mbt:19-25`
- **根因**：在全仓其他模块（`emit_struct.mbt:195`、`emit_block.mbt:116`、`runtime.m:8459`）中，`l` / `L` 在 64 位 Apple LP64 平台上均按 8 字节 `Int64` / `UInt64` 处理；但 `inout_ref_kind` 将 `"i" | "l"` 映射到 `("i32", "Int")`、`"I" | "L"` 映射到 `("u32", "UInt")`。
  凡是接收 `long *` / `unsigned long *`（如 `NSInteger *` / `NSUInteger *` / `CFIndex *` / `size_t *`）的 in/out 参数，MoonBit 仅分配 4 字节 `Bytes` 缓冲区，底层 C/ObjC 函数写入 8 字节时会直接发生 **4 字节 Heap Buffer Overflow**。
- **修复建议**：将 `"l"` 移至 `Some(("i64", "Int64"))`，将 `"L"` 移至 `Some(("u64", "UInt64"))`，并重新运行 `generate` 同步受影响桩代码。

### [P0-15] `Objc2Runtime/runtime.m`：4 个 Block Invoke 在后台线程漏掉 `closure` 生命周期锚定（UAF 风险）
- **位置**：`Objc2Runtime/runtime.m:2554-2561, 2585-2591, 2614-2621, 2645-2652`
  （`objc2_block_invoke_comparator`、`objc2_block_invoke_predicate`、`objc2_block_invoke_id_bool`、`objc2_block_invoke_id_id_stop`）
- **根因**：这 4 个函数在调用 `block->call` 前后写了 `if (on_main) { moonbit_incref(closure); } ... if (on_main) { moonbit_decref(closure); }`（历史遗留写法），与同文件其余 20+ 个 Block Invoke（在 `OBJC2_GIL_HOLD_SCOPE` 下无条件 `incref`/`decref`）不一致。当这些 Block 在后台线程（`on_main == 0`）执行且闭包内部触发了释放 GIL 的 ObjC 消息发送时，若另一线程并发 dispose 该 Block，`closure` 会因缺少执行期 pin 而发生 Use-After-Free。
- **修复建议**：移除这 4 处 `if (on_main)` 判断，统一在 `OBJC2_GIL_HOLD_SCOPE` 下无条件 `moonbit_incref(closure)` / `moonbit_decref(closure)`。

### [P0-16] `Objc2Runtime/runtime.m`：4 个 `objc2_get_cf_*` 懒加载函数指针存在非原子并发 Data Race
- **位置**：`Objc2Runtime/runtime.m:5699-5729`（`objc2_get_cf_retain` / `release` / `autorelease` / `equal`）
- **根因**：四个函数对局部 `static fn` 执行普通非原子读/写（`if (fn == NULL) { fn = dlsym(...); }`）。由于 `objc2_do_cf_retain` / `objc2_do_cf_release` 会在无 GIL 的后台 GCD/XPC 线程中被 `AsyncBox` 完成回调并发调用（第 6861、6793 行），首次并发初始化构成 C11 Data Race（UB / TSan 告警）。
- **修复建议**：改为 `__atomic_load_n(&fn, __ATOMIC_ACQUIRE)` + `__atomic_store_n(&fn, resolved, __ATOMIC_RELEASE)`（或统一用 `dispatch_once` 一次解析四个符号）。

### [P1-19] `Objc2Tools/emit_array.mbt`：`const id *` 数组参数使用无上限 C99 VLA，大数组直接栈溢出（SIGSEGV）
- **位置**：`Objc2Tools/emit_array.mbt:28-38`
- **根因**：`id_array_c_param` 直接在 C 栈上生成 `void *<name>_ids[<name>_n > 0 ? <name>_n : 1];`。macOS/iOS 后台 GCD/pthread 默认栈大小仅 512 KB，传入 6 万个以上元素到 `const id *` 方法（如 `NSArray::array_with_objects` 或 Metal 批量资源绑定）会直接触发栈溢出崩溃。
- **修复建议**：改为小数组走栈缓冲（如 `void *stack_ids[64]`），超过阈值走 `malloc` 并在发送完成后 `free`。

### [P1-20] `Objc2Runtime/runtime.m`：`AsyncBox` / `AsyncStream` GC Finalizer 仍持 GIL 同步 `[obj release]`（AB-BA 死锁盲区）
- **位置**：`Objc2Runtime/runtime.m:6778-6809, 7736-7759`
- **根因**：P1-4 为 `objc2_object_finalize` 补上了每线程延迟 ObjC release 队列以防 `-dealloc` 等待后台线程导致的 AB-BA 死锁，但 `objc2_async_box_finalize` 与 `objc2_async_stream_finalize` 调用的 `*_release_raw` 在 `refs == 1` 时仍会直接持 GIL 同步 `[raw->obj0 release]`、`[raw->cancel_target release]`、`[n->obj0 release]`（例如持有 `NSURLSessionTask`、`NSOperation` 或媒体对象）。
- **修复建议**：在 `objc2_async_box_release_raw` 与 `objc2_async_stream_release_raw` 中，当 `OBJC2_GIL_HELD()` 为真时，将 ObjC 对象释放路由至 `objc2_defer_objc_release(obj)`。

### [P1-21] `Objc2Runtime/runtime.m`：`NSData` 切片构造泄漏至 root autoreleasepool，`NSMutableData` 追加无异常保护，`CFString` 缺空指针兜底
- **位置**：`Objc2Runtime/runtime.m:5665-5676, 6040-6065`
- **根因**：
  1. `objc2_nsdata_from_bytes_slice`（第 6049 行）调用 `[NSData dataWithBytes:ptr length:n]`（返回 autoreleased 对象）且未包 `@autoreleasepool`，在 CLI/高频循环下会持续向 root pool 泄漏；应改为 `[[NSData alloc] initWithBytes:ptr length:n]`（`OBJC2_FAMILY_ALLOC`，零 pool 开销）。
  2. `objc2_nsmutabledata_append_bytes_slice`（第 6064 行）未包裹 `OBJC2_TRY`/`@catch`，对不可变 `NSData` 或 OOM 场景会直接抛出未捕获 `NSException` 穿透 FFI。
  3. `objc2_cfstring_from_mbt_string`（第 5671 行）在 `str == NULL && len == 0` 时直接传 `NULL` 给 `initWithCharacters:length:`，应与上方的 `objc2_nsstring_from_mbt_string` 一致使用 `static const UniChar empty_ch = 0;` 兜底。

### [P2-11] `Objc2Runtime/runtime.m`：`objc2_class_register_default` 与 `objc2_class_set_factory` 覆盖写入时泄漏旧 MoonBit 对象
- **位置**：`Objc2Runtime/runtime.m:3460-3504`
- **根因**：当 `overwrite != 0` 或重复调用 `objc2_class_set_factory` 替换已有 `e->default_host` / `e->factory` 时，直接覆盖指针而未对旧对象执行 `moonbit_decref`，导致永久泄漏。
- **修复建议**：在持 `objc2_class_table_mu` 替换前取出 `old_host` / `old_factory`，解锁后在 GIL 保护下执行 `moonbit_decref(old)`。

---

## 十一、第十轮新增审查发现（`send.m` 错槽、Super Send 泄漏、复检遗留与 Multi-Out 越界）

### [P0-17] 复检确认：`objc2_class_new` 异常/失败分支双 `release` 导致 Over-Release 崩溃
- **位置**：`Objc2Runtime/runtime.m:4610-4628`
- **根因**：`-init` 按 Cocoa `ns_consumes_self` 规则返回 `nil` 时已消费 `allocated` 的 `+1`；若 `allocated` 因外部引用或 autorelease pool 仍存活（`still_alive != nil`），当前代码连调两次 `[still_alive release]` 会多释放一次触发 Over-Release 崩溃。
- **修复建议**：清理 `_mbt` ivar 并配对释放 `host` / `objc2_gil_sources` 后，仅调用**一次** `[still_alive release]` 平衡 `objc_loadWeakRetained`。

### [P0-18] 复检确认：`objc2_main_loop_waker_close` 释放 GIL 期间缺少 `retain_pair` 保护（跨线程 UAF）
- **位置**：`Objc2Runtime/runtime.m:9288-9310`
- **根因**：`close` 先将 `st->active` 置 `0`，随后在 `OBJC2_GIL_RELEASE_SCOPE` 内调用 `CFRunLoopSourceInvalidate(st->source)`。若释放 GIL 期间并发触发 GC 回收 `w`（`objc2_waker_wrap_finalize`），`finalize` 见 `active == 0` 会直接将 `wake_refs` 归零并执行 `CFRelease(st->source)` + `free(st)`，导致 `close` 发生 UAF。
- **修复建议**：`close` 开头先调用 `if (!objc2_waker_try_retain_pair(st)) return;`，在 `invalidate` 结束后配对调用 `objc2_waker_release_pair(st)`。

### [P1-22] `Objc2Runtime/runtime.m`：8 个 `objc2_msg_send_super_id*` 在 `superclass == NULL` 时泄漏 `INIT` 家族 `receiver`
- **位置**：`Objc2Runtime/runtime.m:4866-5019`
  （`objc2_msg_send_super_id`、`id_id`、`id_id_id`、`id_d2`、`id_d4`、`id_d2_id`、`id_i64`、`id_id_sel`）
- **根因**：8 个函数均先求值 `!objc2_instance_family(obj, sel, family, &receiver, &op)` 再判断 `|| superclass == NULL`。当 `family == OBJC2_FAMILY_INIT` 且 `superclass == NULL` 时，`objc2_instance_family` 已调用 `objc2_unwrap_init(obj)` 执行 `[obj retain]`，随后直接 `return NULL`，导致 `+1` 引用永久泄漏。
- **修复建议**：将判断顺序统一调整为 `if (superclass == NULL || !objc2_instance_family(...))`。

### [P1-23] `Objc2Runtime/send.m`：`*_error` Trampoline 在早退路径未设置/清理 `objc2_tls_nserror`
- **位置**：`Objc2Runtime/send.m:3501-4366`（全部 `objc2_msg_send_bool_*_error` 与 `objc2_msg_send_id_*_error`）
- **根因**：在 `if (!recv_obj(...))` / `if (!recv_cls(...))` / `if (!recv_obj_family(...))` 早退返回 `0` 或 `NULL` 时，未调用 `objc2_stash_nserror_failed(NULL, 1)`。后续 MoonBit 侧调用 `check_nserror()`（`object.mbt:358`）时：
  1. 若 TLS 中残留了此前未消费的错误，会误报无关的陈旧 `NSError`；
  2. 若 TLS 为空，`bool_*_error` 方法返回 `0` 后 `check_nserror()` 不会抛出 `CocoaError`，将失败静默吞掉。
- **修复建议**：在所有 `*_error` trampoline 的早退分支先调用 `objc2_stash_nserror_failed(NULL, 1)` 再返回 `0` / `NULL`（同时确保 `recv_obj_family` 失败路径不会在 `sel == NULL` 时多 retain）。

### [P1-24] 复检确认：`Sqlite3/sqlite3_stub.c` 剩余读/绑定接口未加 `box->mu` 锁 & `generated/` 未重新生成
- **位置**：`Sqlite3/sqlite3_stub.c:228-324, 368-439`、`generated/`
- **说明**：
  1. `bind_*`、`column_*`、`changes`、`last_insert_rowid`、`db_errmsg`、`stmt_errmsg` 仍无 `box->mu` 保护，并发 `close`/`finalize` 时可绕过锁读写底层句柄。
  2. `Objc2Tools` 修改完 P0-6 / P1-10 / P2-8 / P0-14 / P1-19 后，需统一运行 `./scripts/objc2-build.sh generate -j 8` 刷入 `generated/`。

### [P2-12] `Objc2Tools/emit_multi_out.mbt`：带非状态主返回值时 16 个 out-param 触发 TLS Lane 越界（Off-by-one）
- **位置**：`Objc2Tools/emit_multi_out.mbt:11-14, 97-105`
- **根因**：`multi_out_ok` 允许 `outs.length() <= 16`，但当 `multi_out_primary_ty(f) is Some(_)` 时，out-param 从 lane `1` 开始存放（`k + 1`），第 16 个 out-param 写入 `lane 16` 超出 `objc2_tls_i64_lanes[16]` 有效范围 `0..15` 并被静默丢弃为 `0`。
- **修复建议**：当 `multi_out_primary_ty(f) is Some(_)` 时将 `outs.length()` 上限收紧为 `15`（或统一用 `multi_out_lane_end(f, outs) > 16` 校验）。

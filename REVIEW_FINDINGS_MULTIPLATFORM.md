# `mbt-objc2` 多平台（iOS / tvOS / visionOS / watchOS / Mac Catalyst）深度审查问题清单

> 审查范围：非 macOS 苹果平台切片（`ios` / `ios-sim` / `tvos` / `visionos` / `watchos` / `maccatalyst`）的 Runtime、手写 C/ObjC 覆盖层、ABI、打包与跨平台构建门禁，以及上游 Holt 移动端驱动（`apple-ios` / `apple-visionos` / `apple-common`）。
> 上游架构参考：`/Users/kee/Workspace/mbt-platforms/ARCHITECTURE.md`、`/Users/kee/Workspace/mbt-platforms/UI_RUNTIME_ARCHITECTURE.md`。
> 架构基线决策：**全线 Apple 平台统一仅支持 64 位 LP64（`arm64` / `x86_64`），彻底移除 `watchos-arm64_32`（ILP32）历史遗留**。
> 用途：供外部 Agent 逐项实施修复与补齐跨平台测试。

---

## 一、P0：跨平台编译合规、64 位 LP64 统一与 GIL 正确性

### [IOS-P0-1] `Objc2Runtime/runtime.m` 的 PTY 实现仅屏蔽 `_WIN32`，未在 iOS / tvOS / watchOS / visionOS 上禁用
- **位置**：`Objc2Runtime/runtime.m:5822-5980`
- **根因**：`objc2_pty_open`（第 5879 行）、`objc2_pty_pts_name`（第 5895 行）、`objc2_pty_set_winsize`（第 5958 行）仅在 `#ifdef _WIN32` 分支返回 `ENOSYS` stub；在非 Windows 平台上会无条件编译 `posix_openpt`、`grantpt`、`unlockpt`、`ptsname_r`、`ptsname` 和 `ioctl(..., TIOCSWINSZ)`。这些接口在 iOS / tvOS / watchOS / visionOS SDK 中为 `API_UNAVAILABLE` 或受沙盒禁止，且当前被 `scripts/check-stubs.sh:45` 的 `-Wno-everything` 掩盖了告警。
- **修复建议**：将第 5822 行条件改为 `#if defined(_WIN32) || !TARGET_OS_OSX`（与 `scripts/ios-shims/spawn.h:14` 的平台策略对齐），确保非 macOS 苹果切片走 `ENOSYS` stub，既消除不可用 API 告警也避免 App Store 审核风险。

### [WATCH-P0-2] 彻底移除 `watchos-arm64_32`（ILP32）遗留，全平台统一锁定 64 位 LP64（`arm64`）
- **决策**：macOS 14+、iOS 17+、tvOS 17+、visionOS 1+、Mac Catalyst 17+ 均已 100% 为 64 位 LP64；watchOS 仅面向支持 64 位 `arm64` 的新设备（Series 9 / Ultra 2 及更新机型与 Simulator），不再兼容 `arm64_32`（ILP32）。
- **需清理/调整位置（共 5 处）**：
  1. `scripts/apple-cc/cc:39, 99`：移除 `watchos-arm64_32` 分支（或显式报错拒绝 `arm64_32`），并将第 99 行默认 triple 改为 `TRIPLE="${EXPLICIT_ARCH:-arm64}-apple-watchos${OBJC2_MIN_WATCHOS}"`。
  2. `Objc2Tools/config.mbt:113`：将 `WatchOS => "arm64_32-apple-watchos\{f[3]}"` 改为 `WatchOS => "arm64-apple-watchos\{f[3]}"`。
  3. `scripts/prebuild.py:89` 与 `scripts/prebuild.mjs:77`：移除 `"watchos-arm64_32"` 映射条目。
  4. `Objc2Tools/TRANSLATOR.md:1522`：更新平台表，将 `arm64_32-apple-watchos10.0` 改为 `arm64-apple-watchos10.0` 并注明仅支持 64 位 LP64。
  5. `Objc2Runtime/runtime.h`：增加编译期硬守卫 `#if !defined(__LP64__) \n #error "opraying/objc2 requires a 64-bit LP64 Apple target (arm64_32/ILP32 is unsupported)" \n #endif`，防止未来误编 32 位架构。
- **顺手加固**：`Objc2Runtime/runtime.m:5369-5370`（`objc2_object_hash`）建议将 `NSUInteger h = [ia hash];` 写为 `uint64_t h = (uint64_t)[ia hash];`，消除位宽隐含假设。

### [WATCH-P0-3] `Objc2Tools/emit_gil.mbt` 遗漏 `WKApplicationMain`，watchOS 主循环入口未释放 GIL
- **位置**：`Objc2Tools/emit_gil.mbt:8-12`
- **根因**：`fn_releases_gil` 已列入 `UIApplicationMain`、`NSApplicationMain`、`dispatch_main`，但遗漏了 watchOS 的 `WKApplicationMain`。在 watchOS 上进入主循环时会全程持锁导致后台 Block/IMP 回调死锁。
- **修复建议**：在 `fn_releases_gil` 中补充 `name == "WKApplicationMain"`（若需要重新生成 WatchKit 桩则同步更新 `generated/`）。

---

## 二、P1：iOS / Catalyst 运行时生命周期、音频、Metal、Keychain 与打包缺陷

### [IOS-P1-1] `AudioToolbox/pcm_output_stub.c` 的 `RemoteIO` 缺少 `AVAudioSession` 激活与中断/重置恢复
- **位置**：`AudioToolbox/pcm_output_stub.c:322-446`（上游直接支撑 `opraying/webaudio` 与 Holt 移动端音频）
- **根因**：`!TARGET_OS_OSX` 分支已正确使用 `kAudioUnitSubType_RemoteIO` 并将 `MaximumFramesPerSlice` 设为 `>= 4096`，但在 iOS / tvOS / visionOS 真机上：
  1. 未配置和激活 `AVAudioSession`（默认 `SoloAmbient` 受硬件静音键影响，且后台/抢占场景下 `AudioOutputUnitStart` 可能直接失败）；
  2. 未订阅 `AVAudioSessionInterruptionNotification` 与 `AVAudioSessionMediaServicesWereResetNotification`。真机来电、Siri、闹钟中断或媒体服务重置后，AudioUnit 不会自动恢复或重建，导致 `webaudio` 输出永久静音。
- **修复建议**：在 `TARGET_OS_IPHONE && !TARGET_OS_MACCATALYST` 路径提供 `AVAudioSession` 激活辅助（支持配置 Category/Mode）及中断/媒体服务重置回调钩子，在 `InterruptionEnded (ShouldResume)` 时自动重新拉起 `AudioOutputUnitStart`。

### [IOS-P1-2] `Security/common_crypto.c` 的 Keychain 封装缺少 iOS 可访问性策略与 App Group / Catalyst 适配
- **位置**：`Security/common_crypto.c:266-324`
- **根因**：
  1. `objc2_sec_keychain_query` / `objc2_sec_keychain_set` 未设置 `kSecAttrAccessible`，在 iOS 上默认使用 `kSecAttrAccessibleWhenUnlocked`。当 App 在后台推送、后台刷新、Widget 或锁屏音频任务中读取凭据时，会直接返回 `errSecInteractionNotAllowed`（`-25308`）。
  2. 未暴露 `kSecAttrAccessGroup` 与 `kSecUseDataProtectionKeychain` 参数，iOS 扩展间共享凭据或 Mac Catalyst 下使用数据保护钥匙串时无法配置；未签名 Simulator 触发 `errSecMissingEntitlement`（`-34018`）时也缺少明确诊断。
- **修复建议**：为 `keychain_set` 增加可选 `accessibility`（支持 `AfterFirstUnlockThisDeviceOnly` 等）与 `access_group` 参数，并在文档/错误层明确 `-34018` 与 `-25308` 的触发原因。

### [IOS-P1-3] `Metal/mtl.mbt:291-299` 在非 macOS 切片下可能误选 `MTLStorageMode::managed()`
- **位置**：`Metal/mtl.mbt:291-299`（`MTLDevice::new_texture_from_iosurface`）
- **根因**：未传入 `storage_mode` 时仅按 `self.has_unified_memory()` 分支，为 `false` 时回退到 `MTLStorageMode::managed()`。但在 Intel 宿主机运行的 `x86_64` iOS/tvOS/visionOS Simulator（独显）或非 macOS 切片上，`MTLStorageModeManaged` 不可用，传入会导致 Metal 运行时抛 `NSInvalidArgumentException`。
- **修复建议**：当 `@Objc2Runtime.target_os() != MacOS` 时，无条件默认使用 `MTLStorageMode::shared()`。

### [UIKIT-P1-4] `UIKit/uikit.mbt:917-961` 的 `UIView::on_display_frame` 丢弃 `Subscription` 永久泄漏且未接入 ProMotion 120Hz
- **位置**：`UIKit/uikit.mbt:917-961`
- **根因**：
  1. `CADisplayLink` 强持有 `target_obj`，`NSRunLoop.mainRunLoop` 强持有 `link`，且函数体直接 `ignore(self)` 未挂接 `on_dealloc`。一旦调用方遗忘 `cancel()`，display link 会永久留在主 RunLoop 中空转并泄漏 `handler` 与 `objc2_gil_sources`。
  2. 未暴露 `preferredFrameRateRange` 配置（配合 `Info.plist` 的 `CADisableMinimumFrameDurationOnPhone=YES` 才能在 ProMotion 机型跑满 120Hz）。
- **修复建议**：在 `self` 上挂接 `on_dealloc` 自动触发 `invalidate()`，并补充 `preferred_frame_rate_range` 可选参数。

### [BUNDLE-P1-5] `scripts/bundle-app.sh` 对 Mac Catalyst、iOS/visionOS Scene 及 watchOS 的 `Info.plist` 与启动逻辑有误
- **位置**：`scripts/bundle-app.sh:311-382, 403-416`
- **根因**：
  1. **Mac Catalyst 版本号写错**（第 317、352–353 行）：将 `OBJC2_MIN_MACCATALYST=17.0`（iOS 语义版本）直接写入 `LSMinimumSystemVersion`。但 macOS LaunchServices 按 macOS 版本号校验该字段（iOS 17 对应 macOS `14.0`），会导致 Catalyst 应用在 macOS 14/15 上被系统拒绝启动（对比 `Objc2Runtime/runtime.m:6387-6391` 已正确处理了 `+3` 偏移）。
  2. **缺少 `UIApplicationSceneManifest` 与屏幕方向配置**（第 371–378 行）：iOS/iPadOS 与 visionOS 未写入 `UIApplicationSceneManifest`（`UISceneConfigurations`）及 `UISupportedInterfaceOrientations`，在 visionOS 和现代 iPadOS 多窗口场景下无法以标准 Scene 生命周期启动。
  3. **watchOS 缺失配置与 `--run` 遗漏**（第 371–378、408 行）：未给 `watchos`/`watchos-sim` 写入 `UIDeviceFamily = [4]` 与 `WKApplication = true`；`--run` 的 `case` 漏掉了 `watchos-sim`。
  4. **Mac Catalyst 直接 `exec` 可执行文件**（第 405–406 行）：绕过 LaunchServices 直接运行 `Contents/MacOS/<bin>` 会导致 Catalyst 窗口/沙盒环境初始化异常，应改用 `open -W -n "${OUT_APP}"`。
- **修复建议**：对 `maccatalyst` 将 `LSMinimumSystemVersion` 映射回 `OBJC2_MIN_MACOS`（或 `min_os - 3`）；补齐 iOS/visionOS/watchOS 的 `Info.plist` 字段与 `watchos-sim` 的 `simctl` 启动分支；Catalyst `--run` 改用 `open -W -n`。

### [CI-P1-6] `scripts/check-stubs.sh` 跨平台验证门禁存在盲区
- **位置**：`scripts/check-stubs.sh:11, 34-46`
- **根因**：
  1. 第 45 行传了 `-Wno-everything`，吞掉了 `-Wunguarded-availability`、`-Wavailability` 等跨平台关键诊断（直接导致 `[IOS-P0-1]` 未被发现）。
  2. `maccatalyst` 分支（第 39 行）未同步 `scripts/apple-cc/cc:127-131` 中的 `-isystem ${SDK_PATH}/System/iOSSupport/usr/include` 与 `-iframework ${SDK_PATH}/System/iOSSupport/System/Library/Frameworks`，无法真实检验 Catalyst 下的 UIKit/iOSSupport 桩。
  3. 默认仅检查 `macos` 和 `ios-sim`，未覆盖 `ios` 真机、`tvos-sim`、`visionos-sim`、`watchos-sim` 和 `maccatalyst`。
- **修复建议**：将 `-Wno-everything` 收紧为针对手写 `.c/.m` 至少开启 `-Wunguarded-availability -Wavailability`；补齐 `maccatalyst` 的 `iOSSupport` 搜索路径，并将 `maccatalyst`/`tvos-sim`/`visionos-sim`/`watchos-sim` 纳入定期 CI 矩阵。

---

## 三、P2：工具链细节、网络状态与 UIKit 移动端覆盖层补齐

### [TOOL-P2-1] `scripts/apple-cc/cc`、`scripts/ios-shims` 与 `scripts/prebuild.py` 边界细节
- **`scripts/apple-cc/cc:167-175`**：目前仅过滤了目标 SDK 中不存在的 `-framework <Name>`，未同步过滤 `-weak_framework <Name>`。
- **`scripts/ios-shims/sys/random.h:8-11`**：`getentropy` shim 在 `buflen > 256` 返回 `-1` 时未设置 `errno = EIO`（POSIX/Darwin 规范要求）。
- **`scripts/prebuild.py:118-121`**：`CoreGraphics/cg_batch.c:694-829` 直接调用 `IOSurface*` C API，建议在 `EXTRA` 中显式列出 `"CoreGraphics": ["IOSurface"]`，避免未来解除模块间传递导入时在 iOS/tvOS/visionOS 上出现链接缺失。

### [IOS-P2-2] `Network/nw_stub.c` 未处理 iOS `nw_connection_state_waiting`
- **位置**：`Network/nw_stub.c:430-445`
- **根因**：仅处理 `ready` / `failed` / `cancelled`。在 iOS 蜂窝/Wi-Fi 切换、飞行模式或用户拒绝 Local Network 隐私权限时，`NWConnection` 会停留在 `nw_connection_state_waiting` 而永不进入 `failed`，导致 `ready_box` 永久挂起。
- **修复建议**：暴露 waiting 状态回调或提供 `fail_on_waiting` 选项，防止移动端网络切换时连接永久卡死。

### [UIKIT-P2-3] `UIKit/` 覆盖层面向 Holt 移动端驱动的生产级能力补齐
- **移动端几何与输入适配**：补齐 `UIView.safeAreaInsets`、键盘高度变化通知（`UIKeyboardWillChangeFrameNotification`）以及 `trait_change.mbt` 与 `on_dealloc` 的自动解绑联动，避免 `Subscription` 遗忘取消时残留观察注册。

---

## 四、上游 Holt 移动端驱动（`apple-ios` / `apple-visionos` / `apple-common`）同步修复项

> 仓库路径：`/Users/kee/.cursor/worktrees/holt/herdr-moonbit-migration/platforms/`

### [HOLT-IOS-P0-1] `apple-ios/driver/background.mbt` 后台任务过期回调为空，触发 iOS Watchdog（`0x8badf00d`）强杀
- **位置**：`platforms/apple-ios/driver/background.mbt:48-55`
- **根因**：`begin_background_task_with_name(..., expiration_handler=fn() { () })` 在系统触发超时回调时未同步调用 `app.end_background_task(bg_id)` 并清理 `active_bg_ids`；同时未校验返回值是否为 `UIBackgroundTaskInvalid`。真机进入后台约 30 秒后会被 RunningBoard 直接终止。
- **修复建议**：校验 `bg_id != UIBackgroundTaskInvalid`，并在 `expiration_handler` 中立即调用 `app.end_background_task(bg_id)` 并从 `active_bg_ids` 移除。

### [HOLT-IOS-P0-2] `apple-ios/driver/window.mbt` 与 `app_runner/run.mbt` 存在窗口/旋转/多任务生命周期缺陷
- **位置**：`platforms/apple-ios/app_runner/run.mbt:61`、`platforms/apple-ios/driver/window.mbt:141-205`、`platforms/apple-ios/driver/toolkit_driver.mbt:816-832`
- **根因**：
  1. `run.mbt:61` 在进入 `UIApplicationMain` 之前即实例化 `UIView::new()`（早于 `UIApplication` 初始化创建 UIKit 视图在真机上存在崩溃/状态异常风险）。
  2. `mount_window` 与 `viewport_metrics` 依赖已废弃的 `UIScreen::main_screen().bounds()` 而非 `UIWindowScene` / `UIWindow.bounds`，在 iPad Split View、Slide Over、Stage Manager 和 Mac Catalyst 下尺寸错误。
  3. `on_resize` 仅在启动 `mount_window` 时触发一次，缺少屏幕旋转（`viewWillTransitionToSize:` / `viewDidLayoutSubviews`）监听，横竖屏切换或分屏拖拽时布局不会重排。
  4. `HoltIosAppDelegate` 类名未拼接 `@Objc2Runtime.image_id()`。

### [HOLT-VISION-P0-3] `apple-visionos/driver/toolkit_driver.mbt:702` 调用 visionOS 不可用的 `UIScreen::main_screen()`
- **位置**：`platforms/apple-visionos/driver/toolkit_driver.mbt:698-723`
- **根因**：visionOS SDK 中 `UIScreen` 已完全移除（`API_UNAVAILABLE(visionos)`），`viewport_metrics` 直接调用 `@UIKit.UIScreen::main_screen()` 在真机/模拟器上会失败或返回无效几何，应改为从挂载的 `UIWindow` / `UIWindowScene.effectiveGeometry` 读取。

### [HOLT-COMMON-P0-4] `apple-common/cg_draw_batch.mbt:120-129` 的 `save`/`restore` 自动平衡缺陷仍未修复
- **位置**：`platforms/apple-common/cg_draw_batch.mbt:120-129`
- **根因**：`flip.save() + flip.replay(ctx)` 返回前被 `CGContext::replay_batch` 的 `done:` 自动平衡机制立刻弹栈，导致后续 `ct_line_draw` 运行在未平移、未翻转的原始坐标系中，影响 macOS、iOS、tvOS 和 visionOS 四端的 `HDB1` 文本绘制。
- **修复建议**：改用 `CGContext::with_g_state`（或直接调用 `cg_context_save_g_state` / `translate_ctm` / `scale_ctm` / `restore_g_state`）。

### [HOLT-IOS-P1-1] 主线程同步自旋 `pump_main_run_loop_ms` 与 `CAMetalLayer` 缩放不同步
- **主线程嵌套 RunLoop 自旋**：`apple-ios/driver/biometrics.mbt:80-84`（最长阻塞 60s）与 `apple-ios/driver/dialog.mbt:133, 214, 289` 通过 `while` + `pump_main_run_loop_ms` 把异步系统弹窗/Face ID 硬转同步，容易引发主线程重入、触摸卡死与 Watchdog 超时，建议改造为异步回调或挂起协程。
- **`CAMetalLayer` 初始缩放与零尺寸保护**：`apple-ios/driver/toolkit_driver.mbt:526-529, 720-732` 创建 `CAMetalLayer` 时使用初始默认 `scale = 2.0`（3× 机型不匹配），后续 `set_viewport_size` 更新 `self.scale` 时未同步刷新既有 `metal_layers` 的 `contentsScale`；且 `frame.w == 0 || frame.h == 0` 时未跳过 `set_drawable_size`。

///|
/// C functions that can park the calling thread until other threads run or
/// perform synchronous IPC / I/O: app mains, run loops, waits, sync dispatch,
/// blocking stream I/O, Keychain/Trust/Audio/FSEvents/IOKit/AX calls. They go
/// through a stub that emits a GIL-release scope directly during codegen (like
/// every ObjC send), so background Block / IMP callbacks into MoonBit can run
/// while the main thread is parked here instead of deadlocking.
fn fn_releases_gil(name : String) -> Bool {
  name == "UIApplicationMain" ||
  name == "NSApplicationMain" ||
  name == "WKApplicationMain" ||
  name == "dispatch_main" ||
  name.contains("RunLoopRun") ||
  name.contains("Wait") ||
  name.contains("_wait") ||
  name.contains("Sleep") ||
  name.contains("_sync") ||
  name.contains("_apply") ||
  name == "CFReadStreamRead" ||
  name == "CFWriteStreamWrite" ||
  name == "CFMessagePortSendRequest" ||
  name == "CFHostStartInfoResolution" ||
  name == "CFNetServiceResolveWithTimeout" ||
  name == "SecItemAdd" ||
  name == "SecItemCopyMatching" ||
  name == "SecItemUpdate" ||
  name == "SecItemDelete" ||
  name == "SecTrustEvaluateWithError" ||
  name == "SecKeyCreateSignature" ||
  name == "SecKeyVerifySignature" ||
  name == "AudioObjectGetPropertyData" ||
  name == "AudioObjectSetPropertyData" ||
  name == "AudioObjectGetPropertyDataSize" ||
  name == "AudioObjectAddPropertyListener" ||
  name == "AudioObjectRemovePropertyListener" ||
  name == "AudioOutputUnitStart" ||
  name == "AudioOutputUnitStop" ||
  name == "AudioUnitInitialize" ||
  name == "AudioUnitUninitialize" ||
  name == "AudioComponentInstanceDispose" ||
  name == "CVDisplayLinkStop" ||
  name == "CVDisplayLinkRelease" ||
  name == "VTCompressionSessionCompleteFrames" ||
  name == "VTCompressionSessionInvalidate" ||
  name == "VTDecompressionSessionWaitForAsynchronousFrames" ||
  name == "VTDecompressionSessionInvalidate" ||
  name == "FSEventStreamStart" ||
  name == "FSEventStreamStop" ||
  name == "FSEventStreamFlushSync" ||
  name == "IOConnectCallMethod" ||
  name == "IOConnectCallStructMethod" ||
  name == "IOConnectCallScalarMethod" ||
  name == "IOConnectCallAsyncMethod" ||
  name == "AXUIElementCopyAttributeValue" ||
  name == "AXUIElementCopyParameterizedAttributeValue" ||
  name == "AXUIElementSetAttributeValue" ||
  name == "AXUIElementPerformAction"
}

///|
/// C statement releasing the MoonBit GIL for the enclosing stub scope.
const GIL_RELEASE_STMT : String = "  int32_t objc2_gil_tok_ __attribute__((cleanup(objc2_gil_restore_ptr), unused)) = objc2_gil_release();\n"

///|
/// Emit the GIL-release scope directly during C stub emission for blocking C
/// functions (replacing post-hoc string splicing).
fn gil_release_stmt(f : FnIr) -> String {
  if fn_releases_gil(f.name) {
    GIL_RELEASE_STMT
  } else {
    ""
  }
}

///|
/// C functions that can park the calling thread until other threads run:
/// app mains, run loops, waits, sync dispatch, blocking stream I/O. They go
/// through a stub that releases the MoonBit lock for the call (like every
/// ObjC send), so background Block / IMP callbacks into MoonBit can run while
/// the main thread is parked here instead of deadlocking.
fn fn_releases_gil(name : String) -> Bool {
  name == "UIApplicationMain" ||
  name == "NSApplicationMain" ||
  name == "dispatch_main" ||
  name.contains("RunLoopRun") ||
  name.contains("Wait") ||
  name.contains("_wait") ||
  name.contains("Sleep") ||
  name.contains("_sync") ||
  name.contains("_apply") ||
  name == "CFReadStreamRead" ||
  name == "CFWriteStreamWrite" ||
  name == "CFMessagePortSendRequest"
}

///|
/// Insert the lock-release scope at the top of every exported function body.
fn release_gil_in_stubs(c : String) -> String {
  let scope = "  int32_t objc2_gil_tok_ __attribute__((cleanup(objc2_gil_restore_ptr), unused)) = objc2_gil_release();\n"
  let parts = c
    .split("MOONBIT_FFI_EXPORT\n")
    .map(fn(v) { v.to_owned() })
    .collect()
  let out = StringBuilder()
  for i, p in parts {
    if i > 0 {
      out.write_string("MOONBIT_FFI_EXPORT\n")
      match p.find(") {\n") {
        Some(k) => {
          out.write_string(p[:k + 4].to_owned())
          out.write_string(scope)
          out.write_string(p[k + 4:].to_owned())
        }
        None => out.write_string(p)
      }
    } else {
      out.write_string(p)
    }
  }
  out.to_string()
}

///|
/// - **Overlay**: c-procedural
///
/// Darwin system, Mach task, dyld executable, and atomic APFS/VFS helpers
/// (`sysctlbyname`, `gethostuuid`, `_NSGetExecutablePath`, `task_info`,
/// `clock_gettime_nsec_np`, `renameatx_np`).

///|
#borrow(name_cstr, ok)
extern "C" fn objc2_foundation_sysctl_string(
  name_cstr : Bytes,
  ok : FixedArray[Int32],
) -> Bytes = "objc2_foundation_sysctl_string"

///|
#borrow(name_cstr, out_val)
extern "C" fn objc2_foundation_sysctl_int64(
  name_cstr : Bytes,
  out_val : FixedArray[Int64],
) -> Int32 = "objc2_foundation_sysctl_int64"

///|
#borrow(ok)
extern "C" fn objc2_foundation_host_uuid(ok : FixedArray[Int32]) -> Bytes = "objc2_foundation_host_uuid"

///|
#borrow(ok)
extern "C" fn objc2_foundation_executable_path(ok : FixedArray[Int32]) -> Bytes = "objc2_foundation_executable_path"

///|
#borrow(out_bytes)
extern "C" fn objc2_foundation_process_memory_rss_bytes(
  out_bytes : FixedArray[UInt64],
) -> Int32 = "objc2_foundation_process_memory_rss_bytes"

///|
extern "C" fn objc2_foundation_monotonic_nanos() -> UInt64 = "objc2_foundation_monotonic_nanos"

///|
#borrow(path_a_cstr, path_b_cstr)
extern "C" fn objc2_foundation_atomic_swap_files(
  path_a_cstr : Bytes,
  path_b_cstr : Bytes,
) -> Int32 = "objc2_foundation_atomic_swap_files"

///|
#borrow(out_user, out_system, out_idle, out_nice)
extern "C" fn objc2_foundation_host_cpu_ticks(
  out_user : FixedArray[UInt64],
  out_system : FixedArray[UInt64],
  out_idle : FixedArray[UInt64],
  out_nice : FixedArray[UInt64],
) -> Int32 = "objc2_foundation_host_cpu_ticks"

///|
#borrow(out_nanos)
extern "C" fn objc2_foundation_process_cpu_time_nanos(
  out_nanos : FixedArray[UInt64],
) -> Int32 = "objc2_foundation_process_cpu_time_nanos"

///|
fn utf8_bytes_to_string(bytes : Bytes) -> String? {
  match NSString::from_utf8(bytes) {
    Some(s) => Some(s.to_string())
    None => None
  }
}

///|
/// Read a string-valued `sysctlbyname` MIB entry (for example `"hw.model"` or
/// `"kern.ostype"`). Returns `None` if the key does not exist or fails.
pub fn sysctl_string(name : String) -> String? {
  if name == "" {
    return None
  }
  let ok = FixedArray::make(1, 0)
  let bytes = objc2_foundation_sysctl_string(@Objc2Runtime.cstring(name), ok)
  if ok[0] == 0 {
    None
  } else {
    utf8_bytes_to_string(bytes)
  }
}

///|
/// Read a 32-bit or 64-bit integer `sysctlbyname` MIB entry (for example
/// `"hw.memsize"` or `"hw.ncpu"`). Returns `None` if unavailable or non-integer.
pub fn sysctl_int64(name : String) -> Int64? {
  if name == "" {
    return None
  }
  let out = FixedArray::make(1, 0L)
  if objc2_foundation_sysctl_int64(@Objc2Runtime.cstring(name), out) == 0 {
    None
  } else {
    Some(out[0])
  }
}

///|
/// Return the 16-byte Darwin host UUID (`gethostuuid`) on macOS (`TARGET_OS_OSX`),
/// or `None` on iOS, watchOS, tvOS, visionOS, Mac Catalyst, or failure.
pub fn host_uuid() -> Bytes? {
  let ok = FixedArray::make(1, 0)
  let bytes = objc2_foundation_host_uuid(ok)
  if ok[0] == 0 || bytes.length() != 16 {
    None
  } else {
    Some(bytes)
  }
}

///|
/// Return the symlink-resolved path of the running executable
/// (`_NSGetExecutablePath` + `realpath`), or `None` on failure.
pub fn executable_path() -> String? {
  let ok = FixedArray::make(1, 0)
  let bytes = objc2_foundation_executable_path(ok)
  if ok[0] == 0 {
    None
  } else {
    utf8_bytes_to_string(bytes)
  }
}

///|
/// Return the current process resident set size (RSS) in bytes via
/// `task_info(mach_task_self(), MACH_TASK_BASIC_INFO, ...)`, or `None` on failure.
pub fn process_memory_rss_bytes() -> UInt64? {
  let out = FixedArray::make(1, 0UL)
  if objc2_foundation_process_memory_rss_bytes(out) == 0 {
    None
  } else {
    Some(out[0])
  }
}

///|
/// Return monotonic uptime nanoseconds (`clock_gettime_nsec_np(CLOCK_UPTIME_RAW)`).
pub fn monotonic_nanos() -> UInt64 {
  objc2_foundation_monotonic_nanos()
}

///|
/// Atomically swap two filesystem paths (`renameatx_np(..., RENAME_SWAP)`).
/// Raises `@Objc2Runtime.CocoaError` (`NSPOSIXErrorDomain`) on error.
pub fn atomic_swap_files(
  path_a : String,
  path_b : String,
) -> Unit raise @Objc2Runtime.CocoaError {
  if path_a == "" || path_b == "" {
    let err = NSError::new(22L, "NSPOSIXErrorDomain")
    raise @Objc2Runtime.CocoaError::from_object(Some(err.as_object())).unwrap()
  }
  let rc = objc2_foundation_atomic_swap_files(
    @Objc2Runtime.cstring(path_a),
    @Objc2Runtime.cstring(path_b),
  )
  if rc != 0 {
    let err = NSError::new(rc.to_int64(), "NSPOSIXErrorDomain")
    raise @Objc2Runtime.CocoaError::from_object(Some(err.as_object())).unwrap()
  }
}

///|
/// Return cumulative host CPU ticks `(user, system, idle, nice)` via
/// `host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, ...)`, or `None` on
/// failure.
pub fn host_cpu_ticks() -> (UInt64, UInt64, UInt64, UInt64)? {
  let u = FixedArray::make(1, 0UL)
  let s = FixedArray::make(1, 0UL)
  let i = FixedArray::make(1, 0UL)
  let n = FixedArray::make(1, 0UL)
  if objc2_foundation_host_cpu_ticks(u, s, i, n) == 0 {
    None
  } else {
    Some((u[0], s[0], i[0], n[0]))
  }
}

///|
/// Return total user + system CPU time consumed by the current process in
/// nanoseconds via Mach `task_info` (`MACH_TASK_BASIC_INFO` +
/// `TASK_THREAD_TIMES_INFO`), or `None` on failure.
pub fn process_cpu_time_nanos() -> UInt64? {
  let out = FixedArray::make(1, 0UL)
  if objc2_foundation_process_cpu_time_nanos(out) == 0 {
    None
  } else {
    Some(out[0])
  }
}

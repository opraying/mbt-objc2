///|
/// - **Overlay**: c-procedural
///
/// Pure-Darwin Libsystem bindings (`sysctlbyname`, `gethostuuid`,
/// `gethostname`, `_NSGetExecutablePath`, `clock_gettime_nsec_np`, Mach
/// `host_statistics` / `task_info`, and APFS/Darwin `renameatx_np`).

///|
#borrow(name, out_ok)
extern "C" fn objc2_darwin_sysctl_string_ffi(
  name : Bytes,
  out_ok : FixedArray[Int32],
) -> Bytes = "objc2_darwin_sysctl_string"

///|
#borrow(name, out_ok)
extern "C" fn objc2_darwin_sysctl_i64_ffi(
  name : Bytes,
  out_ok : FixedArray[Int32],
) -> Int64 = "objc2_darwin_sysctl_i64"

///|
#borrow(name, out_ok)
extern "C" fn objc2_darwin_sysctl_bytes_ffi(
  name : Bytes,
  out_ok : FixedArray[Int32],
) -> Bytes = "objc2_darwin_sysctl_bytes"

///|
#borrow(out_ok)
extern "C" fn objc2_darwin_host_uuid_ffi(out_ok : FixedArray[Int32]) -> Bytes = "objc2_darwin_host_uuid"

///|
#borrow(out_ok)
extern "C" fn objc2_darwin_host_name_ffi(out_ok : FixedArray[Int32]) -> Bytes = "objc2_darwin_host_name"

///|
#borrow(out_ok)
extern "C" fn objc2_darwin_executable_path_ffi(
  out_ok : FixedArray[Int32],
) -> Bytes = "objc2_darwin_executable_path"

///|
extern "C" fn objc2_darwin_uptime_ns_ffi() -> UInt64 = "objc2_darwin_uptime_ns"

///|
#borrow(out4)
extern "C" fn objc2_darwin_cpu_load_ticks_ffi(
  out4 : FixedArray[UInt64],
) -> Int32 = "objc2_darwin_cpu_load_ticks"

///|
#borrow(out2)
extern "C" fn objc2_darwin_task_memory_bytes_ffi(
  out2 : FixedArray[UInt64],
) -> Int32 = "objc2_darwin_task_memory_bytes"

///|
#borrow(out2)
extern "C" fn objc2_darwin_thread_self_instructions_ffi(
  out2 : FixedArray[UInt64],
) -> Int32 = "objc2_darwin_thread_self_instructions"

///|
extern "C" fn objc2_darwin_task_phys_footprint_bytes_ffi() -> UInt64 = "objc2_darwin_task_phys_footprint_bytes"

///|
#borrow(from, to)
extern "C" fn objc2_darwin_rename_swap_ffi(from : Bytes, to : Bytes) -> Int32 = "objc2_darwin_rename_swap"

///|
#borrow(from, to)
extern "C" fn objc2_darwin_rename_excl_ffi(from : Bytes, to : Bytes) -> Int32 = "objc2_darwin_rename_excl"

///|
fn cstr_from_view(s : StringView) -> Bytes {
  @Objc2Runtime.cstring(s.to_owned())
}

///|
/// Read a NUL-terminated UTF-8 sysctl value by MIB name (`sysctlbyname`),
/// returning `None` if the key does not exist or cannot be read.
pub fn sysctl_string(name : StringView) -> String? {
  let ok : FixedArray[Int32] = [0]
  let raw = objc2_darwin_sysctl_string_ffi(cstr_from_view(name), ok)
  if ok[0] != 0 {
    Some(@utf8.decode_lossy(raw[:]))
  } else {
    None
  }
}

///|
/// Read a 32-bit or 64-bit signed integer sysctl value by MIB name
/// (`sysctlbyname`), widening 4-byte `int32_t` values cleanly to `Int64`.
/// Returns `None` if the key is missing or is not 4 or 8 bytes wide.
pub fn sysctl_i64(name : StringView) -> Int64? {
  let ok : FixedArray[Int32] = [0]
  let val = objc2_darwin_sysctl_i64_ffi(cstr_from_view(name), ok)
  if ok[0] != 0 {
    Some(val)
  } else {
    None
  }
}

///|
/// Read raw bytes for a sysctl value by MIB name (`sysctlbyname`), preserving
/// any trailing NUL bytes. Returns `None` if the key does not exist.
pub fn sysctl_bytes(name : StringView) -> Bytes? {
  let ok : FixedArray[Int32] = [0]
  let raw = objc2_darwin_sysctl_bytes_ffi(cstr_from_view(name), ok)
  if ok[0] != 0 {
    Some(raw)
  } else {
    None
  }
}

///|
/// Return the 16-byte Darwin hardware host UUID via `gethostuuid` on macOS, or
/// `None` when unavailable (for example on iOS, tvOS, watchOS, or visionOS).
pub fn host_uuid() -> Bytes? {
  let ok : FixedArray[Int32] = [0]
  let raw = objc2_darwin_host_uuid_ffi(ok)
  if ok[0] != 0 {
    Some(raw)
  } else {
    None
  }
}

///|
/// Return the system host name (`gethostname`), or `None` on failure.
pub fn host_name() -> String? {
  let ok : FixedArray[Int32] = [0]
  let raw = objc2_darwin_host_name_ffi(ok)
  if ok[0] != 0 {
    Some(@utf8.decode_lossy(raw[:]))
  } else {
    None
  }
}

///|
/// Return the path of the running executable via `_NSGetExecutablePath`,
/// retrying with a dynamically sized buffer when the path exceeds the initial
/// stack buffer.
pub fn executable_path() -> String? {
  let ok : FixedArray[Int32] = [0]
  let raw = objc2_darwin_executable_path_ffi(ok)
  if ok[0] != 0 {
    Some(@utf8.decode_lossy(raw[:]))
  } else {
    None
  }
}

///|
/// Monotonic uptime in nanoseconds (`clock_gettime_nsec_np(CLOCK_UPTIME_RAW)`),
/// excluding system sleep time.
pub fn uptime_ns() -> UInt64 {
  objc2_darwin_uptime_ns_ffi()
}

///|
/// Return host-wide CPU tick counters `(user, system, idle, nice)` from Mach
/// `host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, ...)`.
pub fn cpu_load_ticks() -> (UInt64, UInt64, UInt64, UInt64)? {
  let out : FixedArray[UInt64] = FixedArray::make(4, 0UL)
  if objc2_darwin_cpu_load_ticks_ffi(out) != 0 {
    Some((out[0], out[1], out[2], out[3]))
  } else {
    None
  }
}

///|
/// Return current process memory usage `(phys_footprint_or_resident, virtual_size)`
/// in bytes via Mach `task_info(mach_task_self(), TASK_VM_INFO, ...)` with
/// `MACH_TASK_BASIC_INFO` fallback.
pub fn task_memory_bytes() -> (UInt64, UInt64)? {
  let out : FixedArray[UInt64] = FixedArray::make(2, 0UL)
  if objc2_darwin_task_memory_bytes_ffi(out) != 0 {
    Some((out[0], out[1]))
  } else {
    None
  }
}

///|
/// Return the calling thread's hardware retired `(instructions, cycles)` counters
/// via Darwin `thread_selfcounts(THSC_CPI = 1)` (`dlsym(RTLD_DEFAULT, ...)`).
/// Returns `(0UL, 0UL)` when unavailable.
pub fn thread_self_instructions() -> (UInt64, UInt64) {
  let out : FixedArray[UInt64] = FixedArray::make(2, 0UL)
  if objc2_darwin_thread_self_instructions_ffi(out) != 0 {
    (out[0], out[1])
  } else {
    (0UL, 0UL)
  }
}

///|
/// Return the current process's real physical dirty memory footprint in bytes
/// via Mach `task_info(mach_task_self(), TASK_VM_INFO, ...).phys_footprint`,
/// or `0UL` on failure.
pub fn task_phys_footprint_bytes() -> UInt64 {
  objc2_darwin_task_phys_footprint_bytes_ffi()
}

///|
/// Atomically swap two filesystem entries (`renameatx_np(..., RENAME_SWAP)`).
/// Raises `@Objc2Runtime.CocoaError` in `NSPOSIXErrorDomain` on POSIX `errno`.
pub fn rename_swap(
  from : StringView,
  to : StringView,
) -> Unit raise @Objc2Runtime.CocoaError {
  let err = objc2_darwin_rename_swap_ffi(
    cstr_from_view(from),
    cstr_from_view(to),
  )
  if err != 0 {
    raise @Objc2Runtime.CocoaError::posix(err, context="rename_swap")
  }
}

///|
/// Rename `from` to `to` without overwriting an existing destination
/// (`renameatx_np(..., RENAME_EXCL)`). Raises `@Objc2Runtime.CocoaError` in
/// `NSPOSIXErrorDomain` (e.g. `EEXIST` / `ENOENT`) on failure.
pub fn rename_excl(
  from : StringView,
  to : StringView,
) -> Unit raise @Objc2Runtime.CocoaError {
  let err = objc2_darwin_rename_excl_ffi(
    cstr_from_view(from),
    cstr_from_view(to),
  )
  if err != 0 {
    raise @Objc2Runtime.CocoaError::posix(err, context="rename_excl")
  }
}

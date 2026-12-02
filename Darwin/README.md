# opraying/objc2/Darwin

Pure-Darwin Libsystem wrappers (`sysctlbyname`, `gethostuuid`, `gethostname`, `_NSGetExecutablePath`, `clock_gettime_nsec_np`, Mach `host_statistics` / `task_info`, and `renameatx_np`) with zero Objective-C overhead and no extra framework link flags (Libsystem is linked by default on every Apple platform).

## API Summary

- **Sysctl queries**: `sysctl_string(name)`, `sysctl_i64(name)` (handles both 4-byte `int32_t` and 8-byte `int64_t` MIBs), `sysctl_bytes(name)`.
- **Host & process metadata**: `host_name()`, `host_uuid()` (16 bytes on macOS; `None` on iOS/tvOS/watchOS/visionOS), `executable_path()`.
- **Monotonic clock & Mach counters**: `uptime_ns()` (`CLOCK_UPTIME_RAW`), `cpu_load_ticks()` -> `(user, system, idle, nice)`, `task_memory_bytes()` -> `(phys_footprint_or_resident, virtual_size)`.
- **Atomic Darwin filesystem operations**: `rename_swap(from, to)` (`RENAME_SWAP`) and `rename_excl(from, to)` (`RENAME_EXCL`), raising `@Objc2Runtime.CocoaError` in `NSPOSIXErrorDomain` on POSIX `errno`.

## Platform Support

Compiles cleanly across `macos`, `ios`, `ios-sim`, `tvos-sim`, `watchos-sim`, `visionos-sim`, and `maccatalyst` (`arm64` and `x86_64`).

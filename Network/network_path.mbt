///|
/// - **Overlay**: higher-order
///
/// What the network is like now, from one `nw_path_monitor_t` that is started
/// when first asked and lives as long as the process.

///|
extern "C" fn objc2_nw_path_flags() -> Int32 = "objc2_nw_path_flags"

///|
/// The path traffic takes now. An expensive one is paid for by use (cellular,
/// a phone's hotspot); a constrained one is in Low Data Mode.
#derive(Eq, Debug)
pub(all) struct NetworkPath {
  online : Bool
  expensive : Bool
  constrained : Bool
  wifi : Bool
  cellular : Bool
  wired : Bool
}

///|
fn NetworkPath::of_flags(flags : Int32) -> NetworkPath {
  let has = fn(bit : Int32) { (flags & bit) != 0 }
  {
    online: has(1),
    expensive: has(2),
    constrained: has(4),
    wifi: has(8),
    cellular: has(16),
    wired: has(32),
  }
}

///|
/// `None` as long as the system has not said.
pub fn network_path() -> NetworkPath? {
  let flags = objc2_nw_path_flags()
  if flags < 0 {
    None
  } else {
    Some(NetworkPath::of_flags(flags))
  }
}

///|
/// Call `handler` on the main thread each time the path becomes another one.
pub fn on_network_path_change(
  handler : (NetworkPath) -> Unit,
) -> @Objc2Runtime.Subscription {
  ignore(objc2_nw_path_flags())
  @Foundation.NSNotificationCenter::default_center().on_notification(
    "Objc2NetworkPathDidChange",
    fn(_) { if network_path() is Some(path) { handler(path) } },
  )
}

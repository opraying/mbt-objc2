///|
test "object handles: distinct types, receiver methods, typed closures" {
  let obj = fn(s : String, n : String?) -> TypeIr {
    { spelling: s, encode: "@", nullability: n, }
  }
  active_fn_irs.val = Map::from_array([
    (
      "nw_thing_create",
      {
        name: "nw_thing_create",
        framework: "Network",
        return_ty: obj("NSObject<OS_nw_thing> *", Some("nullable")),
        args: [{ name: "peer", ty: obj("NSObject<OS_nw_peer> *", None), }],
        returns_retained: false,
        returns_not_retained: false,
      },
    ),
    (
      "nw_thing_send",
      {
        name: "nw_thing_send",
        framework: "Network",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          { name: "thing", ty: obj("nw_thing_t", None), },
          {
            name: "completion",
            ty: {
              spelling: "nw_thing_send_completion_t",
              encode: "@?\tv\t@\tnw_error_t _Nullable",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ),
    (
      "nw_thing_get_peer",
      {
        name: "nw_thing_get_peer",
        framework: "Network",
        return_ty: obj("nw_peer_t", Some("nullable")),
        args: [{ name: "thing", ty: obj("nw_thing_t", None), }],
        returns_retained: false,
        returns_not_retained: false,
      },
    ),
    (
      "nw_thing_is_supported",
      {
        name: "nw_thing_is_supported",
        framework: "Network",
        return_ty: { spelling: "bool", encode: "B", nullability: None, },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ),
  ])
  let src =
    #|pub fn nw_thing_create(peer : Object) -> @Foundation.NSObject? {
    #|  x
    #|}
    #|pub fn nw_thing_send(thing : Object, completion : (Object?) -> Unit) -> Unit {
    #|  x
    #|}
    #|pub extern "C" fn nw_thing_get_peer(thing : Object) -> Object? = "objc2_nw_thing_get_peer"
    #|pub fn nw_thing_is_supported() -> Bool {
    #|  x
    #|}
  let out = add_object_handles(
    src,
    "",
    Map::from_array([
      ("nw_thing_t", "NWThing"),
      ("nw_peer_t", "NWPeer"),
      ("nw_error_t", "NWError"),
    ]),
  )
  reset_method_selectors()
  let k = out.find("\n///|\n/// `nw_").unwrap()
  // The free functions now behind methods lose `pub`.
  inspect(
    out[:k]
    .split("\n")
    .filter(fn(l) { l.contains("fn nw_") })
    .map(fn(l) { l.to_owned() })
    .to_array()
    .join("\n"),
    content=(
      #|fn nw_thing_create(peer : Object) -> @Foundation.NSObject? {
      #|fn nw_thing_send(thing : Object, completion : (Object?) -> Unit) -> Unit {
      #|extern "C" fn nw_thing_get_peer(thing : Object) -> Object? = "objc2_nw_thing_get_peer"
      #|fn nw_thing_is_supported() -> Bool {
    ),
  )
  let added = out[k:].to_owned()
  let lines = added
    .split("\n")
    .filter(fn(l) { l.has_prefix("pub ") || l.has_prefix("  ") })
    .map(fn(l) { l.to_owned() })
    .to_array()
  inspect(
    lines.join("\n"),
    content=(
      #|pub struct NWPeer(Object)
      #|pub fn NWPeer::as_object(self : NWPeer) -> Object {
      #|  self.0
      #|pub fn NWPeer::from_object(obj : Object) -> NWPeer {
      #|  NWPeer(obj)
      #|pub struct NWError(Object)
      #|pub fn NWError::as_object(self : NWError) -> Object {
      #|  self.0
      #|pub fn NWError::from_object(obj : Object) -> NWError {
      #|  NWError(obj)
      #|pub struct NWThing(Object)
      #|pub fn NWThing::as_object(self : NWThing) -> Object {
      #|  self.0
      #|pub fn NWThing::from_object(obj : Object) -> NWThing {
      #|  NWThing(obj)
      #|pub fn NWThing::new(peer : NWPeer) -> NWThing? {
      #|  nw_thing_create(peer.0).map(fn(o) { NWThing(o.as_object()) })
      #|pub fn NWThing::send(self : NWThing, completion : (NWError?) -> Unit) -> Unit {
      #|  nw_thing_send(self.0, fn(a0) { completion(a0.map(fn(x) { NWError(x) })) })
      #|pub fn NWThing::peer(self : NWThing) -> NWPeer? {
      #|  nw_thing_get_peer(self.0).map(fn(o) { NWPeer(o) })
      #|pub fn NWThing::is_supported() -> Bool {
      #|  nw_thing_is_supported()
    ),
  )
}

///|
test "object handles: never shadow a handwritten type" {
  active_fn_irs.val = Map::from_array([
    (
      "nw_thing_get_port",
      {
        name: "nw_thing_get_port",
        framework: "Network",
        return_ty: { spelling: "uint16_t", encode: "S", nullability: None, },
        args: [
          {
            name: "thing",
            ty: { spelling: "nw_thing_t", encode: "@", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ),
  ])
  let src = "pub fn nw_thing_get_port(thing : Object) -> UInt16 {\n  x\n}"
  let out = add_object_handles(
    src,
    "pub struct NWThing {\n  raw : Object\n}",
    Map::from_array([("nw_thing_t", "NWThing")]),
  )
  reset_method_selectors()
  inspect(out == src, content="true")
}

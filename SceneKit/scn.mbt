///|
/// Idiomatic MoonBit helpers for `SCNNode`, `SCNBox`, and `SCNTransaction`.

///|
/// Construct an `SCNBox` geometry with optional `chamfer_radius` (`+[SCNBox boxWithWidth:height:length:chamferRadius:]`).
pub fn SCNBox::box(
  width : Double,
  height : Double,
  length : Double,
  chamfer_radius? : Double = 0.0,
) -> SCNBox? {
  SCNBox::box_with_width(
    width,
    height=height,
    length=length,
    chamfer_radius=chamfer_radius,
  )
}

///|
/// Look up a child `SCNNode` by MoonBit `String` name (`-[SCNNode childNodeWithName:recursively:]`).
pub fn SCNNode::named(
  self : SCNNode,
  name : String,
  recursively? : Bool = true,
) -> SCNNode? {
  self.child_node_with_name(
    @Foundation.NSString::of(name),
    recursively=recursively,
  )
}

///|
/// Collect direct child `SCNNode` instances (`-[SCNNode childNodes]`).
pub fn SCNNode::children(self : SCNNode) -> Array[SCNNode] {
  match self.child_nodes() {
    Some(arr) => arr.to_array()
    None => []
  }
}

///|
/// Run `body` inside an `SCNTransaction` with implicit animations disabled (`begin` / `setDisableActions:` / `commit`).
pub fn SCNTransaction::with_disabled_actions(body : () -> Unit) -> Unit {
  SCNTransaction::begin()
  SCNTransaction::set_disable_actions(true)
  body()
  SCNTransaction::commit()
}
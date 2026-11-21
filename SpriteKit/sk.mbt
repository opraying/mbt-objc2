///|
/// Idiomatic MoonBit helpers for `SKLabelNode`, `SKNode`, and `SKAction`.

///|
/// Construct an `SKLabelNode` displaying a MoonBit `String` (`+[SKLabelNode labelNodeWithText:]`).
pub fn SKLabelNode::with_text(text : String) -> SKLabelNode? {
  SKLabelNode::label_node_with_text(Some(@Foundation.NSString::of(text)))
}

///|
/// Extract the label text as a MoonBit `String` (`-[SKLabelNode text]`).
pub fn SKLabelNode::text_str(self : SKLabelNode) -> String? {
  match self.text() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// Find a descendant or child `SKNode` by name or path pattern (`-[SKNode childNodeWithName:]`).
pub fn SKNode::find_child(self : SKNode, name : String) -> SKNode? {
  self.child_node_with_name(@Foundation.NSString::of(name))
}

///|
/// Build a sequential `SKAction` from an array of actions (`+[SKAction sequence:]`).
pub fn SKAction::seq(actions : Array[SKAction]) -> SKAction? {
  SKAction::sequence(@Foundation.NSArrayOf::from_array(actions))
}

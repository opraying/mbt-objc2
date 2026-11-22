///|
/// Idiomatic MoonBit helpers for `SKLabelNode`, `SKNode`, and `SKAction`.

///|
/// Construct an `SKLabelNode` displaying a MoonBit `String` (`+[SKLabelNode labelNodeWithText:]`).
pub fn SKLabelNode::with_text(text : String) -> SKLabelNode? {
  Some(SKLabelNode::label_node_with_text(Some(@Foundation.NSString::of(text))))
}

///|
/// Extract the label text as a MoonBit `String` (`-[SKLabelNode text]`).
pub fn SKLabelNode::text_str(self : SKLabelNode) -> String? {
  self.text()
}

///|
/// Find a descendant or child `SKNode` by name or path pattern (`-[SKNode childNodeWithName:]`).
pub fn SKNode::find_child(self : SKNode, name : String) -> SKNode? {
  self.child_node_with_name(name)
}

///|
/// Build a sequential `SKAction` from an array of actions (`+[SKAction sequence:]`).
pub fn SKAction::seq(actions : Array[SKAction]) -> SKAction? {
  Some(SKAction::sequence(@Foundation.NSArrayOf::from_array(actions)))
}

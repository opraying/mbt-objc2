///|
/// Black-box SpriteKit. No objc2 `src/tests`; SKLabelNode text round-trip. CGPoint convert and Blocks stay skipped.
/// Skips: NSZone, IMP `^?`, Blocks `@?`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : Bytes) -> @Foundation.NSString {
  need(@Foundation.NSString::from_utf8(s), "NSString")
}

///|
test "SKLabelNode text round-trip" {
  let hello = ns(b"hello")
  let label = @SpriteKit.SKLabelNode::label_node_with_text(Some(hello))
  let got = need(label.text(), "text")
  assert_eq(got, "hello")
  let node = label.as_sknode()
  node.set_name(Some(ns(b"label")))
  let name = need(node.name(), "name")
  assert_eq(name, "label")
}

///|
test "SKScene size, SKLabelNode position, and child lookup" {
  let scene = @SpriteKit.SKScene::scene_with_size(
    @CoreFoundation.CGSize::new(640.0, 480.0),
  )
  assert_eq(scene.size(), @CoreFoundation.CGSize::new(640.0, 480.0))

  let label = @SpriteKit.SKLabelNode::label_node_with_text(
    Some(@Foundation.NSString::of("Score: 100")),
  )
  assert_eq(label.text_str(), Some("Score: 100"))
  label.set_font_size(24.0)
  assert_eq(label.font_size(), 24.0)

  let label_node = label.as_sknode()
  label_node.set_name(Some(@Foundation.NSString::of("scoreLabel")))
  label_node.set_position(@CoreFoundation.CGPoint::new(120.0, 240.0))
  assert_eq(label_node.position(), @CoreFoundation.CGPoint::new(120.0, 240.0))

  let scene_node = scene.as_sknode()
  scene_node.add_child(label_node)

  let children = scene_node.children()
  assert_eq(children.len(), 1)

  let found = need(
    scene_node.child_node_with_name("scoreLabel"),
    "childNodeWithName:",
  )
  assert_true(found == label_node)
  assert_eq(found.position(), @CoreFoundation.CGPoint::new(120.0, 240.0))
  assert_true(scene_node.find_child("scoreLabel") == Some(label_node))
}

///|
test "SKSpriteNode size and SKAction sequence duration" {
  let sprite = @SpriteKit.SKSpriteNode::node()
  sprite.set_size(@CoreFoundation.CGSize::new(64.0, 32.0))
  assert_eq(sprite.size(), @CoreFoundation.CGSize::new(64.0, 32.0))
  sprite.set_anchor_point(@CoreFoundation.CGPoint::new(0.5, 0.5))
  assert_eq(sprite.anchor_point(), @CoreFoundation.CGPoint::new(0.5, 0.5))

  let move_act = @SpriteKit.SKAction::move_by_x(10.0, y=20.0, duration=0.5)
  let wait_act = @SpriteKit.SKAction::wait_for_duration(0.25)
  let seq = need(
    @SpriteKit.SKAction::seq([move_act, wait_act]),
    "SKAction::seq",
  )
  assert_eq(seq.duration(), 0.75)
}

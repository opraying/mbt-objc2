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
  need(@Foundation.NSString::from_str(s), "NSString")
}

///|
test "SKLabelNode text round-trip" {
  let hello = ns(b"hello")
  let label = need(
    @SpriteKit.SKLabelNode::label_node_with_text(Some(hello)),
    "SKLabelNode",
  )
  let got = need(label.text(), "text")
  assert_true(got.is_equal(hello))
  let node = label.as_sknode()
  node.set_name(Some(ns(b"label")))
  let name = need(node.name(), "name")
  assert_true(name.is_equal(ns(b"label")))
}

///|
test "SKScene size, SKLabelNode position, and child lookup" {
  let scene = need(
    @SpriteKit.SKScene::scene_with_size(@CoreFoundation.CGSize::new(640.0, 480.0)),
    "SKScene::scene_with_size",
  )
  assert_eq(scene.size(), @CoreFoundation.CGSize::new(640.0, 480.0))

  let label = need(
    @SpriteKit.SKLabelNode::label_node_with_text(
      Some(@Foundation.NSString::of("Score: 100")),
    ),
    "SKLabelNode::label_node_with_text",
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

  let children = need(scene_node.children(), "scene.children")
  assert_eq(children.len(), 1)

  let found = need(
    scene_node.child_node_with_name(@Foundation.NSString::of("scoreLabel")),
    "childNodeWithName:",
  )
  assert_true(found == label_node)
  assert_eq(found.position(), @CoreFoundation.CGPoint::new(120.0, 240.0))
  assert_true(scene_node.find_child("scoreLabel") == Some(label_node))
}

///|
test "SKSpriteNode size and SKAction sequence duration" {
  let sprite = need(@SpriteKit.SKSpriteNode::node(), "SKSpriteNode::node")
  sprite.set_size(@CoreFoundation.CGSize::new(64.0, 32.0))
  assert_eq(sprite.size(), @CoreFoundation.CGSize::new(64.0, 32.0))
  sprite.set_anchor_point(@CoreFoundation.CGPoint::new(0.5, 0.5))
  assert_eq(sprite.anchor_point(), @CoreFoundation.CGPoint::new(0.5, 0.5))

  let move_act = need(
    @SpriteKit.SKAction::move_by_x_y_duration(10.0, 20.0, 0.5),
    "moveByX:y:duration:",
  )
  let wait_act = need(
    @SpriteKit.SKAction::wait_for_duration(0.25),
    "waitForDuration:",
  )
  let seq = need(@SpriteKit.SKAction::seq([move_act, wait_act]), "SKAction::seq")
  assert_eq(seq.duration(), 0.75)
}
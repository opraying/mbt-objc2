///|
/// Black-box SceneKit. No objc2 `src/tests`; SCNSphere radius plus
/// `simdPosition` (SIMD `{?=}` / empty encode, flattened).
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
test "SCNSphere radius round-trip" {
  let sphere = @SceneKit.SCNSphere::sphere_with_radius(1.5)
  assert_eq(sphere.radius(), 1.5)
  sphere.set_radius(2.25)
  assert_eq(sphere.radius(), 2.25)
  let scene = @SceneKit.SCNScene::scene()
  let root = scene.root_node()
  let name = need(@Foundation.NSString::from_utf8(b"root"), "name")
  root.set_name(Some(name))
  let got = need(root.name(), "root name")
  assert_eq(got, "root")
}

///|
test "SCNNode simdPosition round-trip" {
  let node = @SceneKit.SCNNode::node()
  node.set_simd_position((1.0, 2.0, 3.0))
  assert_eq(node.simd_position(), (1.0, 2.0, 3.0))
  assert_true(node.simd_position().0 == 1.0)
  assert_true(node.simd_position().1 == 2.0)
  assert_true(node.simd_position().2 == 3.0)
}

///|
test "SCNScene graph, SCNBox geometry, and 3D transforms" {
  let scene = @SceneKit.SCNScene::scene()
  let root = scene.root_node()

  let box = @SceneKit.SCNBox::box_with_width(
    2.0,
    height=4.0,
    length=6.0,
    chamfer_radius=0.25,
  )
  assert_eq(box.width(), 2.0)
  assert_eq(box.height(), 4.0)
  assert_eq(box.length(), 6.0)
  assert_eq(box.chamfer_radius(), 0.25)

  let box_node = @SceneKit.SCNNode::node_with_geometry(
    Some(box.as_scngeometry()),
  )
  box_node.set_name(Some(@Foundation.NSString::of("crate")))
  @SceneKit.SCNTransaction::with_disabled_actions(fn() {
    box_node.set_position((3.0, 4.0, 5.0))
    box_node.set_euler_angles((0.25, 0.5, 0.75))
  })
  assert_eq(box_node.position(), (3.0, 4.0, 5.0))
  assert_eq(box_node.euler_angles(), (0.25, 0.5, 0.75))

  root.add_child_node(box_node)
  let children = root.child_nodes()
  assert_eq(children.len(), 1)
  let first : @SceneKit.SCNNode = need(children.get_as(0), "child[0]")
  assert_true(first == box_node)
  assert_true(root.named("crate") == Some(box_node))
}

///|
test "SCNCamera attachment and projection properties" {
  let scene = @SceneKit.SCNScene::scene()
  let root = scene.root_node()

  let cam = @SceneKit.SCNCamera::camera()
  cam.set_z_near(0.5)
  cam.set_z_far(500.0)
  cam.set_field_of_view(75.0)
  assert_eq(cam.z_near(), 0.5)
  assert_eq(cam.z_far(), 500.0)
  assert_eq(cam.field_of_view(), 75.0)

  let cam_node = @SceneKit.SCNNode::node()
  cam_node.set_name(Some(@Foundation.NSString::of("mainCamera")))
  cam_node.set_camera(Some(cam))
  cam_node.set_position((0.0, 2.0, 10.0))
  assert_eq(cam_node.position(), (0.0, 2.0, 10.0))
  root.add_child_node(cam_node)

  let found = need(root.named("mainCamera"), "lookup mainCamera")
  let got_cam = need(found.camera(), "node.camera")
  assert_true(got_cam == cam)
  assert_eq(got_cam.z_near(), 0.5)
  assert_eq(got_cam.z_far(), 500.0)
  assert_eq(got_cam.field_of_view(), 75.0)
}

///|
/// Black-box GameplayKit. No objc2 `src/tests`; entity/component add.
// port-status: accepted

///|
test "GKEntity add component" {
  let entity = @GameplayKit.GKEntity::new()
  assert_eq(entity.components().count(), 0UL)
  let comp = @GameplayKit.GKComponent::new()
  entity.add_component(comp)
  assert_eq(entity.components().count(), 1UL)
}

///|
test "GKARC4RandomSource new" {
  let src = @GameplayKit.GKARC4RandomSource::new()
  src.drop_values_with_count(2UL)
  ignore(src)
}

///|
test "GKQuadtree: SIMD-field struct GKQuad by value both ways" {
  let tree = @GameplayKit.GKQuadtree::quadtree_with_bounding_quad(
    (0.0, 0.0, 100.0, 100.0),
    minimum_cell_size=1.0,
  )
  let inside = @GameplayKit.GKEntity::new()
  let outside = @GameplayKit.GKEntity::new()
  let node = tree.add_element_with_quad(
    inside.as_nsobject(),
    (10.0, 10.0, 20.0, 20.0),
  )
  ignore(tree.add_element_with_point(outside.as_nsobject(), (90.0, 90.0)))
  // Apple returns a zero quad for leaf nodes (checked against ObjC);
  // the call still exercises the record return path.
  let (x0, _, _, y1) = node.quad()
  assert_eq(x0, 0.0)
  assert_eq(y1, 0.0)
  let hits = tree.elements_in_quad((5.0, 5.0, 25.0, 25.0))
  assert_eq(hits.count(), 1UL)
  let all = tree.elements_in_quad((0.0, 0.0, 100.0, 100.0))
  assert_eq(all.count(), 2UL)
}

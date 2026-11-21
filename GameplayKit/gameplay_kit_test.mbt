///|
/// Black-box GameplayKit. No objc2 `src/tests`; entity/component add.
// port-status: accepted

fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "GKEntity add component" {
  let entity = need(@GameplayKit.GKEntity::new(), "GKEntity")
  match entity.components() {
    None => abort("components")
    Some(arr) => assert_eq(arr.count(), 0UL)
  }
  let comp = need(@GameplayKit.GKComponent::new(), "GKComponent")
  entity.add_component(comp)
  match entity.components() {
    None => abort("components after add")
    Some(arr) => assert_eq(arr.count(), 1UL)
  }
}

///|
test "GKARC4RandomSource new" {
  let src = need(@GameplayKit.GKARC4RandomSource::new(), "GKARC4RandomSource")
  src.drop_values_with_count(2UL)
  ignore(src)
}
///|
test "GKQuadtree: SIMD-field struct GKQuad by value both ways" {
  let tree = need(
    @GameplayKit.GKQuadtree::quadtree_with_bounding_quad(
      (0.0, 0.0, 100.0, 100.0),
      minimum_cell_size=1.0,
    ),
    "GKQuadtree",
  )
  let inside = need(@GameplayKit.GKEntity::new(), "inside")
  let outside = need(@GameplayKit.GKEntity::new(), "outside")
  let node = need(
    tree.add_element_with_quad(inside.as_nsobject(), (10.0, 10.0, 20.0, 20.0)),
    "add inside",
  )
  ignore(tree.add_element_with_point(outside.as_nsobject(), (90.0, 90.0)))
  // Apple returns a zero quad for leaf nodes (checked against ObjC);
  // the call still exercises the record return path.
  let (x0, _, _, y1) = node.quad()
  assert_eq(x0, 0.0)
  assert_eq(y1, 0.0)
  let hits = need(tree.elements_in_quad((5.0, 5.0, 25.0, 25.0)), "elements_in_quad")
  assert_eq(hits.count(), 1UL)
  let all = need(tree.elements_in_quad((0.0, 0.0, 100.0, 100.0)), "all")
  assert_eq(all.count(), 2UL)
}
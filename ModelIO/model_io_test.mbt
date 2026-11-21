///|
/// Black-box ModelIO. Procedural 3D meshes (`simd_float3` / `simd_uint3`),
/// `MDLAsset` hierarchy, and `MDLCamera` projection parameters.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "MDLObject new" {
  let obj = need(@ModelIO.MDLObject::new(), "MDLObject")
  match @ModelIO.MDLObject::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
  let _ = obj
}

///|
test "MDLMesh procedural box and sphere with SIMD args, MDLAsset, and MDLCamera" {
  let allocator = need(
    @ModelIO.MDLMeshBufferDataAllocator::new(),
    "MDLMeshBufferDataAllocator",
  )

  // Generate a 2x3x4 box with 1x1x1 segments (exercises simd_float3 + simd_uint3 ABI)
  let box_mesh = need(
    @ModelIO.MDLMesh::new_box_with_dimensions_segments_geometry_type_inward_normals_allocator(
      (2.0, 3.0, 4.0),
      (1, 1, 1),
      @ModelIO.MDLGeometryTypeTriangles,
      false,
      allocator=@ModelIO.MDLMeshBufferAllocator::from_object(allocator.as_object()),
    ),
    "MDLMesh box",
  )
  // A 1x1x1 box with face normals has 6 faces * 4 vertices = 24 vertices, 12 triangles = 36 indices
  assert_eq(box_mesh.vertex_count(), 24UL)

  let submeshes = need(box_mesh.submeshes(), "box_mesh.submeshes")
  let submeshes_arr = submeshes.as_nsarray()
  assert_eq(submeshes_arr.count(), 1UL)
  let submesh : @ModelIO.MDLSubmesh = need(
    submeshes_arr.get_as(0),
    "MDLSubmesh at 0",
  )
  assert_eq(submesh.geometry_type(), @ModelIO.MDLGeometryTypeTriangles)
  assert_eq(submesh.index_count(), 36UL)

  // Also test procedural sphere cover
  let sphere_mesh = need(
    @ModelIO.MDLMesh::new_sphere(
      (1.5, 1.5, 1.5),
      radial_segments=12UL,
      vertical_segments=8UL,
      allocator=Some(allocator),
    ),
    "MDLMesh sphere",
  )
  assert_true(sphere_mesh.vertex_count() > 24UL)

  // Attach mesh to MDLAsset and verify scene graph & SIMD upAxis tuple round-trip
  let asset = need(@ModelIO.MDLAsset::new_with_allocator(allocator), "MDLAsset")
  assert_eq(asset.count(), 0UL)
  asset.add_object(box_mesh.as_mdlobject())
  assert_eq(asset.count(), 1UL)
  let first_obj = need(asset.object_at_index(0UL), "asset.object_at_index(0)")
  assert_true(first_obj == box_mesh.as_mdlobject())

  asset.set_up_axis((0.0, 0.0, 1.0))
  assert_eq(asset.up_axis(), (0.0, 0.0, 1.0))

  // Verify MDLCamera projection & optical properties + SIMD lookAt:from:
  let camera = need(@ModelIO.MDLCamera::new(), "MDLCamera")
  assert_eq(camera.projection(), @ModelIO.MDLCameraProjectionPerspective)

  camera.set_near_visibility_distance(0.25)
  camera.set_far_visibility_distance(500.0)
  camera.set_sensor_aspect(1.5)
  camera.set_field_of_view(60.0)
  camera.look_at_from((0.0, 0.0, 0.0), (0.0, 2.0, 5.0))

  assert_true((camera.near_visibility_distance() - 0.25).abs() < 1.0e-5)
  assert_true((camera.far_visibility_distance() - 500.0).abs() < 1.0e-3)
  assert_true((camera.sensor_aspect() - 1.5).abs() < 1.0e-5)
  assert_true((camera.field_of_view() - 60.0).abs() < 1.0e-3)

  let (m00, _, _, _, _, m11, _, _, _, _, _, _, _, _, _, _) = camera.projection_matrix()
  assert_true(m00 != 0.0 && m11 != 0.0)

  camera.set_projection(@ModelIO.MDLCameraProjectionOrthographic)
  assert_eq(camera.projection(), @ModelIO.MDLCameraProjectionOrthographic)
}

///|
test "MDLVoxelArray voxelizing mesh and MDLVoxelIndex simd_int4 methods" {
  let allocator = need(
    @ModelIO.MDLMeshBufferDataAllocator::new(),
    "MDLMeshBufferDataAllocator",
  )
  let box_mesh = need(
    @ModelIO.MDLMesh::new_box_with_dimensions_segments_geometry_type_inward_normals_allocator(
      (2.0, 2.0, 2.0),
      (1, 1, 1),
      @ModelIO.MDLGeometryTypeTriangles,
      false,
      allocator=@ModelIO.MDLMeshBufferAllocator::from_object(allocator.as_object()),
    ),
    "MDLMesh box",
  )
  let asset = need(@ModelIO.MDLAsset::new_with_allocator(allocator), "MDLAsset")
  asset.add_object(box_mesh.as_mdlobject())
  let voxels = need(
    match @ModelIO.MDLVoxelArray::alloc() {
      None => None
      Some(raw) => raw.init_with_asset_divisions_patch_radius(asset, 4, 0.0)
    },
    "MDLVoxelArray",
  )
  let initial = voxels.count()
  assert_true(initial > 0UL)
  voxels.set_voxel_at_index((10, 11, 12, 0))
  assert_true(
    voxels.voxel_exists_at_index_allow_any_x_allow_any_y_allow_any_z_allow_any_shell(
      (10, 11, 12, 0),
      false,
      false,
      false,
      true,
    ),
  )
}
///|
test "MDLMesh boundingBox: struct of simd_float3 fields returned by value" {
  let alloc = need(@ModelIO.MDLMeshBufferDataAllocator::new(), "allocator")
  let mesh = need(
    @ModelIO.MDLMesh::new_box_with_dimensions_segments_geometry_type_inward_normals_allocator(
      (2.0, 4.0, 6.0),
      (1, 1, 1),
      2L,
      false,
      allocator=@ModelIO.MDLMeshBufferAllocator::from_object(alloc.as_object()),
    ),
    "box",
  )
  let (max_x, max_y, max_z, min_x, min_y, min_z) = mesh.bounding_box()
  assert_eq((max_x, max_y, max_z), (1.0, 2.0, 3.0))
  assert_eq((min_x, min_y, min_z), (-1.0, -2.0, -3.0))
  assert_eq(mesh.bounding_box().2, 3.0)
}
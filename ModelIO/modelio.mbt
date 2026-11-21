///|
/// Idiomatic MoonBit covers for ModelIO procedural mesh generation and assets.

///|
fn allocator_or_nil(
  allocator : MDLMeshBufferDataAllocator?,
) -> @Foundation.NSObject {
  match allocator {
    Some(a) => a.as_nsobject()
    None =>
      @Foundation.NSObject::from_object(@Objc2Runtime.object_or_none(None))
  }
}

///|
/// Generate a procedural 3D box `MDLMesh` from `dimensions` (`simd_float3`) and
/// `segments` (`simd_uint3`).
pub fn MDLMesh::new_box(
  dimensions : (Double, Double, Double),
  segments~ : (UInt, UInt, UInt) = (1, 1, 1),
  geometry_type~ : Int64 = MDLGeometryTypeTriangles,
  inward_normals~ : Bool = false,
  allocator~ : MDLMeshBufferDataAllocator? = None,
) -> MDLMesh? {
  MDLMesh::new_box_with_dimensions(
    dimensions,
    segments=segments,
    geometry_type=geometry_type,
    inward_normals=inward_normals,
    allocator=MDLMeshBufferAllocator::from_object(allocator_or_nil(allocator).as_object()),
  )
}

///|
/// Generate a procedural 3D ellipsoid / sphere `MDLMesh` from `radii` (`simd_float3`).
pub fn MDLMesh::new_sphere(
  radii : (Double, Double, Double),
  radial_segments~ : UInt64 = 16UL,
  vertical_segments~ : UInt64 = 16UL,
  geometry_type~ : Int64 = MDLGeometryTypeTriangles,
  inward_normals~ : Bool = false,
  hemisphere~ : Bool = false,
  allocator~ : MDLMeshBufferDataAllocator? = None,
) -> MDLMesh? {
  MDLMesh::new_ellipsoid_with_radii(
    radii,
    radial_segments=radial_segments,
    vertical_segments=vertical_segments,
    geometry_type=geometry_type,
    inward_normals=inward_normals,
    hemisphere=hemisphere,
    allocator=MDLMeshBufferAllocator::from_object(allocator_or_nil(allocator).as_object()),
  )
}

///|
/// Allocate and initialize an `MDLAsset` backed by `allocator`.
pub fn MDLAsset::new_with_allocator(
  allocator : MDLMeshBufferDataAllocator,
) -> MDLAsset? {
  match MDLAsset::alloc() {
    None => None
    Some(raw) => raw.init_with_buffer_allocator(Some(MDLMeshBufferAllocator::from_object(allocator.as_object())))
  }
}
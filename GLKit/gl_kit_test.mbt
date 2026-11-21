///|
/// Black-box GLKit. Upstream `src/math_types.rs` `#[test] encoding` checks
/// the `GLKMatrix2/3/4` / `GLKVector*` / `GLKQuaternion` union encodings;
/// here the same layouts are proven live by passing them as tuples through C
/// functions and properties (`GLKMatrix4Invert`, `GLKMatrixStack`,
/// `GLKQuaternion*`, `GLKEffectPropertyTransform` 16 / 9-float matrices,
/// `GLKVector4` colors). Plus effect light / material / fog / texture
/// property round-trips. No `/* skip */` in generated. `bool *` / `int *`
/// out / in params (`isInvertible`, `viewport`) are typed `Bytes`.
// port-status: accepted
// Green on macOS and the iOS Simulator.

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// Column-major scale(2, 4, 8) then translate(1, 2, 3), as the
/// `GLKMatrix4` tuple the bindings take by value.
let m_t : (
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
  Double,
) = (2.0, 0.0, 0.0, 0.0, 0.0, 4.0, 0.0, 0.0, 0.0, 0.0, 8.0, 0.0, 1.0, 2.0, 3.0, 1.0)

///|
let m : FixedArray[Double] = tuple16(m_t)

///|
let m_inv : FixedArray[Double] = [
  0.5, 0.0, 0.0, 0.0, 0.0, 0.25, 0.0, 0.0, 0.0, 0.0, 0.125, 0.0, -0.5, -0.5, -0.375,
  1.0,
]

///|
fn tuple16(
  t : (
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
  ),
) -> FixedArray[Double] {
  let (a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15) = t
  [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15]
}

///|
fn assert_mat(got : FixedArray[Double], want : FixedArray[Double]) -> Unit raise {
  assert_eq(got.length(), want.length())
  for i in 0..<got.length() {
    if (got[i] - want[i]).abs() > 1.0e-6 {
      fail("element \{i}: \{got[i]} != \{want[i]}")
    }
  }
}

///|
test "GLKBaseEffect constant color and GLKVector4 roundtrip" {
  let fx = need(@GLKit.GLKBaseEffect::new(), "GLKBaseEffect")
  fx.set_use_constant_color(true)
  assert_true(fx.use_constant_color())
  fx.set_constant_color((0.25, 0.5, 0.75, 1.0))
  assert_eq(fx.constant_color().0, 0.25)
  assert_eq(fx.constant_color().1, 0.5)
  assert_eq(fx.constant_color().2, 0.75)
  assert_eq(fx.constant_color().3, 1.0)
  assert_eq(fx.constant_color(), (0.25, 0.5, 0.75, 1.0))
  fx.set_use_constant_color(false)
  assert_false(fx.use_constant_color())
  fx.set_label(Some(@Foundation.NSString::of("moon effect")))
  assert_eq(need(fx.label(), "label").to_str(), "moon effect")
}

///|
test "GLKTextureLoader class" {
  assert_true(@GLKit.GLKTextureLoader::hash() != 0UL)
  assert_true(@GLKit.GLKMeshBufferAllocator::hash() != 0UL)
}

///|
test "GLKMatrix4Invert flattens the (_GLKMatrix4=[16f]) union" {
  let ok = Bytes::make(1, b'\x00')
  let inv = tuple16(
@GLKit.glk_matrix4_invert(m_t, ok),
  )
  assert_eq(ok[0], b'\x01')
  assert_mat(inv, m_inv)
  // A singular matrix reports isInvertible = false.
  let ok2 = Bytes::make(1, b'\x01')
  let _ = @GLKit.glk_matrix4_invert(
    (
      0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
    ),
    ok2,
  )
  assert_eq(ok2[0], b'\x00')
}

///|
test "GLKMatrix3Invert flattens the (_GLKMatrix3=[9f]) union" {
  let ok = Bytes::make(1, b'\x00')
  let (a0, a1, a2, a3, a4, a5, a6, a7, a8) = @GLKit.glk_matrix3_invert(
    (2.0, 0.0, 0.0, 0.0, 4.0, 0.0, 0.0, 0.0, 8.0),
    ok,
  )
  assert_eq(ok[0], b'\x01')
  assert_mat([a0, a1, a2, a3, a4, a5, a6, a7, a8], [
    0.5, 0.0, 0.0, 0.0, 0.25, 0.0, 0.0, 0.0, 0.125,
  ])
}

///|
test "GLKMatrixStack load, translate, push/pop, inverse" {
  let stack = need(
    @GLKit.adopt_glkmatrixstack_retained(
      @GLKit.glk_matrix_stack_create(@CoreFoundation.cf_null()),
    ),
    "GLKMatrixStackCreate",
  )
  let s = stack.raw()
  assert_eq(
    @CoreFoundation.cf_get_type_id(s.as_cftype()),
    @GLKit.glk_matrix_stack_get_type_id(),
  )
  assert_eq(@GLKit.glk_matrix_stack_size(s), 1)
  @GLKit.glk_matrix_stack_load_matrix4(s, m_t)
  assert_mat(tuple16(@GLKit.glk_matrix_stack_get_matrix4(s)), m)
  assert_mat(tuple16(@GLKit.glk_matrix_stack_get_matrix4_inverse(s)), m_inv)
  let (b0, _, _, _) = @GLKit.glk_matrix_stack_get_matrix2(s)
  assert_eq(b0, 2.0)

  @GLKit.glk_matrix_stack_push(s)
  assert_eq(@GLKit.glk_matrix_stack_size(s), 2)
  @GLKit.glk_matrix_stack_translate(s, 1.0, 1.0, 1.0)
  let t = tuple16(@GLKit.glk_matrix_stack_get_matrix4(s))
  // M * T(1,1,1): last column = M * (1,1,1,1)
  assert_mat([t[12], t[13], t[14], t[15]], [3.0, 6.0, 11.0, 1.0])
  @GLKit.glk_matrix_stack_pop(s)
  assert_eq(@GLKit.glk_matrix_stack_size(s), 1)
  assert_mat(tuple16(@GLKit.glk_matrix_stack_get_matrix4(s)), m)
  stack.release_now()
}

///|
test "GLKQuaternion from matrix, slerp, axis" {
  let (x, y, z, w) = @GLKit.glk_quaternion_make_with_matrix3(
    (1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0),
  )
  assert_mat([x, y, z, w], [0.0, 0.0, 0.0, 1.0])
  // 90 degrees about z.
  let h = 0.7071067811865476
  let (sx, sy, sz, sw) = @GLKit.glk_quaternion_slerp(
    (0.0, 0.0, 0.0, 1.0),
    (0.0, 0.0, h, h),
    1.0,
  )
  assert_mat([sx, sy, sz, sw], [0.0, 0.0, h, h])
  let (ax, ay, az) = @GLKit.glk_quaternion_axis((0.0, 0.0, h, h))
  assert_mat([ax, ay, az], [0.0, 0.0, 1.0])
}

///|
test "GLKEffectPropertyTransform modelview and derived normal matrix" {
  let fx = need(@GLKit.GLKBaseEffect::new(), "GLKBaseEffect")
  let xf = need(fx.transform(), "transform")
  xf.set_modelview_matrix(m_t)
  assert_eq(xf.modelview_matrix(), m_t)
  assert_mat(tuple16(xf.modelview_matrix()), m)
  assert_eq(xf.modelview_matrix().13, 2.0)
  let (n0, n1, n2, n3, n4, n5, n6, n7, n8) = xf.normal_matrix()
  assert_mat([n0, n1, n2, n3, n4, n5, n6, n7, n8], [
    0.5, 0.0, 0.0, 0.0, 0.25, 0.0, 0.0, 0.0, 0.125,
  ])
}

///|
test "GLKBaseEffect light, material, fog, texture properties" {
  let fx = need(@GLKit.GLKBaseEffect::new(), "GLKBaseEffect")
  fx.set_lighting_type(@GLKit.GLKLightingTypePerPixel)
  assert_eq(fx.lighting_type(), 1)
  fx.set_light_model_two_sided(true)
  assert_true(fx.light_model_two_sided())

  let light = need(fx.light0(), "light0")
  light.set_enabled(true)
  assert_true(light.enabled())
  light.set_position((1.0, 2.0, 3.0, 0.0))
  assert_eq(light.position(), (1.0, 2.0, 3.0, 0.0))
  light.set_spot_direction((0.0, -1.0, 0.0))
  assert_eq(light.spot_direction(), (0.0, -1.0, 0.0))
  light.set_spot_cutoff(45.0)
  assert_eq(light.spot_cutoff(), 45.0)
  light.set_linear_attenuation(0.5)
  assert_eq(light.linear_attenuation(), 0.5)

  let mat = need(fx.material(), "material")
  mat.set_shininess(32.0)
  assert_eq(mat.shininess(), 32.0)
  mat.set_diffuse_color((0.5, 0.25, 0.125, 1.0))
  assert_eq(mat.diffuse_color(), (0.5, 0.25, 0.125, 1.0))

  let fog = need(fx.fog(), "fog")
  fog.set_enabled(true)
  fog.set_mode(@GLKit.GLKFogModeLinear)
  assert_eq(fog.mode(), 2)
  fog.set_start(1.0)
  fog.set_end(10.0)
  assert_eq(fog.start(), 1.0)
  assert_eq(fog.end(), 10.0)

  let tex = need(fx.texture2d0(), "texture2d0")
  tex.set_env_mode(@GLKit.GLKTextureEnvModeDecal)
  assert_eq(tex.env_mode(), 2)
  tex.set_name(7)
  assert_eq(tex.name(), 7)
  assert_eq(tex.target(), @GLKit.GLKTextureTarget2D)
}

///|
test "GLKit enum values and constants" {
  assert_eq(@GLKit.GLKTextureTarget2D, 0x0DE1U)
  assert_eq(@GLKit.GLKTextureTargetCubeMap, 0x8513U)
  assert_eq(@GLKit.GLKVertexAttribTexCoord1, 4)
  assert_eq(@GLKit.GLKTextureLoaderErrorUnsupportedTextureTarget, 19U)
  assert_eq(
    need(@GLKit.glk_texture_loader_error_domain(), "GLKTextureLoaderErrorDomain").to_str(),
    "GLKTextureLoaderErrorDomain",
  )
}

///|
test "vDSP_vadd writes the output buffer in place" {
  let a : FixedArray[Float] = [1.0, 2.0, 3.0, 4.0]
  let b : FixedArray[Float] = [10.0, 20.0, 30.0, 40.0]
  let c : FixedArray[Float] = FixedArray::make(4, 0.0)
  @Accelerate.v_dsp_vadd(a, 1L, b, 1L, c, 1L, 4UL)
  inspect(c, content="[11, 22, 33, 44]")
}

///|
test "vDSP_sve sums with a stride" {
  let a : FixedArray[Float] = [1.0, 100.0, 2.0, 100.0, 3.0, 100.0]
  let sum : FixedArray[Float] = FixedArray::make(1, 0.0)
  @Accelerate.v_dsp_sve(a, 2L, sum, 3UL)
  inspect(sum[0], content="6")
}

///|
test "vDSP double-precision dot product" {
  let a : FixedArray[Double] = [1.0, 2.0, 3.0]
  let b : FixedArray[Double] = [4.0, 5.0, 6.0]
  let r : FixedArray[Double] = FixedArray::make(1, 0.0)
  @Accelerate.v_dsp_dotpr_d(a, 1L, b, 1L, r, 3UL)
  inspect(r[0], content="32")
}

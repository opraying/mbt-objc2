///|
test "LZFSE buffer round trip" {
  let src = b"hello hello hello hello hello compression compression"
  let alg = @Compression.COMPRESSION_LZFSE.reinterpret_as_int()
  let packed = Bytes::make(256, 0)
  let n = @Compression.compression_encode_buffer(
    packed,
    256UL,
    src,
    src.length().to_uint64(),
    @Objc2Runtime.null_ptr(),
    alg,
  )
  inspect(n > 0UL, content="true")
  let out = Bytes::make(src.length(), 0)
  let m = @Compression.compression_decode_buffer(
    out,
    src.length().to_uint64(),
    packed[:n.to_int()].to_bytes(),
    n,
    @Objc2Runtime.null_ptr(),
    alg,
  )
  inspect(m == src.length().to_uint64(), content="true")
  inspect(out == src, content="true")
}

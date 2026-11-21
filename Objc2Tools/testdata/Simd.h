/* Fixture for SIMD spelling / emit. Local typedefs so Cloud (no
 * `<simd/simd.h>`) still parses. Apple SIMD is the same layout. */

typedef float simd_float3 __attribute__((ext_vector_type(3)));
typedef float simd_float4 __attribute__((ext_vector_type(4)));
typedef double simd_double2 __attribute__((ext_vector_type(2)));
typedef _Float16 simd_half3 __attribute__((ext_vector_type(3)));
typedef float packed_float2 __attribute__((ext_vector_type(2)));
typedef struct { simd_float4 vector; } simd_quatf;
typedef struct { simd_float4 columns[4]; } simd_float4x4;
typedef struct MTLPackedFloat3 {
  float x;
  float y;
  float z;
} MTLPackedFloat3;

@interface NSObject
@end

@interface Host : NSObject
@property simd_float3 simdPosition;
@property simd_float4x4 simdTransform;
@property simd_quatf simdOrientation;
- (simd_float3)convert:(simd_float3)p toNode:(id)node;
- (simd_float4)float4;
- (simd_double2)double2;
@property simd_half3 halfPosition;
@property packed_float2 packedXY;
@property MTLPackedFloat3 packed3;
@end

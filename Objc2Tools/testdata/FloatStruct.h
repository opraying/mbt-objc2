/* Fixture for homogeneous float-struct emit. Local typedefs so Cloud
 * (no QuartzCore) still parses. Apple CAFrameRateRange is the same. */

typedef struct CAFrameRateRange {
  float minimum;
  float maximum;
  float preferred;
} CAFrameRateRange;

typedef struct GCPoint2 {
  float x;
  float y;
} GCPoint2;

CAFrameRateRange CAFrameRateRangeMake(float minimum, float maximum,
                                      float preferred);
_Bool CAFrameRateRangeIsEqualToRange(CAFrameRateRange range,
                                     CAFrameRateRange other);

@interface NSObject
@end

@interface Host : NSObject
@property CAFrameRateRange preferredFrameRateRange;
@property GCPoint2 point;
@end

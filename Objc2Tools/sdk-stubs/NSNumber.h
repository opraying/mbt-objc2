/* Hand-minimized NSNumber. Not the Apple SDK. */
#import "NSValue.h"

@interface NSNumber : NSValue
+ (instancetype)numberWithBool:(BOOL)value;
+ (instancetype)numberWithInteger:(NSInteger)value;
+ (instancetype)numberWithDouble:(double)value;
- (BOOL)boolValue;
- (NSInteger)integerValue;
- (double)doubleValue;
@end

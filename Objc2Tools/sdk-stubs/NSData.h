/* Hand-minimized NSData. Not the Apple SDK. */
#import "NSObject.h"

@interface NSData : NSObject
+ (instancetype)dataWithBytes:(const void *)bytes length:(NSUInteger)length;
- (NSUInteger)length;
- (const void *)bytes;
@end

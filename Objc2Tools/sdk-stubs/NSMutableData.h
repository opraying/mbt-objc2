/* Hand-minimized NSMutableData. Not the Apple SDK. */
#import "NSData.h"

@interface NSMutableData : NSData
+ (instancetype)data;
- (void)appendBytes:(const void *)bytes length:(NSUInteger)length;
@end

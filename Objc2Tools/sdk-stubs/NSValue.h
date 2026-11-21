/* Hand-minimized NSValue. Not the Apple SDK. */
#import "NSObject.h"

@interface NSValue : NSObject
+ (instancetype)valueWithPointer:(const void *)pointer;
- (void *)pointerValue;
@end

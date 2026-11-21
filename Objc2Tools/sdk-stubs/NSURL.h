/* Hand-minimized NSURL. Not the Apple SDK. */
#import "NSObject.h"
#import "NSString.h"

@interface NSURL : NSObject
+ (instancetype)URLWithString:(NSString *)URLString;
- (NSString *)absoluteString;
- (NSString *)path;
@end

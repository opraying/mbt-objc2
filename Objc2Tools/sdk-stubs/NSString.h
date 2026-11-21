/* Hand-minimized NSString. Not the Apple SDK. */
#import "NSObject.h"

@interface NSString : NSObject
- (const char *)UTF8String;
- (NSUInteger)length;
+ (instancetype)stringWithUTF8String:(const char *)utf8;
+ (instancetype)stringWithString:(NSString *)string;
- (BOOL)isEqualToString:(NSString *)aString;
- (BOOL)hasPrefix:(NSString *)str;
- (BOOL)hasSuffix:(NSString *)str;
- (BOOL)containsString:(NSString *)str;
- (NSString *)stringByAppendingString:(NSString *)aString;
- (NSString *)lowercaseString;
- (NSString *)uppercaseString;
- (NSInteger)integerValue;
- (double)doubleValue;
- (BOOL)boolValue;
@end

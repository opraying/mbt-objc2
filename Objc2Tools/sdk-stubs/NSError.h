/* Hand-minimized NSError. Not the Apple SDK. */
#import "NSObject.h"
#import "NSString.h"
#import "NSDictionary.h"

@interface NSError : NSObject
+ (instancetype)errorWithDomain:(NSString *)domain
                           code:(NSInteger)code
                       userInfo:(NSDictionary *)dict;
- (NSString *)domain;
- (NSInteger)code;
- (NSString *)localizedDescription;
@end

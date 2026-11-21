/* Hand-minimized NSDictionary. Not the Apple SDK. */
#import "NSObject.h"

@interface NSDictionary : NSObject
+ (instancetype)dictionaryWithObject:(id)object forKey:(id)key;
- (NSUInteger)count;
- (id)objectForKey:(id)aKey;
- (NSArray *)allKeys;
@end

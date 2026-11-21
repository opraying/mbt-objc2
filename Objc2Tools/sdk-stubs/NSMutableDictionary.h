/* Hand-minimized NSMutableDictionary. Not the Apple SDK. */
#import "NSDictionary.h"

@interface NSMutableDictionary : NSDictionary
+ (instancetype)dictionary;
- (void)setObject:(id)anObject forKey:(id)aKey;
- (void)removeObjectForKey:(id)aKey;
@end

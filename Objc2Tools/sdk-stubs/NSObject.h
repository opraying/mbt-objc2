/* Hand-minimized NSObject. Not the Apple SDK. */
#import "objc-types.h"

@interface NSObject
- (NSUInteger)hash;
- (id)description;
- (BOOL)isEqual:(id)object;
- (void)notAllowlisted;
- (Class)class;
- (BOOL)isKindOfClass:(Class)aClass;
- (BOOL)respondsToSelector:(SEL)aSelector;
@end

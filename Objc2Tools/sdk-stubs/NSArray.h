/* Hand-minimized NSArray. Not the Apple SDK. */
#import "NSObject.h"

@interface NSArray : NSObject
+ (id)arrayWithObject:(id)object;
- (NSUInteger)count;
- (id)objectAtIndex:(NSUInteger)index;
+ (instancetype)array;
- (id)firstObject;
- (id)lastObject;
- (BOOL)containsObject:(id)anObject;
- (NSArray *)arrayByAddingObject:(id)anObject;
@end

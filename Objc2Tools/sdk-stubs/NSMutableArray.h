/* Hand-minimized NSMutableArray. Not the Apple SDK. */
#import "NSArray.h"

@interface NSMutableArray : NSArray
+ (instancetype)array;
- (void)addObject:(id)anObject;
- (void)insertObject:(id)anObject atIndex:(NSUInteger)index;
- (void)removeObjectAtIndex:(NSUInteger)index;
- (void)removeLastObject;
- (void)removeAllObjects;
@end

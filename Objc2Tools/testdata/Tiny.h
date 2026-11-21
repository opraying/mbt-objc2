/* Fixture header for translator IR tests. Not an Apple SDK header.
 * NSObject is a local stub so libclang can parse without Xcode. */

@interface NSObject
@end

@interface Tiny : NSObject
- (int)foo;
+ (instancetype)new;
@end

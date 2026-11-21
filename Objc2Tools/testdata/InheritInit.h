/* Inherited instancetype initializers (no SDK needed). */
@interface NSObject
- (instancetype)init;
@end
@interface NSString : NSObject
@end
@interface Item : NSObject
- (instancetype)initWithIdentifier:(NSString *)identifier;
- (id)initialValueLike;
+ (instancetype)itemNamed:(NSString *)name;
@end
@interface Sectioned : Item
@end
@interface Locked : Item
- (instancetype)initWithIdentifier:(NSString *)identifier __attribute__((unavailable));
@end

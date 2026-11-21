/* Fixture for Block encodes (`clang_ir.c` enrich_block_encode): typedef'd
 * Blocks record their result spelling, `(^)()` counts as no arguments, and
 * Blocks with more than four arguments keep their signature. */

typedef signed char BOOL;
typedef long NSInteger;

@interface NSObject
@end

@interface NSView : NSObject
- (NSInteger)tag;
@end

typedef NSView * _Nonnull (^BSViewProvider)(NSObject * _Nonnull item);
typedef NSObject * _Nonnull (^BSNoProtoBlock)();
typedef void (^BSWideHandler)(NSObject *source, float x, float y, float z, BOOL pressed);

@interface BSHost : NSObject
- (void)setViewProvider:(BSViewProvider)provider;
- (void)runBlock:(BSNoProtoBlock)block;
- (void)setWideHandler:(BSWideHandler)handler;
@end

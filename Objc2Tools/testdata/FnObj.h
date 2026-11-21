/* C functions taking ObjC objects (no SDK needed). */
@interface NSObject
@end
@interface NSString : NSObject
- (unsigned long)length;
@end
@protocol MTLDevice
- (NSString *)name;
@end
#pragma clang assume_nonnull begin
void ObjFnTakesString(NSString *s);
void ObjFnTakesMaybeString(NSString * _Nullable s);
void ObjFnTakesDevice(id<MTLDevice> d);
void ObjFnTakesAnything(id _Nullable x);
void ObjFnTakesName(const char *name, const char * _Nullable maybe);
@interface Thing : NSObject
- (void)setCName:(const char *)name;
- (void)setLongCName:(const char *)name extra:(double)extra other:(id)other tail:(long)tail;
- (instancetype)initWithCString:(const char *)s encoding:(unsigned long)encoding;
+ (instancetype)nameWithBytes:(const char *)bytes length:(unsigned long)length;
@end
#pragma clang assume_nonnull end
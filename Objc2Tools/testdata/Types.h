/* Fixture for type precision (tr-types): integer `…Ref` handles, plain C
 * struct-pointer opaques, `void *` buffers / CF outs, scalar outs, typed C
 * object returns, object typedefs, `id<P>`, init-family `id`, and
 * NS_UNAVAILABLE init/new. Local typedefs so it parses without an SDK. */

typedef unsigned int UInt32;
typedef signed int OSStatus;
typedef UInt32 MIDIObjectRef;
typedef MIDIObjectRef MIDIClientRef;
typedef const void *CFTypeRef;
typedef const struct __CFString *CFStringRef;
typedef struct __CFUUID *CFUUIDRef;
typedef struct _CGLContextObject *CGLContextObj;
typedef struct cp_drawable_s *cp_drawable_t;
typedef _Bool BOOL;

OSStatus MIDIClientCreate(CFStringRef name, MIDIClientRef *outClient);
OSStatus MIDIClientDispose(MIDIClientRef client);
OSStatus CGLSetCurrentContext(CGLContextObj ctx);
CGLContextObj CGLGetCurrentContext(void);
OSStatus CGLCreateContextish(UInt32 flags, CGLContextObj _Nullable *ctx);
void cp_drawable_encode_present(cp_drawable_t drawable);
OSStatus SetEventParameter(void *inEvent, UInt32 inSize, const void *inDataPtr);
OSStatus VTSessionCopyProperty(CFTypeRef session, CFStringRef key, void *propertyValueOut);
void CFArrayAppendValue(CFTypeRef array, const void *value);
double GLKMatrixInvertish(double m, _Bool *isInvertible);
typedef struct { float m00, m01, m10, m11; } TyMat2;
TyMat2 TyMat2Invert(TyMat2 matrix, _Bool *isInvertible);

@class NSError;

@interface NSObject
+ (instancetype)new;
+ (instancetype)alloc;
- (instancetype)init;
@end

@interface NSString : NSObject
- (unsigned long)length;
@end

typedef NSString *CKRecordType;

NSString *NSStringFromThing(int x);
Class NSClassFromString(NSString *name);

@protocol MTLDevice
- (NSString *)name;
@end

@interface Thing : NSObject
- (instancetype)init __attribute__((unavailable));
+ (instancetype)new __attribute__((unavailable));
- (id)initWithDevice:(id<MTLDevice>)device type:(CKRecordType)type;
- (CFStringRef)colorMatrix;
+ (Thing *)thingWithUUID:(CFUUIDRef)uuid;
- (BOOL)getSecureBootEnabled:(BOOL *)secureBootEnabled error:(NSError **)error;
@end

@interface Odd : NSObject
- (instancetype)new __attribute__((unavailable));
- (void)poke;
@end
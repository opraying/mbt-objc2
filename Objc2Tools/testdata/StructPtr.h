/* Fixture for struct-pointer arguments, nullable CF arguments and CF
 * subtype typedef chains. Local typedefs so Cloud (no SDK) still parses;
 * shapes match CoreGraphics / CoreVideo / Foundation. */

typedef double CGFloat;
typedef unsigned long size_t;
typedef struct CGPoint { CGFloat x; CGFloat y; } CGPoint;
typedef struct CGSize { CGFloat width; CGFloat height; } CGSize;
typedef struct CGRect { CGPoint origin; CGSize size; } CGRect;
typedef struct CGAffineTransform {
  CGFloat a, b, c, d;
  CGFloat tx, ty;
} CGAffineTransform;
typedef struct _NSRange { unsigned long location; unsigned long length; } NSRange;
typedef NSRange *NSRangePointer;
typedef enum CGRectEdge { CGRectMinXEdge, CGRectMinYEdge } CGRectEdge;

typedef struct CGPath *CGMutablePathRef;
typedef const struct CGPath *CGPathRef;
typedef struct CGColor *CGColorRef;
typedef const struct __CFDictionary *CFDictionaryRef;
typedef const struct __CFString *CFStringRef;
typedef const struct __CFAllocator *CFAllocatorRef;
typedef unsigned long CFTypeID;

typedef struct __CVBuffer *CVBufferRef;
typedef CVBufferRef CVImageBufferRef;
typedef CVImageBufferRef CVPixelBufferRef;

#pragma clang assume_nonnull begin

void CGPathAddRect(CGMutablePathRef path, const CGAffineTransform * _Nullable m,
                   CGRect rect);
void CGPathAddLines(CGMutablePathRef path, const CGAffineTransform * _Nullable m,
                    const CGPoint * _Nullable points, size_t count);
CGMutablePathRef _Nullable CGPathCreateMutableCopyByTransformingPath(
    CGPathRef _Nullable path, const CGAffineTransform * _Nullable transform);
void CGContextConcatLike(const CGAffineTransform *t);
void CGRectDivide(CGRect rect, CGRect *slice, CGRect *remainder,
                  CGRectEdge edge, CGFloat amount);
_Bool CGRectMakeWithDictionaryRepresentation(CFDictionaryRef _Nullable dict,
                                             CGRect * _Nullable rect);
void CTRunGetPositions(CGPathRef run, NSRange range, CGPoint buffer[]);
CFStringRef _Nullable CFCopyMaybe(CFAllocatorRef allocator,
                                  CFStringRef _Nullable s, CFStringRef other);
void CGColorMaybe(CGColorRef _Nullable color);
void CGContextSetLineDashLike(CGColorRef c, CGFloat phase,
                              const CGFloat * _Nullable lengths, size_t count);
CGColorRef _Nullable CGColorCreateLike(CGColorRef _Nullable space,
                                       const CGFloat * _Nullable components);
typedef unsigned short CGGlyph;
void CTFontDrawGlyphsLike(CGColorRef font, const CGGlyph glyphs[],
                          const CGPoint positions[], size_t count);
void CTFontGetGlyphsLike(CGColorRef font, const unsigned short *characters,
                         CGGlyph *glyphs, long count);

CFTypeID CVPixelBufferGetTypeID(void);
size_t CVPixelBufferGetWidth(CVPixelBufferRef pixelBuffer);
CVBufferRef CVBufferRetain(CVBufferRef buffer);
size_t CVImageBufferGetSomething(CVImageBufferRef imageBuffer);

typedef struct { long location; long length; } CFRange;
CGSize CTFramesetterSuggestFrameSizeLike(CGPathRef fs, CFRange stringRange,
                                         CGSize constraints, CFRange * _Nullable fitRange);

int GetOwnerLike(CGColorRef access, unsigned int *userId, unsigned int *groupId,
                 CGColorRef _Nullable * _Nullable aclList);
int GetNodeInfoLike(CGColorRef graph, int node, CGRect *outRect,
                    CGColorRef _Nullable * _Nullable outColor);

#pragma clang assume_nonnull end

@interface NSObject
@end

@protocol MediaTiming
- (double)beginTime;
@end

@interface SPString : NSObject
- (int)length;
@end
@interface NSArray<__covariant ObjectType> : NSObject
- (unsigned long)count;
@end
@interface NSDictionary<KeyType, __covariant ObjectType> : NSObject
- (unsigned long)count;
@end
@interface NSSet<__covariant ObjectType> : NSObject
- (unsigned long)count;
@end
@protocol SPDevice
- (int)tag;
@end
typedef SPString *SPKey;

@interface Host : NSObject <MediaTiming>
- (nullable id)attributesAtIndex:(unsigned long)i
                  effectiveRange:(nullable NSRangePointer)range;
- (void)applyTransform:(const CGAffineTransform *)t;
- (void)maybeTransform:(const CGAffineTransform * _Nullable)t;
- (void)setColor:(nullable CGColorRef)c;
- (void)drawRects:(const CGRect *)rects count:(long)count;
- (NSRange)glyphRangeForCharacterRange:(NSRange)charRange
                  actualCharacterRange:(nullable NSRangePointer)actualCharRange;
- (float * const _Nullable * _Nullable)floatChannelData;
- (NSRange)checkString:(nullable id)s details:(NSObject * _Nullable * _Nullable)details;
- (void)setAction:(SEL _Nullable)action;
+ (instancetype)alloc;
- (NSArray<SPString *> *)names;
- (nullable NSArray *)untypedNames;
- (void)setNames:(NSArray<SPString *> *)names;
- (void)useKeys:(nullable NSArray<SPKey> *)keys;
- (void)useTable:(NSDictionary<SPString *, SPString *> *)table;
- (void)useLoose:(NSDictionary<SPString *, id> *)loose;
- (NSSet<SPString *> *)tags;
- (NSDictionary<SPString *, id> *)info;
- (void)useTags:(nullable NSSet<SPString *> *)tags;
- (void)useDevices:(NSArray<id<SPDevice>> *)devices;
- (void)useNested:(NSArray<NSArray<SPString *> *> *)nested;
- (void)loadKeys:(NSArray<SPString *> *)keys
    completionHandler:(void (^)(SPString * _Nullable s))completionHandler;
- (nullable instancetype)initWithTag:(int)tag action:(SEL _Nullable)action;
- (void)setDoubleAction:(SEL _Nonnull)action;
+ (instancetype)itemWithTitle:(int)tag action:(SEL _Nullable)action keyCode:(int)code;
@end

/* Lightweight generics on C functions. */
NSArray<SPString *> * _Nullable SPCopyNames(NSSet<SPString *> * _Nonnull input);

/* C function-pointer parameters (FSEventStreamCreate-like). */
typedef void (*SPEventCallback)(void *info, int count);
typedef struct SPEventContext { long version; void *info; } SPEventContext;
void *SPStreamCreate(SPEventCallback callback, SPEventContext *context, void (*raw)(int), int flags);

/* Plain void * arguments. */
typedef const void *SPTypeRef;
int SPNumberGetValue(SPTypeRef number, int theType, void *valuePtr);
void SPSetContext(void *refCon, const void *key);

/* CF Create / Copy and nullable results. */
typedef const struct __SPString *SPStringRef2;
typedef const void *CFTypeRef;
CFTypeRef SPCopyPowerInfo(void);
typedef void (*SPProcPtr)(void);
typedef SPProcPtr SPHookUPP;
SPHookUPP NewSPHookUPP(SPProcPtr p);
SPStringRef2 SPStringNewThing(void);
CFTypeRef _Nullable SPGetDescription(CFTypeRef blob);
CFTypeRef SPGetValue(CFTypeRef blob);

/* Header constants without a symbol. */
#define kSPNameKey "Current Capacity"
#define kSPEscaped "a\tb"
static const double SPVariableLength = -1.0;
static const float SPHalf = 0.5f;
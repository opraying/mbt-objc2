/* Raw C pointers on ObjC methods (`^?`, `T **`, `char **`), pointer and
 * enum fields inside by-value structs, a 17-leaf mixed struct argument.
 * Local typedefs so Cloud (no SDK) still parses; shapes match Foundation
 * (`methodForSelector:`, `NSInputStream getBuffer:length:`,
 * `NSHashEnumerator`), AppKit (`NSView getRectsBeingDrawn:count:`),
 * CoreGraphics (`CGContentToneMappingInfo`, `CGColorDataFormat`) and
 * CoreVideo (`CVTimeStamp`). */
typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef unsigned long size_t;
typedef signed char BOOL;
typedef unsigned char uint8_t;
typedef short int16_t;
typedef int int32_t;
typedef unsigned int uint32_t;
typedef long long int64_t;
typedef unsigned long long uint64_t;
typedef double CGFloat;
typedef struct CGPoint { CGFloat x; CGFloat y; } CGPoint;
typedef struct CGSize { CGFloat width; CGFloat height; } CGSize;
typedef struct CGRect { CGPoint origin; CGSize size; } CGRect;
typedef id (*IMP)(id, SEL, ...);
typedef const struct __CFDictionary *CFDictionaryRef;

typedef enum RPToneMapping : uint32_t RPToneMapping;
enum RPToneMapping : uint32_t {
  RPToneMappingDefault = 0,
  RPToneMappingNone = 1
};

typedef enum __attribute__((flag_enum)) : uint32_t {
  RPBitmapAlphaFirst = 1 << 0,
  RPBitmapFloat = 1 << 8
} RPBitmapInfo;

typedef enum RPIntent : int32_t RPIntent;
enum RPIntent : int32_t {
  RPIntentDefault = 0,
  RPIntentPerceptual = 1
};

typedef struct {
  RPToneMapping method;
  CFDictionaryRef _Nullable options;
} RPToneMappingInfo;

typedef struct {
  uint32_t version;
  void *_Nullable info;
  RPBitmapInfo bitmapInfo;
  size_t bitsPerComponent;
  size_t bytesPerRow;
  RPIntent intent;
  const CGFloat *_Nullable decode;
} RPDataFormat;

typedef struct {
  NSUInteger pi;
  NSUInteger si;
  void *_Nullable bs;
} RPEnumerator;

typedef struct {
  int16_t subframes;
  int16_t subframeDivisor;
  uint32_t counter;
  uint32_t type;
  uint32_t flags;
  int16_t hours;
  int16_t minutes;
  int16_t seconds;
  int16_t frames;
} RPSmpte;

typedef struct {
  uint32_t version;
  int32_t videoTimeScale;
  int64_t videoTime;
  uint64_t hostTime;
  double rateScalar;
  int64_t videoRefreshPeriod;
  RPSmpte smpteTime;
  uint64_t flags;
  uint64_t reserved;
} RPTimeStamp;

#pragma clang assume_nonnull begin

@interface NSObject
- (IMP)methodForSelector:(SEL)aSelector;
@end

@interface RPThing : NSObject
- (void)sortUsingFunction:(NSInteger (*)(id, id, void *_Nullable))compare
                  context:(void *_Nullable)context;
- (BOOL)getBuffer:(uint8_t *_Nullable *_Nonnull)buffer length:(NSUInteger *)len;
- (void)getRectsBeingDrawn:(const CGRect *_Nullable *_Nullable)rects
                     count:(NSInteger *_Nullable)count;
- (void)getPlanes:(unsigned char *_Nullable *_Nonnull)planes;
- (RPToneMappingInfo)toneMappingInfo;
- (void)setToneMappingInfo:(RPToneMappingInfo)info;
- (RPEnumerator)enumerator;
- (void)useFormat:(RPDataFormat)format;
- (CGFloat)timeFor:(RPTimeStamp)timeStamp;
@end

RPToneMappingInfo RPGetToneMappingInfo(void);

typedef struct OpaqueRPObject *RPObjectRef;
typedef uint32_t RPStage;
/* `FSFileOperationCopyStatus`: scalar outs next to two pointer outs. */
int32_t RPCopyStatus(RPObjectRef op, RPStage *stage, int32_t *error,
                     CFDictionaryRef _Nullable *_Nullable statusDictionary,
                     void *_Nullable *_Nullable info);
/* `JSObjectMakeDeferredPromise`: a pointer result next to several outs. */
RPObjectRef _Nullable RPMakeDeferred(RPObjectRef ctx,
                                     RPObjectRef _Nullable *_Nullable resolve,
                                     RPObjectRef _Nullable *_Nullable reject);

#pragma clang assume_nonnull end

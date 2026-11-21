/* Plain C enums as newtypes, NSOperatingSystemVersion as a named struct
 * (no SDK needed). NS_ENUM spelled out: `typedef enum T : U T; enum T : U {…}`. */
typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef signed char BOOL;
typedef long long int64_t;

typedef enum NSAppPolicy : NSInteger NSAppPolicy;
enum NSAppPolicy : NSInteger {
  NSAppPolicyRegular = 0,
  NSAppPolicyAccessory = 1,
  NSAppPolicyProhibited = 2
};

typedef enum NSCountStyle : NSUInteger NSCountStyle;
enum NSCountStyle : NSUInteger {
  NSCountStyleFile = 0,
  NSCountStyleMemory = 2
};

typedef enum { DemoEdgeMin, DemoEdgeMax } DemoEdge;

typedef enum __attribute__((flag_enum)) : NSUInteger {
  DemoMaskA = 1 << 0,
  DemoMaskB = 1 << 1
} DemoMask;

enum { kDemoAnonymous = 7 };

typedef struct {
  NSInteger majorVersion;
  NSInteger minorVersion;
  NSInteger patchVersion;
} NSOperatingSystemVersion;

@interface NSObject
@end
@interface NSString : NSObject
@end
@interface NSApp : NSObject
@property NSAppPolicy activationPolicy;
- (NSString *)stringFromByteCount:(int64_t)count countStyle:(NSCountStyle)style;
- (NSCountStyle)countStyle;
- (NSOperatingSystemVersion)operatingSystemVersion;
- (BOOL)isAtLeast:(NSOperatingSystemVersion)version;
- (void)divideEdge:(DemoEdge)edge amount:(double)amount;
- (void)maskWith:(DemoMask)mask;
- (void)onPolicy:(void (^)(NSAppPolicy policy))handler;
- (void)onMask:(void (^)(DemoMask mask))handler;
- (void)onStyle:(void (^)(NSCountStyle style, NSString *name))handler;
- (void)onEdge:(void (^)(DemoEdge edge))handler;
- (void)readMask:(DemoMask *)mask;
- (void)readPolicy:(NSAppPolicy *)policy;
@end

NSAppPolicy NSAppPolicyFor(NSCountStyle style);
DemoEdge DemoEdgeFlip(DemoEdge edge);
void DemoEdgeRead(DemoEdge * _Nullable edge);

/* Fixture for integer #define constants in IR. Local so Cloud
 * (no SDK) still parses. Not an Apple header. Function-like and
 * alias macros stay out. */

#define kCFStringEncodingMacRoman 0
#define kCFStringEncodingUTF8 0x08000100
#define NSWindowStyleMaskFullScreen (1 << 14)
#define kParenthesized (4)
#define kAliasMacro kCFStringEncodingMacRoman
#define PLUS(x, y) ((x) + (y))
#define kCFCoreFoundationVersionNumber10_0 256.0
